import 'package:flutter_test/flutter_test.dart';
import 'package:le_pacte/models/chat_apres_swend.dart';
import 'package:le_pacte/models/entree_messages.dart';
import 'package:le_pacte/models/fil_de_discussion.dart';

void main() {
  final maintenant = DateTime.utc(2026, 12, 14, 12);
  final avant = maintenant.subtract(const Duration(hours: 1));
  final bienAvant = maintenant.subtract(const Duration(days: 2));
  // 13 janvier, 19h30 à Paris.
  final apres = DateTime.utc(2027, 1, 13, 18, 30);

  FilDeDiscussion fil(
    String id, {
    DateTime? dernier,
    bool nonLu = false,
    DateTime? swend,
    String? pacteId,
    String interlocuteur = 'Kevin Durand',
    bool tiers = false,
  }) => FilDeDiscussion(
    remplacantId: id,
    nomInterlocuteur: interlocuteur,
    autrePartieNom: 'David Schlang',
    dateDernierMessage: dernier,
    nonLu: nonLu,
    dateNonLu: nonLu ? dernier : null,
    dateConcernee: swend,
    pacteId: pacteId,
    jeSuisLeTiers: tiers,
  );

  ChatApresSwend chat(
    String id, {
    int nonLus = 0,
    bool jamaisOuvert = false,
    bool ferme = false,
    String nature = 'apres_swend',
    String? pacteId,
  }) => ChatApresSwend(
    id: id,
    pacteId: pacteId ?? 'p-$id',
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
    expect(e.single.swend, 'Après le Swend avec David');
  });

  test('chat d’annulation sans message : listé, sans « nouveau »', () {
    final e = entreesMessages(
      fils: const [],
      chats: [chat('c1', nature: 'annulation', jamaisOuvert: true)],
      maintenant: maintenant,
    );
    expect(e.single.nonLu, isFalse);
    expect(e.single.swend, 'Swend annulé avec David');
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
    expect(e[1].swend, 'Swend avec David · 13/01');
    expect(e[2].nouveau, isNull);
  });

  test('classées par Swend : un groupe par Swend, du nouveau d’abord', () {
    final groupes = groupesMessages(
      entreesMessages(
        fils: [
          fil(
            'kevin',
            dernier: avant,
            nonLu: true,
            swend: apres,
            pacteId: 'p1',
          ),
          fil(
            'tom',
            dernier: bienAvant,
            swend: apres,
            pacteId: 'p1',
            interlocuteur: 'Tom',
          ),
          fil(
            'sylvain',
            dernier: avant,
            swend: DateTime.utc(2027, 1, 9, 18),
            pacteId: 'p2',
            interlocuteur: 'Sylvain Morel',
            tiers: true,
          ),
        ],
        chats: [chat('lea')],
        maintenant: maintenant,
      ),
    );
    expect(groupes.map((g) => g.titre), [
      'Swend avec David · 13/01',
      'Swend de Sylvain · 9/01',
      'Après le Swend avec David',
    ]);
    expect(groupes.first.entrees.map((e) => e.fil!.remplacantId), [
      'kevin',
      'tom',
    ]);
    expect(groupes.first.nonLu, isTrue);
    expect(groupes[1].nonLu, isFalse);
  });

  test('Swend annulé : imprévu et chat d’annulation dans le même groupe', () {
    final groupes = groupesMessages(
      entreesMessages(
        fils: [fil('kevin', dernier: avant, swend: apres, pacteId: 'p1')],
        chats: [chat('c1', nature: 'annulation', pacteId: 'p1')],
        maintenant: maintenant,
      ),
    );
    expect(groupes, hasLength(1));
    expect(groupes.single.titre, 'Swend annulé avec David');
    expect(groupes.single.entrees, hasLength(2));
  });
}
