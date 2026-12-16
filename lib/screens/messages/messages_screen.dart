import 'package:flutter/material.dart';

import '../../models/chat_apres_swend.dart';
import '../../models/entree_messages.dart';
import '../../models/pacte.dart';
import '../../services/chat_apres_swend_repository.dart';
import '../../services/pacte_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/date_fr.dart';
import '../../widgets/carte/elements_carte.dart';
import '../detail_pacte/chat_apres_swend_screen.dart';
import '../detail_pacte/chat_screen.dart';

/// « Messages » (D-030) : les conversations existantes de mes Swends,
/// classées par Swend : un titre par Swend, ses conversations dessous.
/// Chacune reste celle d'un Swend (PRODUCT_RULES §9) : on ne démarre pas de
/// conversation d'ici, on ouvre celles qui existent, comme depuis l'accueil
/// ou la fiche du Swend.
class MessagesScreen extends StatefulWidget {
  final VoidCallback onChanged;

  const MessagesScreen({super.key, required this.onChanged});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  List<GroupeMessages>? groupes;
  String? erreur;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    setState(() => erreur = null);
    try {
      final fils = await PacteRepository.mesFilsDeDiscussion();
      var chats = const <ChatApresSwend>[];
      try {
        chats = await ChatApresSwendRepository.mesChats();
      } catch (_) {
        // Sans chats : seulement les conversations d'imprévu.
      }
      // Restaurant et date des chats, pour situer chacun dans son Swend.
      final pactes = chats.isEmpty
          ? const <Pacte>[]
          : await PacteRepository.mesPactes();
      if (!mounted) return;
      setState(
        () => groupes = groupesMessages(
          entreesMessages(fils: fils, chats: chats, pactes: pactes),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => erreur = e.toString());
    }
  }

  Future<void> _ouvrir(EntreeMessages e) async {
    final f = e.fil;
    final Widget ecran = f != null
        ? ChatScreen(
            remplacantId: f.remplacantId,
            nomInterlocuteur: f.nomInterlocuteur,
            telephoneInterlocuteur: f.telephoneInterlocuteur,
          )
        : ChatApresSwendScreen(chatId: e.chat!.id);
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ecran));
    widget.onChanged();
    _charger();
  }

  @override
  Widget build(BuildContext context) {
    final liste = groupes;
    final Widget corps = erreur != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline,
                    color: AppColors.erreur,
                    size: 32,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Impossible de charger tes messages.\n$erreur',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.erreur,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _charger,
                    child: const Text('Réessayer'),
                  ),
                ],
              ),
            ),
          )
        : liste == null
        ? const Center(child: CircularProgressIndicator())
        : liste.isEmpty
        ? const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                "Aucune conversation pour l'instant.\n"
                'Elles commencent depuis la fiche d’un Swend.',
                textAlign: TextAlign.center,
              ),
            ),
          )
        : ListView(
            padding: margesPageCarte.copyWith(top: 14),
            children: [
              for (final (i, g) in liste.indexed) ...[
                if (i > 0) const SizedBox(height: 14),
                RubriqueCarte(g.titre),
                const SizedBox(height: 12),
                for (final e in g.entrees) ...[
                  _ligne(e),
                  const SizedBox(height: 10),
                ],
              ],
            ],
          );

    return PageCarte(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              margesPageCarte.left - 8,
              margesPageCarte.top - 8,
              margesPageCarte.right,
              4,
            ),
            child: const EnTetePageCarte(titre: 'Messages'),
          ),
          Expanded(child: corps),
        ],
      ),
    );
  }

  Widget _ligne(EntreeMessages e) {
    return CartonCarte(
      onTap: () => _ouvrir(e),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(
        children: [
          Icon(
            e.nonLu ? Icons.mail_outline : Icons.forum_outlined,
            color: e.nonLu ? AppColors.accent : AppColors.texteAttenue,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        e.titre,
                        style: const TextStyle(
                          fontFamily: policeTitres,
                          fontSize: 16,
                          height: 1.2,
                          color: AppColors.texte,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Dernière activité : « il y a 2 h », « hier », « 4/10 ».
                    Text(
                      formaterDateRelative(e.date),
                      style: StylesCarte.detail,
                    ),
                  ],
                ),
                if (e.detail != null) ...[
                  const SizedBox(height: 2),
                  Text(e.detail!, style: StylesCarte.detail),
                ],
                if (e.nouveau != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    '● ${e.nouveau}',
                    style: const TextStyle(
                      fontFamily: policeTexte,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.accent,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.texteAttenue),
        ],
      ),
    );
  }
}
