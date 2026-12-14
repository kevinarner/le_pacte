import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:le_pacte/widgets/carte/livre_carte.dart';

/// Carte « Maison » (D-028) : on tourne les pages sans changer de route.
void main() {
  late LivreCarteControleur controleur;
  late List<int> pagesAnnoncees;
  late List<String> touches;

  Future<void> monter(WidgetTester tester) async {
    controleur = LivreCarteControleur();
    pagesAnnoncees = [];
    touches = [];
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LivreCarte(
            controleur: controleur,
            nombrePages: 3,
            onPage: pagesAnnoncees.add,
            page: (context, i) => Center(
              child: TextButton(
                onPressed: () => touches.add('page $i'),
                child: Text('page $i'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('aller tourne jusqu’à la page demandée et l’annonce', (
    tester,
  ) async {
    await monter(tester);
    expect(controleur.page, 0);
    controleur.aller(2);
    await tester.pumpAndSettle();
    expect(controleur.page, 2);
    expect(pagesAnnoncees, [2]);
    controleur.aller(0);
    await tester.pumpAndSettle();
    expect(controleur.page, 0);
    expect(pagesAnnoncees, [2, 0]);
  });

  testWidgets('une demande pendant le mouvement est faite juste après', (
    tester,
  ) async {
    await monter(tester);
    controleur.aller(1);
    await tester.pump(const Duration(milliseconds: 300));
    controleur.aller(0); // les pages tournent encore
    await tester.pumpAndSettle();
    expect(controleur.page, 0);
    await tester.pumpAndSettle(); // fin du second mouvement
    expect(pagesAnnoncees, [1, 0]);
  });

  testWidgets('seule la page courante réagit au toucher', (tester) async {
    await monter(tester);
    await tester.tap(find.text('page 0'));
    expect(touches, ['page 0']);
    controleur.aller(1);
    await tester.pumpAndSettle();
    await tester.tap(find.text('page 1'));
    expect(touches, ['page 0', 'page 1']);
    // La couverture, tournée sur la gauche, n'est plus touchable.
    expect(find.text('page 0').hitTestable(), findsNothing);
  });

  testWidgets('tirer la page de droite vers la gauche avance, '
      'tirer la page de gauche vers la droite revient', (tester) async {
    await monter(tester);
    // Page de droite : de x = 300 vers la gauche.
    await tester.dragFrom(const Offset(300, 400), const Offset(-220, 0));
    await tester.pumpAndSettle();
    expect(controleur.page, 1);
    // Tirer la page de droite vers la droite ne fait rien.
    await tester.dragFrom(const Offset(200, 400), const Offset(150, 0));
    await tester.pumpAndSettle();
    expect(controleur.page, 1);
    // Page de gauche (30 % de 390 = 117 px) : de x = 60 vers la droite.
    await tester.dragFrom(const Offset(60, 400), const Offset(220, 0));
    await tester.pumpAndSettle();
    expect(controleur.page, 0);
  });
}
