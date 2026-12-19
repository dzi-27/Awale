// ============================================================
//  JOUEURS (polymorphisme)
//  Le contrôleur de partie appelle simplement choisirCoup() :
//  il ne sait pas si c'est un humain (qui touche l'écran) ou
//  l'IA (qui calcule). C'est le même principe qu'en version console,
//  mais la réponse est maintenant asynchrone (Future) car on doit
//  attendre le tap de l'utilisateur.
// ============================================================

import 'dart:async';
import 'dart:math';

import 'plateau.dart';

// ------------------------------------------------------------
//  Classe abstraite
// ------------------------------------------------------------
abstract class Joueur {
  final String nom;
  final int numero; // 0 ou 1

  Joueur(this.nom, this.numero);

  // Renvoie le numéro du trou choisi (0 à 5)
  Future<int> choisirCoup(Plateau plateau);
}

// ------------------------------------------------------------
//  Joueur humain : attend qu'on lui "donne" un coup (tap sur un trou)
// ------------------------------------------------------------
class JoueurHumain extends Joueur {
  Completer<int>? _attente;

  JoueurHumain(String nom, int numero) : super(nom, numero);

  // Vrai tant qu'on attend le tap de l'utilisateur
  bool get attendUnCoup => _attente != null && !_attente!.isCompleted;

  @override
  Future<int> choisirCoup(Plateau plateau) {
    _attente = Completer<int>();
    return _attente!.future;
  }

  // Appelé par l'interface quand l'utilisateur touche un trou
  void jouer(int numero) {
    if (attendUnCoup) _attente!.complete(numero);
  }

  // Appelé quand on quitte la partie : on débloque l'attente (-1 = annulé)
  void annuler() {
    if (attendUnCoup) _attente!.complete(-1);
  }
}

// ------------------------------------------------------------
//  Joueur IA : algorithme minimax
//  Principe : l'IA essaie tous ses coups, puis tous les coups de
//  l'adversaire, etc. jusqu'à "profondeur" coups. Elle suppose que
//  l'adversaire joue le mieux possible, et choisit le coup dont le
//  pire scénario est le meilleur.
// ------------------------------------------------------------
class JoueurIA extends Joueur {
  final int profondeur; // nombre de coups regardés à l'avance
  final Random _hasard = Random();

  JoueurIA(String nom, int numero, {this.profondeur = 4})
      : super(nom, numero);

  @override
  Future<int> choisirCoup(Plateau plateau) async {
    // Petite pause pour que l'interface affiche "L'IA réfléchit..."
    await Future.delayed(const Duration(milliseconds: 700));
    return _meilleurCoup(plateau);
  }

  // Évaluation d'une position : avantage en graines capturées
  int _evaluer(Plateau p) => p.scores[numero] - p.scores[1 - numero];

  // Minimax récursif.
  // joueurCourant = celui qui doit jouer dans la position simulée.
  // On maximise quand c'est l'IA qui joue, on minimise sinon.
  int _minimax(Plateau p, int prof, int joueurCourant) {
    if (prof == 0 || p.partieTerminee()) return _evaluer(p);

    final coups = p.coupsLegaux(joueurCourant);
    if (coups.isEmpty) {
      // Plus de coup possible : fin de partie, chacun garde son camp
      final fin = Plateau.copie(p);
      fin.ramasserReste();
      return _evaluer(fin);
    }

    final jeMaximise = joueurCourant == numero;
    int meilleur = jeMaximise ? -1000 : 1000;

    for (final coup in coups) {
      final simulation = Plateau.copie(p); // on ne touche pas au vrai plateau
      simulation.jouer(joueurCourant, coup);
      final valeur = _minimax(simulation, prof - 1, 1 - joueurCourant);

      if (jeMaximise) {
        meilleur = max(meilleur, valeur);
      } else {
        meilleur = min(meilleur, valeur);
      }
    }
    return meilleur;
  }

  int _meilleurCoup(Plateau plateau) {
    int meilleureValeur = -1000;
    final meilleursCoups = <int>[];

    for (final coup in plateau.coupsLegaux(numero)) {
      final simulation = Plateau.copie(plateau);
      simulation.jouer(numero, coup);
      final valeur = _minimax(simulation, profondeur - 1, 1 - numero);

      if (valeur > meilleureValeur) {
        meilleureValeur = valeur;
        meilleursCoups
          ..clear()
          ..add(coup);
      } else if (valeur == meilleureValeur) {
        meilleursCoups.add(coup); // égalité : on garde tous les ex aequo
      }
    }
    // Parmi les meilleurs coups, on en tire un au hasard (parties variées)
    return meilleursCoups[_hasard.nextInt(meilleursCoups.length)];
  }
}
