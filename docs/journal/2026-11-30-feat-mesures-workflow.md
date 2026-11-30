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

- Implémentation (fait dans l'entrée suivante).

## 2026-11-30 12:28

### Fait

- Implémentation de la spec 011 après le go de Yanis : \`scripts/mesures.sh\` (agrégat), contrôle de la rubrique dans \`.github/scripts/verifier-journal.sh\` (fonction \`check_measures\`), rubrique dans \`docs/templates/journal.md\`, \`CLAUDE.md\` (« Reprise de session », cinq rubriques), renvoi dans la spec 004, copie de \`scripts/mesures.sh\` par \`init.sh\`, tests branchés en CI (\`template-ci.yml\` pour \`tests/mesures.sh\`, shellcheck de \`scripts/mesures.sh\` dans \`garde-fous.yml\`), README.
- Tous les tests au vert en local (13 fichiers), lint et shellcheck au vert. Aucun test modifié pendant l'implémentation.
- Contrôle par mutation de \`verifier-journal.sh\` : 9 protections désactivées une à une (rubrique absente, « Aucun » avec d'autres lignes, ligne invalide, « ? » mesuré, durée estimée, étape et gravité hors liste, durée 0, contrôle non appelé), chacune fait échouer de 1 à 28 tests.
- \`scripts/mesures.sh\` sur ce dépôt : 1 lancement de \`test-writer\`, 4 min.

### Décisions

- Agent : comparaisons \`awk\` en \`LC_ALL=C\` (libellés UTF-8 comparés comme octets, même résultat quelle que soit la locale de la CI).
- Agent : toute puce de la rubrique qui n'est ni un incident, ni une durée, ni « - Aucun » est refusée, y compris le « - … » du modèle laissé tel quel.
- Agent : \`tests/mesures.sh\` tourne dans la CI du template seulement (il lit la spec 004, absente des projets).

### Corrections et limites

- Testé en local avec l'\`awk\` de macOS seulement : la CI Linux (mawk ou gawk) confirmera.

### Incidents et durées

- Incident : contrôle par mutation plus long que le délai de 120 s de la commande, passé en arrière-plan · étape : tests · perdu : 1 min (estimé) · gravité : faible · suite : aucune

### Prochaine étape

- Revue de sécurité du diff (\`security-reviewer\`), puis test humain par Yanis.

## 2026-11-30 16:25

### Fait

- Revue de sécurité du diff par \`security-reviewer\` : aucun bloquant, deux points à corriger, trois suggestions.
- Corrigé, avec un test qui échouait avant la correction :
  - contrôle de la rubrique fermé en cas de panne : la sortie d'awk est lue dans une variable et son code testé, une panne d'awk refuse le journal (test : awk factice en erreur dans le \`PATH\`) ;
  - caractères de contrôle neutralisés dans les messages de refus (\`refuse\`, par \`tr\`) : un retour chariot dans un journal ne forge plus de commande de workflow GitHub \`::error\` en début de ligne des logs. Couvre aussi l'affichage des titres, qui existait avant ;
  - suggestion 4 suivie : \`scripts/mesures.sh\` neutralise les caractères de contrôle du texte des incidents, du nom de fichier et du titre avant affichage.
- Tous les tests, le lint et shellcheck au vert.

### Décisions

- Agent : suggestion 3 (rubrique vide acceptée, titre « Prochaine étape » approximatif qui lève l'obligation) non suivie ici, car elle durcit CA4 au-delà de la spec : à proposer à Yanis, dans les points d'attention de la PR.
- Agent : suggestion 5 (le job \`journal\` exécute le script de la PR, qui peut donc réécrire son propre contrôle) hors diff : signalée dans la PR, issue à ouvrir seulement avec l'accord de Yanis.

### Corrections et limites

- Première tentative de neutralisation par une plage de caractères de contrôle dans un motif bash (\`${1//[...]/?}\`) : sans effet, le test a continué d'échouer. Remplacée par \`tr\`.

### Incidents et durées

- Durée : security-reviewer · revue de sécurité de la spec 011 · 2 min (mesuré)

### Prochaine étape

- Test humain (entrée suivante).

## 2026-11-30 17:14

### Fait

- Test humain positif de Yanis, sans boucle négative : agrégat sur ce dépôt, \`--depuis\` sans mesure, \`--depuis hier\` (usage, code 2), refus par \`verifier-journal.sh\` d'une entrée complète sans rubrique.
- Pas de \`learning-curator\` : aucune boucle négative.
- Documents de référence : le template n'a ni cahier des charges, ni architecture technique, ni plan (spec 003). Rien à cocher.

### Décisions

- Yanis : test humain validé.

### Corrections et limites

- Aucune.

### Incidents et durées

- Aucun

### Prochaine étape

- PR #73 ouverte (entrée suivante).

## 2026-11-30 17:17

### Fait

- PR #73 ouverte. CI au vert sur Linux (tests des garde-fous, vérifications du template, journal, secrets) : le script fonctionne aussi avec l'awk du runner.
- Revue IA en échec deux fois (run 46459601330, puis sa relance) : l'action s'arrête en moins d'une demi-seconde, coût nul, \`is_error: true\`, sans message d'erreur de l'API dans le log.

### Décisions

- Agent : pas de troisième relance avant que Yanis vérifie le jeton de la revue IA.

### Corrections et limites

- Cause non confirmée. Hypothèse : jeton OAuth de la revue IA (\`CLAUDE_CODE_OAUTH_TOKEN\`) refusé, après la limite d'usage atteinte plus tôt dans la journée, ou expiré.

### Incidents et durées

- Incident : revue IA de la PR #73 en échec immédiat, deux fois, cause non visible dans le log · étape : revue · perdu : 10 min (estimé) · gravité : moyenne · suite : issue #63

### Prochaine étape

- Yanis vérifie le jeton de la revue IA, puis relance du job « Revue IA de la PR », réponse à la revue, merge.
