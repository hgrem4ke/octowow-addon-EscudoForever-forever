# Priest Shield Forever pour OctoWoW Forever : guide de test

Adaptation de Priest Shield Forever 1.0.0 (ZanoX). **Elle n'a jamais été testée en jeu**, seulement sur un client simulé. Il faut un prêtre pour la vérifier.

## Ce que l'addon doit faire

Deux courbes : **toi à gauche**, **l'allié ciblé à droite** (en groupe ou en raid).

- La courbe reste pleine tant que Mot de pouvoir : Bouclier est actif, puis disparaît.
- `max 942` est la **capacité** du rang lancé, **pas ce qu'il reste**.
- La ligne claire sur le côté compte 30 s depuis ton lancement.
- `max ?` : l'addon ne t'a pas vu lancer ce bouclier.

## Installation

1. Copie le dossier `EscudoForever` dans `_forever_\Interface\AddOns`, dans le dossier du jeu.
2. Relance complètement le jeu.
3. Au chargement, le chat doit afficher `Priest Shield Forever: v1.0.0-octowow.1 loaded`. L'addon est en anglais sur un client français.
4. Tape `/console scriptErrors 1` pour voir les erreurs Lua.

## Tests

| # | À faire | Attendu |
| --- | --- | --- |
| 1 | Hors combat, bouclier sur toi, puis `/efshield diag` | Courbe à gauche, `max N`, ligne claire qui descend |
| 2 | Comparer N avec la description du sort | Même chiffre |
| 3 | En combat, bouclier sur toi, le laisser se casser | La courbe disparaît en même temps que le buff |
| 4 | Toujours en combat, `/efshield diag` juste après un bouclier | Des lignes `diag`, sans erreur |
| 5 | En groupe, cibler un allié et lui mettre un bouclier | Courbe à droite |
| 6 | Changer de cible puis revenir sur l'allié | Sa courbe et son minuteur reviennent |
| 7 | `/efshield source native`, bouclier, prendre des coups | Noter si un chiffre apparaît et **s'il baisse** |
| 8 | `/efshield source octo` | Retour à l'affichage OctoWoW |

## À renvoyer

- Des captures d'écran des lignes `diag` (hors combat et en combat).
- Le texte des erreurs Lua, s'il y en a.
- Pour chaque test : ça marche, ou ce que tu as vu à la place.

## Licence

© 2026 ZanoX, tous droits réservés (`LICENSE.txt`). Ne pas rediffuser cette version sans son accord écrit.
