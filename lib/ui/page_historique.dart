// ============================================================
//  PAGE HISTORIQUE : liste des 10 derniers matchs terminés
//  (le plus récent en premier). Elle se met à jour toute seule
//  grâce à ListenableBuilder et à Historique (ChangeNotifier).
// ============================================================

import 'package:flutter/material.dart';

import '../modele/historique.dart';
import 'theme.dart';

// "03/12/2026 à 20h15"
String _dateTexte(DateTime d) {
  String deux(int n) => n.toString().padLeft(2, '0');
  return '${deux(d.day)}/${deux(d.month)}/${d.year} à ${deux(d.hour)}h${deux(d.minute)}';
}

class PageHistorique extends StatelessWidget {
  final Historique historique;

  const PageHistorique({super.key, required this.historique});

  Future<void> _confirmerEffacement(BuildContext context) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Couleurs.boisFonce,
        title: const Text(
          "Effacer l'historique ?",
          style: TextStyle(color: Couleurs.dore, fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Tous les matchs enregistrés seront supprimés.',
          style: TextStyle(color: Couleurs.ivoire),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Couleurs.terracotta,
              foregroundColor: Couleurs.ivoire,
            ),
            child: const Text('Effacer'),
          ),
        ],
      ),
    );
    if (confirme == true) historique.effacer();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: historique,
      builder: (context, _) {
        final matchs = historique.matchs;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // En-tête : titre + bouton pour effacer
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Historique',
                          style: TextStyle(
                            color: Couleurs.dore,
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          'Tes ${Historique.maxMatchs} derniers matchs',
                          style: const TextStyle(
                            color: Couleurs.ivoire,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (matchs.isNotEmpty)
                    IconButton(
                      tooltip: "Effacer l'historique",
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Couleurs.ivoire,
                      ),
                      onPressed: () => _confirmerEffacement(context),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: matchs.isEmpty
                    ? const _AucunMatch()
                    : ListView.separated(
                        itemCount: matchs.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, i) => _CarteMatch(match: matchs[i]),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// Message affiché tant qu'aucun match n'est terminé
class _AucunMatch extends StatelessWidget {
  const _AucunMatch();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.history, size: 48, color: Couleurs.ivoire),
          SizedBox(height: 8),
          Text(
            'Aucun match terminé pour le moment.',
            style: TextStyle(color: Couleurs.ivoire, fontSize: 16),
          ),
          SizedBox(height: 4),
          Text(
            'Va jouer, tes parties apparaîtront ici !',
            style: TextStyle(color: Couleurs.ivoire, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// Une ligne de l'historique : gagnant, scores, date, mode, nombre de coups
class _CarteMatch extends StatelessWidget {
  final MatchTermine match;

  const _CarteMatch({required this.match});

  @override
  Widget build(BuildContext context) {
    final g = match.gagnant;
    final verdict = g == null
        ? 'Match nul'
        : '${g == 0 ? match.nom1 : match.nom2} gagne';

    const normal = TextStyle(color: Couleurs.ivoire, fontSize: 16);
    const vainqueur = TextStyle(
      color: Couleurs.dore,
      fontSize: 16,
      fontWeight: FontWeight.w900,
    );

    return Semantics(
      label: '${match.nom1} ${match.score1}, ${match.nom2} ${match.score2}. '
          '$verdict. ${match.libelleMode}. ${_dateTexte(match.date)}',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Couleurs.boisMoyen, Couleurs.boisFonce],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: g == null
                  ? Couleurs.contour
                  : avecOpacite(Couleurs.dore, 0.7),
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Icon(
                g == null ? Icons.balance : Icons.emoji_events,
                color: g == null ? Couleurs.ivoire : Couleurs.dore,
                size: 30,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: match.nom1,
                            style: g == 0 ? vainqueur : normal,
                          ),
                          TextSpan(
                            text: '   ${match.score1} - ${match.score2}   ',
                            style: const TextStyle(
                              color: Couleurs.ivoire,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          TextSpan(
                            text: match.nom2,
                            style: g == 1 ? vainqueur : normal,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_dateTexte(match.date)}  ·  ${match.libelleMode}'
                      '  ·  ${match.nbCoups} coups',
                      style: TextStyle(
                        color: avecOpacite(Couleurs.ivoire, 0.75),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
