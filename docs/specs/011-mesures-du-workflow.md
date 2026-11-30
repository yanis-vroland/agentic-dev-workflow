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
- **Durée d'un subagent** : temps d'exécution renvoyé par l'outil qui l'a lancé. Toujours « mesuré », sinon non consigné.

## Format

Rubrique `### Incidents et durées`, placée après « Corrections et limites » et avant « Prochaine étape ». Une ligne par élément, champs séparés par ` · ` :

```
- Incident : <problème> · étape : <étape> · perdu : <n> min (mesuré|estimé) · gravité : faible|moyenne|haute · suite : <PR #n | issue #n | docs/learnings/<fichier> | aucune>
- Durée : <subagent> · <tâche> · <n> min (mesuré)
- Aucun
```

Étapes possibles : `cadrage`, `spec`, `maquette`, `tests`, `implémentation`, `revue`, `test humain`, `PR`, `CI`, `session`, `autre`.

## Le script

`scripts/mesures.sh [--depuis AAAA-MM-JJ] [dossier]` lit tous les journaux de `docs/journal/` (ou du dossier donné) et affiche un rapport Markdown :

- incidents : nombre, et temps perdu par étape et par gravité, en deux colonnes séparées « mesuré » et « estimé » ;
- incidents sans suite (`suite : aucune`), à traiter ;
- durées par subagent : nombre de lancements, médiane, maximum.

## Critères d'acceptation

### Règle et modèle

- CA1 : Étant donné `CLAUDE.md`, quand on lit la section « Reprise de session », alors elle décrit cinq rubriques, dont « Incidents et durées », et dit que l'agent la remplit sans qu'on le demande, avec la définition d'un incident.
- CA2 : Étant donné le modèle `docs/templates/journal.md`, quand on le lit, alors il contient la rubrique « Incidents et durées » entre « Corrections et limites » et « Prochaine étape », avec le format des lignes et la liste des étapes en commentaire.
- CA3 : Étant donné un projet initialisé par `scripts/init.sh`, quand on liste ses fichiers, alors il contient `scripts/mesures.sh` et le modèle de journal à cinq rubriques.

### Contrôle en CI

- CA4 : Étant donné une PR qui ajoute une entrée de journal sans rubrique « Incidents et durées », quand la CI des garde-fous tourne, alors elle échoue en nommant le fichier et l'entrée.
- CA5 : Étant donné une PR qui ajoute une ligne `- Incident :` sans l'un des champs `étape`, `perdu`, `gravité` ou `suite`, ou avec une étape, une gravité ou une provenance (`mesuré`, `estimé`) hors liste, quand la CI tourne, alors elle échoue en nommant le fichier et la ligne.
- CA6 : Étant donné une ligne `- Durée :` marquée « estimé », quand la CI tourne, alors elle échoue : une durée de subagent est mesurée ou absente.
- CA7 : Étant donné des entrées de journal antérieures à cette spec, sans la rubrique, quand la CI tourne, alors elle ne les signale pas : seules les entrées ajoutées par la PR sont contrôlées.

### Agrégat

- CA8 : Étant donné trois journaux contenant des incidents « mesuré » et « estimé », quand on lance `scripts/mesures.sh`, alors le rapport donne pour chaque étape le temps mesuré et le temps estimé dans deux colonnes distinctes, jamais leur somme.
- CA9 : Étant donné des incidents dont un a `suite : aucune`, quand on lance le script, alors le rapport les liste dans « Sans suite », avec leur fichier de journal.
- CA10 : Étant donné cinq lignes `- Durée :` pour `test-writer` (2, 3, 4, 5 et 20 min), quand on lance le script, alors le rapport donne pour `test-writer` : 5 lancements, médiane 4 min, maximum 20 min.
- CA11 : Étant donné `--depuis 2026-12-01`, quand on lance le script, alors seules les entrées datées du 2026-12-01 ou après sont comptées.
- CA12 : Étant donné `scripts/mesures.sh`, quand on le lit, alors aucun tuyau ne se termine par `grep -q` ou `head` (piège `pipefail-grep-q-sigpipe`), et `scripts/lint-shell.sh` passe dessus.

## Cas limites et erreurs

- Aucun journal ou aucune ligne de mesure : le script affiche « Aucune mesure » et sort en succès.
- Ligne de mesure mal formée dans un ancien journal : le script la signale (fichier et ligne) sur la sortie d'erreur, ne la compte pas, et continue.
- `--depuis` avec une date invalide : message d'usage, code de sortie 2.
- Rubrique « Aucun » avec d'autres lignes : la CI refuse (contradiction).
- Une ligne d'incident respecte la règle des traces de contrôle (`CLAUDE.md`, « Noms exclus ») : elle ne cite jamais un nom recherché. Le contrôle des noms exclus couvre déjà les journaux.
- Temps perdu non chiffrable : `perdu : ? min (estimé)` est accepté et compté comme incident, sans durée.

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
