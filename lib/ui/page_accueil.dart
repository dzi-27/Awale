// ============================================================
//  PAGE ACCUEIL : l'écran d'entrée avec deux onglets
//  (barre de navigation à gauche) :  Jouer  |  Historique
//  IndexedStack garde chaque onglet en vie : on retrouve le niveau
//  de difficulté choisi quand on revient sur "Jouer".
// ============================================================

import 'package:flutter/material.dart';

import '../modele/historique.dart';
import 'page_historique.dart';
import 'page_menu.dart';
import 'theme.dart';

class PageAccueil extends StatefulWidget {
  final Historique historique;

  const PageAccueil({super.key, required this.historique});

  @override
  State<PageAccueil> createState() => _EtatPageAccueil();
}

class _EtatPageAccueil extends State<PageAccueil> {
  int _onglet = 0; // 0 = Jouer, 1 = Historique

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FondAfricain(
        child: SafeArea(
          // marge pour ne pas toucher les bandes de triangles du fond
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Row(
              children: [
                NavigationRail(
                  backgroundColor: Colors.transparent,
                  selectedIndex: _onglet,
                  onDestinationSelected: (i) => setState(() => _onglet = i),
                  labelType: NavigationRailLabelType.all,
                  indicatorColor: Couleurs.terracotta,
                  selectedIconTheme:
                      const IconThemeData(color: Couleurs.ivoire),
                  unselectedIconTheme: IconThemeData(
                    color: avecOpacite(Couleurs.ivoire, 0.7),
                  ),
                  selectedLabelTextStyle: const TextStyle(
                    color: Couleurs.dore,
                    fontWeight: FontWeight.w700,
                  ),
                  unselectedLabelTextStyle: TextStyle(
                    color: avecOpacite(Couleurs.ivoire, 0.7),
                  ),
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.sports_esports),
                      label: Text('Jouer'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.history),
                      label: Text('Historique'),
                    ),
                  ],
                ),
                Expanded(
                  child: IndexedStack(
                    index: _onglet,
                    children: [
                      PageMenu(historique: widget.historique),
                      PageHistorique(historique: widget.historique),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
