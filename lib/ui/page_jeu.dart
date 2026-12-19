// ============================================================
//  PAGE JEU : l'écran de la partie.
//  Disposition : scores centrés en haut, plateau au milieu,
//  message ("à qui le tour", dernier coup) en bas.
//  Il crée un PartieControleur et se redessine à chaque
//  notifyListeners() grâce à ListenableBuilder.
// ============================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../controleur/partie_controleur.dart';
import '../modele/historique.dart';
import '../modele/joueur.dart';
import 'carte_score.dart';
import 'crocodile_painter.dart';
import 'plateau_widget.dart';
import 'theme.dart';

class PageJeu extends StatefulWidget {
  final ModeJeu mode;
  final int profondeur; // difficulté de l'IA
  final String nomJoueur1;
  final String nomJoueur2;
  final Historique historique; // pour enregistrer le match terminé

  const PageJeu({
    super.key,
    required this.mode,
    required this.profondeur,
    required this.historique,
    this.nomJoueur1 = 'Joueur 1',
    this.nomJoueur2 = 'Joueur 2',
  });

  @override
  State<PageJeu> createState() => _EtatPageJeu();
}

class _EtatPageJeu extends State<PageJeu> {
  // Position horizontale du crocodile : -1 = collé à gauche, 0 = centré.
  // Modifie cette valeur pour le décaler plus ou moins vers la gauche.
  static const double _alignementPlateau = -0.6;

  // Part de la largeur disponible que le crocodile peut occuper (0.88 = 88 %).
  // On garde un peu de marge sur les côtés pour que le décalage soit visible
  // même sur un grand écran.
  static const double _partLargeurPlateau = 0.88;

  late PartieControleur ctrl;
  bool _en3D = true; // vue 3D (inclinée) ou vue à plat

  @override
  void initState() {
    super.initState();
    ctrl = _nouvellePartie();
  }

  PartieControleur _nouvellePartie() {
    return PartieControleur(
      mode: widget.mode,
      profondeurIA: widget.profondeur,
      nomJoueur1: widget.nomJoueur1,
      nomJoueur2: widget.nomJoueur2,
      historique: widget.historique,
    )..demarrer();
  }

  void _rejouer() {
    final ancien = ctrl;
    setState(() => ctrl = _nouvellePartie());
    // on libère l'ancienne partie une fois l'écran redessiné
    WidgetsBinding.instance.addPostFrameCallback((_) => ancien.dispose());
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FondAfricain(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: ctrl,
            builder: (context, _) {
              return Stack(
                children: [
                  Column(
                    children: [
                      _barreDuHaut(context),
                      Expanded(child: _zoneDeJeu()),
                      _barreDuBas(),
                    ],
                  ),
                  if (ctrl.terminee) _ecranResultat(context),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // Haut : bouton retour, les deux scores CENTRÉS, bouton nouvelle partie
  Widget _barreDuHaut(BuildContext context) {
    final j = ctrl.joueurs;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 22, 8, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Retour au menu',
            icon: const Icon(Icons.arrow_back, color: Couleurs.ivoire),
            onPressed: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: Center(
              // FittedBox réduit les cartes si l'écran est trop étroit
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CarteScore(
                      nom: j[0].nom,
                      score: ctrl.plateau.scores[0],
                      actif: !ctrl.terminee && ctrl.courant == 0,
                      estIA: j[0] is JoueurIA,
                    ),
                    const SizedBox(width: 16),
                    CarteScore(
                      nom: j[1].nom,
                      score: ctrl.plateau.scores[1],
                      actif: !ctrl.terminee && ctrl.courant == 1,
                      estIA: j[1] is JoueurIA,
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: _en3D ? 'Passer en vue 2D' : 'Passer en vue 3D',
            icon: Icon(
              Icons.threed_rotation,
              color: _en3D ? Couleurs.dore : Couleurs.ivoire,
            ),
            onPressed: () => setState(() => _en3D = !_en3D),
          ),
          IconButton(
            tooltip: 'Nouvelle partie',
            icon: const Icon(Icons.refresh, color: Couleurs.ivoire),
            onPressed: _rejouer,
          ),
        ],
      ),
    );
  }

  // Milieu : le crocodile, un peu décalé vers la gauche.
  // Sa largeur est limitée (_partLargeurPlateau) ET par la hauteur disponible,
  // pour qu'il ne déborde jamais de l'écran.
  // TweenAnimationBuilder anime le passage 2D <-> 3D (relief de 0 à 1).
  Widget _zoneDeJeu() {
    final j = ctrl.joueurs;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: LayoutBuilder(
        builder: (context, c) {
          const ratio = GeometrieCrocodile.largeur / GeometrieCrocodile.hauteur;
          final largeur = math.min(
            c.maxWidth * _partLargeurPlateau,
            c.maxHeight * ratio,
          );
          return Align(
            alignment: const Alignment(_alignementPlateau, 0),
            child: SizedBox(
              width: largeur,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: _en3D ? 1.0 : 0.0),
                duration: const Duration(milliseconds: 450),
                curve: Curves.easeInOut,
                builder: (context, relief, _) => PlateauWidget(
                  relief: relief,
                  graines: ctrl.plateau.trous.map((t) => t.graines).toList(),
                  trouSurligne: ctrl.trouSurligne,
                  trousCaptures: ctrl.trousCaptures,
                  jouable: ctrl.peutJouer,
                  onTap: ctrl.tapTrou,
                  libelle: (i) {
                    final t = ctrl.plateau.trous[i];
                    return 'Trou ${i % 6 + 1} de ${j[t.proprietaire].nom}, '
                        '${t.graines} graines';
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // Bas : message "à qui le tour" et dernier coup joué
  Widget _barreDuBas() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 22),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: avecOpacite(Colors.black, 0.35),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Semantics(
            liveRegion: true, // annoncé automatiquement par les lecteurs d'écran
            child: Text(
              ctrl.message,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Couleurs.ivoire,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Fenêtre de fin de partie, posée par-dessus le plateau
  Widget _ecranResultat(BuildContext context) {
    final s0 = ctrl.plateau.scores[0];
    final s1 = ctrl.plateau.scores[1];
    final titre = ctrl.gagnant == null
        ? 'Match nul !'
        : '${ctrl.joueurs[ctrl.gagnant!].nom} gagne !';

    return Positioned.fill(
      child: Container(
        color: Colors.black54,
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Couleurs.boisMoyen, Couleurs.boisFonce],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Couleurs.dore, width: 3),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  titre,
                  style: const TextStyle(
                    color: Couleurs.dore,
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$s0  -  $s1',
                  style: const TextStyle(color: Couleurs.ivoire, fontSize: 22),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _rejouer,
                      icon: const Icon(Icons.replay),
                      label: const Text('Rejouer'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Couleurs.terracotta,
                        foregroundColor: Couleurs.ivoire,
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.home),
                      label: const Text('Menu'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Couleurs.ivoire,
                        side: const BorderSide(color: Couleurs.dore),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
