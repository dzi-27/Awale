// ============================================================
//  PAGE MENU : écran d'accueil.
//  On y choisit le mode (contre l'IA ou à deux) et la difficulté.
// ============================================================

import 'package:flutter/material.dart';

import '../controleur/partie_controleur.dart';
import '../modele/historique.dart';
import 'dialogue_noms.dart';
import 'page_jeu.dart';
import 'plateau_widget.dart';
import 'theme.dart';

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
