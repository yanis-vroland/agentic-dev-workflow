# Spec 011 : mesures du workflow (incidents et durées des subagents)

Statut : validée (Yanis, 2026-11-30)
Date : 2026-11-30
Design : sans objet (script shell et rubrique de journal, aucun écran ; Yanis, 2026-11-30)

## Besoin

En tant que développeur qui conduit ses projets avec la chaîne, je veux que l'agent consigne, sans qu'on le lui demande, chaque friction de la chaîne et la durée de chaque subagent, afin de montrer avec des chiffres où la chaîne coûte du temps et de vérifier que ses évolutions le réduisent.

Constat d'origine ([issue #64](https://github.com/yanis-vroland/agentic-dev-workflow/issues/64)) : la chaîne affirme faire gagner du temps sans rien mesurer. Sur un projet antérieur, un registre des incidents tenu au fil de l'eau a donné, en une semaine, 18 incidents chiffrés et leurs pistes de correction, mais dans un fichier unique qui a produit un conflit à chaque fusion.

Le template n'a ni cahier des charges ni architecture technique propres (spec 003, « Hors périmètre »). Piège relu : `docs/learnings/pipefail-grep-q-sigpipe.md` (scripts shell), repris en CA12.

## Principes

1. **Le journal de branche porte les mesures.** Une cinquième rubrique, « Incidents et durées », s'ajoute aux quatre de la spec 004. Un fichier par branche : aucun conflit entre PR parallèles (Yanis, 2026-11-30).
2. **Toute friction compte, sans seuil de durée.** Les petites frictions répétées coûtent autant qu'un gros incident (Yanis, 2026-11-30).
3. **Un chiffre dit d'où il vient.** Chaque temps perdu porte « mesuré » ou « estimé », et l'agrégat ne les additionne jamais ensemble (Yanis, 2026-11-30).
4. **Dans le socle.** `init.sh` copie la rubrique et le script d'agrégat : les vraies données viennent des projets construits avec la chaîne (Yanis, 2026-11-30).

## Définitions

- **Incident** : friction de la chaîne elle-même, quelle que soit sa durée. Par exemple : une étape rejouée, une commande refusée à tort par un hook ou une permission, une correction demandée par l'humain sur un livrable de l'agent, une revue IA ou une CI en échec, un subagent interrompu, une attente due au workflow. Un bug du produit trouvé par un test n'est pas un incident, mais le temps perdu à cause de la chaîne pour le trouver en est un.
- **Piège** (spec 005) : leçon sur le code, capitalisée dans `docs/learnings/`. Un incident peut mener à un piège : sa suite le cite.
- **Durée d'un subagent** : temps d'exécution renvoyé par l'outil qui l'a lancé (compte rendu de fin, y compris pour un subagent lancé en arrière-plan). Toujours « mesuré », sinon non consigné. Que l'outil renvoie bien cette durée dans les deux cas est vérifié en premier par `/implement`, sur un lancement réel, et consigné dans le journal.

## Format

Rubrique `### Incidents et durées`, placée après « Corrections et limites » et avant « Prochaine étape ». Une ligne par élément, champs séparés par ` · ` :

```
- Incident : <problème> · étape : <étape> · perdu : <n> min (mesuré|estimé) · gravité : faible|moyenne|haute · suite : <PR #n | issue #n | docs/learnings/<fichier> | aucune>
- Durée : <subagent> · <tâche> · <n> min (mesuré)
- Aucun
```

Étapes possibles : `cadrage`, `spec`, `maquette`, `tests`, `implémentation`, `revue`, `test humain`, `PR`, `CI`, `session`, `autre`.

- `<n>` : nombre entier de minutes, arrondi à la minute supérieure (une durée de 20 secondes s'écrit `1`). Jamais `0` ni de décimale (minutes entières : Yanis, 2026-11-30 ; arrondi supérieur : proposé par l'agent).
- `?` à la place de `<n>` : seulement avec « estimé », pour un temps perdu non chiffrable.
- La date d'une ligne est celle de l'en-tête `## AAAA-MM-JJ HH:MM` de l'entrée qui la contient, jamais celle du nom de fichier.
- La rubrique est exigée dans toute entrée complète, c'est-à-dire qui contient « Prochaine étape ». Une entrée partielle, qui complète celle du jour (par exemple une rubrique « Fait » seule), ne l'exige pas.

## Le script

`scripts/mesures.sh [--depuis AAAA-MM-JJ] [dossier]` lit tous les journaux de `docs/journal/` (ou du dossier donné) et affiche un rapport Markdown :

- incidents : nombre, et temps perdu par étape et par gravité, en deux colonnes séparées « mesuré » et « estimé » ;
- incidents sans suite (`suite : aucune`), à traiter ;
- durées par subagent : nombre de lancements, médiane (moyenne des deux valeurs centrales pour un nombre pair, d'où une demi-minute possible, écrite `3,5`), maximum.

## Critères d'acceptation

### Règle et modèle

- CA1 : Étant donné `CLAUDE.md`, quand on lit la section « Reprise de session », alors elle décrit cinq rubriques, dont « Incidents et durées », et dit que l'agent la remplit sans qu'on le demande, avec la définition d'un incident, et la spec 004 porte une ligne qui renvoie vers la spec 011 pour cette cinquième rubrique.
- CA2 : Étant donné le modèle `docs/templates/journal.md`, quand on le lit, alors il contient la rubrique « Incidents et durées » entre « Corrections et limites » et « Prochaine étape », avec le format des lignes et la liste des étapes en commentaire.
- CA3 : Étant donné un projet initialisé par `scripts/init.sh`, quand on liste ses fichiers, alors il contient `scripts/mesures.sh` et le modèle de journal à cinq rubriques.

### Contrôle en CI

- CA4 : Étant donné une PR qui ajoute une entrée de journal contenant « Prochaine étape » mais sans rubrique « Incidents et durées », quand la CI des garde-fous tourne, alors elle échoue en nommant le fichier et l'entrée. Une entrée partielle, sans « Prochaine étape », est acceptée.
- CA5 : Étant donné une PR qui ajoute une ligne `- Incident :` sans l'un des champs `étape`, `perdu`, `gravité` ou `suite`, ou avec une étape, une gravité ou une provenance (`mesuré`, `estimé`) hors liste, ou avec `?` marqué « mesuré », ou avec une durée qui n'est pas un entier strictement positif (`0`, `0,5`, `1.5`), quand la CI tourne, alors elle échoue en nommant le fichier et la ligne. `perdu : ? min (estimé)` et `perdu : 1 min (mesuré)` sont acceptés. Même contrôle de la durée pour les lignes `- Durée :`.
- CA6 : Étant donné une ligne `- Durée :` marquée « estimé », quand la CI tourne, alors elle échoue : une durée de subagent est mesurée ou absente.
- CA7 : Étant donné des entrées de journal antérieures à cette spec, sans la rubrique, quand la CI tourne, alors elle ne les signale pas : seules les entrées ajoutées par la PR sont contrôlées.

### Agrégat

- CA8 : Étant donné trois journaux contenant des incidents « mesuré » et « estimé » de plusieurs étapes et gravités, quand on lance `scripts/mesures.sh`, alors le rapport donne pour chaque étape, puis pour chaque gravité, le nombre d'incidents, le temps mesuré et le temps estimé dans deux colonnes distinctes, jamais leur somme. Un incident `perdu : ? min (estimé)` compte dans le nombre, pas dans le temps.
- CA9 : Étant donné des incidents dont un a `suite : aucune`, quand on lance le script, alors le rapport les liste dans « Sans suite », avec leur fichier de journal.
- CA10 : Étant donné cinq lignes `- Durée :` pour `test-writer` (2, 3, 4, 5 et 20 min), quand on lance le script, alors le rapport donne pour `test-writer` : 5 lancements, médiane 4 min, maximum 20 min. Avec une sixième ligne de 1 min, il donne 6 lancements et une médiane de 3,5 min (moyenne des deux valeurs centrales).
- CA11 : Étant donné `--depuis 2026-12-01` et un journal créé le 2026-11-28 dont une entrée est datée du 2026-12-02, quand on lance le script, alors seules les lignes des entrées dont l'en-tête est daté du 2026-12-01 ou après sont comptées, celle du 2026-12-02 comprise.
- CA12 : Étant donné `scripts/mesures.sh`, quand on le lit, alors aucun tuyau ne se termine par `grep -q` ou `head` (piège `pipefail-grep-q-sigpipe`), et `scripts/lint-shell.sh` passe dessus.
- CA13 : Étant donné un dossier sans journal, ou des journaux sans aucune ligne de mesure, quand on lance le script, alors il affiche « Aucune mesure » et sort avec le code 0.
- CA14 : Étant donné un journal ancien dont une ligne `- Incident :` est mal formée, quand on lance le script, alors il écrit le fichier et le numéro de ligne sur la sortie d'erreur, ne compte pas la ligne, compte les autres et sort avec le code 0.
- CA15 : Étant donné `--depuis 2026-13-45` ou `--depuis hier`, quand on lance le script, alors il affiche son usage et sort avec le code 2.
- CA16 : Étant donné une PR qui ajoute une rubrique « Incidents et durées » contenant « - Aucun » et une autre ligne, quand la CI tourne, alors elle échoue en nommant le fichier et l'entrée.

## Cas limites et erreurs

- Aucun journal ou aucune ligne de mesure : CA13.
- Ligne de mesure mal formée dans un ancien journal : CA14.
- `--depuis` avec une date invalide : CA15.
- Rubrique « Aucun » avec d'autres lignes : CA16.
- Entrée partielle qui complète celle du jour : rubrique non exigée (CA4).
- L'outil ne renvoie pas la durée d'un subagent : aucune ligne `- Durée :` pour ce lancement, jamais une estimation (CA6).
- Une ligne d'incident respecte la règle des traces de contrôle (`CLAUDE.md`, « Noms exclus ») : elle ne cite jamais un nom recherché. Le contrôle des noms exclus couvre déjà les journaux.
- Temps perdu non chiffrable : `perdu : ? min (estimé)`, compté comme incident, sans durée (CA5, CA8).

## Hors périmètre

- Publication des chiffres dans le README : à faire quand des projets auront produit assez de données (issue à ouvrir à ce moment-là).
- Mesure du temps de l'humain (attente d'une validation, test humain) : voir « Questions ouvertes ».
- Les autres pistes tirées du même projet antérieur : issues #65 à #71.
- Reprise des journaux existants pour leur ajouter la rubrique.

## Maquette

Sans objet.

## Questions ouvertes

- Faut-il mesurer le temps total d'une PR (premier commit, PR prête, merge), lisible dans Git et GitHub, pour suivre la tendance d'un lot à l'autre ?
- Faut-il consigner l'attente de l'humain comme une durée à part, sachant qu'elle dépend de sa disponibilité et pas de la chaîne ?
