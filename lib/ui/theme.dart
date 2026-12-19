// ============================================================
//  THEME : palette de couleurs (bois, terre, or) et fond décoratif
// ============================================================

import 'package:flutter/material.dart';

class Couleurs {
  static const Color fondHaut = Color(0xFF4A2A14);
  static const Color fondBas = Color(0xFF140A05);

  static const Color boisClair = Color(0xFFB9824A);
  static const Color boisMoyen = Color(0xFF8A5A2E);
  static const Color boisFonce = Color(0xFF55321A);
  static const Color contour = Color(0xFF2E1A0C);

  static const Color dore = Color(0xFFE5B046);
  static const Color terracotta = Color(0xFFC4501A);
  static const Color vert = Color(0xFF5FA06B);
  static const Color ivoire = Color(0xFFF3E6C8);

  // Couleurs des graines (ivoire, ocre, rouge, vert, bleu nuit)
  static const List<Color> graines = [
    Color(0xFFE8D2A0),
    Color(0xFFD9822B),
    Color(0xFFB5361F),
    Color(0xFF4F8A45),
    Color(0xFF3B5B7A),
  ];
}

// Couleur avec une opacité donnée (0.0 à 1.0)
Color avecOpacite(Color c, double opacite) =>
    c.withAlpha((opacite * 255).round());

// ------------------------------------------------------------
//  Fond : dégradé de terre + bandes de triangles (motif de tissu africain)
// ------------------------------------------------------------
class FondAfricain extends StatelessWidget {
  final Widget child;
  const FondAfricain({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _FondPainter(),
      child: child,
    );
  }
}

class _FondPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // Dégradé radial : clair au centre, sombre sur les bords
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.2),
          radius: 1.2,
          colors: [Couleurs.fondHaut, Couleurs.fondBas],
        ).createShader(rect),
    );

    _bande(canvas, size, 0, 1);
    _bande(canvas, size, size.height, -1);
  }

  // Une bande de triangles collés le long du bord haut ou bas
  // sens = 1 pour le haut (triangles vers le bas), -1 pour le bas
  void _bande(Canvas canvas, Size size, double y, int sens) {
    const double t = 14;
    int i = 0;
    for (double x = 0; x < size.width; x += t * 2) {
      final couleur = i.isEven ? Couleurs.terracotta : Couleurs.dore;
      final triangle = Path()
        ..moveTo(x, y)
        ..lineTo(x + t, y + sens * t)
        ..lineTo(x + 2 * t, y)
        ..close();
      canvas.drawPath(triangle, Paint()..color = avecOpacite(couleur, 0.55));
      i++;
    }
    // fine ligne dorée sous la bande
    canvas.drawLine(
      Offset(0, y + sens * (t + 3)),
      Offset(size.width, y + sens * (t + 3)),
      Paint()
        ..color = avecOpacite(Couleurs.dore, 0.5)
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
