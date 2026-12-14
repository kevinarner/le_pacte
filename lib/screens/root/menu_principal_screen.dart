import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/chat_apres_swend.dart';
import '../../models/demande_statut.dart';
import '../../models/fil_de_discussion.dart';
import '../../models/gel_swend.dart';
import '../../models/pacte.dart';
import '../../models/perspective_pacte.dart';
import '../../models/statut_pacte.dart';
import '../../services/app_store.dart';
import '../../services/chat_apres_swend_repository.dart';
import '../../services/pacte_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/date_fr.dart';
import '../../utils/heure_paris.dart';
import '../../utils/noms.dart';
import '../../widgets/action_disponibilite.dart';
import '../../widgets/carte/elements_carte.dart';
import '../../widgets/carte/livre_carte.dart';
import '../accueil/accueil_screen.dart';
import '../creer_pacte/creer_pacte_screen.dart';
import '../detail_pacte/chat_apres_swend_screen.dart';
import '../detail_pacte/chat_screen.dart';
import '../detail_pacte/detail_pacte_screen.dart';
import '../profil/profil_screen.dart';

/// Écran d'accueil général après connexion. Chaque Swend est pensé comme
/// un objet autonome qui porte lui-même sa messagerie (voir le détail
/// d'un pacte) : cet écran ne propose donc plus de section Messagerie
/// indépendante, seulement le prochain rendez-vous, une éventuelle
/// notification de message, la liste des Swends et un accès discret au
/// profil.
///
/// Présentation (14/12) : une carte de restaurant (« Maison »). La
/// couverture porte l'accueil ; « Mes Swends » et « Profil » sont les pages
/// suivantes, que l'on ouvre en tournant les pages au lieu d'ouvrir un
/// nouvel écran. Contenu, ordre et actions inchangés.
class MenuPrincipalScreen extends StatefulWidget {
  final VoidCallback onDeconnexion;
  final VoidCallback onChanged;

  const MenuPrincipalScreen({
    super.key,
    required this.onDeconnexion,
    required this.onChanged,
  });

  @override
  State<MenuPrincipalScreen> createState() => _MenuPrincipalScreenState();
}

const _pageCouverture = 0;
const _pageMesSwends = 1;
const _pageProfil = 2;

class _MenuPrincipalScreenState extends State<MenuPrincipalScreen> {
  final _livre = LivreCarteControleur();
  int _page = _pageCouverture;
  List<Pacte>? mesPactes;
  List<FilDeDiscussion>? mesFils;

  /// Chats après le Swend ouverts (D-023b).
  List<ChatApresSwend>? mesChatsApres;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    try {
      final pactes = await PacteRepository.mesPactes();
      if (!mounted) return;
      setState(() => mesPactes = pactes);
    } catch (_) {
      // Purement indicatif : on laisse simplement vide si ça échoue.
    }
    try {
      final fils = await PacteRepository.mesFilsDeDiscussion();
      if (!mounted) return;
      setState(() => mesFils = fils);
    } catch (_) {
      // Idem.
    }
    try {
      final chats = await ChatApresSwendRepository.mesChats();
      if (!mounted) return;
      setState(() => mesChatsApres = chats);
    } catch (_) {
      // Idem.
    }
  }

  PerspectivePacte? _perspective(Pacte p) =>
      PerspectivePacte.de(p, AppStore.moi.id);

  /// Je serai réellement présent à ce Swend : titulaire, ou personne
  /// tierce qui a accepté de prendre une place. Une personne seulement
  /// "prévue en cas d'imprévu" n'y va pas.
  bool _jyVais(Pacte p) {
    final v = _perspective(p);
    if (v == null) return false;
    return v.estTitulaire || v.maFiche!.selectionne;
  }

  /// Un pacte attend une action de ma part : c'est mon tour de choisir
  /// une date ou de répondre (titulaire), ou une demande "Un imprévu ?"
  /// m'attend (personne tierce).
  bool _actionRequise(Pacte p) {
    final v = _perspective(p);
    if (v == null) return false;
    if (!v.estTitulaire) {
      // Après l'heure du Swend, une demande encore en attente n'est plus
      // d'actualité (D-023a) : rien à faire.
      return imprevuOuvert(p, DateTime.now()) &&
          !v.maFiche!.selectionne &&
          v.maFiche!.demandeStatut == DemandeStatut.envoyee;
    }
    return pacteEstMonTour(p.statut, v.jeSuisInitiateur);
  }

  Pacte? get _prochainPacte {
    final liste = mesPactes;
    if (liste == null) return null;
    final maintenant = DateTime.now();
    final confirmes =
        liste
            .where(
              (p) =>
                  p.statut == StatutPacte.confirme &&
                  _jyVais(p) &&
                  p.dateRetenue != null &&
                  p.dateRetenue!.isAfter(maintenant),
            )
            .toList()
          ..sort((a, b) => a.dateRetenue!.compareTo(b.dateRetenue!));
    return confirmes.isEmpty ? null : confirmes.first;
  }

  /// Swends à venir : ni terminés, ni annulés, ni passés (un Swend dont
  /// l'heure est passée rejoint « Passés et annulés », D-023a).
  int get _pactesAVenir {
    final maintenant = DateTime.now();
    return mesPactes
            ?.where(
              (p) =>
                  _jyVais(p) &&
                  p.statut != StatutPacte.maintenu &&
                  p.statut != StatutPacte.annule &&
                  p.statut != StatutPacte.annuleDoubleAbsence &&
                  !estPasse(p, maintenant),
            )
            .length ??
        0;
  }

  int get _nombreActionsRequises =>
      mesPactes?.where(_actionRequise).length ?? 0;

  /// Mes rôles de personne de confiance encore d'actualité (Swend ni
  /// passé ni annulé, et pas "indisponible" : refusé, clôturé, désisté),
  /// du plus proche au plus lointain. Un rôle n'est pas un Swend "à
  /// venir" tant que je n'ai pas accepté de prendre la place.
  List<(Pacte, PerspectivePacte)> get _rolesTiers {
    final liste = mesPactes;
    if (liste == null) return [];
    final maintenant = DateTime.now();
    final roles = [
      for (final p in liste)
        if (_perspective(p) case final v? when !v.estTitulaire)
          if (p.statut != StatutPacte.maintenu &&
              p.statut != StatutPacte.annule &&
              p.statut != StatutPacte.annuleDoubleAbsence &&
              (p.dateRetenue == null || p.dateRetenue!.isAfter(maintenant)) &&
              !v.maFiche!.demandeStatut.estIndisponible)
            (p, v),
    ];
    roles.sort((a, b) {
      final da = a.$1.dateRetenue;
      final db = b.$1.dateRetenue;
      if (da == null || db == null) return da == null ? 1 : -1;
      return da.compareTo(db);
    });
    return roles;
  }

  /// Demandes "Un imprévu ?" qui attendent ma réponse : en tête d'accueil.
  List<(Pacte, PerspectivePacte)> get _demandesTiers => [
    for (final (p, v) in _rolesTiers)
      if (_actionRequise(p)) (p, v),
  ];

  /// Rôles sans action à faire : prévu (pas encore sollicité) ou ayant
  /// accepté de prendre la place.
  List<(Pacte, PerspectivePacte)> get _onCompteSurMoi => [
    for (final (p, v) in _rolesTiers)
      if (!_actionRequise(p) &&
          (v.maFiche!.selectionne || v.maFiche!.demandeStatut == null))
        (p, v),
  ];

  /// Les conversations où l'interlocuteur a écrit depuis ma dernière
  /// lecture (suivi enregistré en base), de la plus récente à la plus
  /// ancienne — une box chacune, dans les deux sens (titulaire ↔ personne
  /// de confiance). Ouvrir la conversation la marque comme lue.
  /// Les conversations d'un Swend passé sont terminées (D-023a) : plus de
  /// box sur l'accueil, elles restent lisibles depuis la fiche.
  List<FilDeDiscussion> get _filsNonLus {
    final fils = mesFils;
    if (fils == null) return [];
    final maintenant = DateTime.now();
    return fils
        .where(
          (f) =>
              f.nonLu &&
              f.dateNonLu != null &&
              (f.dateConcernee == null || f.dateConcernee!.isAfter(maintenant)),
        )
        .toList()
      ..sort((a, b) => b.dateNonLu!.compareTo(a.dateNonLu!));
  }

  Future<void> _ouvrir(Widget ecran) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ecran));
    widget.onChanged();
    _charger();
  }

  /// Retour sur la couverture : elle recharge ses données, comme au retour
  /// d'un écran auparavant.
  void _surPage(int page) {
    setState(() => _page = page);
    if (page == _pageCouverture) {
      widget.onChanged();
      _charger();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.neutre,
      body: SafeArea(
        child: PopScope(
          // Retour système depuis Mes Swends ou Profil : on revient sur la
          // couverture, comme on fermait l'écran auparavant.
          canPop: _page == _pageCouverture,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _livre.aller(_pageCouverture);
          },
          child: LivreCarte(
            controleur: _livre,
            nombrePages: 3,
            onPage: _surPage,
            page: (context, index) => switch (index) {
              _pageMesSwends => AccueilScreen(
                onChanged: widget.onChanged,
                onRetourMenu: () => _livre.aller(_pageCouverture),
              ),
              _pageProfil => ProfilScreen(
                onDeconnexion: widget.onDeconnexion,
                onChanged: widget.onChanged,
                onRetourMenu: () => _livre.aller(_pageCouverture),
              ),
              _ => _couverture(),
            },
          ),
        ),
      ),
    );
  }

  Widget _couverture() {
    final prochain = _prochainPacte;
    final nonLus = _filsNonLus;
    final demandes = _demandesTiers;
    final onCompteSurMoi = _onCompteSurMoi;
    // Après le Swend (D-023b) : au plus 2 cartes, après les urgences des
    // Swends en cours (demandes, conversations d'imprévu non lues) et avant
    // le prochain Swend.
    final apresSwend = cartesAccueilApresSwend(mesChatsApres ?? const []);

    return Material(
      type: MaterialType.transparency,
      child: SingleChildScrollView(
        padding: margesPageCarte,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 6),
            Center(
              child: Image.asset('assets/images/logo_mains.png', width: 44),
            ),
            const SizedBox(height: 8),
            Center(
              child: Image.asset(
                'assets/images/logo_swend_wordmark.png',
                width: 120,
              ),
            ),
            const SizedBox(height: 2),
            Center(
              child: Transform.rotate(
                angle: -3 * math.pi / 180,
                child: Text(
                  'Bonjour ${AppStore.moi.prenom}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: policeMain,
                    fontWeight: FontWeight.w700,
                    fontSize: 26,
                    height: 1.1,
                    color: AppColors.accent,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            for (final (p, v) in demandes) ...[
              _carteDemande(p, v),
              const SizedBox(height: 12),
            ],
            for (final fil in nonLus) ...[
              _carteMessage(fil),
              const SizedBox(height: 12),
            ],
            for (final chat in apresSwend) ...[
              _carteApresSwend(chat),
              const SizedBox(height: 12),
            ],
            if (prochain != null) ...[
              const SizedBox(height: 4),
              _cartePlusProche(prochain),
              const SizedBox(height: 18),
            ],
            FilledButton.icon(
              onPressed: () => _ouvrir(const CreerPacteScreen()),
              icon: const Icon(Icons.add, size: 20),
              label: const Text('Créer un Swend'),
            ),
            const SizedBox(height: 22),
            const RubriqueCarte('Au menu'),
            const SizedBox(height: 6),
            _platMesSwends(),
            if (onCompteSurMoi.isNotEmpty) ...[
              const SizedBox(height: 18),
              const RubriqueCarte('ON COMPTE SUR TOI'),
              const SizedBox(height: 10),
              for (final (p, v) in onCompteSurMoi) ...[
                _carteOnCompteSurMoi(p, v),
                const SizedBox(height: 10),
              ],
            ],
            const SizedBox(height: 4),
            _lignProfil(),
            const SizedBox(height: 14),
            const Divider(color: AppColors.outline, height: 1),
            const SizedBox(height: 8),
            const ExcludeSemantics(
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'glisse ›',
                  style: TextStyle(
                    fontFamily: policeMain,
                    fontWeight: FontWeight.w700,
                    fontSize: 19,
                    color: AppColors.accent,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Le prochain Swend : un carton posé de biais, avec le sceau.
  Widget _cartePlusProche(Pacte pacte) {
    final v = _perspective(pacte)!;
    final autreNom = v.estTitulaire
        ? (v.jeSuisInitiateur
              ? pacte.destinataire.nomTitulaire
              : pacte.initiateur.nomTitulaire)
        : v.coteAutreParticipant!.nomTitulaire;
    return Transform.rotate(
      angle: -2 * math.pi / 180,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            decoration: BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: AppColors.texte.withValues(alpha: 0.08),
                  offset: const Offset(0, 6),
                  blurRadius: 14,
                ),
              ],
            ),
            child: CartonCarte(
              rayon: BorderRadius.circular(4),
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
              onTap: () => _ouvrir(DetailPacteScreen(pacte: pacte)),
              child: Column(
                children: [
                  const Text(
                    'TON PROCHAIN SWEND',
                    textAlign: TextAlign.center,
                    style: StylesCarte.etiquette,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    formaterDateEtHeure(pacte.dateRetenue!),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: policeTitres,
                      fontSize: 18,
                      height: 1.25,
                      color: AppColors.texte,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Avec $autreNom'
                    '${pacte.restaurantRetenu != null ? ' · ${pacte.restaurantRetenu!.nom}' : ''}',
                    textAlign: TextAlign.center,
                    style: StylesCarte.detail,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: -8,
            top: -16,
            child: ExcludeSemantics(
              child: Container(
                width: 44,
                height: 44,
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppColors.pecheClair,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.outline),
                ),
                child: Image.asset('assets/images/logo_mains.png'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// "Swend avec David · Mercredi 25 novembre · 19h30"
  String _contexteTiers(Pacte p, PerspectivePacte v) {
    final autre = prenomDe(v.coteAutreParticipant!.nomTitulaire);
    final date = p.dateRetenue;
    return 'Swend avec $autre · '
        '${date != null ? formaterJourEtHeureCourt(date) : 'date à confirmer'}';
  }

  /// Une demande "Un imprévu ?" en attente de ma réponse : l'élément le
  /// plus visible de l'accueil. Ouvre la fiche du Swend (vue tiers), d'où
  /// l'on répond.
  Widget _carteDemande(Pacte p, PerspectivePacte v) {
    final titulaire = prenomDe(v.coteTitulaire!.nomTitulaire);
    final autre = prenomDe(v.coteAutreParticipant!.nomTitulaire);
    return CartonCarte(
      bordure: AppColors.accent,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  "UNE DEMANDE T'ATTEND",
                  style: StylesCarte.etiquette,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('$titulaire a un imprévu', style: StylesCarte.plat),
          const SizedBox(height: 4),
          Text(
            '$titulaire te demande de prendre sa place pour son Swend avec $autre.',
            style: const TextStyle(fontSize: 13.5, height: 1.35),
          ),
          const SizedBox(height: 4),
          Text(_contexteTiers(p, v), style: StylesCarte.detail),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => _ouvrir(DetailPacteScreen(pacte: p)),
              child: const Text('Répondre à la demande'),
            ),
          ),
        ],
      ),
    );
  }

  /// Rôle sans action à faire : "X compte sur toi" (prévu) ou "Tu prends
  /// la place de X" (accepté). Ouvre la fiche du Swend (vue tiers).
  Widget _carteOnCompteSurMoi(Pacte p, PerspectivePacte v) {
    final titulaire = prenomDe(v.coteTitulaire!.nomTitulaire);
    final autre = prenomDe(v.coteAutreParticipant!.nomTitulaire);
    final accepte = v.maFiche!.selectionne;
    final indisponible = v.maFiche!.indisponibleSpontanement;
    return CartonCarte(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            accepte
                ? 'Tu prends la place ${deNom(titulaire)}'
                : '$titulaire compte sur toi pour un Swend',
            style: StylesCarte.plat,
          ),
          const SizedBox(height: 2),
          Text(_contexteTiers(p, v), style: StylesCarte.detail),
          const SizedBox(height: 4),
          Text(
            accepte
                ? "$autre ne saura pas que c'est toi."
                : indisponible
                ? "Tu as indiqué que tu ne seras pas disponible. $titulaire le sait."
                : "Tu pourrais prendre sa place en cas d'imprévu.",
            style: const TextStyle(fontSize: 13, height: 1.35),
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ActionDisponibilite(fiche: v.maFiche!, onChange: _charger),
              TextButton(
                onPressed: () => _ouvrir(DetailPacteScreen(pacte: p)),
                child: const Text('Voir le Swend'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Bulle de conversation (petits mots) : coin bas gauche resserré.
  static const _rayonBulle = BorderRadius.only(
    topLeft: Radius.circular(16),
    topRight: Radius.circular(16),
    bottomRight: Radius.circular(16),
    bottomLeft: Radius.circular(4),
  );

  Widget _bulle({
    required IconData icone,
    required String titre,
    required String sousTitre,
    required VoidCallback onTap,
  }) {
    return CartonCarte(
      rayon: _rayonBulle,
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(
        children: [
          Icon(icone, color: AppColors.accent, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titre,
                  style: const TextStyle(
                    fontFamily: policeTitres,
                    fontSize: 16,
                    height: 1.2,
                    color: AppColors.texte,
                  ),
                ),
                const SizedBox(height: 2),
                Text(sousTitre, style: StylesCarte.detail),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.texteAttenue),
        ],
      ),
    );
  }

  Widget _carteMessage(FilDeDiscussion fil) {
    final avecQui = fil.autrePartieNom;
    final base = avecQui != null && avecQui.trim().isNotEmpty
        ? 'Swend avec ${prenomDe(avecQui)}'
        : 'Ton Swend';
    final contexte = fil.dateConcernee != null
        ? '$base · ${_libelleDateCourt(fil.dateConcernee!)} à ${formaterHeure(heureParis(fil.dateConcernee!))}'
        : base;
    return _bulle(
      icone: Icons.mail_outline,
      titre:
          fil.evenementNonLu?.texte(
            vuParTiers: fil.jeSuisLeTiers,
            autre: prenomDe(fil.nomInterlocuteur),
          ) ??
          '${fil.nomInterlocuteur} t’a écrit',
      sousTitre: contexte,
      onTap: () => _ouvrir(
        ChatScreen(
          remplacantId: fil.remplacantId,
          nomInterlocuteur: fil.nomInterlocuteur,
          telephoneInterlocuteur: fil.telephoneInterlocuteur,
        ),
      ),
    );
  }

  /// « Alors, ce Swend ? / Le silence est levé. » tant que je n'ai jamais
  /// ouvert le chat, puis « David t’a écrit / Après le Swend · Au Père
  /// Lapin · 13 octobre » s'il y a des messages non lus. Jamais le contenu.
  Widget _carteApresSwend(ChatApresSwend chat) {
    final pacte = mesPactes?.where((p) => p.id == chat.pacteId).firstOrNull;
    return _bulle(
      icone: chat.nonLus > 0 ? Icons.mail_outline : Icons.forum_outlined,
      titre: chat.titreCarteAccueil,
      sousTitre: chat.sousTitreCarteAccueil(
        restaurant: pacte?.restaurantRetenu?.nom,
        date: pacte?.dateRetenue,
      ),
      onTap: () => _ouvrir(ChatApresSwendScreen(chatId: chat.id)),
    );
  }

  String _libelleDateCourt(DateTime date) => formaterJourEtMois(date);

  /// « Mes Swends » sur la carte : un plat, son nombre à venir écrit à la
  /// main, des pointillés et la pastille des actions à faire.
  Widget _platMesSwends() {
    final badge = _nombreActionsRequises;
    return InkWell(
      borderRadius: BorderRadius.circular(radiusCarte),
      onTap: () => _livre.aller(_pageMesSwends),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
        child: Row(
          children: [
            const PastilleCarte(Icons.favorite_outline),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Mes Swends', style: StylesCarte.plat),
                Text(
                  mesPactes == null ? '...' : '$_pactesAVenir à venir',
                  style: const TextStyle(
                    fontFamily: policeMain,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    height: 1.1,
                    color: AppColors.peche,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 8),
            const Expanded(child: PointillesCarte()),
            const SizedBox(width: 8),
            if (badge > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$badge',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.surface,
                  ),
                ),
              )
            else
              const Icon(
                Icons.chevron_right,
                size: 18,
                color: AppColors.texteAttenue,
              ),
          ],
        ),
      ),
    );
  }

  /// Profil est volontairement discret : une ligne plus légère que
  /// « Mes Swends ».
  Widget _lignProfil() {
    return InkWell(
      borderRadius: BorderRadius.circular(radiusCarte),
      onTap: () => _livre.aller(_pageProfil),
      child: const Padding(
        padding: EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Row(
          children: [
            PastilleCarte(
              Icons.person_outline,
              taille: 30,
              fond: Colors.transparent,
              couleur: AppColors.texteAttenue,
            ),
            SizedBox(width: 10),
            Text(
              'Profil',
              style: TextStyle(
                fontFamily: policeTitres,
                fontSize: 15,
                color: AppColors.texteAttenue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
