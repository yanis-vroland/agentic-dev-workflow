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
