// ============================================================
//  TROU WIDGET : un trou sculpté dans le bois, avec ses graines.
//  - TrouPainter dessine (rebord, creux, graines, pastille du nombre)
//  - TrouWidget ajoute le tap, l'animation et l'accessibilité
// ============================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

class TrouPainter extends CustomPainter {
  final int index;
  final int graines;
  final bool surligne; // dernier trou touché par le semis
  final bool capture; // trou en train d'être capturé
  final bool jouable; // trou que le joueur peut toucher

  const TrouPainter({
    required this.index,
    required this.graines,
    required this.surligne,
    required this.capture,
    required this.jouable,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final rTotal = size.width / 2;
    final r = rTotal * 0.84; // rayon du creux

    // Halo + anneau net : rouge = capture, or = semis, vert = jouable
    if (capture || surligne || jouable) {
      final couleur = capture
          ? Couleurs.terracotta
          : (surligne ? Couleurs.dore : Couleurs.vert);
      canvas.drawCircle(
        centre,
        rTotal * 0.98,
        Paint()
          ..color = avecOpacite(couleur, capture || surligne ? 0.75 : 0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      canvas.drawCircle(
        centre,
        rTotal * 0.94,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = couleur,
      );
    }

    // Rebord sculpté (dégradé clair en haut à gauche, sombre en bas à droite)
    final rayonRebord = r * 1.1;
    canvas.drawCircle(
      centre,
      rayonRebord,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Couleurs.boisClair, Couleurs.boisFonce],
        ).createShader(Rect.fromCircle(center: centre, radius: rayonRebord)),
    );
    canvas.drawCircle(
      centre,
      rayonRebord,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Couleurs.contour,
    );

    // Creux : dégradé radial très sombre (effet de profondeur)
    canvas.drawCircle(
      centre,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.35),
          radius: 1.0,
          colors: [Color(0xFF3B210F), Color(0xFF0F0703)],
        ).createShader(Rect.fromCircle(center: centre, radius: r)),
    );
    // Ombre intérieure le long du bord du creux
    canvas.drawCircle(
      centre,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.12
        ..color = Colors.black.withAlpha(110)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );

    _dessinerGraines(canvas, centre, r);
    _dessinerPastille(canvas, centre, r, rTotal);
  }

  // Les graines sont réparties en spirale (disposition des tournesols) :
  // elles se répartissent bien dans le creux, quel que soit leur nombre.
  void _dessinerGraines(Canvas canvas, Offset centre, double r) {
    final rs = graines <= 10 ? r * 0.21 : r * 0.16; // rayon d'une graine
    final m = math.max(graines, 7);

    for (int k = 0; k < graines; k++) {
      final angle = k * 2.399963 + index; // angle d'or (en radians)
      final distance = r * 0.68 * math.sqrt((k + 0.5) / m);
      final p = centre + Offset(math.cos(angle), math.sin(angle)) * distance;

      // ombre de la graine
      canvas.drawCircle(
        p + const Offset(1.2, 1.8),
        rs,
        Paint()..color = Colors.black.withAlpha(140),
      );

      // graine avec un petit reflet (dégradé radial)
      final base = Couleurs.graines[(k + index) % Couleurs.graines.length];
      final clair = Color.lerp(base, Colors.white, 0.5)!;
      final fonce = Color.lerp(base, Colors.black, 0.4)!;
      canvas.drawCircle(
        p,
        rs,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.4, -0.4),
            colors: [clair, base, fonce],
            stops: const [0.0, 0.5, 1.0],
          ).createShader(Rect.fromCircle(center: p, radius: rs)),
      );

      // petit point brillant : la graine paraît ronde (sphère)
      canvas.drawCircle(
        p + Offset(-rs * 0.35, -rs * 0.35),
        rs * 0.22,
        Paint()..color = Colors.white.withAlpha(170),
      );
    }
  }

  // Petite pastille ronde en bas à droite avec le nombre de graines
  void _dessinerPastille(Canvas canvas, Offset centre, double r, double rTotal) {
    final pos = centre + Offset(r * 0.80, r * 0.80);
    final rb = rTotal * 0.27;

    canvas.drawCircle(pos, rb, Paint()..color = const Color(0xFF1A0E07));
    canvas.drawCircle(
      pos,
      rb,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Couleurs.dore,
    );

    final texte = TextPainter(
      text: TextSpan(
        text: '$graines',
        style: TextStyle(
          color: graines == 0 ? Colors.white54 : Couleurs.ivoire,
          fontSize: rTotal * 0.34,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    texte.paint(canvas, pos - Offset(texte.width / 2, texte.height / 2));
  }

  @override
  bool shouldRepaint(covariant TrouPainter ancien) =>
      ancien.graines != graines ||
      ancien.surligne != surligne ||
      ancien.capture != capture ||
      ancien.jouable != jouable;
}

class TrouWidget extends StatelessWidget {
  final int index;
  final int graines;
  final double taille;
  final String libelle; // texte lu par les lecteurs d'écran
  final bool surligne;
  final bool capture;
  final bool jouable;
  final VoidCallback onTap;

  const TrouWidget({
    super.key,
    required this.index,
    required this.graines,
    required this.taille,
    required this.libelle,
    required this.surligne,
    required this.capture,
    required this.jouable,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: jouable,
      label: libelle,
      onTap: onTap,
      child: ExcludeSemantics(
        child: MouseRegion(
          cursor: jouable ? SystemMouseCursors.click : SystemMouseCursors.basic,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: AnimatedScale(
              scale: surligne ? 1.1 : 1.0,
              duration: const Duration(milliseconds: 150),
              child: SizedBox(
                width: taille,
                height: taille,
                child: CustomPaint(
                  painter: TrouPainter(
                    index: index,
                    graines: graines,
                    surligne: surligne,
                    capture: capture,
                    jouable: jouable,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
