# Scénarios de test de `analyse_grades`

29 scénarios, définis dans [test_grades.asm](test_grades.asm). Pour les lancer : `.\run.bat`

## Codes de retour

| Code | Signification |
|---|---|
| 0 | OK |
| 1 | Liste vide |
| 2 | Note hors de 0 à 20 |

En cas d'erreur (code 1 ou 2), les trois résultats doivent rester à `-1`, la valeur placée avant l'appel. Cela prouve que la fonction n'a rien écrit.

Les nombres sont comparés avec une tolérance de `1e-9`.

## 1. Cas valides (1 à 7)

| N° | Scénario | Notes en entrée | Code | Moyenne | Max | Min |
|---|---|---|---|---|---|---|
| 1 | Liste typique | `[12, 8, 17, 15]` | 0 | 13 | 17 | 8 |
| 2 | Une seule note | `[14]` | 0 | 14 | 14 | 14 |
| 3 | Notes décimales | `[10.5, 11.25, 19.75]` | 0 | 13.8333… | 19.75 | 10.5 |
| 4 | Ordre croissant | `[3, 9, 18]` | 0 | 10 | 18 | 3 |
| 5 | Ordre décroissant | `[18, 9, 3]` | 0 | 10 | 18 | 3 |
| 6 | Ordre mélangé | `[9, 18, 3]` | 0 | 10 | 18 | 3 |
| 7 | Limites 0 et 20 acceptées | `[0, 20]` | 0 | 10 | 20 | 0 |

## 2. Liste vide (8)

| N° | Scénario | Notes en entrée | Code attendu |
|---|---|---|---|
| 8 | Liste vide refusée | `[]` | 1 |

## 3. Notes invalides (9 à 29)

7 valeurs interdites, chacune placée à 3 positions (début, milieu, fin). Les deux autres notes valent 10.

| N° | Valeur interdite | Position | Notes en entrée | Code attendu |
|---|---|---|---|---|
| 9 | -1 | 0 | `[-1, 10, 10]` | 2 |
| 10 | -1 | 1 | `[10, -1, 10]` | 2 |
| 11 | -1 | 2 | `[10, 10, -1]` | 2 |
| 12 | -0.001 | 0 | `[-0.001, 10, 10]` | 2 |
| 13 | -0.001 | 1 | `[10, -0.001, 10]` | 2 |
| 14 | -0.001 | 2 | `[10, 10, -0.001]` | 2 |
| 15 | 20.001 | 0 | `[20.001, 10, 10]` | 2 |
| 16 | 20.001 | 1 | `[10, 20.001, 10]` | 2 |
| 17 | 20.001 | 2 | `[10, 10, 20.001]` | 2 |
| 18 | 21 | 0 | `[21, 10, 10]` | 2 |
| 19 | 21 | 1 | `[10, 21, 10]` | 2 |
| 20 | 21 | 2 | `[10, 10, 21]` | 2 |
| 21 | +infini | 0 | `[+inf, 10, 10]` | 2 |
| 22 | +infini | 1 | `[10, +inf, 10]` | 2 |
| 23 | +infini | 2 | `[10, 10, +inf]` | 2 |
| 24 | -infini | 0 | `[-inf, 10, 10]` | 2 |
| 25 | -infini | 1 | `[10, -inf, 10]` | 2 |
| 26 | -infini | 2 | `[10, 10, -inf]` | 2 |
| 27 | NaN | 0 | `[NaN, 10, 10]` | 2 |
| 28 | NaN | 1 | `[10, NaN, 10]` | 2 |
| 29 | NaN | 2 | `[10, 10, NaN]` | 2 |
