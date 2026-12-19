// ============================================================
//  CARTE SCORE : petit panneau horizontal d'un joueur
//  (nom + graines capturées), affiché en haut de l'écran.
//  Il s'illumine en or quand c'est son tour.
// ============================================================

import 'package:flutter/material.dart';

import 'theme.dart';

class CarteScore extends StatelessWidget {
  final String nom;
  final int score;
  final bool actif; // vrai si c'est son tour
  final bool estIA;

  const CarteScore({
    super.key,
    required this.nom,
    required this.score,
    required this.actif,
    required this.estIA,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$nom, $score graines capturées${actif ? ", à son tour" : ""}',
      child: ExcludeSemantics(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Couleurs.boisMoyen, Couleurs.boisFonce],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: actif ? Couleurs.dore : Couleurs.contour,
              width: actif ? 3 : 1.5,
            ),
            boxShadow: actif
                ? [
                    BoxShadow(
                      color: avecOpacite(Couleurs.dore, 0.55),
                      blurRadius: 14,
                    ),
                  ]
                : const [],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                estIA ? Icons.smart_toy : Icons.person,
                size: 18,
                color: Couleurs.ivoire,
              ),
              const SizedBox(width: 6),
              // largeur limitée : un nom trop long est coupé avec "..."
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 110),
                child: Text(
                  nom,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Couleurs.ivoire,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$score',
                style: const TextStyle(
                  color: Couleurs.dore,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
