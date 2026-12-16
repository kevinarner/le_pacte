import '../utils/date_fr.dart';
import '../utils/noms.dart';
import 'chat_apres_swend.dart';
import 'fil_de_discussion.dart';
import 'pacte.dart';

/// Une ligne de l'écran « Messages » (D-030) : une conversation existante,
/// toujours rattachée à son Swend. Les conversations restent celles des
/// Swends (PRODUCT_RULES §9) : l'écran les regroupe par Swend, il n'en crée
/// aucune et n'affiche jamais le contenu d'un message.
class EntreeMessages {
  /// Conversation d'imprévu (titulaire ↔ personne de confiance)…
  final FilDeDiscussion? fil;

  /// … ou chat après le Swend / chat d'annulation.
  final ChatApresSwend? chat;

  /// Avec qui : « Kevin Durand », « David », « David et Kevin ».
  final String titre;

  /// Le Swend concerné, titre de son groupe sur l'écran : « Swend avec
  /// David · 13/01 », « Swend de Sylvain · 9/01 », « Après le Swend avec
  /// Léa · 4/10 », « Swend annulé avec David · 21/12 ».
  final String swend;

  /// Clé du Swend : les conversations d'un même Swend sont regroupées.
  final String cleSwend;

  /// Précision sous le nom, si utile : le restaurant d'un chat après le
  /// Swend (« Au Père Lapin »). Null sinon.
  final String? detail;

  /// Ce qui attend, s'il y a du nouveau : « Nouveau message »,
  /// « Kevin a accepté. », « Alors, ce Swend ? ». Null : rien de nouveau.
  final String? nouveau;

  /// Ordre de la liste : le plus récent d'abord.
  final DateTime date;

  const EntreeMessages._({
    this.fil,
    this.chat,
    required this.titre,
    required this.swend,
    required this.cleSwend,
    required this.detail,
    required this.nouveau,
    required this.date,
  });

  bool get nonLu => nouveau != null;
}

/// Un Swend et ses conversations, tel qu'affiché sur l'écran « Messages ».
class GroupeMessages {
  /// « Swend avec David · 21/12 »…
  final String titre;
  final List<EntreeMessages> entrees;

  const GroupeMessages(this.titre, this.entrees);

  bool get nonLu => entrees.any((e) => e.nonLu);
}

/// Les conversations de l'écran « Messages », les non lues d'abord, puis de
/// la plus récente à la plus ancienne.
///
/// - Conversations d'imprévu : celles d'un Swend pas encore passé (après
///   l'heure, elles sont terminées et restent lisibles depuis la fiche,
///   D-023a), où quelque chose a déjà été écrit ou s'est passé.
/// - Chats après le Swend et d'annulation : ceux qui sont encore ouverts
///   (un chat fermé par un nouveau Swend reste lisible depuis la fiche,
///   D-023c) ; un chat après le Swend jamais ouvert y figure déjà
///   (« Alors, ce Swend ? »), comme sur l'accueil.
List<EntreeMessages> entreesMessages({
  required List<FilDeDiscussion> fils,
  required List<ChatApresSwend> chats,
  List<Pacte> pactes = const [],
  DateTime? maintenant,
}) {
  final now = maintenant ?? DateTime.now();
  final entrees = <EntreeMessages>[];

  for (final f in fils) {
    if (f.dateConcernee != null && !f.dateConcernee!.isAfter(now)) continue;
    final date = f.dateNonLu ?? f.dateDernierMessage;
    if (date == null) continue;
    // Le Swend d'un autre (je suis sa personne de confiance) : « Swend de
    // Sylvain » ; le mien : « Swend avec David ».
    final avec = f.autrePartieNom;
    final base = f.jeSuisLeTiers
        ? 'Swend de ${prenomDe(f.nomInterlocuteur)}'
        : avec != null && avec.trim().isNotEmpty
        ? 'Swend avec ${prenomDe(avec)}'
        : 'Ton Swend';
    entrees.add(
      EntreeMessages._(
        fil: f,
        titre: f.nomInterlocuteur,
        swend: _avecDate(base, f.dateConcernee),
        cleSwend: f.pacteId ?? 'fil:${f.remplacantId}',
        detail: null,
        nouveau: f.nonLu
            ? (f.evenementNonLu?.texte(
                    vuParTiers: f.jeSuisLeTiers,
                    autre: prenomDe(f.nomInterlocuteur),
                  ) ??
                  'Nouveau message')
            : null,
        date: date,
      ),
    );
  }

  for (final c in chats) {
    if (c.ferme) continue;
    final pacte = pactes.where((p) => p.id == c.pacteId).firstOrNull;
    final autres = [
      for (final p in c.participants)
        if (!p.estMoi) p.prenom,
    ];
    final avecQui = autres.isEmpty
        ? null
        : autres.length == 1
        ? autres.first
        : '${autres.sublist(0, autres.length - 1).join(', ')} et ${autres.last}';
    final base = avecQui == null
        ? c.sousTitreChat
        : '${c.sousTitreChat} avec $avecQui';
    final restaurant = pacte?.restaurantRetenu?.nom;
    final String? nouveau = c.nonLus > 0
        ? (c.nonLus == 1 || c.aTrois
              ? (c.libelleNonLu ?? '${c.nonLus} nouveaux messages')
              : '${c.nonLus} nouveaux messages')
        : (c.jamaisOuvert && !c.estAnnulation ? 'Alors, ce Swend ?' : null);
    entrees.add(
      EntreeMessages._(
        chat: c,
        titre: avecQui ?? c.sousTitreChat,
        swend: _avecDate(base, pacte?.dateRetenue),
        cleSwend: c.pacteId,
        detail: restaurant != null && restaurant.isNotEmpty ? restaurant : null,
        nouveau: nouveau,
        date: c.dateTri,
      ),
    );
  }

  entrees.sort((a, b) {
    if (a.nonLu != b.nonLu) return a.nonLu ? -1 : 1;
    return b.date.compareTo(a.date);
  });
  return entrees;
}

/// Les mêmes conversations, regroupées par Swend : les Swends avec du
/// nouveau d'abord, puis le plus récent ; dans un Swend, le même ordre.
///
/// Un Swend annulé peut réunir ses conversations d'imprévu et son chat
/// d'annulation : le titre du groupe vient alors du chat (« Swend annulé
/// avec David · 21/12 »).
List<GroupeMessages> groupesMessages(List<EntreeMessages> entrees) {
  final parCle = <String, List<EntreeMessages>>{};
  for (final e in entrees) {
    parCle.putIfAbsent(e.cleSwend, () => []).add(e);
  }
  return [
    for (final liste in parCle.values)
      GroupeMessages(
        (liste.where((e) => e.chat != null).firstOrNull ?? liste.first).swend,
        liste,
      ),
  ];
}

String _avecDate(String base, DateTime? date) =>
    date == null ? base : '$base · ${formaterJourMoisChiffres(date)}';
