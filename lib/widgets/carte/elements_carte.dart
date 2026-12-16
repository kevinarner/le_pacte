import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Éléments graphiques de la carte « Maison » (prototype v3, choisi le
/// 14/12) : typographie, rubriques, cartons en papier. Purement visuels :
/// les textes lus par l'accessibilité restent ceux des écrans d'avant.

/// Marges du contenu d'un écran de la carte.
const EdgeInsets margesPageCarte = EdgeInsets.fromLTRB(20, 20, 20, 24);

/// Largeur maximale du contenu sur un grand écran : une seule colonne,
/// centrée.
const double largeurMaxCarte = 640;

/// Écran de la carte : fond du thème, contenu centré sur une seule colonne.
class PageCarte extends StatelessWidget {
  final Widget child;
  const PageCarte({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: largeurMaxCarte),
          child: child,
        ),
      ),
    ),
  );
}

class StylesCarte {
  static const titre = TextStyle(
    fontFamily: policeTitres,
    fontSize: 27,
    height: 1.1,
    letterSpacing: -0.6,
    fontWeight: FontWeight.w400,
    color: AppColors.texte,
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
      // Le titre prend la largeur dont il a besoin (les filets se partagent
      // le reste) ; un titre long (« Après le Swend avec David et Kevin ·
      // 13/10 ») passe à la ligne en gardant un filet de chaque côté.
      child: LayoutBuilder(
        builder: (context, c) => Row(
          children: [
            const Expanded(child: Divider(color: AppColors.outline, height: 1)),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: c.maxWidth.isFinite
                    ? c.maxWidth - 48
                    : double.infinity,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  texte.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: policeTexte,
                    fontSize: 12,
                    letterSpacing: 1.9,
                    color: AppColors.accent,
                  ),
                ),
              ),
            ),
            const Expanded(child: Divider(color: AppColors.outline, height: 1)),
          ],
        ),
      ),
    );
  }
}

/// En-tête d'un écran intérieur : le titre et le logo, qui ramène au menu
/// principal (même libellé qu'avant : « Menu principal »).
class EnTetePageCarte extends StatelessWidget {
  final String titre;

  const EnTetePageCarte({super.key, required this.titre});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        IconButton(
          tooltip: 'Menu principal',
          onPressed: () => Navigator.pop(context),
          icon: Image.asset('assets/images/logo_mains.png', width: 30),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(titre, style: StylesCarte.titre),
          ),
        ),
      ],
    );
  }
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
