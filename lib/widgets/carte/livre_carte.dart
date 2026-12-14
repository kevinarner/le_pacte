import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'elements_carte.dart';

/// Pilote un [LivreCarte] depuis l'extérieur (tuiles du menu, bouton
/// « Menu principal », retour système).
class LivreCarteControleur {
  _LivreCarteState? _etat;

  /// Page affichée (ou en train d'arriver).
  int get page => _etat?._courant ?? 0;

  /// Tourne les pages jusqu'à [cible] (plusieurs pages d'affilée si besoin).
  void aller(int cible) => _etat?._aller(cible);
}

/// La carte du restaurant : un livre ouvert dont on tourne les pages en 3D.
///
/// Sur téléphone, la page de droite (le contenu) occupe 70 % de la largeur
/// et l'on voit 30 % de la page de gauche (sans contenu) ; à partir de
/// 720 px, deux pages entières. On avance en tirant la page de droite vers
/// la gauche, on revient en tirant la page de gauche vers la droite.
///
/// Seule la page courante est interactive et lue par l'accessibilité. La
/// page 0 (couverture) garde son état ; les autres sont reconstruites à
/// chaque ouverture, comme un écran que l'on ouvrait auparavant.
class LivreCarte extends StatefulWidget {
  final LivreCarteControleur controleur;
  final int nombrePages;

  /// Contenu de la page [index] ; appelé seulement quand elle est visible.
  final Widget Function(BuildContext context, int index) page;

  /// Appelé dès qu'une autre page devient la page courante.
  final ValueChanged<int>? onPage;

  const LivreCarte({
    super.key,
    required this.controleur,
    required this.nombrePages,
    required this.page,
    this.onPage,
  });

  @override
  State<LivreCarte> createState() => _LivreCarteState();
}

const _duree = Duration(milliseconds: 850);
const _decalage = Duration(milliseconds: 140);

/// Léger rebond à l'arrivée (cubic-bezier(.3, 1.18, .5, 1) du prototype).
const _courbe = Cubic(0.3, 1.18, 0.5, 1);

/// Une page tournée n'est pas tout à fait à plat (178°).
const _angleMax = math.pi * 178 / 180;

class _Feuille {
  final AnimationController temps;
  double de = 0;
  double a = 0;

  _Feuille(TickerProvider vsync)
    : temps = AnimationController(vsync: vsync, duration: _duree, value: 1);

  /// 0 : à plat à droite ; 1 : tournée sur la gauche.
  double get valeur => de + (a - de) * _courbe.transform(temps.value);

  void fixer(double v) {
    temps.stop();
    de = v;
    a = v;
    temps.value = 1;
  }

  Future<void> animer(double cible) async {
    de = valeur;
    a = cible;
    try {
      await temps.forward(from: 0).orCancel;
    } on TickerCanceled {
      // Remplacé par un geste ou par la fermeture de l'écran.
    }
  }
}

class _Geste {
  final bool depuisGauche;
  double dx = 0;

  /// Page qui tourne pendant le geste (null : sens pas encore décidé).
  int? feuille;
  bool avance = false;
  bool abandonne = false;

  _Geste(this.depuisGauche);
}

class _LivreCarteState extends State<LivreCarte> with TickerProviderStateMixin {
  late final List<_Feuille> _feuilles;
  late final List<int> _ouvertures;
  int _courant = 0;

  /// Page que l'on quitte, encore visible pendant le mouvement.
  int? _origine;

  /// Page découverte pendant un geste, avant qu'il soit validé.
  int? _apercu;
  bool _enMouvement = false;

  /// Page demandée pendant un mouvement, ouverte dès qu'il se termine.
  int? _enAttente;
  _Geste? _geste;
  double _dosX = 0;
  double _largeurPage = 1;

  @override
  void initState() {
    super.initState();
    widget.controleur._etat = this;
    _feuilles = [for (var i = 0; i < widget.nombrePages; i++) _Feuille(this)];
    _ouvertures = List.filled(widget.nombrePages, 0);
  }

  @override
  void didUpdateWidget(covariant LivreCarte oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controleur != widget.controleur) {
      oldWidget.controleur._etat = null;
      widget.controleur._etat = this;
    }
  }

  @override
  void dispose() {
    if (widget.controleur._etat == this) widget.controleur._etat = null;
    for (final f in _feuilles) {
      f.temps.dispose();
    }
    super.dispose();
  }

  Future<void> _aller(int cible) async {
    if (cible < 0 || cible >= widget.nombrePages || _geste != null) return;
    if (_enMouvement) {
      // Demandé pendant que les pages tournent : on y va juste après.
      _enAttente = cible;
      return;
    }
    if (cible == _courant) return;
    final origine = _courant;
    final avance = cible > origine;
    final aTourner = avance
        ? [for (var k = origine; k < cible; k++) k]
        : [for (var k = origine - 1; k >= cible; k--) k];
    setState(() {
      _origine = origine;
      _courant = cible;
      _ouvertures[cible]++;
      _enMouvement = true;
    });
    widget.onPage?.call(cible);
    await Future.wait([
      for (var j = 0; j < aTourner.length; j++)
        if (j == 0)
          _feuilles[aTourner[j]].animer(avance ? 1 : 0)
        else
          Future.delayed(
            _decalage * j,
            () => _feuilles[aTourner[j]].animer(avance ? 1 : 0),
          ),
    ]);
    if (!mounted) return;
    setState(() {
      _origine = null;
      _enMouvement = false;
    });
    _suivreAttente();
  }

  void _suivreAttente() {
    final suivante = _enAttente;
    _enAttente = null;
    if (suivante != null) _aller(suivante);
  }

  // --- Geste : tirer la page de droite (avancer) ou de gauche (revenir) ---

  void _debutGeste(DragStartDetails d) {
    if (_enMouvement) return;
    _geste = _Geste(d.localPosition.dx < _dosX);
  }

  void _suiteGeste(DragUpdateDetails d) {
    final g = _geste;
    if (g == null || g.abandonne) return;
    g.dx += d.delta.dx;
    if (g.feuille == null) {
      if (g.dx.abs() < 4) return;
      final versLaGauche = g.dx < 0;
      // Page de droite : on la tire vers la gauche ; page de gauche : vers
      // la droite. Tout autre glissement est ignoré.
      if (versLaGauche == g.depuisGauche) {
        g.abandonne = true;
        return;
      }
      g.avance = versLaGauche;
      final k = g.avance ? _courant : _courant - 1;
      final suivante = g.avance ? _courant + 1 : _courant - 1;
      if (k < 0 || suivante < 0 || suivante >= widget.nombrePages) {
        g.abandonne = true;
        return;
      }
      g.feuille = k;
      setState(() {
        _apercu = suivante;
        _ouvertures[suivante]++;
      });
    }
    final p = (g.avance ? -g.dx : g.dx) / _largeurPage;
    final v = (g.avance ? p : 1 - p).clamp(0.0, 1.0);
    setState(() => _feuilles[g.feuille!].fixer(v));
  }

  Future<void> _finGeste(DragEndDetails d) async {
    final g = _geste;
    _geste = null;
    if (g == null || g.feuille == null) return;
    final f = _feuilles[g.feuille!];
    final vitesse = d.velocity.pixelsPerSecond.dx;
    final parcouru = g.avance ? f.valeur : 1 - f.valeur;
    final valide =
        parcouru > 0.35 || (g.avance ? vitesse < -500 : vitesse > 500);
    if (valide) {
      final cible = _apercu!;
      setState(() {
        _origine = _courant;
        _courant = cible;
        _apercu = null;
        _enMouvement = true;
      });
      widget.onPage?.call(cible);
      await f.animer(g.avance ? 1 : 0);
      if (!mounted) return;
      setState(() {
        _origine = null;
        _enMouvement = false;
      });
    } else {
      setState(() => _enMouvement = true);
      await f.animer(g.avance ? 0 : 1);
      if (!mounted) return;
      setState(() {
        _apercu = null;
        _enMouvement = false;
      });
    }
    _suivreAttente();
  }

  // --- Rendu -----------------------------------------------------------------

  bool _contenuVisible(int i) =>
      i == 0 || i == _courant || i == _origine || i == _apercu;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final large = c.maxWidth >= 720;
        final largeur = large ? math.min(c.maxWidth, 860.0) : c.maxWidth;
        final hauteur = large ? math.min(c.maxHeight, 860.0) : c.maxHeight;
        _dosX = largeur * (large ? 0.5 : 0.3);
        _largeurPage = largeur - _dosX;

        Widget livre = GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragStart: _debutGeste,
          onHorizontalDragUpdate: _suiteGeste,
          onHorizontalDragEnd: _finGeste,
          onHorizontalDragCancel: () => _finGeste(DragEndDetails()),
          child: AnimatedBuilder(
            animation: Listenable.merge([for (final f in _feuilles) f.temps]),
            builder: (context, _) => Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: _dosX - _largeurPage,
                  width: _largeurPage,
                  top: 0,
                  bottom: 0,
                  child: const _Garde(),
                ),
                for (final i in _ordreDAffichage()) _feuille(context, i),
              ],
            ),
          ),
        );
        if (!large) livre = ClipRect(child: livre);
        return Center(
          child: SizedBox(width: largeur, height: hauteur, child: livre),
        );
      },
    );
  }

  /// Ordre de peinture : d'abord les pages tournées (la plus récente au
  /// dessus), puis celles de droite (la plus petite au-dessus).
  List<int> _ordreDAffichage() {
    final n = widget.nombrePages;
    final tournees = [
      for (var i = 0; i < n; i++)
        if (_feuilles[i].valeur > 0.5) i,
    ];
    final aDroite = [
      for (var i = n - 1; i >= 0; i--)
        if (_feuilles[i].valeur <= 0.5) i,
    ];
    return [...tournees, ...aDroite];
  }

  Widget _feuille(BuildContext context, int i) {
    final angle = _feuilles[i].valeur * _angleMax;
    final verso = angle > math.pi / 2;
    final ombre = (math.sin(angle.clamp(0.0, math.pi))).clamp(0.0, 1.0);
    final contenu = _contenuVisible(i)
        ? KeyedSubtree(
            key: ValueKey('page-$i-${_ouvertures[i]}'),
            child: widget.page(context, i),
          )
        : null;
    final active = i == _courant;
    return Positioned(
      key: ValueKey('feuille-$i'),
      left: _dosX,
      width: _largeurPage,
      top: 0,
      bottom: 0,
      child: Transform(
        alignment: Alignment.centerLeft,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0005)
          ..rotateY(-angle),
        child: IgnorePointer(
          ignoring: !active,
          child: ExcludeSemantics(
            excluding: !active,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Offstage(
                  offstage: verso,
                  child: _Recto(ombre: ombre, child: contenu),
                ),
                if (verso) _Verso(ombre: ombre),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

const _encre = Color(0xFF39291F);

class _Recto extends StatelessWidget {
  final double ombre;
  final Widget? child;
  const _Recto({required this.ombre, this.child});

  static const _rayon = BorderRadius.horizontal(
    left: Radius.circular(2),
    right: Radius.circular(8),
  );

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.outline),
        borderRadius: _rayon,
        boxShadow: [
          BoxShadow(
            color: _encre.withValues(alpha: 0.05),
            offset: const Offset(0, 2),
            blurRadius: 3,
          ),
          BoxShadow(
            color: _encre.withValues(alpha: 0.09),
            offset: const Offset(2, 9),
            blurRadius: 18,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: _rayon,
        child: Stack(
          fit: StackFit.expand,
          children: [
            child ?? const SizedBox.shrink(),
            // Couture de reliure.
            const Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 18,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0x1439291F), Color(0x0039291F)],
                    ),
                  ),
                  child: CustomPaint(
                    painter: TiretsVerticaux(AppColors.outline),
                  ),
                ),
              ),
            ),
            if (ombre > 0.01)
              Positioned.fill(
                child: IgnorePointer(
                  child: Opacity(
                    opacity: ombre,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          stops: [0.3, 1],
                          colors: [Color(0x0039291F), Color(0x2E39291F)],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Dos d'une page tournée : crème, ombré près de la reliure.
class _Verso extends StatelessWidget {
  final double ombre;
  const _Verso({required this.ombre});

  @override
  Widget build(BuildContext context) {
    // Vu de dos, la page est retournée : son bord gauche (x = 0) est
    // celui de la reliure.
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.horizontal(
          left: Radius.circular(2),
          right: Radius.circular(8),
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            stops: const [0, 0.28],
            colors: [
              Color.lerp(
                const Color(0x2639291F),
                const Color(0x3D39291F),
                ombre,
              )!,
              const Color(0x0039291F),
            ],
          ),
        ),
      ),
    );
  }
}

/// Page de gauche permanente, sans contenu.
class _Garde extends StatelessWidget {
  const _Garde();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: const BorderRadius.horizontal(
          left: Radius.circular(8),
          right: Radius.circular(2),
        ),
        boxShadow: [
          BoxShadow(
            color: _encre.withValues(alpha: 0.05),
            offset: const Offset(0, 2),
            blurRadius: 3,
          ),
          BoxShadow(
            color: _encre.withValues(alpha: 0.09),
            offset: const Offset(-2, 9),
            blurRadius: 18,
          ),
        ],
      ),
      child: const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerRight,
            end: Alignment.centerLeft,
            stops: [0, 0.28],
            colors: [Color(0x2639291F), Color(0x0039291F)],
          ),
        ),
      ),
    );
  }
}
