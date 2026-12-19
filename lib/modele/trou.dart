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
