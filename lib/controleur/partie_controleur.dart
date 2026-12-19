// ============================================================
//  PARTIE CONTROLEUR : le "chef d'orchestre" de la partie.
//  Il fait le lien entre le modèle (Plateau, Joueur) et l'interface.
//  Il hérite de ChangeNotifier : à chaque changement d'état, il
//  appelle notifyListeners() et l'interface se redessine toute seule.
// ============================================================

import 'package:flutter/foundation.dart';

import '../modele/historique.dart';
import '../modele/joueur.dart';
import '../modele/plateau.dart';
import '../modele/trou.dart';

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
