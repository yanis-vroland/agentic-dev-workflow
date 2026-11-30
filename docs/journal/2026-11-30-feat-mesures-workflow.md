# Journal : mesures du workflow (spec 011)

Branche `feat/mesures-workflow`.

## 2026-11-30 12:17

### Fait

- Tests de la spec 011 écrits par `test-writer`, CA1 à CA16 : `tests/mesures.sh` (nouveau : CA1, CA2, CA8 à CA15), `tests/verifier-journal.sh` (CA4 à CA7, CA16), `tests/init-script.sh` (CA3). Committés avant l'implémentation.
- Échecs vérifiés, tous pour la bonne raison : `scripts/mesures.sh` absent (code 127), rubrique absente du modèle et de `CLAUDE.md`, `verifier-journal.sh` qui accepte encore les lignes que CA4, CA5, CA6 et CA16 refusent. Les tests de la spec 004 passent encore. shellcheck au vert sur les trois fichiers.
- Vérification demandée par la spec (définition « Durée d'un subagent ») : la notification de fin d'un subagent lancé en arrière-plan porte sa durée (`duration_ms`). La rubrique durées sera donc alimentée.
- Piège appliqué : `pipefail-grep-q-sigpipe`, transmis à `test-writer` (aucun tuyau finissant par `grep -q` ou `head` dans les tests) et testé sur le script (CA12).

### Décisions

- Agent : contrôle CI ajouté à `.github/scripts/verifier-journal.sh` plutôt que dans un nouveau script, pour réutiliser son calcul des fichiers de la PR.
- Agent (`test-writer`) : format du rapport fixé par les tests (tableaux Markdown, en-têtes `Étape`, `Gravité`, `Incidents`, `Mesuré (min)`, `Estimé (min)`, section « Sans suite », médiane `3,5`).

### Corrections et limites

- Test existant modifié, signalé : le jeu `valid_journal` (spec 004, CA8) reçoit la rubrique « Incidents et durées » dans ses deux entrées complètes. Sans elle, il serait refusé par CA4. L'entrée partielle est inchangée.
- `tests/mesures.sh` n'est pas copié par `init.sh` : la spec ne le demande pas.

### Incidents et durées

- Durée : test-writer · tests de la spec 011 · 4 min (mesuré)

### Prochaine étape

- Accord de Yanis sur les tests, puis implémentation jusqu'au vert.
