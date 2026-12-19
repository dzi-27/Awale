// ============================================================
//  STOCKAGE PREFERENCES : sauvegarde durable de l'historique sur
//  l'appareil (téléphone, émulateur, PC) avec le paquet
//  shared_preferences. On enregistre la liste des matchs en texte JSON.
// ============================================================

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../modele/historique.dart';

class StockagePreferences implements StockageHistorique {
  static const String _cle = 'historique_awale';

  @override
  Future<List<MatchTermine>> charger() async {
    final prefs = await SharedPreferences.getInstance();
    final texte = prefs.getString(_cle);
    if (texte == null) return [];

    final liste = jsonDecode(texte) as List<dynamic>;
    return liste
        .map((e) => MatchTermine.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> sauvegarder(List<MatchTermine> matchs) async {
    final prefs = await SharedPreferences.getInstance();
    final texte = jsonEncode(matchs.map((m) => m.toJson()).toList());
    await prefs.setString(_cle, texte);
  }
}
