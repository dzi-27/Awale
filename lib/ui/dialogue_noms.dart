// ============================================================
//  DIALOGUE NOMS : fenêtre où les deux joueurs saisissent leur nom
//  avant une partie "Humain contre Humain".
//  Elle renvoie la liste [nom1, nom2] (ou null si on annule).
// ============================================================

import 'package:flutter/material.dart';

import 'theme.dart';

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
