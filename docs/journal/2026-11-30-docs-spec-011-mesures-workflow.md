# Journal : spec 011, mesures du workflow

Branche `docs/spec-011-mesures-workflow`.

## 2026-11-30 11:58

### Fait

- Spec 011 rédigée (skill `spec`) à partir de l'issue #64 : rubrique « Incidents et durées » dans le journal de branche, contrôle en CI des entrées ajoutées, script d'agrégat `scripts/mesures.sh` copié dans le socle. 12 critères d'acceptation.
- Issues #64 à #71 (ce dépôt) et #42, #43 (FieldOps) ouvertes, une par piste tirée d'un projet antérieur. Aucun label.
- README : spec 011 ajoutée au tableau des specs et à la liste des fichiers propres au template.
- Piège relu : `docs/learnings/pipefail-grep-q-sigpipe.md`, repris en CA12.

### Décisions

- Yanis : registre dans une rubrique du journal de branche (pas de fichier unique, source de conflits), toute friction comptée sans seuil, temps perdu marqué « mesuré » ou « estimé », registre dans le socle d'`init.sh`.
- Yanis : spec validée, ligne « Design » sans objet.

### Corrections et limites

- Le template n'a ni cahier des charges ni plan (spec 003) : aucune mise à jour de ce côté.
- Deux questions ouvertes non tranchées : temps total d'une PR, attente de l'humain.

### Prochaine étape

- Merge de la PR par Yanis, puis `/implement` de la spec 011.

## 2026-11-30 12:06

### Fait

- Revue IA de la PR #72 traitée : CA4 restreint aux entrées complètes (avec « Prochaine étape »), CA8 étendu à la gravité, cas limites testables repris en CA13 à CA16, format de `<n>` précisé (minutes entières, `?` seulement avec « estimé »), médiane d'un nombre pair, date d'une ligne lue dans l'en-tête de l'entrée, CA1 exige un renvoi depuis la spec 004, README cite #72.
- Contrôle des noms exclus lancé en local par Yanis sur `origin/main..HEAD` : 0 occurrence.

### Décisions

- Yanis : création d'une issue par piste (#64 à #71, FieldOps #42 et #43), demandée dans la conversation du 2026-11-30.
- Yanis, sur les précisions de la revue IA : rubrique exigée dans une entrée complète seulement, médiane paire par moyenne des deux valeurs centrales, date lue dans l'en-tête de l'entrée. Durées en minutes entières, et non en décimal comme proposé par l'agent : arrondi à la minute supérieure (choix de l'agent, pour ne jamais écrire 0).

### Corrections et limites

- La durée renvoyée par l'outil pour un subagent en arrière-plan n'est pas vérifiée : `/implement` la vérifie en premier sur un lancement réel.
- La ligne de renvoi dans la spec 004 sera ajoutée par la PR d'implémentation (CA1), pas ici.

### Prochaine étape

- Merge de la PR #72 par Yanis, puis `/implement` de la spec 011.
