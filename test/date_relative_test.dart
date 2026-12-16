import 'package:flutter_test/flutter_test.dart';
import 'package:le_pacte/utils/date_fr.dart';

void main() {
  // Mercredi 16 décembre 2026, 16h00 à Paris.
  final maintenant = DateTime.utc(2026, 12, 16, 15);
  String rel(DateTime d) => formaterDateRelative(d, maintenant: maintenant);

  test('le jour même : à l’instant, minutes, heures', () {
    expect(
      rel(maintenant.subtract(const Duration(seconds: 30))),
      'à l’instant',
    );
    expect(
      rel(maintenant.subtract(const Duration(minutes: 5))),
      'il y a 5 min',
    );
    expect(rel(maintenant.subtract(const Duration(hours: 2))), 'il y a 2 h');
    // 0h30 à Paris le même jour.
    expect(rel(DateTime.utc(2026, 12, 15, 23, 30)), 'il y a 15 h');
  });

  test('hier, puis le jour de la semaine, puis la date', () {
    // 23h30 à Paris la veille.
    expect(rel(DateTime.utc(2026, 12, 15, 22, 30)), 'hier');
    expect(rel(DateTime.utc(2026, 12, 14, 12)), 'lundi');
    expect(rel(DateTime.utc(2026, 12, 9, 12)), '9/12');
    expect(rel(DateTime.utc(2026, 10, 4, 18)), '4/10');
  });
}
