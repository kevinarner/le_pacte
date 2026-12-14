import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Éléments graphiques de la carte « Maison » (prototype v3, choisi le
/// 14/12) : typographie, rubriques, cartons en papier. Purement visuels :
/// les textes lus par l'accessibilité restent ceux des écrans d'avant.

/// Marges du contenu d'une page : à gauche, on laisse la couture.
const EdgeInsets margesPageCarte = EdgeInsets.fromLTRB(28, 20, 14, 18);

class StylesCarte {
  static const titre = TextStyle(
    fontFamily: policeTitres,
    fontSize: 27,
    height: 1.1,
    letterSpacing: -0.6,
    fontWeight: FontWeight.w400,
    color: AppColors.texte,
  );
  static const note = TextStyle(
    fontFamily: policeMain,
    fontSize: 21,
    height: 1.1,
    fontWeight: FontWeight.w700,
    color: AppColors.accent,
  );
  static const plat = TextStyle(
    fontFamily: policeTitres,
    fontSize: 17,
    height: 1.25,
    fontWeight: FontWeight.w400,
    color: AppColors.texte,
  );
  static const detail = TextStyle(
    fontFamily: policeTexte,
    fontSize: 13,
    height: 1.35,
    color: AppColors.texteAttenue,
  );
  static const etiquette = TextStyle(
    fontFamily: policeTexte,
    fontSize: 10.5,
    height: 1.3,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.6,
    color: AppColors.accent,
  );
}

/// Fond « papier » d'un carton de la carte.
BoxDecoration decorPapier({
  Color fond = AppColors.surface,
  Color bordure = AppColors.outline,
  BorderRadius? rayon,
}) => BoxDecoration(
  color: fond,
  border: Border.all(color: bordure),
  borderRadius: rayon ?? BorderRadius.circular(radiusCarte),
);

/// Carton cliquable (ou non) de la carte : papier, filet, encre.
class CartonCarte extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color fond;
  final Color bordure;
  final BorderRadius? rayon;
  final EdgeInsetsGeometry padding;

  const CartonCarte({
    super.key,
    required this.child,
    this.onTap,
    this.fond = AppColors.surface,
    this.bordure = AppColors.outline,
    this.rayon,
    this.padding = const EdgeInsets.fromLTRB(14, 12, 12, 12),
  });

  @override
  Widget build(BuildContext context) {
    final r = rayon ?? BorderRadius.circular(radiusCarte);
    return Material(
      color: fond,
      shape: RoundedRectangleBorder(
        borderRadius: r,
        side: BorderSide(color: bordure),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              onTap: onTap,
              child: Padding(padding: padding, child: child),
            ),
    );
  }
}

/// Rubrique de la carte : capitales espacées entre deux filets. Le texte
/// lu par l'accessibilité reste [texte] tel quel.
class RubriqueCarte extends StatelessWidget {
  final String texte;
  const RubriqueCarte(this.texte, {super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      label: texte,
      excludeSemantics: true,
      child: Row(
        children: [
          const Expanded(child: Divider(color: AppColors.outline, height: 1)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              texte.toUpperCase(),
              style: const TextStyle(
                fontFamily: policeTexte,
                fontSize: 12,
                letterSpacing: 1.9,
                color: AppColors.accent,
              ),
            ),
          ),
          const Expanded(child: Divider(color: AppColors.outline, height: 1)),
        ],
      ),
    );
  }
}

/// En-tête d'une page intérieure : le logo ramène à la couverture
/// (même libellé qu'avant : « Menu principal »), une note manuscrite et le
/// titre de la page.
class EnTetePageCarte extends StatelessWidget {
  final String note;
  final String titre;
  final VoidCallback onRetour;

  const EnTetePageCarte({
    super.key,
    required this.note,
    required this.titre,
    required this.onRetour,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(child: Text(note, style: StylesCarte.note)),
              Semantics(
                header: true,
                child: Text(titre, style: StylesCarte.titre),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Menu principal',
          onPressed: onRetour,
          icon: Image.asset('assets/images/logo_mains.png', width: 30),
        ),
      ],
    );
  }
}

/// Numéro de page en bas de page, décoratif.
class PiedDePageCarte extends StatelessWidget {
  final int numero;
  const PiedDePageCarte(this.numero, {super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Center(
      child: Text(
        '— $numero —',
        style: const TextStyle(
          fontFamily: policeTitres,
          fontStyle: FontStyle.italic,
          fontSize: 13,
          color: AppColors.texteAttenue,
        ),
      ),
    ),
  );
}

/// Pastille ronde « sceau » avec une icône bordeaux.
class PastilleCarte extends StatelessWidget {
  final IconData icone;
  final double taille;
  final Color fond;
  final Color couleur;

  const PastilleCarte(
    this.icone, {
    super.key,
    this.taille = 38,
    this.fond = AppColors.pecheClair,
    this.couleur = AppColors.accent,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: taille,
    height: taille,
    decoration: BoxDecoration(color: fond, shape: BoxShape.circle),
    alignment: Alignment.center,
    child: Icon(icone, size: taille * 0.5, color: couleur),
  );
}

/// Filet en pointillés entre un plat et son prix.
class PointillesCarte extends StatelessWidget {
  const PointillesCarte({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 2,
    child: CustomPaint(painter: _Pointilles(), size: Size.infinite),
  );
}

class _Pointilles extends CustomPainter {
  const _Pointilles();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = AppColors.peche;
    for (var x = 1.0; x < size.width; x += 4) {
      canvas.drawCircle(Offset(x, size.height / 2), 0.8, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Ligne verticale en tirets (couture de reliure).
class TiretsVerticaux extends CustomPainter {
  final Color couleur;
  const TiretsVerticaux(this.couleur);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = couleur
      ..strokeWidth = 1;
    final x = size.width - 0.5;
    for (var y = 0.0; y < size.height; y += 8) {
      canvas.drawLine(Offset(x, y), Offset(x, math.min(y + 4, size.height)), p);
    }
  }

  @override
  bool shouldRepaint(covariant TiretsVerticaux oldDelegate) =>
      oldDelegate.couleur != couleur;
}
