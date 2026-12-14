import 'package:flutter/material.dart';

import '../../models/annulation_swend.dart';
import '../../models/chat_apres_swend.dart';
import '../../models/demande_statut.dart';
import '../../models/gel_swend.dart';
import '../../models/pacte.dart';
import '../../models/perspective_pacte.dart';
import '../../models/statut_pacte.dart';
import '../../models/type_repas.dart';
import '../../services/app_store.dart';
import '../../services/chat_apres_swend_repository.dart';
import '../../services/pacte_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/date_fr.dart';
import '../../utils/heure_paris.dart';
import '../../utils/noms.dart';
import '../../widgets/carte/elements_carte.dart';
import '../detail_pacte/detail_pacte_screen.dart';

/// « Mes Swends » : page 1 de la carte (voir `MenuPrincipalScreen`).
class AccueilScreen extends StatefulWidget {
  final VoidCallback onChanged;

  /// Revient sur la couverture de la carte (bouton « Menu principal »).
  final VoidCallback onRetourMenu;

  const AccueilScreen({
    super.key,
    required this.onChanged,
    required this.onRetourMenu,
  });

  @override
  State<AccueilScreen> createState() => _AccueilScreenState();
}

class _AccueilScreenState extends State<AccueilScreen> {
  List<Pacte>? pactes;
  String? erreur;

  /// Mes Swends déjà scellés (D-022) : jamais supprimables, ils restent
  /// dans l'historique. Null si la liste n'a pas pu être chargée : on ne
  /// propose alors la suppression que pendant la négociation.
  Set<String>? _scelles;

  /// Chats après le Swend ouverts (D-023b), par Swend.
  Map<String, ChatApresSwend> _chats = const {};

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    setState(() {
      erreur = null;
      pactes = null;
    });
    try {
      final resultat = (await PacteRepository.mesPactes())
          .where((p) => !_desisteDe(p) && !_passeSansMoi(p))
          .toList();
      _trierParPriorite(resultat);
      Set<String>? scelles;
      try {
        scelles = await PacteRepository.mesSwendsScelles();
      } catch (_) {
        scelles = null;
      }
      var chats = const <String, ChatApresSwend>{};
      try {
        chats = {
          for (final c in await ChatApresSwendRepository.mesChats())
            c.pacteId: c,
        };
      } catch (_) {
        // Sans chats : les cartes restent celles d'avant.
      }
      if (!mounted) return;
      setState(() {
        pactes = resultat;
        _scelles = scelles;
        _chats = chats;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => erreur = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final liste = pactes;

    final Widget corps = erreur != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline,
                    color: AppColors.erreur,
                    size: 32,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    "Impossible de charger tes Swends.\n$erreur",
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.erreur,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _charger,
                    child: const Text('Réessayer'),
                  ),
                ],
              ),
            ),
          )
        : liste == null
        ? const Center(child: CircularProgressIndicator())
        : liste.isEmpty
        ? const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                "Aucun Swend pour l'instant.\nCrée-en un depuis l'accueil.",
                textAlign: TextAlign.center,
              ),
            ),
          )
        : _liste(liste);

    return Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              margesPageCarte.left,
              margesPageCarte.top,
              margesPageCarte.right - 8,
              4,
            ),
            child: EnTetePageCarte(
              note: 'la spécialité maison',
              titre: 'Mes Swends',
              onRetour: widget.onRetourMenu,
            ),
          ),
          Expanded(child: corps),
        ],
      ),
    );
  }

  // Swend annulé où je suis une personne de confiance : la base ne me le
  // renvoie que si j'y ai encore accès (remplaçant sélectionné, ou D-027
  // lot 2 : conversation conservée — personne sollicitée ou avec qui des
  // messages ont été échangés) ; il reste alors dans mon historique pour
  // retrouver cette conversation.

  /// Swend passé où je n'étais qu'une personne de confiance sans avoir pris
  /// la place (prévue, sollicitée, ayant refusé, clôturée) : il ne reste pas
  /// dans mon historique (D-023a). Les titulaires et le remplaçant
  /// sélectionné le gardent. Un Swend annulé, même passé (annulé à
  /// l'échéance H-3 après une interruption des traitements, ou annulé avant
  /// H puis dépassé), suit la règle ci-dessus : la base décide.
  bool _passeSansMoi(Pacte p) {
    if (estAnnule(p)) return false;
    if (!estPasse(p, DateTime.now())) return false;
    final v = PerspectivePacte.de(p, AppStore.moi.id);
    return v != null && !v.estTitulaire && !v.maFiche!.selectionne;
  }

  /// Suppression par glissement : seulement un Swend dont je suis titulaire
  /// et qui n'a jamais été scellé (D-022).
  bool _supprimable(Pacte p) {
    final scelles = _scelles;
    if (scelles != null) return !scelles.contains(p.id);
    return p.statut == StatutPacte.enAttenteChoixDateDestinataire ||
        p.statut == StatutPacte.enAttenteChoixDateInitiateur ||
        p.statut == StatutPacte.enAttenteReponse;
  }

  /// J'avais accepté de prendre une place puis je me suis désisté : je ne
  /// suis plus affilié à ce Swend (les données restent, pour la
  /// conversation et l'historique).
  bool _desisteDe(Pacte p) {
    if (estAnnule(p)) return false; // conversation conservée (D-027)
    final v = PerspectivePacte.de(p, AppStore.moi.id);
    return v != null &&
        !v.estTitulaire &&
        v.maFiche!.demandeStatut == DemandeStatut.desistee;
  }

  /// Priorité d'affichage : mon tour à moi (0) < scellé, trié
  /// chronologiquement dans ce groupe (1) < j'attends l'autre partie,
  /// visible mais pas plus urgent qu'un scellé à venir (2) <
  /// terminé/annulé (3). Une seule solution de tri, pas de sections.
  int _priorite(Pacte p) {
    final perspective = PerspectivePacte.de(p, AppStore.moi.id);
    if (perspective == null) return 3;
    if (!perspective.estTitulaire) {
      final fiche = perspective.maFiche!;
      if (p.statut != StatutPacte.confirme) {
        return p.statut == StatutPacte.maintenu ||
                p.statut == StatutPacte.annule ||
                p.statut == StatutPacte.annuleDoubleAbsence
            ? 3
            : 2;
      }
      if (fiche.demandeStatut == DemandeStatut.envoyee) return 0;
      if (fiche.selectionne) return 1;
      return fiche.demandeStatut.estIndisponible ? 3 : 2;
    }
    final jeSuisInitiateur = perspective.jeSuisInitiateur;
    final enNegociation =
        p.statut == StatutPacte.enAttenteChoixDateInitiateur ||
        p.statut == StatutPacte.enAttenteChoixDateDestinataire ||
        p.statut == StatutPacte.enAttenteReponse;
    if (enNegociation) {
      return pacteEstMonTour(p.statut, jeSuisInitiateur) ? 0 : 2;
    }
    if (p.statut == StatutPacte.confirme) return 1;
    return 3;
  }

  /// Tri stable même à priorité et date égales (ou absentes) : l'id
  /// départage en dernier recours pour un ordre déterministe.
  void _trierParPriorite(List<Pacte> pactes) {
    pactes.sort((a, b) {
      final pa = _priorite(a);
      final pb = _priorite(b);
      if (pa != pb) return pa.compareTo(pb);
      final da = a.dateRetenue;
      final db = b.dateRetenue;
      if (da != null && db != null && da != db) return da.compareTo(db);
      if (da == null && db != null) return 1;
      if (da != null && db == null) return -1;
      return a.id.compareTo(b.id);
    });
  }

  /// « À venir » puis « Passés et annulés » (D-022), chaque section
  /// affichée seulement si elle n'est pas vide.
  Widget _liste(List<Pacte> liste) {
    final maintenant = DateTime.now();
    final aVenir = [
      for (final p in liste)
        if (!estPasseOuAnnule(p, maintenant)) p,
    ];
    final passes =
        [
          for (final p in liste)
            if (estPasseOuAnnule(p, maintenant)) p,
        ]..sort((a, b) {
          final da = a.dateRetenue;
          final db = b.dateRetenue;
          if (da != null && db != null && da != db) return db.compareTo(da);
          if (da == null && db != null) return 1;
          if (da != null && db == null) return -1;
          return a.id.compareTo(b.id);
        });
    return ListView(
      padding: EdgeInsets.fromLTRB(
        margesPageCarte.left,
        14,
        margesPageCarte.right,
        margesPageCarte.bottom,
      ),
      children: [
        if (aVenir.isNotEmpty) ...[
          _titreSection('À venir'),
          for (final p in aVenir) _cardPacte(p),
        ],
        if (passes.isNotEmpty) ...[
          if (aVenir.isNotEmpty) const SizedBox(height: 8),
          _titreSection('Passés et annulés'),
          for (final p in passes) _cardPacte(p),
        ],
        const SizedBox(height: 14),
        const PiedDePageCarte(1),
      ],
    );
  }

  /// Swend passé dont le chat après le Swend est ouvert (D-023b) :
  /// « Discuter », « ● David t’a écrit », plus tard « Conversation
  /// terminée » (D-023c). Simple libellé : la carte ouvre la fiche, d'où
  /// l'on rejoint le chat ; l'ordre des cartes ne change pas.
  Widget _ligneChat(ChatApresSwend chat) {
    final nonLu = chat.etat == EtatChatApres.nonLu;
    return Text(
      chat.libelleMesSwends,
      style: TextStyle(
        fontSize: 13,
        fontWeight: nonLu ? FontWeight.w800 : FontWeight.w600,
        color: chat.ferme ? AppColors.texteAttenue : AppColors.accentFonce,
      ),
    );
  }

  Widget _titreSection(String titre) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 4, 0, 12),
    child: RubriqueCarte(titre),
  );

  Widget _cardPacte(Pacte pacte) {
    final perspective = PerspectivePacte.de(pacte, AppStore.moi.id);
    final estTiers = perspective != null && !perspective.estTitulaire;
    final String autreNom;
    final String titre;
    final StatutAffichage affichage;
    if (estTiers) {
      autreNom = perspective.coteAutreParticipant!.nomTitulaire;
      titre =
          'Swend ${deNom(prenomDe(perspective.coteTitulaire!.nomTitulaire))} '
          'avec ${prenomDe(autreNom)}';
      affichage = statutAffichageTiers(pacte.statut, perspective.maFiche!);
    } else {
      final estInitiateur = perspective?.jeSuisInitiateur ?? false;
      autreNom = estInitiateur
          ? pacte.destinataire.nomTitulaire
          : pacte.initiateur.nomTitulaire;
      titre = 'Swend avec $autreNom';
      affichage = statutAffichagePourMoi(
        pacte.statut,
        jeSuisInitiateur: estInitiateur,
        autrePrenom: prenomDe(autreNom),
      );
    }
    final annule = estAnnule(pacte);
    final tag = annule
        ? const StatutTag(
            fond: Colors.transparent,
            texte: AppColors.texte,
            bordure: AppColors.texteAttenue,
          )
        : affichage.style;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Dismissible(
        key: ValueKey(pacte.id),
        // Seuls les titulaires peuvent supprimer un Swend, et seulement
        // s'il n'a jamais été scellé (D-022).
        direction: estTiers || !_supprimable(pacte)
            ? DismissDirection.none
            : DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: AppColors.erreur,
            borderRadius: BorderRadius.circular(radiusCarte),
          ),
          child: const Icon(Icons.delete_outline, color: Colors.white),
        ),
        confirmDismiss: (_) => _confirmerSuppression(autreNom),
        onDismissed: (_) => _supprimer(pacte),
        // Un Swend annulé reste consultable mais ne doit jamais paraître
        // actif : carte grisée, textes atténués, badge « Annulé » bien
        // lisible, pas de compte à rebours.
        child: CartonCarte(
          fond: annule ? AppColors.neutre : AppColors.surface,
          padding: EdgeInsets.zero,
          child: InkWell(
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DetailPacteScreen(pacte: pacte),
                ),
              );
              widget.onChanged();
              await _charger();
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 11),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Le statut est affiché au-dessus du nom mais lu après
                  // lui (accessibilité), comme avant.
                  ExcludeSemantics(
                    child: Wrap(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: tag.fond,
                            borderRadius: BorderRadius.circular(999),
                            border: tag.bordure != null
                                ? Border.all(color: tag.bordure!)
                                : null,
                          ),
                          child: Text(
                            affichage.libelle,
                            style: TextStyle(fontSize: 11.5, color: tag.texte),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    titre,
                    style: StylesCarte.plat.copyWith(
                      color: annule ? AppColors.texteAttenue : null,
                    ),
                  ),
                  Semantics(
                    label: affichage.libelle,
                    child: const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 4),
                  if (pacte.dateRetenue != null)
                    Text(
                      '${pacte.type == TypeRepas.dejeuner ? 'Déjeuner' : 'Dîner'} · '
                      '${formaterJourCourtChiffres(pacte.dateRetenue!)} '
                      'à ${formaterHeure(heureParis(pacte.dateRetenue!))}',
                      style: StylesCarte.detail.copyWith(
                        color: annule
                            ? AppColors.texteAttenue.withValues(alpha: 0.7)
                            : null,
                      ),
                    )
                  else if (pacte.datesProposees.isNotEmpty)
                    Text(
                      '${pacte.type == TypeRepas.dejeuner ? 'Déjeuner' : 'Dîner'} · '
                      '${pacte.datesProposees.length} date${pacte.datesProposees.length > 1 ? 's' : ''} proposée${pacte.datesProposees.length > 1 ? 's' : ''}',
                      style: StylesCarte.detail,
                    ),
                  // Chat après le Swend ; Swend annulé : chat d'annulation
                  // entre titulaires (D-027 lot 2).
                  if (_chats[pacte.id] case final chat?
                      when !annule || chat.estAnnulation) ...[
                    const SizedBox(height: 8),
                    _ligneChat(chat),
                  ],
                  if (pacte.dateRetenue != null && !annule) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.access_time,
                          size: 14,
                          color: AppColors.peche,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _libelleRelatif(pacte.dateRetenue!),
                          style: const TextStyle(
                            fontFamily: policeMain,
                            fontWeight: FontWeight.w700,
                            fontSize: 17,
                            height: 1.1,
                            color: AppColors.peche,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<bool> _confirmerSuppression(String autreNom) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer ce Swend ?'),
        content: Text(
          'Le Swend avec $autreNom et toute sa messagerie seront supprimés définitivement. '
          'Cette action est irréversible.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.erreur),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    return confirme ?? false;
  }

  Future<void> _supprimer(Pacte pacte) async {
    setState(() => pactes!.remove(pacte));
    try {
      await PacteRepository.supprimerPacte(pacte.id);
      widget.onChanged();
    } catch (e) {
      if (!mounted) return;
      setState(() => pactes!.add(pacte));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Impossible de supprimer ce Swend pour le moment. Réessaie.',
          ),
        ),
      );
    }
  }

  String _libelleRelatif(DateTime date) {
    // Jours civils de Paris ; UTC pour une différence en jours exacte.
    final jour = jourParis(date);
    final aujourdhui = aujourdhuiParis();
    final jours = DateTime.utc(jour.year, jour.month, jour.day)
        .difference(
          DateTime.utc(aujourdhui.year, aujourdhui.month, aujourdhui.day),
        )
        .inDays;
    if (jours < 0) return 'Passé';
    if (jours == 0) return "Aujourd'hui";
    if (jours == 1) return 'Demain';
    return 'Dans $jours jours';
  }
}
