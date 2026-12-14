import 'package:flutter_test/flutter_test.dart';
import 'package:le_pacte/models/chat_apres_swend.dart';
import 'package:le_pacte/models/entree_messages.dart';
import 'package:le_pacte/models/fil_de_discussion.dart';

void main() {
  final maintenant = DateTime.utc(2026, 12, 14, 12);
  final avant = maintenant.subtract(const Duration(hours: 1));
  final bienAvant = maintenant.subtract(const Duration(days: 2));
  final apres = maintenant.add(const Duration(days: 30));

  FilDeDiscussion fil(
    String id, {
    DateTime? dernier,
    bool nonLu = false,
    DateTime? swend,
  }) => FilDeDiscussion(
    remplacantId: id,
    nomInterlocuteur: 'Kevin Durand',
    autrePartieNom: 'David Schlang',
    dateDernierMessage: dernier,
    nonLu: nonLu,
    dateNonLu: nonLu ? dernier : null,
    dateConcernee: swend,
  );

  ChatApresSwend chat(
    String id, {
    int nonLus = 0,
    bool jamaisOuvert = false,
    bool ferme = false,
    String nature = 'apres_swend',
  }) => ChatApresSwend(
    id: id,
    pacteId: 'p-$id',
    nature: nature,
    ouvertLe: bienAvant,
    fermeLe: ferme ? avant : null,
    nonLus: nonLus,
    jamaisOuvert: jamaisOuvert,
    dernierMessageLe: nonLus > 0 ? avant : null,
    dernierExpediteur: nonLus > 0 ? 'David' : null,
    participants: const [
      ParticipantChat(
        id: 'a',
        role: RoleChat.initiateur,
        prenom: 'Eliot',
        estMoi: true,
      ),
      ParticipantChat(id: 'b', role: RoleChat.destinataire, prenom: 'David'),
    ],
  );

  test('conversations sans aucun échange : absentes', () {
    final e = entreesMessages(
      fils: [fil('f1', swend: apres)],
      chats: const [],
      maintenant: maintenant,
    );
    expect(e, isEmpty);
  });

  test('conversation d’imprévu d’un Swend passé : absente (fiche)', () {
    final e = entreesMessages(
      fils: [fil('f1', dernier: bienAvant, swend: avant)],
      chats: const [],
      maintenant: maintenant,
    );
    expect(e, isEmpty);
  });

  test('chat fermé : absent ; chat jamais ouvert : « Alors, ce Swend ? »', () {
    final e = entreesMessages(
      fils: const [],
      chats: [chat('c1', ferme: true), chat('c2', jamaisOuvert: true)],
      maintenant: maintenant,
    );
    expect(e.map((x) => x.chat!.id), ['c2']);
    expect(e.single.nouveau, 'Alors, ce Swend ?');
    expect(e.single.titre, 'David');
    expect(e.single.contexte, 'Après le Swend');
  });

  test('chat d’annulation sans message : listé, sans « nouveau »', () {
    final e = entreesMessages(
      fils: const [],
      chats: [chat('c1', nature: 'annulation', jamaisOuvert: true)],
      maintenant: maintenant,
    );
    expect(e.single.nonLu, isFalse);
    expect(e.single.contexte, 'Swend annulé');
  });

  test('non lues d’abord, puis les plus récentes', () {
    final e = entreesMessages(
      fils: [
        fil('lu-recent', dernier: avant, swend: apres),
        fil('non-lu-ancien', dernier: bienAvant, nonLu: true, swend: apres),
      ],
      chats: [chat('c1', nonLus: 1)],
      maintenant: maintenant,
    );
    expect(e.map((x) => x.fil?.remplacantId ?? x.chat!.id), [
      'c1',
      'non-lu-ancien',
      'lu-recent',
    ]);
    expect(e[0].nouveau, 'David t’a écrit');
    expect(e[1].nouveau, 'Nouveau message');
    expect(e[1].titre, 'Kevin Durand');
    expect(e[1].contexte, startsWith('Swend avec David · '));
    expect(e[2].nouveau, isNull);
  });
}
