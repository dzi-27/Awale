// ============================================================
//  PLATEAU : les 12 trous, les scores et toutes les règles.
//  Cette classe ne sait RIEN de l'interface graphique :
//  c'est la "logique métier" (séparation modèle / vue).
// ============================================================

import 'trou.dart';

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
