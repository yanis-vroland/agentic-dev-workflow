#!/usr/bin/env bash
# Vérifie scripts/mesures.sh et les documents de la spec
# docs/specs/011-mesures-du-workflow.md : CA1, CA2 et CA8 à CA15. CA3 est dans
# tests/init-script.sh, CA4 à CA7 et CA16 dans tests/verifier-journal.sh.
#
# Format du rapport fixé par ce test (le script le choisit, les espaces
# d'alignement sont libres) : tableaux Markdown dont la première colonne porte
# le libellé de la ligne.
#   Étape | Incidents | Mesuré (min) | Estimé (min)
#   Gravité | Incidents | Mesuré (min) | Estimé (min)
#   Subagent | Lancements | Médiane (min) | Max (min)
# plus une section dont le titre est « Sans suite » (titre Markdown) qui liste
# les incidents sans suite, avec le fichier de journal. Une médiane
# demi-entière s'écrit « 3,5 ». Un temps nul s'écrit « 0 ».
# Sans mesure : « Aucune mesure » sur la sortie standard, code 0.
set -u -o pipefail

template="$(cd "$(dirname "$0")/.." && pwd -P)"
script="$template/scripts/mesures.sh"
fail=0

pass() { echo "OK     $1"; }
failed() {
  echo "ÉCHEC  $1${2:+ ($2)}"
  fail=1
}

if [ ! -f "$script" ]; then
  echo "ÉCHEC  $script est absent : toutes les vérifications du script vont échouer"
  fail=1
fi

if ! work=$(mktemp -d) || ! work=$(cd "$work" && pwd -P); then
  echo "Erreur : mktemp -d a échoué" >&2
  exit 1
fi
trap 'rm -rf "$work"' EXIT
neutral="$work/cwd"
mkdir "$neutral"

out=""
err=""
code=0

# run_mes <arguments...> : sortie standard dans $out, erreur dans $err
run_mes() {
  out=$(cd "$neutral" && "$script" "$@" 2>"$work/err")
  code=$?
  err=$(<"$work/err")
}

# new_dir : dossier de journaux vide
new_dir() {
  mktemp -d "$work/j.XXXXXX"
}

# entry <en-tête> <lignes...> : une entrée de journal avec la rubrique
entry() {
  local header=$1 line
  shift
  printf '## %s\n\n### Incidents et durées\n\n' "$header"
  for line in "$@"; do printf '%s\n' "$line"; done
  printf '\n'
}

# journal <dossier> <nom> <entrées...> : fichier de journal
journal() {
  local dir=$1 name=$2
  shift 2
  { printf '# Journal : test\n\n'; printf '%s\n' "$@"; } >"$dir/$name"
}

inc() { # inc <problème> <étape> <perdu> <gravité> <suite>
  printf -- '- Incident : %s · étape : %s · perdu : %s · gravité : %s · suite : %s' "$1" "$2" "$3" "$4" "$5"
}

dur() { # dur <subagent> <minutes>
  printf -- '- Durée : %s · tâche · %s min (mesuré)' "$1" "$2"
}

# cells <titre de la première colonne> <libellé de la ligne> : cellules de la
# ligne du tableau, séparées par des tabulations (vide si absente). Sans libellé :
# les cellules de la ligne d'en-tête.
cells() {
  awk -F'|' -v h="$1" -v l="${2:-}" '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    function emit(  i, r) {
      r = trim($2)
      for (i = 3; i < NF; i++) r = r "\t" trim($i)
      print r
    }
    /^\|/ {
      if (trim($2) == h) { in_table = 1; if (l == "") { emit(); exit } ; next }
      if (in_table && l != "" && trim($2) == l) { emit(); exit }
      next
    }
    { in_table = 0 }' <<<"$out"
}

# section <titre> : contenu de la section Markdown, jusqu'au titre suivant
section() {
  awk -v t="$1" '
    /^#+ / { in_s = ($0 ~ t); next }
    in_s { print }' <<<"$out"
}

expect_cells() { # expect_cells <description> <attendu (tabulations)> <titre> <libellé>
  local actual
  actual=$(cells "$3" "$4")
  if [ "$actual" = "$2" ]; then
    pass "$1"
  else
    failed "$1" "attendu « ${2//$'\t'/ | } », obtenu « ${actual//$'\t'/ | } »"
  fi
}

expect_code() { # expect_code <description> <code attendu>
  if [ "$code" -eq "$2" ]; then
    pass "$1"
  else
    failed "$1" "attendu $2, obtenu $code : $(head -n 1 <<<"$out$err")"
  fi
}

expect_in() { # expect_in <description> <texte> <fragment>
  if grep -qF -- "$3" <<<"$2"; then
    pass "$1"
  else
    failed "$1" "fragment « $3 » absent"
  fi
}

expect_not_in() {
  if grep -qF -- "$3" <<<"$2"; then
    failed "$1" "fragment « $3 » présent"
  else
    pass "$1"
  fi
}

# --- CA1 : CLAUDE.md et spec 004 ---------------------------------------------

claude="$template/CLAUDE.md"
reprise=$(awk '/^## Reprise de session/ { s = 1; next } /^## / { s = 0 } s { print }' "$claude")
expect_in "CA1 : « Reprise de session » décrit cinq rubriques" "$reprise" "cinq rubriques"
expect_in "CA1 : « Reprise de session » cite « Incidents et durées »" "$reprise" "Incidents et durées"
if grep -qE "sans qu.(on|il)[^.]*demande" <<<"$reprise"; then
  pass "CA1 : l'agent remplit la rubrique sans qu'on le lui demande"
else
  failed "CA1 : l'agent remplit la rubrique sans qu'on le lui demande" "formule « sans qu'on le (lui) demande » absente"
fi
expect_in "CA1 : « Reprise de session » définit l'incident (friction)" "$reprise" "friction"
expect_in "CA1 : « Reprise de session » renvoie vers la spec 011" "$reprise" "011-mesures-du-workflow"

spec004=$(<"$template/docs/specs/004-reprise-de-session.md")
renvoi=$(grep -E "011-mesures-du-workflow|spec 011" <<<"$spec004" || true)
if [ -n "$renvoi" ] && grep -qiF "cinquième" <<<"$renvoi"; then
  pass "CA1 : la spec 004 renvoie vers la spec 011 pour la cinquième rubrique (même ligne)"
else
  failed "CA1 : la spec 004 renvoie vers la spec 011 pour la cinquième rubrique (même ligne)" "aucune ligne ne cite la spec 011 et « cinquième »"
fi

# --- CA2 : modèle de journal -------------------------------------------------

model="$template/docs/templates/journal.md"
model_text=$(<"$model")
l_corr=$(grep -n -m 1 '^### Corrections et limites' "$model" | cut -d: -f1)
l_inc=$(grep -n -m 1 '^### Incidents et durées' "$model" | cut -d: -f1)
l_next=$(grep -n -m 1 '^### Prochaine étape' "$model" | cut -d: -f1)
if [ -n "$l_inc" ] && [ -n "$l_corr" ] && [ -n "$l_next" ] && [ "$l_corr" -lt "$l_inc" ] && [ "$l_inc" -lt "$l_next" ]; then
  pass "CA2 : rubrique « Incidents et durées » entre « Corrections et limites » et « Prochaine étape »"
else
  failed "CA2 : rubrique « Incidents et durées » entre « Corrections et limites » et « Prochaine étape »" "lignes ${l_corr:-?}, ${l_inc:-?}, ${l_next:-?}"
fi
for fragment in "- Incident :" "- Durée :" "- Aucun" "étape :" "perdu :" "gravité :" "suite :" "(mesuré" "estimé" " · "; do
  expect_in "CA2 : le modèle contient « $fragment » (format des lignes)" "$model_text" "$fragment"
done
if grep -qE "cadrage.*spec.*maquette.*tests.*implémentation.*revue.*test humain.*PR.*CI.*session.*autre" "$model"; then
  pass "CA2 : le modèle liste les onze étapes sur une même ligne"
else
  failed "CA2 : le modèle liste les onze étapes sur une même ligne" "cadrage, spec, maquette, tests, implémentation, revue, test humain, PR, CI, session, autre"
fi

# --- CA8 : agrégat par étape et par gravité ----------------------------------
# Étape  : spec 3 incidents (mesuré 7, estimé 10) ; tests 2 (7, 0) ; CI 2 (3, 4)
# Gravité: faible 3 (8, 0) ; moyenne 2 (2, 10) ; haute 2 (7, 4)
# Sommes interdites : spec 17, faible 8 avec estimé nul, moyenne 12, haute 11.

d8=$(new_dir)
journal "$d8" 2026-11-01-feat-un.md \
  "$(entry '2026-11-01 09:00' \
    "$(inc 'incident-A' spec '5 min (mesuré)' faible 'PR #1')" \
    "$(inc 'incident-B' spec '10 min (estimé)' moyenne aucune)")"
journal "$d8" 2026-11-02-feat-deux.md \
  "$(entry '2026-11-02 09:00' \
    "$(inc 'incident-C' tests '7 min (mesuré)' haute 'issue #2')" \
    "$(inc 'incident-D' tests '? min (estimé)' faible aucune)")" \
  "$(entry '2026-11-02 14:00' \
    "$(inc 'incident-E' CI '3 min (mesuré)' faible 'PR #3')")"
journal "$d8" 2026-11-03-feat-trois.md \
  "$(entry '2026-11-03 09:00' \
    "$(inc 'incident-F' spec '2 min (mesuré)' moyenne 'docs/learnings/un-piege.md')" \
    "$(inc 'incident-G' CI '4 min (estimé)' haute 'PR #4')" \
    "$(dur test-writer 6)")"
run_mes "$d8"
expect_code "CA8 : code de sortie 0" 0

T=$'\t'
head_step=$(cells "Étape")
expect_in "CA8 : en-têtes du tableau par étape" "$head_step" "Étape${T}Incidents${T}Mesuré (min)${T}Estimé (min)"
head_grav=$(cells "Gravité")
expect_in "CA8 : en-têtes du tableau par gravité" "$head_grav" "Gravité${T}Incidents${T}Mesuré (min)${T}Estimé (min)"
expect_cells "CA8 : étape spec : 3 incidents, mesuré 7, estimé 10 (pas de somme)" "spec${T}3${T}7${T}10" "Étape" spec
expect_cells "CA8 : étape tests : 2 incidents, mesuré 7, estimé 0 (le « ? » compte sans durée)" "tests${T}2${T}7${T}0" "Étape" tests
expect_cells "CA8 : étape CI : 2 incidents, mesuré 3, estimé 4" "CI${T}2${T}3${T}4" "Étape" CI
expect_cells "CA8 : gravité faible : 3 incidents, mesuré 8, estimé 0" "faible${T}3${T}8${T}0" "Gravité" faible
expect_cells "CA8 : gravité moyenne : 2 incidents, mesuré 2, estimé 10 (pas de somme)" "moyenne${T}2${T}2${T}10" "Gravité" moyenne
expect_cells "CA8 : gravité haute : 2 incidents, mesuré 7, estimé 4" "haute${T}2${T}7${T}4" "Gravité" haute
for sum in 17 12 11; do
  if [ -z "$(cells Étape spec)" ]; then
    failed "CA8 : aucune somme mesuré + estimé ($sum) dans le rapport" "rapport vide ou tableau absent"
  elif grep -qE "(^|[|[:space:]])$sum([|[:space:]]|$)" <<<"$out"; then
    failed "CA8 : aucune somme mesuré + estimé ($sum) dans le rapport"
  else
    pass "CA8 : aucune somme mesuré + estimé ($sum) dans le rapport"
  fi
done

# --- CA9 : incidents sans suite ----------------------------------------------

sans_suite=$(section "Sans suite")
expect_in "CA9 : « Sans suite » liste incident-B" "$sans_suite" "incident-B"
expect_in "CA9 : « Sans suite » liste incident-D" "$sans_suite" "incident-D"
expect_in "CA9 : « Sans suite » cite le journal d'incident-B" "$sans_suite" "2026-11-01-feat-un.md"
expect_in "CA9 : « Sans suite » cite le journal d'incident-D" "$sans_suite" "2026-11-02-feat-deux.md"
if [ -z "$sans_suite" ]; then
  failed "CA9 : la section « Sans suite » existe et n'est pas vide"
else
  pass "CA9 : la section « Sans suite » existe et n'est pas vide"
fi
for other in incident-A incident-C incident-E incident-F incident-G; do
  expect_not_in "CA9 : « Sans suite » ne liste pas $other (suite renseignée)" "$sans_suite" "$other"
done

# --- CA10 : durées par subagent ----------------------------------------------

d10=$(new_dir)
journal "$d10" 2026-11-01-feat-un.md \
  "$(entry '2026-11-01 09:00' "$(dur test-writer 2)" "$(dur test-writer 3)")" \
  "$(entry '2026-11-01 15:00' "$(dur test-writer 4)")"
journal "$d10" 2026-11-02-feat-deux.md \
  "$(entry '2026-11-02 09:00' "$(dur test-writer 5)" "$(dur test-writer 20)" "$(dur code-reviewer 9)")"
run_mes "$d10"
expect_code "CA10 : code de sortie 0" 0
head_dur=$(cells "Subagent")
expect_in "CA10 : en-têtes du tableau des durées" "$head_dur" "Subagent${T}Lancements${T}Médiane (min)${T}Max (min)"
expect_cells "CA10 : test-writer : 5 lancements, médiane 4, max 20" "test-writer${T}5${T}4${T}20" "Subagent" test-writer
expect_cells "CA10 : code-reviewer : 1 lancement, médiane 9, max 9" "code-reviewer${T}1${T}9${T}9" "Subagent" code-reviewer

journal "$d10" 2026-11-03-feat-trois.md "$(entry '2026-11-03 09:00' "$(dur test-writer 1)")"
run_mes "$d10"
expect_cells "CA10 : avec 1 min en plus : 6 lancements, médiane 3,5, max 20" "test-writer${T}6${T}3,5${T}20" "Subagent" test-writer

# --- CA11 : --depuis, date lue dans l'en-tête de l'entrée --------------------
# Journal créé le 2026-11-28 (nom du fichier) avec des entrées des 11-28, 12-01
# (borne incluse) et 12-02 : seules les deux dernières sont comptées.

d11=$(new_dir)
journal "$d11" 2026-11-28-feat-long.md \
  "$(entry '2026-11-28 10:00' "$(inc 'avant' spec '100 min (mesuré)' faible aucune)" "$(dur test-writer 50)")" \
  "$(entry '2026-12-01 09:00' "$(inc 'borne' spec '1 min (mesuré)' faible aucune)")" \
  "$(entry '2026-12-02 10:00' "$(inc 'apres' spec '4 min (mesuré)' faible aucune)" "$(dur test-writer 7)")"
run_mes --depuis 2026-12-01 "$d11"
expect_code "CA11 : --depuis valide, code 0" 0
expect_cells "CA11 : entrées du 2026-12-01 et du 2026-12-02 seules comptées (2 incidents, 5 min)" "spec${T}2${T}5${T}0" "Étape" spec
expect_cells "CA11 : durées filtrées de même (1 lancement)" "test-writer${T}1${T}7${T}7" "Subagent" test-writer
run_mes "$d11"
expect_cells "CA11 : sans --depuis, toutes les entrées (3 incidents, 105 min)" "spec${T}3${T}105${T}0" "Étape" spec

# La borne est incluse : avec --depuis 2026-12-02, l'entrée du 12-01 est exclue
run_mes --depuis 2026-12-02 "$d11"
expect_cells "CA11 : --depuis 2026-12-02 : l'entrée du 12-01 est exclue (1 incident, 4 min)" "spec${T}1${T}4${T}0" "Étape" spec

# --- CA12 : aucun tuyau ne se termine par grep -q ou head ---------------------

if [ -f "$script" ]; then
  # Rejoint les lignes continuées par « | » ou « \ » pour voir chaque tuyau en entier
  joined=$(awk '{ line = $0; while (line ~ /(\||\\)[ \t]*$/ && (getline nxt) > 0) { sub(/\\[ \t]*$/, "", line); line = line " " nxt } print line }' "$script")
  bad=$(grep -E '\|[[:space:]]*(grep[^|]*[[:space:]]-[a-zA-Z]*q|head)([[:space:]]|$)' <<<"$joined" || true)
  if [ -z "$bad" ]; then
    pass "CA12 : aucun tuyau de scripts/mesures.sh ne se termine par grep -q ou head"
  else
    failed "CA12 : aucun tuyau de scripts/mesures.sh ne se termine par grep -q ou head" "$(head -n 1 <<<"$bad")"
  fi
  lint_out=$(cd "$template" && scripts/lint-shell.sh scripts/mesures.sh 2>&1)
  lint_code=$?
  if [ "$lint_code" -eq 0 ]; then
    pass "CA12 : scripts/lint-shell.sh passe sur scripts/mesures.sh"
  else
    failed "CA12 : scripts/lint-shell.sh passe sur scripts/mesures.sh" "code $lint_code : $(head -n 1 <<<"$lint_out")"
  fi
else
  failed "CA12 : aucun tuyau de scripts/mesures.sh ne se termine par grep -q ou head" "scripts/mesures.sh absent"
  failed "CA12 : scripts/lint-shell.sh passe sur scripts/mesures.sh" "scripts/mesures.sh absent"
fi

# --- CA13 : aucune mesure ----------------------------------------------------

d13=$(new_dir)
run_mes "$d13"
expect_code "CA13 : dossier sans journal, code 0" 0
expect_in "CA13 : dossier sans journal, « Aucune mesure »" "$out" "Aucune mesure"

journal "$d13" 2026-11-01-feat-vide.md \
  "$(printf '## 2026-11-01 09:00\n\n### Fait\n\n- rien\n')" \
  "$(entry '2026-11-01 15:00' '- Aucun')"
run_mes "$d13"
expect_code "CA13 : journaux sans ligne de mesure, code 0" 0
expect_in "CA13 : journaux sans ligne de mesure, « Aucune mesure »" "$out" "Aucune mesure"

# --- CA14 : ligne mal formée dans un ancien journal --------------------------

d14=$(new_dir)
journal "$d14" 2026-10-01-feat-ancien.md \
  "$(entry '2026-10-01 09:00' \
    "$(inc 'bonne-1' spec '5 min (mesuré)' faible aucune)" \
    '- Incident : mal-formee · étape : spec · perdu : 99 min (mesuré) · gravité : faible')" \
  "$(entry '2026-10-02 09:00' "$(inc 'bonne-2' spec '2 min (mesuré)' faible aucune)")"
bad_line=$(grep -nF 'mal-formee' "$d14/2026-10-01-feat-ancien.md" | cut -d: -f1)
run_mes "$d14"
expect_code "CA14 : ligne mal formée, code 0" 0
expect_in "CA14 : l'erreur cite le fichier" "$err" "2026-10-01-feat-ancien.md"
if grep -qE "(:|ligne )$bad_line([^0-9]|$)" <<<"$err"; then
  pass "CA14 : l'erreur cite le numéro de ligne ($bad_line)"
else
  failed "CA14 : l'erreur cite le numéro de ligne ($bad_line)" "stderr : $err"
fi
expect_cells "CA14 : la ligne mal formée n'est pas comptée, les autres le sont (2 incidents, 7 min)" "spec${T}2${T}7${T}0" "Étape" spec
expect_not_in "CA14 : l'erreur n'est pas sur la sortie standard" "$out" "mal-formee"

# --- CA15 : --depuis invalide ------------------------------------------------

for value in 2026-13-45 hier 2026-02-30; do
  run_mes --depuis "$value" "$d14"
  expect_code "CA15 : --depuis $value, code 2" 2
  if grep -qi "usage" <<<"$out$err"; then
    pass "CA15 : --depuis $value, usage affiché"
  else
    failed "CA15 : --depuis $value, usage affiché" "ni « usage » sur la sortie ni sur l'erreur"
  fi
done

# --- Revue de sécurité : séquences de terminal neutralisées ----------------

dsec=$(new_dir)
journal "$dsec" 2026-11-01-feat-esc.md \
  "$(entry '2026-11-01 09:00' "$(inc "$(printf 'piege\033]52;c;eA==\a')" spec '2 min (mesuré)' faible aucune)")"
run_mes "$dsec"
expect_code "Sécurité : incident avec séquence d'échappement, code 0" 0
if [[ $out == *$'\033'* || $out == *$'\a'* ]]; then
  failed "Sécurité : aucune séquence de terminal dans le rapport" "caractère de contrôle présent"
else
  pass "Sécurité : aucune séquence de terminal dans le rapport"
fi

# --- Revue IA de la PR #73 -------------------------------------------------

# Un sous-titre « #### » dans la rubrique ne la ferme pas
dsub=$(new_dir)
journal "$dsub" 2026-11-02-feat-sous-titre.md \
  "$(entry '2026-11-02 09:00' '#### Détail' "$(inc 'apres-sous-titre' spec '3 min (mesuré)' faible 'PR #1')")"
run_mes "$dsub"
expect_cells "Revue IA : incident après un sous-titre « #### » compté" "spec${T}1${T}3${T}0" "Étape" spec

# L'en-tête d'un fichier ne déborde pas sur le fichier suivant
dhdr=$(new_dir)
journal "$dhdr" 2026-11-03-a.md "$(entry '2026-11-03 09:00' '- Aucun')"
printf '# Journal : test\n\n### Incidents et durées\n\n%s\n' \
  "$(inc 'sans-entete' spec '1 min (estimé)' faible aucune)" >"$dhdr/2026-11-04-b.md"
run_mes "$dhdr"
expect_not_in "Revue IA : en-tête du fichier précédent non repris" "$(section 'Sans suite')" "2026-11-03 09:00"

# Le nom de fichier est neutralisé aussi sur la sortie d'erreur
desc=$(new_dir)
journal "$desc" "$(printf '2026-11-05-x\033]0;t\a.md')" \
  "$(entry '2026-11-05 09:00' '- Incident : mal formee')"
run_mes "$desc"
if [[ $err == *$'\033'* || $err == *$'\a'* ]]; then
  failed "Revue IA : aucune séquence de terminal sur la sortie d'erreur" "caractère de contrôle présent"
else
  pass "Revue IA : aucune séquence de terminal sur la sortie d'erreur"
fi

exit $fail
