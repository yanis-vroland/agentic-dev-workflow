#!/usr/bin/env bash
# Vérifie .github/scripts/verifier-journal.sh <base> <head> selon la spec
# docs/specs/004-reprise-de-session.md (CA8 à CA16, dont CA9 bis) et la rubrique
# « Incidents et durées » de docs/specs/011-mesures-du-workflow.md (CA4 à CA7 et CA16,
# préfixés « Spec 011 »), sur des dépôts temporaires.
# Le script est lancé depuis la racine du dépôt, avec base = main et head = la
# branche de la PR. Codes : 0 accepté, 1 refusé, 2 usage invalide.
set -u

template="$(cd "$(dirname "$0")/.." && pwd -P)"
script="$template/.github/scripts/verifier-journal.sh"
fail=0

if [ ! -f "$script" ]; then
  echo "ÉCHEC  $script est absent : toutes les vérifications vont échouer"
  fail=1
fi

# Chemin canonique : sous macOS, /var est un lien vers /private/var
# Un échec de mktemp arrête le test : sinon « cd "" » laisserait $work sur le
# dossier courant, que le trap effacerait.
if ! work=$(mktemp -d) || ! work=$(cd "$work" && pwd -P); then
  echo "Erreur : mktemp -d a échoué" >&2
  exit 1
fi
trap 'rm -rf "$work"' EXIT

# Isole les tests de la configuration Git de l'utilisateur et de l'appelant
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
cat >"$work/gitconfig" <<'EOF'
[user]
	name = Test
	email = test@example.com
[init]
	defaultBranch = main
[commit]
	gpgsign = false
EOF
export GIT_CONFIG_GLOBAL="$work/gitconfig"
export GIT_CONFIG_NOSYSTEM=1

# --- Outils de vérification -------------------------------------------------

output=""
code=0

pass() {
  echo "OK     $1"
}

failed() {
  echo "ÉCHEC  $1${2:+ ($2)}"
  fail=1
}

# Lance le script depuis la racine du dépôt
run_script() {
  local repo=$1
  shift
  output=$(cd "$repo" && "$script" "$@" 2>&1)
  code=$?
}

# verify <code attendu> <description> <fragment ou vide> : vérifie le dernier lancement
verify() {
  local expected=$1 description=$2 fragment=$3
  if [ "$code" -ne "$expected" ]; then
    failed "$description" "attendu $expected, obtenu $code : $(head -n 1 <<<"$output")"
  elif [ -n "$fragment" ] && ! grep -qiF -- "$fragment" <<<"$output"; then
    failed "$description" "fragment « $fragment » absent de la sortie : $(head -n 1 <<<"$output")"
  else
    pass "$description"
  fi
}

# write_file <dépôt> <chemin> <contenu>
write_file() {
  mkdir -p "$(dirname "$1/$2")"
  printf '%s\n' "$3" >"$1/$2"
}

commit_all() {
  git -C "$1" add -A
  git -C "$1" commit -q -m "$2"
}

# Journal déjà mergé sur main
base_journal='# Journal : feat/ancienne

## 2026-10-01 09:00

- Fait : mise en place'

# Nouveau dépôt : main avec un README, puis un journal déjà mergé dans un
# second commit ; affiche son chemin. Le journal n'est pas dans le commit
# racine : sa suppression reste refusée (CA9), contrairement au CA9 bis.
new_repo() {
  local r
  r=$(mktemp -d "$work/repo.XXXXXX")
  git init -q -b main "$r"
  write_file "$r" README.md "Projet de test"
  commit_all "$r" "chore: initialisation"
  write_file "$r" docs/journal/2026-10-01-feat-ancienne.md "$base_journal"
  commit_all "$r" "docs: journal de feat/ancienne"
  echo "$r"
}

# Dépôt créé par « Use this template » : le commit racine est la copie du
# template, journaux compris ; affiche son chemin
template_repo() {
  local r
  r=$(mktemp -d "$work/repo.XXXXXX")
  git init -q -b main "$r"
  write_file "$r" README.md "Copie du template"
  write_file "$r" docs/journal/2026-10-01-feat-ancienne.md "$base_journal"
  write_file "$r" docs/journal/2026-09-01-historique.md '# Journal de bord

## 2026-09-01 : mise en place'
  commit_all "$r" "Initial commit"
  echo "$r"
}

# Ajoute docs/journal.md (ancien format) sur main
add_old_journal() {
  write_file "$1" docs/journal.md '# Journal de bord

## 2026-01-01 : première entrée

- Une note.'
  commit_all "$1" "docs: ancien journal"
}

# case_add <code attendu> <description> <fragment> <chemin> <contenu>
# PR qui ajoute un seul fichier sur la branche feat/pr depuis main
case_add() {
  local expected=$1 description=$2 fragment=$3 path=$4 content=$5 r
  r=$(new_repo)
  git -C "$r" checkout -q -b feat/pr
  write_file "$r" "$path" "$content"
  commit_all "$r" "docs: journal de la PR"
  run_script "$r" main feat/pr
  verify "$expected" "$description" "$fragment"
}

# Fichier de journal conforme : plusieurs entrées, rubriques en niveau 3
valid_journal='# Journal : feat/pr

## 2026-10-08 09:15

### Fait

- Spec rédigée.

### Décisions

- rien

### Corrections et limites

- rien

### Incidents et durées

- Aucun

### Prochaine étape

- Écrire les tests.

## 2026-10-08 17:40

### Fait

- Tests écrits.

## 2026-10-09 08:05

### Incidents et durées

- Aucun

### Prochaine étape

- Implémenter.'

# --- CA8 : fichier conforme --------------------------------------------------

case_add 0 "CA8 : fichier de journal conforme accepté" "" \
  docs/journal/2026-10-08-feat-pr.md "$valid_journal"

# --- CA9 : fichier présent dans la base modifié, supprimé ou renommé ---------

r=$(new_repo)
git -C "$r" checkout -q -b feat/pr
printf '\n## 2026-10-09 10:00\n\n- Fait : ajout tardif\n' \
  >>"$r/docs/journal/2026-10-01-feat-ancienne.md"
commit_all "$r" "docs: modification d'un journal mergé"
run_script "$r" main feat/pr
verify 1 "CA9 : journal de la base modifié refusé, fichier cité" "2026-10-01-feat-ancienne.md"

r=$(new_repo)
git -C "$r" checkout -q -b feat/pr
git -C "$r" rm -q docs/journal/2026-10-01-feat-ancienne.md
commit_all "$r" "docs: suppression d'un journal mergé"
run_script "$r" main feat/pr
verify 1 "CA9 : journal de la base supprimé refusé, fichier cité" "2026-10-01-feat-ancienne.md"

r=$(new_repo)
git -C "$r" checkout -q -b feat/pr
git -C "$r" mv docs/journal/2026-10-01-feat-ancienne.md docs/journal/2026-10-01-feat-renomme.md
commit_all "$r" "docs: renommage d'un journal mergé"
run_script "$r" main feat/pr
# L'ancien ou le nouveau nom peut être cité : les deux commencent ainsi
verify 1 "CA9 : journal de la base renommé refusé, fichier cité" "2026-10-01-feat-"

# --- CA9 bis : journaux du commit racine (dépôt créé par « Use this template »)

r=$(template_repo)
git -C "$r" checkout -q -b chore/init
git -C "$r" rm -q 'docs/journal/*.md'
write_file "$r" docs/journal/.gitkeep ""
commit_all "$r" "chore: journal du template vidé"
run_script "$r" main chore/init
verify 0 "CA9 bis : journaux du commit racine supprimés acceptés" ""

r=$(template_repo)
git -C "$r" checkout -q -b chore/init
git -C "$r" rm -q 'docs/journal/*.md'
write_file "$r" docs/journal/2026-10-19-chore-init.md '# Journal : chore/init

## 2026-10-19 17:00

- Fait : nettoyage du template'
commit_all "$r" "chore: journal du template remplacé par celui de la branche"
run_script "$r" main chore/init
verify 0 "CA9 bis : suppression des journaux du commit racine et ajout du journal de la branche acceptés" ""

r=$(template_repo)
git -C "$r" checkout -q -b chore/init
printf '\n## 2026-10-19 10:00\n\n- Fait : ajout tardif\n' \
  >>"$r/docs/journal/2026-10-01-feat-ancienne.md"
commit_all "$r" "docs: modification d'un journal du commit racine"
run_script "$r" main chore/init
verify 1 "CA9 bis : journal du commit racine modifié refusé, fichier cité" "2026-10-01-feat-ancienne.md"

r=$(template_repo)
git -C "$r" checkout -q -b chore/init
git -C "$r" mv docs/journal/2026-10-01-feat-ancienne.md docs/journal/2026-10-01-feat-renomme.md
commit_all "$r" "docs: renommage d'un journal du commit racine"
run_script "$r" main chore/init
verify 1 "CA9 bis : journal du commit racine renommé refusé, fichier cité" "2026-10-01-feat-"

# Un journal ajouté après le commit racine reste protégé, même à côté des
# journaux du template supprimés dans la même PR
r=$(template_repo)
write_file "$r" docs/journal/2026-10-19-chore-init.md '# Journal : chore/init

## 2026-10-19 17:00

- Fait : nettoyage du template'
commit_all "$r" "docs: journal du projet mergé"
git -C "$r" checkout -q -b chore/menage
git -C "$r" rm -q 'docs/journal/*.md'
commit_all "$r" "chore: suppression de tous les journaux"
run_script "$r" main chore/menage
verify 1 "CA9 bis : journal ajouté après le commit racine supprimé refusé, fichier cité" "2026-10-19-chore-init.md"
if grep -qF "2026-10-01-feat-ancienne.md" <<<"$output"; then
  failed "CA9 bis : journal du commit racine non cité parmi les refus" "$(grep -F "2026-10-01-feat-ancienne.md" <<<"$output" | head -n 1)"
else
  pass "CA9 bis : journal du commit racine non cité parmi les refus"
fi

# --- CA10 : nom de fichier invalide (format ou date) -------------------------

entry='# Journal

## 2026-10-09 10:00

- Fait : quelque chose'

case_add 1 "CA10 : nom avec majuscules refusé, fichier cité" "2026-10-09-Feat-Majuscules.md" \
  docs/journal/2026-10-09-Feat-Majuscules.md "$entry"
case_add 1 "CA10 : nom sans date refusé, fichier cité" "feat-sans-date.md" \
  docs/journal/feat-sans-date.md "$entry"
case_add 1 "CA10 : fichier dans un sous-dossier refusé, chemin cité" "sous-dossier" \
  docs/journal/sous-dossier/2026-10-09-feat-x.md "$entry"
case_add 1 "CA10 : slug avec un tiret bas refusé, fichier cité" "2026-10-09-feat_x.md" \
  docs/journal/2026-10-09-feat_x.md "$entry"
case_add 1 "CA10 : extension autre que .md refusée, fichier cité" "2026-10-09-feat-x.txt" \
  docs/journal/2026-10-09-feat-x.txt "$entry"
case_add 1 "CA10 : date de nom invalide (2026-02-30) refusée, fichier cité" "2026-02-30-feat-x.md" \
  docs/journal/2026-02-30-feat-x.md "$entry"
case_add 1 "CA10 : date de nom invalide (2026-13-01) refusée, fichier cité" "2026-13-01-feat-x.md" \
  docs/journal/2026-13-01-feat-x.md "$entry"

# --- CA11 : titre d'entrée invalide (format ou date) -------------------------
# La date du nom diffère de celle du titre fautif, pour que le fragment cherché
# ne puisse venir que du titre cité.

case_add 1 "CA11 : titre sans heure refusé, titre cité" "2026-10-09" \
  docs/journal/2026-10-08-feat-titre.md '# Journal

## 2026-10-08 10:00

- Fait : entrée valide

## 2026-10-09

- Fait : titre sans heure'
case_add 1 "CA11 : heure invalide (25:00) refusée, titre cité" "25:00" \
  docs/journal/2026-10-08-feat-titre.md '# Journal

## 2026-10-08 10:00

- Fait : entrée valide

## 2026-10-09 25:00

- Fait : heure invalide'
case_add 1 "CA11 : date de titre invalide (2026-02-30) refusée, titre cité" "2026-02-30" \
  docs/journal/2026-02-01-feat-titre.md '# Journal

## 2026-02-01 10:00

- Fait : entrée valide

## 2026-02-30 10:00

- Fait : date invalide'
case_add 1 "CA11 : titre sans date (## Notes) refusé, titre cité" "Notes" \
  docs/journal/2026-10-08-feat-titre.md '# Journal

## 2026-10-08 10:00

- Fait : entrée valide

## Notes

- Un titre libre'

# --- CA12 : ordre chronologique et date du nom --------------------------------

case_add 1 "CA12 : entrées non chronologiques refusées, fichier cité" "2026-10-09-feat-ordre.md" \
  docs/journal/2026-10-09-feat-ordre.md '# Journal

## 2026-10-09 14:00

- Fait : après-midi

## 2026-10-09 09:00

- Fait : matin, écrit après'
case_add 1 "CA12 : entrée antérieure à la date du nom refusée, fichier cité" "2026-10-09-feat-avant.md" \
  docs/journal/2026-10-09-feat-avant.md '# Journal

## 2026-10-08 23:59

- Fait : la veille de la création'
case_add 0 "CA12 : deux entrées à la même minute acceptées" "" \
  docs/journal/2026-10-09-feat-meme-minute.md '# Journal

## 2026-10-09 10:00

- Fait : première

## 2026-10-09 10:00

- Fait : seconde'

# --- CA13 : docs/journal.md recréé ou modifié --------------------------------

r=$(new_repo)
git -C "$r" checkout -q -b feat/pr
write_file "$r" docs/journal.md '# Journal de bord

## 2026-10-09 : recréé'
commit_all "$r" "docs: recréation de l'ancien journal"
run_script "$r" main feat/pr
verify 1 "CA13 : docs/journal.md recréé refusé, fichier cité" "journal.md"

r=$(new_repo)
add_old_journal "$r"
git -C "$r" checkout -q -b feat/pr
printf '\n## 2026-10-09 : ajout\n' >>"$r/docs/journal.md"
commit_all "$r" "docs: modification de l'ancien journal"
run_script "$r" main feat/pr
verify 1 "CA13 : docs/journal.md modifié refusé, fichier cité" "journal.md"

# --- CA14 : PR sans journal, suppression de docs/journal.md, .gitkeep ---------

r=$(new_repo)
git -C "$r" checkout -q -b feat/pr
write_file "$r" src/app.txt "code"
commit_all "$r" "feat: code sans journal"
run_script "$r" main feat/pr
verify 0 "CA14 : PR qui ne touche pas docs/journal/ acceptée" ""

r=$(new_repo)
add_old_journal "$r"
git -C "$r" checkout -q -b feat/pr
git -C "$r" rm -q docs/journal.md
commit_all "$r" "docs: suppression de l'ancien journal"
run_script "$r" main feat/pr
verify 0 "CA14 : docs/journal.md supprimé accepté" ""

r=$(new_repo)
add_old_journal "$r"
git -C "$r" checkout -q -b feat/pr
git -C "$r" mv docs/journal.md docs/journal/2026-01-01-historique.md
commit_all "$r" "docs: migration de l'ancien journal"
run_script "$r" main feat/pr
verify 0 "CA14/CA15 : migration par git mv vers 2026-01-01-historique.md acceptée" ""

case_add 0 "CA14 : docs/journal/.gitkeep ajouté accepté" "" docs/journal/.gitkeep ""

# --- CA15 : historique à l'ancien format --------------------------------------

case_add 0 "CA15 : 2026-10-07-historique.md avec titres à l'ancien format accepté" "" \
  docs/journal/2026-10-07-historique.md '# Journal de bord

## 2026-10-07 : mise en place

- Une note.

## 2026-10-08 : suite

- Une autre note.'
case_add 1 "CA15 : historique au nom invalide (2026-13-01) refusé, fichier cité" "2026-13-01-historique.md" \
  docs/journal/2026-13-01-historique.md '# Journal de bord

## 2026-10-07 : mise en place'

# --- CA16 : deux branches parallèles, fusionnées l'une après l'autre ---------

r=$(new_repo)
git -C "$r" checkout -q -b feat/un
write_file "$r" docs/journal/2026-10-09-feat-un.md '# Journal : feat/un

## 2026-10-09 10:00

- Fait : branche un'
commit_all "$r" "docs: journal de feat/un"
git -C "$r" checkout -q main
git -C "$r" checkout -q -b feat/deux
write_file "$r" docs/journal/2026-10-09-feat-deux.md '# Journal : feat/deux

## 2026-10-09 11:00

- Fait : branche deux'
commit_all "$r" "docs: journal de feat/deux"
git -C "$r" checkout -q main

git -C "$r" merge -q --no-ff -m "Merge feat/un" feat/un >/dev/null 2>&1
code=$?
verify 0 "CA16 : merge de la première branche sans conflit" ""

run_script "$r" main feat/deux
verify 0 "CA16 : script accepté pour la seconde branche, base = main après le premier merge" ""

git -C "$r" merge -q --no-ff -m "Merge feat/deux" feat/deux >/dev/null 2>&1
code=$?
verify 0 "CA16 : merge de la seconde branche sans conflit" ""

# --- Spec 011 : rubrique « Incidents et durées » (CA4 à CA7, CA16) -----------
# Le fichier de la PR est toujours docs/journal/2026-10-09-feat-mesures.md et
# son entrée « ## 2026-10-09 10:00 ».

mfile=docs/journal/2026-10-09-feat-mesures.md
mname=2026-10-09-feat-mesures.md
mheader="2026-10-09 10:00"

# complete_entry <lignes de la rubrique> : entrée complète (avec « Prochaine étape »)
complete_entry() {
  printf '# Journal : feat/mesures\n\n## %s\n\n### Fait\n\n- x\n\n### Corrections et limites\n\n- rien\n\n### Incidents et durées\n\n%s\n\n### Prochaine étape\n\n- y\n' \
    "$mheader" "$1"
}

# has_fragment <description> <fragment> : le dernier refus contient le fragment
has_fragment() {
  if grep -qiF -- "$2" <<<"$output"; then
    pass "$1"
  else
    failed "$1" "fragment « $2 » absent de la sortie : $(head -n 1 <<<"$output")"
  fi
}

# has_line_ref <description> <texte de la ligne> <numéro> : la sortie cite la
# ligne par son texte ou par son numéro (décision d'implémentation libre)
has_line_ref() {
  if grep -qF -- "$2" <<<"$output" || grep -qE -- "(:|ligne )$3([^0-9]|$)" <<<"$output"; then
    pass "$1"
  else
    failed "$1" "ni le texte ni le numéro $3 de la ligne dans la sortie : $(head -n 1 <<<"$output")"
  fi
}

# ligne_case <code> <description> <ligne> : une entrée complète dont la rubrique
# contient la ligne ; en cas de refus, le fichier et la ligne sont cités
ligne_case() {
  local expected=$1 description=$2 line=$3 r n
  r=$(new_repo)
  git -C "$r" checkout -q -b feat/pr
  write_file "$r" "$mfile" "$(complete_entry "$line")"
  commit_all "$r" "docs: journal de la PR"
  run_script "$r" main feat/pr
  verify "$expected" "$description" ""
  if [ "$expected" -eq 1 ] && [ "$code" -eq 1 ]; then
    has_fragment "$description : fichier cité" "$mname"
    n=$(grep -nxF -- "$line" "$r/$mfile" | cut -d: -f1)
    has_line_ref "$description : ligne citée" "$line" "$n"
  fi
}

ok_tail='gravité : faible · suite : aucune'

# CA4 : entrée complète sans la rubrique
case_add 1 "Spec 011 CA4 : entrée complète sans rubrique refusée, fichier cité" "$mname" \
  "$mfile" '# Journal : feat/mesures

## 2026-10-09 10:00

### Fait

- x

### Prochaine étape

- y'
has_fragment "Spec 011 CA4 : entrée sans rubrique refusée, entrée citée" "$mheader"

case_add 0 "Spec 011 CA4 : entrée partielle (sans « Prochaine étape ») acceptée sans rubrique" "" \
  "$mfile" '# Journal : feat/mesures

## 2026-10-09 10:00

### Fait

- x'

case_add 0 "Spec 011 CA4 : entrée complète avec rubrique acceptée" "" \
  "$mfile" "$(complete_entry "- Aucun")"

# Seule l'entrée fautive est citée, la seconde entrée du fichier
case_add 1 "Spec 011 CA4 : seconde entrée complète sans rubrique refusée, fichier cité" "$mname" \
  "$mfile" "$(complete_entry "- Aucun")

## 2026-10-09 15:30

### Fait

- z

### Prochaine étape

- w"
has_fragment "Spec 011 CA4 : seconde entrée citée" "2026-10-09 15:30"

# CA5 : lignes d'incident acceptées
ligne_case 0 "Spec 011 CA5 : incident valide mesuré accepté" \
  "- Incident : hook trop strict · étape : tests · perdu : 3 min (mesuré) · $ok_tail"
ligne_case 0 "Spec 011 CA5 : « perdu : ? min (estimé) » accepté" \
  "- Incident : attente floue · étape : session · perdu : ? min (estimé) · $ok_tail"
ligne_case 0 "Spec 011 CA5 : « perdu : 1 min (mesuré) » accepté" \
  "- Incident : petite friction · étape : CI · perdu : 1 min (mesuré) · $ok_tail"
ligne_case 0 "Spec 011 CA5 : incident estimé chiffré accepté" \
  "- Incident : revue rejouée · étape : revue · perdu : 12 min (estimé) · gravité : haute · suite : PR #7"
for step in cadrage spec maquette tests implémentation revue "test humain" PR CI session autre; do
  ligne_case 0 "Spec 011 CA5 : étape « $step » acceptée" \
    "- Incident : friction · étape : $step · perdu : 2 min (mesuré) · $ok_tail"
done
for gravity in faible moyenne haute; do
  ligne_case 0 "Spec 011 CA5 : gravité « $gravity » acceptée" \
    "- Incident : friction · étape : spec · perdu : 2 min (mesuré) · gravité : $gravity · suite : aucune"
done
for follow in "PR #12" "issue #3" "docs/learnings/un-piege.md" "aucune"; do
  ligne_case 0 "Spec 011 CA5 : suite « $follow » acceptée" \
    "- Incident : friction · étape : spec · perdu : 2 min (mesuré) · gravité : faible · suite : $follow"
done

# CA5 : lignes d'incident refusées
ligne_case 1 "Spec 011 CA5 : champ « étape » absent refusé" \
  "- Incident : friction · perdu : 2 min (mesuré) · $ok_tail"
ligne_case 1 "Spec 011 CA5 : champ « perdu » absent refusé" \
  "- Incident : friction · étape : spec · $ok_tail"
ligne_case 1 "Spec 011 CA5 : champ « gravité » absent refusé" \
  "- Incident : friction · étape : spec · perdu : 2 min (mesuré) · suite : aucune"
ligne_case 1 "Spec 011 CA5 : champ « suite » absent refusé" \
  "- Incident : friction · étape : spec · perdu : 2 min (mesuré) · gravité : faible"
ligne_case 1 "Spec 011 CA5 : étape hors liste refusée" \
  "- Incident : friction · étape : déploiement · perdu : 2 min (mesuré) · $ok_tail"
ligne_case 1 "Spec 011 CA5 : gravité hors liste refusée" \
  "- Incident : friction · étape : spec · perdu : 2 min (mesuré) · gravité : critique · suite : aucune"
ligne_case 1 "Spec 011 CA5 : provenance hors liste refusée" \
  "- Incident : friction · étape : spec · perdu : 2 min (vérifié) · $ok_tail"
ligne_case 1 "Spec 011 CA5 : « ? » marqué « mesuré » refusé" \
  "- Incident : friction · étape : spec · perdu : ? min (mesuré) · $ok_tail"
ligne_case 1 "Spec 011 CA5 : durée 0 refusée" \
  "- Incident : friction · étape : spec · perdu : 0 min (mesuré) · $ok_tail"
ligne_case 1 "Spec 011 CA5 : durée 0,5 refusée" \
  "- Incident : friction · étape : spec · perdu : 0,5 min (estimé) · $ok_tail"
ligne_case 1 "Spec 011 CA5 : durée 1.5 refusée" \
  "- Incident : friction · étape : spec · perdu : 1.5 min (estimé) · $ok_tail"
ligne_case 1 "Spec 011 CA5 : durée 2,5 refusée" \
  "- Incident : friction · étape : spec · perdu : 2,5 min (mesuré) · $ok_tail"

# CA5 : une ligne mal formée est contrôlée même dans une entrée partielle
case_add 1 "Spec 011 CA5 : incident mal formé dans une entrée partielle refusé, fichier cité" "$mname" \
  "$mfile" '# Journal : feat/mesures

## 2026-10-09 10:00

### Incidents et durées

- Incident : friction · étape : spec · perdu : 0 min (mesuré) · gravité : faible · suite : aucune'

# CA5 : mêmes contrôles de durée pour « - Durée : »
ligne_case 0 "Spec 011 CA5 : durée de subagent valide acceptée" \
  "- Durée : test-writer · tests de la spec 011 · 4 min (mesuré)"
ligne_case 0 "Spec 011 CA5 : durée de subagent de 1 min acceptée" \
  "- Durée : test-writer · tests de la spec 011 · 1 min (mesuré)"
ligne_case 1 "Spec 011 CA5 : durée de subagent 0 refusée" \
  "- Durée : test-writer · tests de la spec 011 · 0 min (mesuré)"
ligne_case 1 "Spec 011 CA5 : durée de subagent 0,5 refusée" \
  "- Durée : test-writer · tests de la spec 011 · 0,5 min (mesuré)"
ligne_case 1 "Spec 011 CA5 : durée de subagent 1.5 refusée" \
  "- Durée : test-writer · tests de la spec 011 · 1.5 min (mesuré)"
ligne_case 1 "Spec 011 CA5 : durée de subagent « ? » refusée" \
  "- Durée : test-writer · tests de la spec 011 · ? min (mesuré)"

# CA6 : une durée de subagent « estimé » est refusée
ligne_case 1 "Spec 011 CA6 : durée de subagent estimée refusée" \
  "- Durée : test-writer · tests de la spec 011 · 4 min (estimé)"
ligne_case 1 "Spec 011 CA6 : durée de subagent « ? min (estimé) » refusée" \
  "- Durée : test-writer · tests de la spec 011 · ? min (estimé)"

# CA16 : « - Aucun » avec une autre ligne
ligne_case 0 "Spec 011 CA16 : « - Aucun » seul accepté" "- Aucun"
case_add 1 "Spec 011 CA16 : « - Aucun » et un incident refusés, fichier cité" "$mname" \
  "$mfile" "$(complete_entry "- Aucun
- Incident : friction · étape : spec · perdu : 2 min (mesuré) · $ok_tail")"
has_fragment "Spec 011 CA16 : entrée citée" "$mheader"
case_add 1 "Spec 011 CA16 : un incident puis « - Aucun » refusés, fichier cité" "$mname" \
  "$mfile" "$(complete_entry "- Incident : friction · étape : spec · perdu : 2 min (mesuré) · $ok_tail
- Aucun")"
has_fragment "Spec 011 CA16 : entrée citée (ordre inverse)" "$mheader"
case_add 1 "Spec 011 CA16 : « - Aucun » et une durée refusés, fichier cité" "$mname" \
  "$mfile" "$(complete_entry "- Aucun
- Durée : test-writer · tests · 4 min (mesuré)")"

# CA7 : seules les entrées ajoutées par la PR sont contrôlées
r=$(mktemp -d "$work/repo.XXXXXX")
git init -q -b main "$r"
write_file "$r" README.md "Projet de test"
commit_all "$r" "chore: initialisation"
write_file "$r" docs/journal/2026-09-01-feat-ancienne-complete.md '# Journal : feat/ancienne-complete

## 2026-09-01 09:00

### Fait

- ancien

### Prochaine étape

- ancien

### Incidents et durées

- Incident : ancienne ligne mal formée'
commit_all "$r" "docs: journal ancien sans rubrique conforme"
git -C "$r" checkout -q -b feat/pr
write_file "$r" "$mfile" "$(complete_entry "- Aucun")"
commit_all "$r" "docs: journal de la PR"
run_script "$r" main feat/pr
verify 0 "Spec 011 CA7 : journal antérieur sans rubrique ni ligne conforme non signalé" ""
if grep -qF "2026-09-01-feat-ancienne-complete.md" <<<"$output"; then
  failed "Spec 011 CA7 : journal antérieur non cité" "$(head -n 1 <<<"$output")"
else
  pass "Spec 011 CA7 : journal antérieur non cité"
fi

# Le journal ancien existant dans new_repo (base_journal, sans rubrique) reste ignoré
case_add 0 "Spec 011 CA7 : PR qui n'ajoute qu'un journal partiel, ancien journal de la base ignoré" "" \
  "$mfile" '# Journal : feat/mesures

## 2026-10-09 10:00

### Fait

- x'

# Revue de sécurité de la spec 011 : le contrôle ne doit pas laisser passer
# un journal si awk échoue (fail-closed)
fake=$(mktemp -d "$work/fakeawk.XXXXXX")
printf '#!/bin/sh\nexit 2\n' >"$fake/awk"
chmod +x "$fake/awk"
r=$(new_repo)
git -C "$r" checkout -q -b feat/pr
write_file "$r" "$mfile" '# Journal : feat/mesures
## 2026-10-09 10:00
### Fait
- x
### Prochaine étape
- y'
commit_all "$r" "docs: journal de la PR"
output=$(cd "$r" && PATH="$fake:$PATH" "$script" main feat/pr 2>&1)
code=$?
verify 1 "Spec 011 sécurité : awk en erreur, journal refusé (fail-closed)" ""

# Revue de sécurité de la spec 011 : un caractère de contrôle du journal ne
# doit pas pouvoir forger une commande de workflow GitHub (« ::error »…) en
# début de ligne dans les logs
r=$(new_repo)
git -C "$r" checkout -q -b feat/pr
write_file "$r" "$mfile" "$(complete_entry "$(printf -- '- x\r::error title=CI::faux positif')")"
commit_all "$r" "docs: journal de la PR"
run_script "$r" main feat/pr
verify 1 "Spec 011 sécurité : ligne avec retour chariot interne refusée" ""
forged=$(tr '\r' '\n' <<<"$output" | grep -c '^::' || true)
if [ "$forged" -eq 0 ]; then
  pass "Spec 011 sécurité : aucune commande de workflow forgée dans la sortie"
else
  failed "Spec 011 sécurité : aucune commande de workflow forgée dans la sortie" "$forged ligne(s) commençant par « :: »"
fi

# Revue IA de la PR #73 : un sous-titre « #### » dans la rubrique ne doit pas
# soustraire les lignes suivantes au contrôle
r=$(new_repo)
git -C "$r" checkout -q -b feat/pr
write_file "$r" "$mfile" "$(complete_entry "$(printf -- '#### Détail\n\n- Incident : sans champs')")"
commit_all "$r" "docs: journal de la PR"
run_script "$r" main feat/pr
verify 1 "Spec 011 revue IA : ligne mal formée après un sous-titre « #### » refusée" ""

# --- Usage invalide ----------------------------------------------------------

r=$(new_repo)
run_script "$r"
verify 2 "Usage : aucun argument, code de sortie 2" ""
run_script "$r" main
verify 2 "Usage : un seul argument, code de sortie 2" ""

exit $fail
