// ============================================================
//  HISTORIQUE : mémorise les 10 derniers matchs terminés.
//  - MatchTermine         : les données d'un match (une "fiche")
//  - StockageHistorique   : interface "où sauvegarder ?" (abstraite)
//  - StockageMemoire      : sauvegarde en mémoire (perdue à la fermeture)
//  - Historique           : la liste des matchs (ChangeNotifier : l'écran
//                           se met à jour tout seul quand on ajoute un match)
//  La sauvegarde durable sur le téléphone / PC est dans
//  donnees/stockage_preferences.dart (même interface).
// ============================================================

import 'package:flutter/foundation.dart';

// ------------------------------------------------------------
//  Un match terminé
// ------------------------------------------------------------
class MatchTermine {
  final DateTime date;
  final bool contreIA; // false = à deux joueurs
  final int profondeurIA; // difficulté de l'IA (sans objet si à deux)
  final String nom1; // joueur du camp du bas
  final String nom2; // joueur du camp du haut
  final int score1;
  final int score2;
  final int nbCoups;

  const MatchTermine({
    required this.date,
    required this.contreIA,
    required this.profondeurIA,
    required this.nom1,
    required this.nom2,
    required this.score1,
    required this.score2,
    required this.nbCoups,
  });

  // 0 si le joueur 1 gagne, 1 si le joueur 2 gagne, null si match nul
  int? get gagnant => score1 > score2 ? 0 : (score2 > score1 ? 1 : null);

  String get libelleMode {
    if (!contreIA) return 'À deux';
    switch (profondeurIA) {
      case 2:
        return "Contre l'IA (Facile)";
      case 4:
        return "Contre l'IA (Moyen)";
      case 5:
        return "Contre l'IA (Difficile)";
      default:
        return "Contre l'IA";
    }
  }

  // Conversion en dictionnaire pour la sauvegarde (format JSON)
  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'contreIA': contreIA,
        'profondeurIA': profondeurIA,
        'nom1': nom1,
        'nom2': nom2,
        'score1': score1,
        'score2': score2,
        'nbCoups': nbCoups,
      };

  factory MatchTermine.fromJson(Map<String, dynamic> j) => MatchTermine(
        date: DateTime.parse(j['date'] as String),
        contreIA: j['contreIA'] as bool,
        profondeurIA: j['profondeurIA'] as int,
        nom1: j['nom1'] as String,
        nom2: j['nom2'] as String,
        score1: j['score1'] as int,
        score2: j['score2'] as int,
        nbCoups: j['nbCoups'] as int,
      );
}

// ------------------------------------------------------------
//  Où sauvegarder ? (interface : plusieurs façons possibles)
// ------------------------------------------------------------
abstract class StockageHistorique {
  Future<List<MatchTermine>> charger();
  Future<void> sauvegarder(List<MatchTermine> matchs);
}

// Sauvegarde simple en mémoire (utile pour DartPad ou pour des tests)
class StockageMemoire implements StockageHistorique {
  List<MatchTermine> _matchs = [];

  @override
  Future<List<MatchTermine>> charger() async => List.of(_matchs);

  @override
  Future<void> sauvegarder(List<MatchTermine> matchs) async {
    _matchs = List.of(matchs);
  }
}

// ------------------------------------------------------------
//  La liste des matchs (les plus récents d'abord, 10 maximum)
// ------------------------------------------------------------
class Historique extends ChangeNotifier {
  static const int maxMatchs = 10;

  final StockageHistorique _stockage;
  List<MatchTermine> _matchs = [];

  Historique(this._stockage);

  List<MatchTermine> get matchs => List.unmodifiable(_matchs);

  // À appeler au démarrage de l'appli
  Future<void> charger() async {
    try {
      _matchs = await _stockage.charger();
    } catch (_) {
      _matchs = []; // en cas de souci de lecture, on repart d'un historique vide
    }
    notifyListeners();
  }

  // Ajoute un match en tête de liste et oublie les plus anciens
  Future<void> ajouter(MatchTermine match) async {
    _matchs.insert(0, match);
    if (_matchs.length > maxMatchs) {
      _matchs = _matchs.sublist(0, maxMatchs);
    }
    notifyListeners();
    await _sauver();
  }

  Future<void> effacer() async {
    _matchs = [];
    notifyListeners();
    await _sauver();
  }

  Future<void> _sauver() async {
    try {
      await _stockage.sauvegarder(_matchs);
    } catch (_) {
      // la sauvegarde a échoué : l'historique reste valable pendant la session
    }
  }
}
