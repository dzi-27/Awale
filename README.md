# Awalé 

Jeu d'Awalé en **Flutter** : le plateau est un crocodile en bois, dessiné entièrement en code (pas d'images), avec une vue 3D, une IA et un historique des matchs.


## Fonctionnalités

- **Humain contre IA** avec 3 niveaux de difficulté (Facile, Moyen, Difficile)
- **Humain contre Humain** : chaque joueur saisit son nom avant la partie
- **IA minimax** : elle simule les coups à l'avance (2, 4 ou 5 coups selon le niveau)
- **Plateau en crocodile** dessiné avec `CustomPainter`, en **vue 3D** inclinée ou à plat (bouton pour basculer)
- **Semis animé** graine par graine, captures mises en évidence
- **Historique** des 10 derniers matchs, sauvegardé sur l'appareil
- **Accessibilité** : chaque trou est annoncé par les lecteurs d'écran (TalkBack, VoiceOver)
- **Règles** consultables depuis le menu

## Règles du jeu

- 12 trous, 6 par joueur, 4 graines dans chaque trou au départ.
- On prend toutes les graines d'un de ses trous et on les sème une par une, dans le sens inverse des aiguilles d'une montre (on saute le trou de départ à partir de 12 graines).
- Si la dernière graine tombe chez l'adversaire et que le trou contient alors 2 ou 3 graines, on les capture, ainsi que les trous précédents qui contiennent aussi 2 ou 3 graines.
- Si l'adversaire n'a plus de graines, il faut lui en donner. Une capture qui lui prendrait tout est annulée.
- Le premier à capturer **25 graines** gagne. Si plus personne ne peut jouer, chacun garde les graines de son camp.

## Installation et lancement

Prérequis communs : [Flutter](https://docs.flutter.dev/get-started/install) installé et `flutter doctor` au vert.

```bash
git clone https://github.com/dzi-27/Awale.git
cd Awale
flutter pub get
```

### Sous Linux

```bash
sudo apt install clang cmake ninja-build pkg-config libgtk-3-dev
flutter run -d linux
```

### Sous Windows

1. Installe Flutter en suivant [le guide officiel](https://docs.flutter.dev/get-started/install/windows/desktop) et ajoute `flutter\bin` à ton `PATH`.
2. Installe **Visual Studio 2022** (pas Visual Studio Code) avec la charge de travail **« Développement Desktop en C++ »**. Elle est obligatoire pour compiler une application Windows.
3. Active le **mode développeur** : Paramètres > Confidentialité et sécurité > Pour les développeurs > Mode développeur. Sans lui, la compilation échoue dès qu'un paquet comme `shared_preferences` est utilisé.
4. Vérifie avec `flutter doctor` que la ligne « Visual Studio » est cochée, puis dans PowerShell :

```powershell
flutter pub get
flutter run -d windows
```

> Si le dossier `windows/` n'existe pas dans le projet, génère-le une fois avec :
> `flutter create --platforms=windows .`

### Sur Android (émulateur ou téléphone)

```bash
flutter run
```

## Version console

Une version sans interface graphique (même logique de jeu, en terminal) est disponible dans `console/` :

```bash
dart run console/awale.dart        # Linux / macOS
dart run console\awale.dart        # Windows (PowerShell)
```

## Structure du projet

```
lib/
├── main.dart                    point d'entrée
├── modele/                      logique du jeu (aucune interface)
│   ├── trou.dart                un trou (liste chaînée circulaire)
│   ├── plateau.dart             règles : semis, captures, coups légaux
│   ├── joueur.dart              Joueur (abstrait), JoueurHumain, JoueurIA (minimax)
│   └── historique.dart          les 10 derniers matchs
├── donnees/
│   └── stockage_preferences.dart  sauvegarde de l'historique (shared_preferences)
├── controleur/
│   └── partie_controleur.dart   boucle de jeu et animations
└── ui/                          écrans et dessins (accueil, jeu, historique, crocodile…)
```

Le code suit une séparation **modèle / contrôleur / interface** : le dossier `modele/` ne dépend pas de Flutter, et le `PartieControleur` (un `ChangeNotifier`) fait le lien avec l'écran.

## Technologies

Flutter, Dart (programmation orientée objet), `CustomPainter`, `shared_preferences`.


dzi-27