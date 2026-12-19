// ============================================================
//  AWALÉ - Flutter
//  Point d'entrée de l'application.
//
//  Architecture :
//    modele/      -> logique du jeu (Trou, Plateau, Joueur, Historique) : aucune UI
//    donnees/     -> sauvegarde de l'historique sur l'appareil
//    controleur/  -> PartieControleur : relie le modèle à l'interface
//    ui/          -> écrans et dessins (accueil, menu, jeu, historique, crocodile)
// ============================================================

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'donnees/stockage_preferences.dart';
import 'modele/historique.dart';
import 'ui/page_accueil.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Sur téléphone / émulateur Android : écran en paysage et plein écran,
  // pour que le crocodile ait toute la place.
  if (defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS) {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  // L'historique des matchs est sauvegardé sur l'appareil.
  // On le charge avant d'afficher l'appli.
  final historique = Historique(StockagePreferences());
  await historique.charger();

  runApp(AwaleApp(historique: historique));
}

class AwaleApp extends StatelessWidget {
  final Historique historique;

  const AwaleApp({super.key, required this.historique});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Awalé',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Couleurs.terracotta,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: Couleurs.fondBas,
      ),
      home: PageAccueil(historique: historique),
    );
  }
}
