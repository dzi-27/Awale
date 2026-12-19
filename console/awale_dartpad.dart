// ============================================================
//  AWALÉ - version UN SEUL FICHIER pour DartPad (dartpad.dev)
//  Même code que le projet complet, simplement mis bout à bout.
//  Différence : l'historique est gardé en mémoire (perdu quand on
//  recharge la page), car DartPad ne permet pas shared_preferences.
//  Dans DartPad : New > Flutter, colle tout ce fichier, puis Run.
// ============================================================

import 'dart:async';
import 'dart:math';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// ----- modele/trou.dart -----
// ============================================================
//  TROU : un trou du plateau d'Awalé.
//  C'est un maillon d'une liste chaînée circulaire :
//  chaque trou connaît le trou "suivant" (comme le pointeur
//  "suivant" de la structure en C).
// ============================================================

class Trou {
  final int index; // position dans le plateau (0 à 11)
  final int proprietaire; // 0 = joueur du bas, 1 = joueur du haut
  int graines; // nombre de graines dans le trou
  late Trou suivant; // trou suivant (sens inverse des aiguilles d'une montre)

  Trou(this.index, this.proprietaire, this.graines);
}


// ----- modele/plateau.dart -----
// ============================================================
//  PLATEAU : les 12 trous, les scores et toutes les règles.
//  Cette classe ne sait RIEN de l'interface graphique :
//  c'est la "logique métier" (séparation modèle / vue).
// ============================================================


class Plateau {
  static const int nbTrous = 12;
  static const int trousParJoueur = 6;
  static const int grainesInitiales = 4;
  static const int scoreVictoire = 25; // 25 graines capturées = victoire

  // Les trous 0 à 5 appartiennent au joueur 0, les trous 6 à 11 au joueur 1
  late final List<Trou> trous;

  // scores[0] = graines capturées par le joueur 0, scores[1] = joueur 1
  final List<int> scores = [0, 0];

  // Constructeur normal : plateau de départ (4 graines partout)
  Plateau() {
    trous = List.generate(
      nbTrous,
      (i) => Trou(i, i ~/ trousParJoueur, grainesInitiales),
    );
    _relierLesTrous();
  }

  // Constructeur de copie : sert à l'IA pour simuler des coups
  // sans abîmer le vrai plateau
  Plateau.copie(Plateau autre) {
    trous = List.generate(
      nbTrous,
      (i) => Trou(i, autre.trous[i].proprietaire, autre.trous[i].graines),
    );
    _relierLesTrous();
    scores[0] = autre.scores[0];
    scores[1] = autre.scores[1];
  }

  // Relie chaque trou au suivant, le dernier revient au premier (circulaire)
  void _relierLesTrous() {
    for (int i = 0; i < nbTrous; i++) {
      trous[i].suivant = trous[(i + 1) % nbTrous];
    }
  }

  // Trou précédent (utile pour remonter les captures)
  Trou _precedent(Trou t) => trous[(t.index + nbTrous - 1) % nbTrous];

  // Renvoie le trou numéro "numero" (0 à 5) d'un joueur
  Trou trouDe(int joueur, int numero) =>
      trous[joueur * trousParJoueur + numero];

  // Total de graines présentes dans le camp d'un joueur
  int grainesDuCamp(int joueur) {
    int total = 0;
    for (int n = 0; n < trousParJoueur; n++) {
      total += trouDe(joueur, n).graines;
    }
    return total;
  }

  // ---------- Règles : coups autorisés ----------

  // Un coup est légal si le trou n'est pas vide ET
  // si, quand l'adversaire n'a plus de graines, le coup lui en donne.
  bool coupLegal(int joueur, int numero) {
    if (trouDe(joueur, numero).graines == 0) return false;

    final adversaire = 1 - joueur;
    if (grainesDuCamp(adversaire) > 0) return true;

    // L'adversaire est affamé : on simule le semis pour voir si on le nourrit
    final simulation = Plateau.copie(this);
    simulation.semer(simulation.trouDe(joueur, numero));
    return simulation.grainesDuCamp(adversaire) > 0;
  }

  // Liste des numéros (0 à 5) des coups légaux d'un joueur
  List<int> coupsLegaux(int joueur) {
    final coups = <int>[];
    for (int n = 0; n < trousParJoueur; n++) {
      if (coupLegal(joueur, n)) coups.add(n);
    }
    return coups;
  }

  bool aUnCoupLegal(int joueur) => coupsLegaux(joueur).isNotEmpty;

  // ---------- Règles : jouer un coup ----------

  // Trajet du semis : la liste des trous qui recevront UNE graine chacun,
  // dans l'ordre. On saute le trou de départ si on fait un tour complet.
  // Cette méthode ne modifie rien : l'interface s'en sert pour animer
  // le semis graine par graine.
  List<Trou> trajet(Trou depart) {
    final chemin = <Trou>[];
    Trou courant = depart;
    int restantes = depart.graines;
    while (restantes > 0) {
      courant = courant.suivant;
      if (identical(courant, depart)) continue; // on saute le trou de départ
      chemin.add(courant);
      restantes--;
    }
    return chemin;
  }

  // Semis complet : on vide le trou de départ et on distribue.
  // Renvoie le dernier trou où une graine est tombée.
  Trou semer(Trou depart) {
    final chemin = trajet(depart);
    depart.graines = 0;
    for (final trou in chemin) {
      trou.graines++;
    }
    return chemin.isEmpty ? depart : chemin.last;
  }

  // Trous qui seraient capturés si la dernière graine est tombée dans "dernier".
  // Règle : on capture si la dernière graine tombe chez l'adversaire dans un trou
  // qui contient alors 2 ou 3 graines, puis on remonte les trous précédents tant
  // qu'ils contiennent 2 ou 3 graines.
  // "Grand chelem" : si la capture viderait tout le camp adverse,
  // le coup est autorisé mais on ne capture rien (liste vide).
  List<Trou> trousACapturer(Trou dernier, int joueur) {
    if (dernier.proprietaire == joueur) return []; // tombé dans son propre camp

    final liste = <Trou>[];
    Trou t = dernier;
    while (t.proprietaire != joueur && (t.graines == 2 || t.graines == 3)) {
      liste.add(t);
      t = _precedent(t);
    }

    int total = 0;
    for (final trou in liste) {
      total += trou.graines;
    }
    if (total == grainesDuCamp(1 - joueur)) return []; // grand chelem

    return liste;
  }

  // Capture effective : vide les trous et renvoie le nombre de graines prises
  int capturer(Trou dernier, int joueur) {
    int total = 0;
    for (final trou in trousACapturer(dernier, joueur)) {
      total += trou.graines;
      trou.graines = 0;
    }
    return total;
  }

  // Joue un coup complet (semis + capture + mise à jour du score).
  // Renvoie le nombre de graines capturées.
  int jouer(int joueur, int numero) {
    final dernier = semer(trouDe(joueur, numero));
    final pris = capturer(dernier, joueur);
    scores[joueur] += pris;
    return pris;
  }

  // ---------- Fin de partie ----------

  bool partieTerminee() =>
      scores[0] >= scoreVictoire || scores[1] >= scoreVictoire;

  // Quand plus personne ne peut jouer : chacun garde les graines de son camp
  void ramasserReste() {
    for (final t in trous) {
      scores[t.proprietaire] += t.graines;
      t.graines = 0;
    }
  }
}


// ----- modele/joueur.dart -----
// ============================================================
//  JOUEURS (polymorphisme)
//  Le contrôleur de partie appelle simplement choisirCoup() :
//  il ne sait pas si c'est un humain (qui touche l'écran) ou
//  l'IA (qui calcule). C'est le même principe qu'en version console,
//  mais la réponse est maintenant asynchrone (Future) car on doit
//  attendre le tap de l'utilisateur.
// ============================================================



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


// ----- modele/historique.dart -----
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


// ----- controleur/partie_controleur.dart -----
// ============================================================
//  PARTIE CONTROLEUR : le "chef d'orchestre" de la partie.
//  Il fait le lien entre le modèle (Plateau, Joueur) et l'interface.
//  Il hérite de ChangeNotifier : à chaque changement d'état, il
//  appelle notifyListeners() et l'interface se redessine toute seule.
// ============================================================



enum ModeJeu { humainContreIA, humainContreHumain }

class PartieControleur extends ChangeNotifier {
  static const int maxCoups = 300; // sécurité contre les parties infinies

  final ModeJeu mode;
  final int profondeurIA;
  final String nomJoueur1;
  final String nomJoueur2;
  final Historique? historique; // où enregistrer le match à la fin
  final Plateau plateau = Plateau();
  late final List<Joueur> joueurs;

  int courant = 0; // joueur dont c'est le tour (0 ou 1)
  int nbCoups = 0;
  bool animationEnCours = false;
  bool terminee = false;
  int? gagnant; // 0, 1, ou null si match nul

  // Ce qui est affiché à l'écran
  String message = '';
  String _dernierCoup = '';
  int? trouSurligne; // dernier trou où une graine est tombée
  Set<int> trousCaptures = {}; // trous en cours de capture

  bool _actif = true; // devient false quand on quitte la page

  PartieControleur({
    required this.mode,
    this.profondeurIA = 4,
    this.nomJoueur1 = 'Joueur 1',
    this.nomJoueur2 = 'Joueur 2',
    this.historique,
  }) {
    joueurs = [
      JoueurHumain(nomJoueur1, 0),
      mode == ModeJeu.humainContreIA
          ? JoueurIA('IA', 1, profondeur: profondeurIA)
          : JoueurHumain(nomJoueur2, 1),
    ];
  }

  // Lance la boucle de jeu (appelée une seule fois, au début)
  void demarrer() {
    _boucle();
  }

  // ---------- Interaction avec l'interface ----------

  // Vrai si le trou peut être touché maintenant (sert à le mettre en évidence)
  bool peutJouer(int index) {
    if (terminee || animationEnCours) return false;
    final j = joueurs[courant];
    if (j is! JoueurHumain || !j.attendUnCoup) return false;
    return plateau.trous[index].proprietaire == courant &&
        plateau.coupLegal(courant, index % Plateau.trousParJoueur);
  }

  // Appelé quand l'utilisateur touche un trou
  void tapTrou(int index) {
    if (terminee || animationEnCours) return;
    final j = joueurs[courant];
    if (j is! JoueurHumain || !j.attendUnCoup) return;

    final trou = plateau.trous[index];
    final numero = index % Plateau.trousParJoueur;

    if (trou.proprietaire != courant) {
      message = "Ce n'est pas ton camp !";
      _maj();
    } else if (trou.graines == 0) {
      message = 'Ce trou est vide.';
      _maj();
    } else if (!plateau.coupLegal(courant, numero)) {
      message = "Tu dois nourrir l'adversaire.";
      _maj();
    } else {
      j.jouer(numero); // débloque la boucle de jeu
    }
  }

  // ---------- Boucle de jeu ----------

  Future<void> _boucle() async {
    while (_actif && !terminee) {
      final fin25 = plateau.partieTerminee();
      final bloque = !plateau.aUnCoupLegal(courant) || nbCoups >= maxCoups;
      if (fin25 || bloque) {
        if (!fin25) plateau.ramasserReste(); // chacun garde son camp
        _terminer();
        return;
      }

      final joueur = joueurs[courant];
      final tour = joueur is JoueurIA
          ? "L'IA réfléchit..."
          : '${joueur.nom}, à toi de jouer !';
      message = '$_dernierCoup $tour'.trim();
      _maj();

      final numero = await joueur.choisirCoup(plateau);
      if (!_actif || numero < 0) return;

      await _jouerAvecAnimation(numero);
      if (!_actif) return;

      courant = 1 - courant; // on passe la main
      nbCoups++;
    }
  }

  // Joue un coup en l'animant : on soulève les graines, on les dépose
  // une par une, puis on illumine et on retire les trous capturés.
  Future<void> _jouerAvecAnimation(int numero) async {
    animationEnCours = true;
    final joueur = courant;
    final depart = plateau.trouDe(joueur, numero);
    final chemin = plateau.trajet(depart); // calculé AVANT de vider le trou

    depart.graines = 0;
    trouSurligne = depart.index;
    _maj();
    await _pause(350);

    Trou dernier = depart;
    for (final trou in chemin) {
      if (!_actif) return;
      trou.graines++;
      trouSurligne = trou.index;
      dernier = trou;
      _maj();
      await _pause(280);
    }
    if (!_actif) return;

    // Capture éventuelle : on montre d'abord les trous en rouge
    final aCapturer = plateau.trousACapturer(dernier, joueur);
    int pris = 0;
    if (aCapturer.isNotEmpty) {
      trousCaptures = {for (final t in aCapturer) t.index};
      _maj();
      await _pause(750);
      if (!_actif) return;
      pris = plateau.capturer(dernier, joueur);
      plateau.scores[joueur] += pris;
    }

    trousCaptures = {};
    trouSurligne = null;
    _dernierCoup = '${joueurs[joueur].nom} joue le trou ${numero + 1}'
        '${pris > 0 ? " et capture $pris graines !" : "."}';
    animationEnCours = false;
    _maj();
  }

  void _terminer() {
    terminee = true;
    final s0 = plateau.scores[0];
    final s1 = plateau.scores[1];
    gagnant = s0 > s1 ? 0 : (s1 > s0 ? 1 : null);
    message = 'Partie terminée';

    // On enregistre le match dans l'historique (10 derniers matchs conservés)
    historique?.ajouter(MatchTermine(
      date: DateTime.now(),
      contreIA: mode == ModeJeu.humainContreIA,
      profondeurIA: profondeurIA,
      nom1: joueurs[0].nom,
      nom2: joueurs[1].nom,
      score1: s0,
      score2: s1,
      nbCoups: nbCoups,
    ));
    _maj();
  }

  Future<void> _pause(int millisecondes) =>
      Future.delayed(Duration(milliseconds: millisecondes));

  // notifyListeners() uniquement si la page existe encore
  void _maj() {
    if (_actif) notifyListeners();
  }

  @override
  void dispose() {
    _actif = false;
    for (final j in joueurs) {
      if (j is JoueurHumain) j.annuler();
    }
    super.dispose();
  }
}


// ----- ui/theme.dart -----
// ============================================================
//  THEME : palette de couleurs (bois, terre, or) et fond décoratif
// ============================================================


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


// ----- ui/crocodile_painter.dart -----
// ============================================================
//  CROCODILE : on dessine le plateau en bois avec un CustomPainter.
//  Tout est dessiné dans un repère fixe de 1000 x 420 unités, puis
//  mis à l'échelle selon la taille de l'écran (canvas.scale).
//  Le crocodile est vu de dessus : queue à gauche, tête à droite.
// ============================================================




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


// ----- ui/trou_widget.dart -----
// ============================================================
//  TROU WIDGET : un trou sculpté dans le bois, avec ses graines.
//  - TrouPainter dessine (rebord, creux, graines, pastille du nombre)
//  - TrouWidget ajoute le tap, l'animation et l'accessibilité
// ============================================================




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


// ----- ui/plateau_widget.dart -----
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


// ----- ui/carte_score.dart -----
// ============================================================
//  CARTE SCORE : petit panneau horizontal d'un joueur
//  (nom + graines capturées), affiché en haut de l'écran.
//  Il s'illumine en or quand c'est son tour.
// ============================================================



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


// ----- ui/dialogue_noms.dart -----
// ============================================================
//  DIALOGUE NOMS : fenêtre où les deux joueurs saisissent leur nom
//  avant une partie "Humain contre Humain".
//  Elle renvoie la liste [nom1, nom2] (ou null si on annule).
// ============================================================



class DialogueNoms extends StatefulWidget {
  const DialogueNoms({super.key});

  @override
  State<DialogueNoms> createState() => _EtatDialogueNoms();
}

class _EtatDialogueNoms extends State<DialogueNoms> {
  final TextEditingController _nom1 = TextEditingController();
  final TextEditingController _nom2 = TextEditingController();
  String? _erreur;

  @override
  void dispose() {
    _nom1.dispose();
    _nom2.dispose();
    super.dispose();
  }

  // Un champ vide garde le nom par défaut. Les deux noms doivent différer
  // pour qu'on puisse savoir qui joue.
  void _valider() {
    final n1 = _nom1.text.trim().isEmpty ? 'Joueur 1' : _nom1.text.trim();
    final n2 = _nom2.text.trim().isEmpty ? 'Joueur 2' : _nom2.text.trim();

    if (n1.toLowerCase() == n2.toLowerCase()) {
      setState(() => _erreur = 'Les deux noms doivent être différents.');
      return;
    }
    Navigator.of(context).pop([n1, n2]);
  }

  InputDecoration _decoration(String libelle, String indice) {
    return InputDecoration(
      labelText: libelle,
      hintText: indice,
      counterText: '', // on cache le compteur de caractères
      labelStyle: const TextStyle(color: Couleurs.ivoire),
      hintStyle: TextStyle(color: avecOpacite(Couleurs.ivoire, 0.5)),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: avecOpacite(Couleurs.dore, 0.6)),
      ),
      focusedBorder: const OutlineInputBorder(
        borderSide: BorderSide(color: Couleurs.dore, width: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Couleurs.boisFonce,
      title: const Text(
        'Noms des joueurs',
        style: TextStyle(color: Couleurs.dore, fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _nom1,
                maxLength: 14,
                autofocus: true,
                textInputAction: TextInputAction.next,
                style: const TextStyle(color: Couleurs.ivoire),
                decoration: _decoration('Joueur 1 (camp du bas)', 'Joueur 1'),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _nom2,
                maxLength: 14,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _valider(),
                style: const TextStyle(color: Couleurs.ivoire),
                decoration: _decoration('Joueur 2 (camp du haut)', 'Joueur 2'),
              ),
              if (_erreur != null) ...[
                const SizedBox(height: 10),
                Text(
                  _erreur!,
                  style: const TextStyle(color: Color(0xFFFF8A65)),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        ElevatedButton(
          onPressed: _valider,
          style: ElevatedButton.styleFrom(
            backgroundColor: Couleurs.terracotta,
            foregroundColor: Couleurs.ivoire,
          ),
          child: const Text('Commencer'),
        ),
      ],
    );
  }
}


// ----- ui/page_jeu.dart -----
// ============================================================
//  PAGE JEU : l'écran de la partie.
//  Disposition : scores centrés en haut, plateau au milieu,
//  message ("à qui le tour", dernier coup) en bas.
//  Il crée un PartieControleur et se redessine à chaque
//  notifyListeners() grâce à ListenableBuilder.
// ============================================================




class PageJeu extends StatefulWidget {
  final ModeJeu mode;
  final int profondeur; // difficulté de l'IA
  final String nomJoueur1;
  final String nomJoueur2;
  final Historique historique; // pour enregistrer le match terminé

  const PageJeu({
    super.key,
    required this.mode,
    required this.profondeur,
    required this.historique,
    this.nomJoueur1 = 'Joueur 1',
    this.nomJoueur2 = 'Joueur 2',
  });

  @override
  State<PageJeu> createState() => _EtatPageJeu();
}

class _EtatPageJeu extends State<PageJeu> {
  // Position horizontale du crocodile : -1 = collé à gauche, 0 = centré.
  // Modifie cette valeur pour le décaler plus ou moins vers la gauche.
  static const double _alignementPlateau = -0.6;

  // Part de la largeur disponible que le crocodile peut occuper (0.88 = 88 %).
  // On garde un peu de marge sur les côtés pour que le décalage soit visible
  // même sur un grand écran.
  static const double _partLargeurPlateau = 0.88;

  late PartieControleur ctrl;
  bool _en3D = true; // vue 3D (inclinée) ou vue à plat

  @override
  void initState() {
    super.initState();
    ctrl = _nouvellePartie();
  }

  PartieControleur _nouvellePartie() {
    return PartieControleur(
      mode: widget.mode,
      profondeurIA: widget.profondeur,
      nomJoueur1: widget.nomJoueur1,
      nomJoueur2: widget.nomJoueur2,
      historique: widget.historique,
    )..demarrer();
  }

  void _rejouer() {
    final ancien = ctrl;
    setState(() => ctrl = _nouvellePartie());
    // on libère l'ancienne partie une fois l'écran redessiné
    WidgetsBinding.instance.addPostFrameCallback((_) => ancien.dispose());
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FondAfricain(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: ctrl,
            builder: (context, _) {
              return Stack(
                children: [
                  Column(
                    children: [
                      _barreDuHaut(context),
                      Expanded(child: _zoneDeJeu()),
                      _barreDuBas(),
                    ],
                  ),
                  if (ctrl.terminee) _ecranResultat(context),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // Haut : bouton retour, les deux scores CENTRÉS, bouton nouvelle partie
  Widget _barreDuHaut(BuildContext context) {
    final j = ctrl.joueurs;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 22, 8, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Retour au menu',
            icon: const Icon(Icons.arrow_back, color: Couleurs.ivoire),
            onPressed: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: Center(
              // FittedBox réduit les cartes si l'écran est trop étroit
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CarteScore(
                      nom: j[0].nom,
                      score: ctrl.plateau.scores[0],
                      actif: !ctrl.terminee && ctrl.courant == 0,
                      estIA: j[0] is JoueurIA,
                    ),
                    const SizedBox(width: 16),
                    CarteScore(
                      nom: j[1].nom,
                      score: ctrl.plateau.scores[1],
                      actif: !ctrl.terminee && ctrl.courant == 1,
                      estIA: j[1] is JoueurIA,
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: _en3D ? 'Passer en vue 2D' : 'Passer en vue 3D',
            icon: Icon(
              Icons.threed_rotation,
              color: _en3D ? Couleurs.dore : Couleurs.ivoire,
            ),
            onPressed: () => setState(() => _en3D = !_en3D),
          ),
          IconButton(
            tooltip: 'Nouvelle partie',
            icon: const Icon(Icons.refresh, color: Couleurs.ivoire),
            onPressed: _rejouer,
          ),
        ],
      ),
    );
  }

  // Milieu : le crocodile, un peu décalé vers la gauche.
  // Sa largeur est limitée (_partLargeurPlateau) ET par la hauteur disponible,
  // pour qu'il ne déborde jamais de l'écran.
  // TweenAnimationBuilder anime le passage 2D <-> 3D (relief de 0 à 1).
  Widget _zoneDeJeu() {
    final j = ctrl.joueurs;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: LayoutBuilder(
        builder: (context, c) {
          const ratio = GeometrieCrocodile.largeur / GeometrieCrocodile.hauteur;
          final largeur = math.min(
            c.maxWidth * _partLargeurPlateau,
            c.maxHeight * ratio,
          );
          return Align(
            alignment: const Alignment(_alignementPlateau, 0),
            child: SizedBox(
              width: largeur,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: _en3D ? 1.0 : 0.0),
                duration: const Duration(milliseconds: 450),
                curve: Curves.easeInOut,
                builder: (context, relief, _) => PlateauWidget(
                  relief: relief,
                  graines: ctrl.plateau.trous.map((t) => t.graines).toList(),
                  trouSurligne: ctrl.trouSurligne,
                  trousCaptures: ctrl.trousCaptures,
                  jouable: ctrl.peutJouer,
                  onTap: ctrl.tapTrou,
                  libelle: (i) {
                    final t = ctrl.plateau.trous[i];
                    return 'Trou ${i % 6 + 1} de ${j[t.proprietaire].nom}, '
                        '${t.graines} graines';
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // Bas : message "à qui le tour" et dernier coup joué
  Widget _barreDuBas() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 22),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: avecOpacite(Colors.black, 0.35),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Semantics(
            liveRegion: true, // annoncé automatiquement par les lecteurs d'écran
            child: Text(
              ctrl.message,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Couleurs.ivoire,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Fenêtre de fin de partie, posée par-dessus le plateau
  Widget _ecranResultat(BuildContext context) {
    final s0 = ctrl.plateau.scores[0];
    final s1 = ctrl.plateau.scores[1];
    final titre = ctrl.gagnant == null
        ? 'Match nul !'
        : '${ctrl.joueurs[ctrl.gagnant!].nom} gagne !';

    return Positioned.fill(
      child: Container(
        color: Colors.black54,
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Couleurs.boisMoyen, Couleurs.boisFonce],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Couleurs.dore, width: 3),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  titre,
                  style: const TextStyle(
                    color: Couleurs.dore,
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$s0  -  $s1',
                  style: const TextStyle(color: Couleurs.ivoire, fontSize: 22),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _rejouer,
                      icon: const Icon(Icons.replay),
                      label: const Text('Rejouer'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Couleurs.terracotta,
                        foregroundColor: Couleurs.ivoire,
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.home),
                      label: const Text('Menu'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Couleurs.ivoire,
                        side: const BorderSide(color: Couleurs.dore),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


// ----- ui/page_historique.dart -----
// ============================================================
//  PAGE HISTORIQUE : liste des 10 derniers matchs terminés
//  (le plus récent en premier). Elle se met à jour toute seule
//  grâce à ListenableBuilder et à Historique (ChangeNotifier).
// ============================================================



// "03/12/2026 à 20h15"
String _dateTexte(DateTime d) {
  String deux(int n) => n.toString().padLeft(2, '0');
  return '${deux(d.day)}/${deux(d.month)}/${d.year} à ${deux(d.hour)}h${deux(d.minute)}';
}

class PageHistorique extends StatelessWidget {
  final Historique historique;

  const PageHistorique({super.key, required this.historique});

  Future<void> _confirmerEffacement(BuildContext context) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Couleurs.boisFonce,
        title: const Text(
          "Effacer l'historique ?",
          style: TextStyle(color: Couleurs.dore, fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Tous les matchs enregistrés seront supprimés.',
          style: TextStyle(color: Couleurs.ivoire),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Couleurs.terracotta,
              foregroundColor: Couleurs.ivoire,
            ),
            child: const Text('Effacer'),
          ),
        ],
      ),
    );
    if (confirme == true) historique.effacer();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: historique,
      builder: (context, _) {
        final matchs = historique.matchs;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // En-tête : titre + bouton pour effacer
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Historique',
                          style: TextStyle(
                            color: Couleurs.dore,
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          'Tes ${Historique.maxMatchs} derniers matchs',
                          style: const TextStyle(
                            color: Couleurs.ivoire,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (matchs.isNotEmpty)
                    IconButton(
                      tooltip: "Effacer l'historique",
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Couleurs.ivoire,
                      ),
                      onPressed: () => _confirmerEffacement(context),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: matchs.isEmpty
                    ? const _AucunMatch()
                    : ListView.separated(
                        itemCount: matchs.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, i) => _CarteMatch(match: matchs[i]),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// Message affiché tant qu'aucun match n'est terminé
class _AucunMatch extends StatelessWidget {
  const _AucunMatch();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.history, size: 48, color: Couleurs.ivoire),
          SizedBox(height: 8),
          Text(
            'Aucun match terminé pour le moment.',
            style: TextStyle(color: Couleurs.ivoire, fontSize: 16),
          ),
          SizedBox(height: 4),
          Text(
            'Va jouer, tes parties apparaîtront ici !',
            style: TextStyle(color: Couleurs.ivoire, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// Une ligne de l'historique : gagnant, scores, date, mode, nombre de coups
class _CarteMatch extends StatelessWidget {
  final MatchTermine match;

  const _CarteMatch({required this.match});

  @override
  Widget build(BuildContext context) {
    final g = match.gagnant;
    final verdict = g == null
        ? 'Match nul'
        : '${g == 0 ? match.nom1 : match.nom2} gagne';

    const normal = TextStyle(color: Couleurs.ivoire, fontSize: 16);
    const vainqueur = TextStyle(
      color: Couleurs.dore,
      fontSize: 16,
      fontWeight: FontWeight.w900,
    );

    return Semantics(
      label: '${match.nom1} ${match.score1}, ${match.nom2} ${match.score2}. '
          '$verdict. ${match.libelleMode}. ${_dateTexte(match.date)}',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Couleurs.boisMoyen, Couleurs.boisFonce],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: g == null
                  ? Couleurs.contour
                  : avecOpacite(Couleurs.dore, 0.7),
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Icon(
                g == null ? Icons.balance : Icons.emoji_events,
                color: g == null ? Couleurs.ivoire : Couleurs.dore,
                size: 30,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: match.nom1,
                            style: g == 0 ? vainqueur : normal,
                          ),
                          TextSpan(
                            text: '   ${match.score1} - ${match.score2}   ',
                            style: const TextStyle(
                              color: Couleurs.ivoire,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          TextSpan(
                            text: match.nom2,
                            style: g == 1 ? vainqueur : normal,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_dateTexte(match.date)}  ·  ${match.libelleMode}'
                      '  ·  ${match.nbCoups} coups',
                      style: TextStyle(
                        color: avecOpacite(Couleurs.ivoire, 0.75),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


// ----- ui/page_menu.dart -----
// ============================================================
//  PAGE MENU : écran d'accueil.
//  On y choisit le mode (contre l'IA ou à deux) et la difficulté.
// ============================================================



class PageMenu extends StatefulWidget {
  final Historique historique; // transmis à l'écran de jeu

  const PageMenu({super.key, required this.historique});

  @override
  State<PageMenu> createState() => _EtatPageMenu();
}

class _EtatPageMenu extends State<PageMenu> {
  // Difficulté = profondeur du minimax (nombre de coups regardés à l'avance)
  static const List<String> _niveaux = ['Facile', 'Moyen', 'Difficile'];
  static const List<int> _profondeurs = [2, 4, 5];
  int _niveau = 1;

  static const String _regles =
      "• Chaque joueur possède les 6 trous de son côté. Au départ, il y a "
      "4 graines dans chaque trou.\n\n"
      "• À ton tour, tu prends toutes les graines d'un de tes trous et tu les "
      "sèmes une par une, dans le sens inverse des aiguilles d'une montre. "
      "Avec 12 graines ou plus, tu sautes le trou de départ.\n\n"
      "• Si ta dernière graine tombe chez l'adversaire et que ce trou contient "
      "alors 2 ou 3 graines, tu les captures. Tu captures aussi les trous "
      "précédents tant qu'ils contiennent 2 ou 3 graines.\n\n"
      "• Si l'adversaire n'a plus de graines, tu dois lui en donner. Une "
      "capture qui lui prendrait toutes ses graines est annulée.\n\n"
      "• Le premier qui capture 25 graines gagne. Si plus personne ne peut "
      "jouer, chacun garde les graines de son camp.";

  void _lancer(
    ModeJeu mode, {
    String nom1 = 'Joueur 1',
    String nom2 = 'Joueur 2',
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PageJeu(
          mode: mode,
          profondeur: _profondeurs[_niveau],
          historique: widget.historique,
          nomJoueur1: nom1,
          nomJoueur2: nom2,
        ),
      ),
    );
  }

  // Mode à deux : on demande d'abord les noms, puis on lance la partie
  Future<void> _jouerADeux() async {
    final noms = await showDialog<List<String>>(
      context: context,
      builder: (_) => const DialogueNoms(),
    );
    if (noms == null || !mounted) return; // annulé
    _lancer(ModeJeu.humainContreHumain, nom1: noms[0], nom2: noms[1]);
  }

  void _afficherRegles() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Couleurs.boisFonce,
        title: const Text(
          'Règles du jeu',
          style: TextStyle(color: Couleurs.dore, fontWeight: FontWeight.w800),
        ),
        content: const SingleChildScrollView(
          child: Text(_regles, style: TextStyle(color: Couleurs.ivoire)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Compris !'),
          ),
        ],
      ),
    );
  }

  // Le fond et la barre d'onglets sont fournis par PageAccueil :
  // ici on ne dessine que le contenu du menu.
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, contraintes) {
        final large = contraintes.maxWidth > 640;

        // Aperçu décoratif : le crocodile en 3D avec 4 graines par trou
        final apercu = ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: PlateauWidget(
                relief: 1,
                graines: List.filled(12, 4),
                trouSurligne: null,
                trousCaptures: const {},
                jouable: (_) => false,
                onTap: (_) {},
                libelle: (_) => '',
              ),
            ),
          ),
        );

        if (large) {
          return Row(
            children: [
              Expanded(flex: 5, child: apercu),
              Expanded(
                flex: 4,
                child: Center(
                  child: SingleChildScrollView(child: _controles()),
                ),
              ),
            ],
          );
        }
        return SingleChildScrollView(
          child: Column(children: [apercu, _controles()]),
        );
      },
    );
  }

  // Titre, choix de la difficulté et boutons
  Widget _controles() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ShaderMask(
            shaderCallback: (zone) => const LinearGradient(
              colors: [Couleurs.dore, Couleurs.terracotta],
            ).createShader(zone),
            child: const Text(
              'AWALÉ',
              style: TextStyle(
                fontSize: 48,
                fontWeight: FontWeight.w900,
                letterSpacing: 8,
                color: Colors.white,
              ),
            ),
          ),
          const Text(
            "Le jeu de stratégie d'Afrique de l'Ouest",
            textAlign: TextAlign.center,
            style: TextStyle(color: Couleurs.ivoire, fontSize: 13),
          ),
          const SizedBox(height: 20),
          const Text(
            "Niveau de l'IA",
            style: TextStyle(color: Couleurs.ivoire, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (int i = 0; i < _niveaux.length; i++)
                ChoiceChip(
                  label: Text(_niveaux[i]),
                  selected: _niveau == i,
                  selectedColor: Couleurs.terracotta,
                  backgroundColor: Couleurs.boisFonce,
                  labelStyle: const TextStyle(color: Couleurs.ivoire),
                  onSelected: (_) => setState(() => _niveau = i),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _bouton(
            "Jouer contre l'IA",
            Icons.smart_toy,
            () => _lancer(ModeJeu.humainContreIA),
            principal: true,
          ),
          const SizedBox(height: 10),
          _bouton(
            'Jouer à deux',
            Icons.people,
            _jouerADeux,
          ),
          const SizedBox(height: 10),
          _bouton('Règles du jeu', Icons.menu_book, _afficherRegles),
        ],
      ),
    );
  }

  Widget _bouton(
    String texte,
    IconData icone,
    VoidCallback onPressed, {
    bool principal = false,
  }) {
    return SizedBox(
      width: 280,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icone),
        label: Text(texte),
        style: ElevatedButton.styleFrom(
          backgroundColor: principal ? Couleurs.terracotta : Couleurs.boisFonce,
          foregroundColor: Couleurs.ivoire,
          padding: const EdgeInsets.symmetric(vertical: 14),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: Couleurs.dore, width: principal ? 2 : 1),
          ),
        ),
      ),
    );
  }
}


// ----- ui/page_accueil.dart -----
// ============================================================
//  PAGE ACCUEIL : l'écran d'entrée avec deux onglets
//  (barre de navigation à gauche) :  Jouer  |  Historique
//  IndexedStack garde chaque onglet en vie : on retrouve le niveau
//  de difficulté choisi quand on revient sur "Jouer".
// ============================================================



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


// ----- main.dart -----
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
  final historique = Historique(StockageMemoire());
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
