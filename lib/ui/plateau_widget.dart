// ============================================================
//  PLATEAU WIDGET : le crocodile avec ses 12 trous posés dessus.
//  Ce widget ne connaît pas le contrôleur : on lui donne juste les
//  données à afficher et des fonctions à appeler (réutilisable aussi
//  pour l'aperçu du menu).
//
//  "relief" règle l'effet 3D : 0 = vue à plat, 1 = vue 3D.
//  En 3D on incline le plateau en perspective (Transform) et on dessine
//  l'épaisseur du bois. Les trous restent cliquables, car Flutter
//  applique aussi l'inclinaison au calcul des touches.
// ============================================================

import 'package:flutter/material.dart';

import 'crocodile_painter.dart';
import 'trou_widget.dart';

class PlateauWidget extends StatelessWidget {
  final List<int> graines; // 12 valeurs : graines de chaque trou
  final int? trouSurligne;
  final Set<int> trousCaptures;
  final bool Function(int index) jouable;
  final void Function(int index) onTap;
  final String Function(int index) libelle;
  final double relief; // 0.0 (2D) à 1.0 (3D)

  const PlateauWidget({
    super.key,
    required this.graines,
    required this.trouSurligne,
    required this.trousCaptures,
    required this.jouable,
    required this.onTap,
    required this.libelle,
    this.relief = 0,
  });

  // Épaisseur maximale du bois (en unités du dessin) et angle d'inclinaison
  static const double _epaisseurMax = 26;
  static const double _inclinaisonMax = 0.5; // radians (environ 29 degrés)

  @override
  Widget build(BuildContext context) {
    // AspectRatio garde les proportions du crocodile quel que soit l'écran
    return AspectRatio(
      aspectRatio: GeometrieCrocodile.largeur / GeometrieCrocodile.hauteur,
      child: LayoutBuilder(
        builder: (context, contraintes) {
          // échelle entre le repère du dessin (1000 unités) et l'écran
          final echelle = contraintes.maxWidth / GeometrieCrocodile.largeur;
          final taille = 2 * GeometrieCrocodile.rayonTrou * 1.18 * echelle;

          final plateau = Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: CrocodilePainter(epaisseur: _epaisseurMax * relief),
                ),
              ),
              for (int i = 0; i < 12; i++)
                Positioned(
                  left: GeometrieCrocodile.centreTrou(i).dx * echelle -
                      taille / 2,
                  top: GeometrieCrocodile.centreTrou(i).dy * echelle -
                      taille / 2,
                  width: taille,
                  height: taille,
                  child: TrouWidget(
                    index: i,
                    graines: graines[i],
                    taille: taille,
                    libelle: libelle(i),
                    surligne: trouSurligne == i,
                    capture: trousCaptures.contains(i),
                    jouable: jouable(i),
                    onTap: () => onTap(i),
                  ),
                ),
            ],
          );

          if (relief <= 0) return plateau;

          // Vue 3D : perspective (le haut s'éloigne, le bas se rapproche),
          // puis inclinaison autour de l'axe horizontal, puis léger
          // rétrécissement pour que le bas ne dépasse pas de l'écran.
          final matrice = Matrix4.identity()
            ..setEntry(3, 2, relief * 0.9 / contraintes.maxWidth)
            ..rotateX(-_inclinaisonMax * relief)
            ..scale(1.0 - 0.07 * relief);

          return Transform(
            alignment: Alignment.center,
            transform: matrice,
            child: plateau,
          );
        },
      ),
    );
  }
}
