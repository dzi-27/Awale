// ============================================================
//  CROCODILE : on dessine le plateau en bois avec un CustomPainter.
//  Tout est dessiné dans un repère fixe de 1000 x 420 unités, puis
//  mis à l'échelle selon la taille de l'écran (canvas.scale).
//  Le crocodile est vu de dessus : queue à gauche, tête à droite.
// ============================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

// ------------------------------------------------------------
//  Géométrie : où se trouvent les 12 trous sur le dos du crocodile
// ------------------------------------------------------------
class GeometrieCrocodile {
  static const double largeur = 1000;
  static const double hauteur = 420;
  static const double rayonTrou = 31;

  // Trous 0 à 5 : rangée du bas, de gauche à droite (joueur 0).
  // Trous 6 à 11 : rangée du haut, de droite à gauche (joueur 1).
  // Le semis tourne donc bien dans le sens inverse des aiguilles d'une montre.
  static Offset centreTrou(int index) {
    if (index < 6) {
      return Offset(295.0 + 69 * index, 262);
    }
    return Offset(295.0 + 69 * (11 - index), 158);
  }
}

class CrocodilePainter extends CustomPainter {
  // Épaisseur de la "planche" de bois, en unités du dessin (0 = à plat).
  // En vue 3D on dessine la tranche du bois, un biseau et un éclairage.
  final double epaisseur;

  const CrocodilePainter({this.epaisseur = 0});

  // Moitié haute du contour, de la queue vers le museau.
  // Chaque ligne = une courbe de Bézier cubique :
  // [contrôle1 x, y, contrôle2 x, y, point d'arrivée x, y]
  static const double _departX = 20;
  static const double _departY = 210;
  static const List<List<double>> _segments = [
    [60, 205, 130, 175, 210, 160], // la queue s'élargit
    [260, 150, 270, 95, 350, 88], // les hanches
    [450, 82, 580, 82, 660, 92], // le dos
    [710, 98, 725, 130, 760, 128], // le cou
    [790, 125, 800, 108, 840, 112], // l'arrière de la tête
    [890, 116, 900, 150, 940, 152], // le museau
    [975, 154, 990, 185, 988, 210], // le bout du museau
  ];

  // Contour complet : on trace la moitié haute, puis on revient par le bas
  // en prenant les mêmes courbes à l'envers et en miroir vertical.
  static Path _contour() {
    final p = Path()..moveTo(_departX, _departY);
    for (final s in _segments) {
      p.cubicTo(s[0], s[1], s[2], s[3], s[4], s[5]);
    }
    for (int i = _segments.length - 1; i >= 0; i--) {
      final s = _segments[i];
      final double finX = i == 0 ? _departX : _segments[i - 1][4];
      final double finY = i == 0 ? _departY : _segments[i - 1][5];
      p.cubicTo(
        s[2], GeometrieCrocodile.hauteur - s[3],
        s[0], GeometrieCrocodile.hauteur - s[1],
        finX, GeometrieCrocodile.hauteur - finY,
      );
    }
    p.close();
    return p;
  }

  // Une patte avant (en haut à droite), avec ses orteils
  static Path _patte() {
    return Path()
      ..moveTo(660, 105)
      ..cubicTo(680, 70, 690, 45, 718, 30)
      ..lineTo(748, 36)
      ..lineTo(730, 50)
      ..lineTo(754, 62)
      ..lineTo(722, 72)
      ..cubicTo(712, 88, 706, 104, 700, 122)
      ..close();
  }

  // Les 4 pattes : on copie la patte avant et on la retourne en miroir
  static List<Path> _pattes() {
    final base = _patte();
    final pattes = <Path>[];
    for (final miroirX in [false, true]) {
      for (final miroirY in [false, true]) {
        final m = Matrix4.identity();
        if (miroirY) {
          m.translate(0.0, GeometrieCrocodile.hauteur);
          m.scale(1.0, -1.0);
        }
        if (miroirX) {
          // pattes arrière : tournées vers l'arrière, plus près de la queue
          m.translate(990.0, 0.0);
          m.scale(-1.0, 1.0);
        }
        pattes.add(base.transform(m.storage));
      }
    }
    return pattes;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(
      size.width / GeometrieCrocodile.largeur,
      size.height / GeometrieCrocodile.hauteur,
    );

    final corps = _contour();
    final pattes = _pattes();
    final e = epaisseur;
    const zone = Rect.fromLTWH(0, 0, 1000, 420);

    // 1) Ombre portée au sol (plus décalée quand la planche est épaisse)
    canvas.save();
    canvas.translate(6 + e * 0.3, 12 + e);
    final ombre = Paint()
      ..color = Colors.black.withAlpha(110)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    canvas.drawPath(corps, ombre);
    for (final p in pattes) {
      canvas.drawPath(p, ombre);
    }
    canvas.restore();

    final trait = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeJoin = StrokeJoin.round
      ..color = Couleurs.contour;

    // 2) La tranche (côté épais du bois) : on empile des copies du contour
    // décalées vers le bas, de plus en plus sombres en profondeur.
    if (e > 0.5) {
      for (double i = e; i >= 1; i -= 1) {
        final tranche = Paint()
          ..color = Color.lerp(Couleurs.boisFonce, Couleurs.contour, i / e)!;
        canvas.save();
        canvas.translate(0, i);
        canvas.drawPath(corps, tranche);
        for (final p in pattes) {
          canvas.drawPath(p, tranche);
        }
        if (i == e) {
          // contour net tout en bas de la tranche
          canvas.drawPath(corps, trait);
          for (final p in pattes) {
            canvas.drawPath(p, trait);
          }
        }
        canvas.restore();
      }
    }

    // 3) La face du dessus : pattes puis corps, dégradé couleur bois
    final bois = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Couleurs.boisClair, Couleurs.boisMoyen, Couleurs.boisFonce],
      ).createShader(zone);

    for (final p in pattes) {
      canvas.drawPath(p, bois);
      canvas.drawPath(p, trait);
    }
    canvas.drawPath(corps, bois);

    // 4) Veines du bois, éclairage et biseau (seulement dans le corps)
    canvas.save();
    canvas.clipPath(corps);
    _veinesDuBois(canvas);
    _lumiere(canvas, corps, zone);
    canvas.restore();

    canvas.drawPath(corps, trait);

    // 5) Décorations : queue, colonne vertébrale, tête
    _decorations(canvas);

    canvas.restore();
  }

  // Éclairage venant du haut à gauche + biseau (bord clair en haut,
  // bord sombre en bas) : donne l'impression d'un bois arrondi.
  void _lumiere(Canvas canvas, Path corps, Rect zone) {
    canvas.drawRect(
      zone,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withAlpha(45),
            Colors.transparent,
            Colors.black.withAlpha(70),
          ],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(zone),
    );
    canvas.drawPath(
      corps,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withAlpha(120),
            Colors.transparent,
            Colors.black.withAlpha(130),
          ],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(zone),
    );
  }

  void _veinesDuBois(Canvas canvas) {
    final veine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = Couleurs.contour.withAlpha(45);
    for (int k = 0; k < 16; k++) {
      final y = 60.0 + k * 20;
      final dec = 14 * math.sin(k * 1.7);
      final ligne = Path()
        ..moveTo(0, y)
        ..cubicTo(250, y + dec, 560, y - dec, 1000, y + dec / 2);
      canvas.drawPath(ligne, veine);
    }
    // léger reflet sur le haut du dos
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 1000, 130),
      Paint()..color = Colors.white.withAlpha(18),
    );
  }

  void _decorations(Canvas canvas) {
    final sombre = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Couleurs.contour;

    // Chevrons gravés sur la queue (motif africain)
    for (double x = 60; x <= 190; x += 26) {
      final h = 8 + (x - 20) * 0.2;
      canvas.drawPath(
        Path()
          ..moveTo(x - 10, 210 - h)
          ..lineTo(x + 8, 210)
          ..lineTo(x - 10, 210 + h),
        sombre,
      );
    }

    // Colonne vertébrale : ligne dorée + un losange entre les deux rangées
    canvas.drawLine(
      const Offset(250, 210),
      const Offset(690, 210),
      Paint()
        ..color = avecOpacite(Couleurs.dore, 0.6)
        ..strokeWidth = 2,
    );
    for (int k = 0; k < 6; k++) {
      final x = 295.0 + 69 * k;
      final grand = Path()
        ..moveTo(x, 198)
        ..lineTo(x + 11, 210)
        ..lineTo(x, 222)
        ..lineTo(x - 11, 210)
        ..close();
      final petit = Path()
        ..moveTo(x, 203)
        ..lineTo(x + 6, 210)
        ..lineTo(x, 217)
        ..lineTo(x - 6, 210)
        ..close();
      canvas.drawPath(grand, Paint()..color = Couleurs.contour);
      canvas.drawPath(petit, Paint()..color = Couleurs.dore);
    }

    // Les deux yeux (bombés, comme un vrai crocodile)
    final pupille = Paint()..color = const Color(0xFF110803);
    for (final y in [138.0, 282.0]) {
      canvas.drawCircle(
        Offset(832, y + 4),
        17,
        Paint()..color = Colors.black.withAlpha(90),
      );
      canvas.drawCircle(Offset(832, y), 17, Paint()..color = Couleurs.boisClair);
      canvas.drawCircle(Offset(832, y), 17, sombre);
      canvas.drawCircle(Offset(836, y), 8, pupille);
      canvas.drawCircle(
        Offset(839, y - 3),
        2.5,
        Paint()..color = Colors.white.withAlpha(200),
      );
    }

    // Les narines
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(966, 192), width: 12, height: 8),
      pupille,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(966, 228), width: 12, height: 8),
      pupille,
    );

    // La gueule : une ligne en zigzag pour figurer les dents
    final dents = Path()..moveTo(872, 210);
    bool haut = true;
    for (double x = 884; x <= 972; x += 11) {
      dents.lineTo(x, haut ? 202 : 218);
      haut = !haut;
    }
    dents.lineTo(982, 210);
    canvas.drawPath(
      dents,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..color = Couleurs.ivoire,
    );
  }

  @override
  bool shouldRepaint(covariant CrocodilePainter ancien) =>
      ancien.epaisseur != epaisseur;
}
