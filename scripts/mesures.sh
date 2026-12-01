#!/usr/bin/env bash
# Agrège la rubrique « Incidents et durées » des journaux de branche : temps
# perdu par étape et par gravité (mesuré et estimé jamais additionnés),
# incidents sans suite, durées des subagents (lancements, médiane, maximum).
# Spec : docs/specs/011-mesures-du-workflow.md
# Usage : scripts/mesures.sh [--depuis AAAA-MM-JJ] [dossier]
#   dossier : docs/journal par défaut. La date d'une ligne est celle de l'en-tête
#   « ## AAAA-MM-JJ HH:MM » de son entrée, jamais celle du nom de fichier.
# Codes : 0 rapport affiché (ou « Aucune mesure »), 2 usage invalide.
# Une ligne de mesure mal formée est signalée sur la sortie d'erreur et ignorée.
set -u -o pipefail

usage() {
  echo "Usage : scripts/mesures.sh [--depuis AAAA-MM-JJ] [dossier]" >&2
  exit 2
}

# valid_date <AAAA-MM-JJ> : date du calendrier grégorien
valid_date() {
  [[ $1 =~ ^([0-9]{4})-([0-9]{2})-([0-9]{2})$ ]] || return 1
  local y=$((10#${BASH_REMATCH[1]})) m=$((10#${BASH_REMATCH[2]})) d=$((10#${BASH_REMATCH[3]})) max
  [ "$m" -ge 1 ] && [ "$m" -le 12 ] && [ "$d" -ge 1 ] || return 1
  case $m in
    2)
      if { [ $((y % 4)) -eq 0 ] && [ $((y % 100)) -ne 0 ]; } || [ $((y % 400)) -eq 0 ]; then
        max=29
      else
        max=28
      fi
      ;;
    4 | 6 | 9 | 11) max=30 ;;
    *) max=31 ;;
  esac
  [ "$d" -le "$max" ]
}

since=""
dir=""
while [ "$#" -gt 0 ]; do
  case $1 in
    --depuis)
      [ "$#" -ge 2 ] || usage
      valid_date "$2" || {
        echo "Date invalide pour --depuis : $2" >&2
        usage
      }
      since=$2
      shift 2
      ;;
    -*) usage ;;
    *)
      [ -z "$dir" ] || usage
      dir=$1
      shift
      ;;
  esac
done
dir=${dir:-docs/journal}
if [ ! -d "$dir" ]; then
  echo "Dossier introuvable : $dir" >&2
  usage
fi

shopt -s nullglob
files=("$dir"/*.md)
if [ "${#files[@]}" -eq 0 ]; then
  echo "Aucune mesure"
  exit 0
fi

# Comparaisons octet par octet : les libellés accentués et « · » sont des
# littéraux UTF-8, identiques quelle que soit la locale
LC_ALL=C awk -v since="$since" '
  function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t\r]+$/, "", s); return s }
  function base(p) { sub(/.*\//, "", p); return p }
  # Caractères de contrôle neutralisés : un journal ne doit pas envoyer de
  # séquence de terminal (presse-papiers, lien trompeur) à qui lit le rapport
  function safe(s) { gsub(/[\001-\037\177]/, "?", s); return s }
  function after(s, prefix) { return substr(s, length(prefix) + 1) }

  # parse_incident <ligne> : remplit I[] ; 0 si la ligne est mal formée
  function parse_incident(line,   p, n, i, perdu) {
    n = split(line, p, / · /)
    if (n < 5 || p[1] !~ /^- Incident : ./) return 0
    if (p[n-3] !~ /^étape : (cadrage|spec|maquette|tests|implémentation|revue|test humain|PR|CI|session|autre)$/) return 0
    if (p[n-2] !~ /^perdu : ([1-9][0-9]*|\?) min \((mesuré|estimé)\)$/) return 0
    if (p[n-2] ~ /^perdu : \? min \(mesuré\)$/) return 0
    if (p[n-1] !~ /^gravité : (faible|moyenne|haute)$/) return 0
    if (p[n] !~ /^suite : (PR #[0-9]+|issue #[0-9]+|docs\/learnings\/[^ ]+\.md|aucune)$/) return 0
    I["problem"] = after(p[1], "- Incident : ")
    for (i = 2; i <= n - 4; i++) I["problem"] = I["problem"] " · " p[i]
    I["step"] = after(p[n-3], "étape : ")
    perdu = after(p[n-2], "perdu : ")
    I["min"] = perdu; sub(/ .*/, "", I["min"])
    I["prov"] = (perdu ~ /mesuré/) ? "m" : "e"
    I["grav"] = after(p[n-1], "gravité : ")
    I["suite"] = after(p[n], "suite : ")
    return 1
  }

  # parse_duration <ligne> : remplit D[] ; 0 si la ligne est mal formée
  function parse_duration(line,   p, n) {
    n = split(line, p, / · /)
    if (n < 3 || p[1] !~ /^- Durée : [A-Za-z0-9_.:-]+$/) return 0
    if (p[n] !~ /^[1-9][0-9]* min \(mesuré\)$/) return 0
    D["agent"] = after(p[1], "- Durée : ")
    D["min"] = p[n]; sub(/ .*/, "", D["min"])
    return 1
  }

  FNR == 1 { in_r = 0; date = ""; header = "" }
  /^## / {
    in_r = 0
    date = ($0 ~ /^## [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] /) ? substr($0, 4, 10) : ""
    header = substr($0, 4)
    next
  }
  # Titres de niveau 1 à 3 seulement : un sous-titre « #### » reste dans la rubrique
  /^(#|##|###)( |$)/ { in_r = ($0 ~ /^### Incidents et durées[ \t]*$/); next }
  !in_r || !/^- / { next }
  {
    line = trim($0)
    if (line == "- Aucun") next
    counted = (since == "" || (date != "" && date >= since))
    if (line ~ /^- Incident : /) {
      if (!parse_incident(line)) { bad(FILENAME, FNR); next }
      if (!counted) next
      found = 1
      s = I["step"]; g = I["grav"]
      n_inc++; n_step[s]++; n_grav[g]++
      if (I["min"] != "?") {
        t_step[s, I["prov"]] += I["min"]
        t_grav[g, I["prov"]] += I["min"]
      }
      if (I["suite"] == "aucune")
        pending[++n_open] = safe(I["problem"]) " · " s " · " safe(base(FILENAME)) " (" safe(header) ")"
    } else if (line ~ /^- Durée : /) {
      if (!parse_duration(line)) { bad(FILENAME, FNR); next }
      if (!counted) next
      found = 1
      a = D["agent"]
      if (!(a in n_agent)) agents[++n_agents] = a
      vals[a, ++n_agent[a]] = D["min"] + 0
    } else {
      bad(FILENAME, FNR)
    }
  }

  function bad(f, n) {
    printf "%s:%d : ligne de mesure mal formée, ignorée (format : spec 011).\n", safe(f), n > "/dev/stderr"
  }

  function num(x) { return (x == "") ? 0 : x }

  function median(a, n,   i, j, v, t, m) {
    for (i = 1; i <= n; i++) v[i] = vals[a, i]
    for (i = 2; i <= n; i++) {
      t = v[i]
      for (j = i - 1; j >= 1 && v[j] > t; j--) v[j+1] = v[j]
      v[j+1] = t
    }
    m = (n % 2) ? v[(n + 1) / 2] : (v[n / 2] + v[n / 2 + 1]) / 2
    if (m == int(m)) return m
    m = sprintf("%.1f", m); sub(/\./, ",", m)
    return m
  }

  function maximum(a, n,   i, m) {
    m = 0
    for (i = 1; i <= n; i++) if (vals[a, i] > m) m = vals[a, i]
    return m
  }

  END {
    if (!found) { print "Aucune mesure"; exit 0 }
    print "# Mesures du workflow"
    if (since != "") print "\nEntrées datées du " since " ou après."

    k = split("cadrage|spec|maquette|tests|implémentation|revue|test humain|PR|CI|session|autre", steps, "|")
    if (n_inc) {
      print "\n## Incidents par étape\n"
      print "| Étape | Incidents | Mesuré (min) | Estimé (min) |"
      print "| --- | --- | --- | --- |"
      for (i = 1; i <= k; i++) {
        s = steps[i]
        if (s in n_step) printf "| %s | %d | %d | %d |\n", s, n_step[s], num(t_step[s, "m"]), num(t_step[s, "e"])
      }

      print "\n## Incidents par gravité\n"
      print "| Gravité | Incidents | Mesuré (min) | Estimé (min) |"
      print "| --- | --- | --- | --- |"
      split("faible moyenne haute", gravs, " ")
      for (i = 1; i <= 3; i++) {
        g = gravs[i]
        if (g in n_grav) printf "| %s | %d | %d | %d |\n", g, n_grav[g], num(t_grav[g, "m"]), num(t_grav[g, "e"])
      }

      print "\n## Sans suite\n"
      if (n_open == 0) print "- Aucun"
      for (i = 1; i <= n_open; i++) print "- " pending[i]
    }

    if (n_agents) {
      print "\n## Durées des subagents\n"
      print "| Subagent | Lancements | Médiane (min) | Max (min) |"
      print "| --- | --- | --- | --- |"
      for (i = 1; i <= n_agents; i++) {
        a = agents[i]
        printf "| %s | %d | %s | %d |\n", a, n_agent[a], median(a, n_agent[a]), maximum(a, n_agent[a])
      }
    }
  }
' "${files[@]}"
