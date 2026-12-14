import '../utils/date_fr.dart';
import '../utils/heure_paris.dart';
import '../utils/noms.dart';
import 'chat_apres_swend.dart';
import 'fil_de_discussion.dart';
import 'pacte.dart';

/// Une ligne de l'écran « Messages » (D-030) : une conversation existante,
/// toujours rattachée à son Swend. Les conversations restent celles des
/// Swends (PRODUCT_RULES §9) : l'écran les regroupe, il n'en crée aucune et
/// n'affiche jamais le contenu d'un message.
class EntreeMessages {
  /// Conversation d'imprévu (titulaire ↔ personne de confiance)…
  final FilDeDiscussion? fil;

  /// … ou chat après le Swend / chat d'annulation.
  final ChatApresSwend? chat;

  /// Avec qui : « Kevin Durand », « David », « David et Kevin ».
  final String titre;

  /// Le Swend concerné : « Swend avec David · 13 janvier à 20h30 »,
  /// « Après le Swend · Au Père Lapin · 13 janvier ».
  final String contexte;

  /// Ce qui attend, s'il y a du nouveau : « Nouveau message »,
  /// « Kevin a accepté. », « Alors, ce Swend ? ». Null : rien de nouveau.
  final String? nouveau;

  /// Ordre de la liste : le plus récent d'abord.
  final DateTime date;

  const EntreeMessages._({
    this.fil,
    this.chat,
    required this.titre,
    required this.contexte,
    required this.nouveau,
    required this.date,
  });

  bool get nonLu => nouveau != null;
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
    final avec = f.autrePartieNom;
    final base = avec != null && avec.trim().isNotEmpty
        ? 'Swend avec ${prenomDe(avec)}'
        : 'Ton Swend';
    final contexte = f.dateConcernee != null
        ? '$base · ${formaterJourEtMois(f.dateConcernee!)} à '
              '${formaterHeure(heureParis(f.dateConcernee!))}'
        : base;
    entrees.add(
      EntreeMessages._(
        fil: f,
        titre: f.nomInterlocuteur,
        contexte: contexte,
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
    final titre = autres.isEmpty
        ? c.sousTitreChat
        : autres.length == 1
        ? autres.first
        : '${autres.sublist(0, autres.length - 1).join(', ')} et ${autres.last}';
    final restaurant = pacte?.restaurantRetenu?.nom;
    final contexte = [
      c.sousTitreChat,
      if (restaurant != null && restaurant.isNotEmpty) restaurant,
      if (pacte?.dateRetenue != null) formaterJourEtMois(pacte!.dateRetenue!),
    ].join(' · ');
    final String? nouveau = c.nonLus > 0
        ? (c.nonLus == 1 || c.aTrois
              ? (c.libelleNonLu ?? '${c.nonLus} nouveaux messages')
              : '${c.nonLus} nouveaux messages')
        : (c.jamaisOuvert && !c.estAnnulation ? 'Alors, ce Swend ?' : null);
    entrees.add(
      EntreeMessages._(
        chat: c,
        titre: titre,
        contexte: contexte,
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
