import 'package:flutter/material.dart';

import '../../models/perspective_pacte.dart';
import '../../models/statut_pacte.dart';
import '../../services/app_store.dart';
import '../../services/pacte_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/carte/elements_carte.dart';
import '../../widgets/photo_avatar.dart';
import '../contact/contact_screen.dart';
import 'mes_informations_screen.dart';

/// « Profil » : dernière page de la carte (voir `MenuPrincipalScreen`).
class ProfilScreen extends StatefulWidget {
  final VoidCallback onDeconnexion;
  final VoidCallback onChanged;

  /// Revient sur la couverture de la carte (bouton « Menu principal »).
  final VoidCallback onRetourMenu;

  const ProfilScreen({
    super.key,
    required this.onDeconnexion,
    required this.onChanged,
    required this.onRetourMenu,
  });

  @override
  State<ProfilScreen> createState() => _ProfilScreenState();
}

class _ProfilScreenState extends State<ProfilScreen> {
  int? pactesRealises;
  int? remplacementsEffectues;
  int? fiabilite;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    try {
      // Seuls les Swends dont je suis titulaire comptent ici : ceux où je
      // suis seulement prévu "en cas d'imprévu" ne sont pas les miens.
      final pactes = (await PacteRepository.mesPactes())
          .where(
            (p) =>
                PerspectivePacte.de(p, AppStore.moi.id)?.estTitulaire ?? false,
          )
          .toList();
      final termines = pactes
          .where(
            (p) =>
                p.statut == StatutPacte.maintenu ||
                p.statut == StatutPacte.confirme ||
                p.statut == StatutPacte.annule ||
                p.statut == StatutPacte.annuleDoubleAbsence,
          )
          .toList();
      final honores = termines.where(
        (p) =>
            p.statut == StatutPacte.maintenu ||
            p.statut == StatutPacte.confirme,
      );
      if (!mounted) return;
      setState(() {
        pactesRealises = pactes
            .where((p) => p.statut == StatutPacte.maintenu)
            .length;
        fiabilite = termines.isEmpty
            ? null
            : (honores.length / termines.length * 100).round();
      });
    } catch (_) {
      // Purement indicatif : on laisse simplement vide si ça échoue.
    }
    try {
      final n = await PacteRepository.nombreRemplacementsEffectues();
      if (!mounted) return;
      setState(() => remplacementsEffectues = n);
    } catch (_) {
      // Idem.
    }
  }

  @override
  Widget build(BuildContext context) {
    final utilisateur = AppStore.moi;

    return Material(
      type: MaterialType.transparency,
      child: ListView(
        padding: margesPageCarte,
        children: [
          EnTetePageCarte(
            note: "le chef, c'est toi",
            titre: 'Profil',
            onRetour: widget.onRetourMenu,
          ),
          const SizedBox(height: 18),
          Center(
            child: Column(
              children: [
                PhotoAvatar(
                  photo: utilisateur.photo,
                  nom: utilisateur.nomComplet,
                  taille: 76,
                  libellePlaceholder: utilisateur.photo == null
                      ? 'Ta photo'
                      : null,
                  onPhotoChoisie: (octets) => setState(() {
                    utilisateur.photo = octets;
                    widget.onChanged();
                  }),
                ),
                const SizedBox(height: 12),
                Text(
                  utilisateur.nomComplet,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: policeTitres,
                    fontSize: 22,
                    height: 1.2,
                    color: AppColors.texte,
                  ),
                ),
                Text(
                  utilisateur.email,
                  style: const TextStyle(color: AppColors.texteAttenue),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _statTuile(pactesRealises, 'Swends réalisés')),
                const SizedBox(width: 6),
                Expanded(
                  child: _statTuile(remplacementsEffectues, 'remplacements'),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _statTuile(fiabilite, 'fiabilité', suffixe: '%'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _ligneReglage('Mes informations', _ouvrirMesInformations),
          _ligneReglage('Notifications', _bientotDisponible),
          _ligneReglage('Aide / Nous contacter', _ouvrirContact),
          const SizedBox(height: 18),
          OutlinedButton(
            onPressed: widget.onDeconnexion,
            child: const Text('Se déconnecter'),
          ),
          const SizedBox(height: 22),
          const PiedDePageCarte(2),
        ],
      ),
    );
  }

  Widget _statTuile(int? valeur, String label, {String suffixe = ''}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      decoration: decorPapier(),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            valeur == null ? '—' : '$valeur$suffixe',
            style: const TextStyle(
              fontFamily: policeTitres,
              fontSize: 20,
              color: AppColors.accent,
            ),
          ),
          const SizedBox(height: 2),
          // Page étroite (70 %) : un mot long se réduit au lieu d'être coupé.
          // Un mot par ligne ; lu d'une traite par l'accessibilité.
          Semantics(
            label: label,
            excludeSemantics: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label.replaceAll(' ', '\n'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.texteAttenue,
                  height: 1.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ligneReglage(String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(radiusCarte),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 13),
        // Le libellé prend sa largeur naturelle (au plus 80 %), les
        // pointillés le reste.
        child: LayoutBuilder(
          builder: (context, c) => Row(
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: c.maxWidth * 0.8),
                child: Text(
                  label,
                  style: const TextStyle(
                    fontFamily: policeTitres,
                    fontSize: 16,
                    color: AppColors.texte,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(child: PointillesCarte()),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right,
                size: 18,
                color: AppColors.texteAttenue,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _ouvrirMesInformations() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MesInformationsScreen()),
    );
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _ouvrirContact() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ContactScreen()),
    );
  }

  void _bientotDisponible() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Bientôt disponible.')));
  }
}
