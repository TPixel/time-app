#!/bin/zsh
# 🎭 Søg events til hoved-bogens Event-side (TPixel/apps#5).
# Henter de fulgte (bands/spillesteder/museer/restauranter/popups) fra /api/foelger,
# beder claude CLI søge nettet efter kommende events pr. fulgt, og POSTer fundene
# til /api/events — workeren dedupper på titel+dato+sted, så scriptet kan køres igen og igen.
# Kør manuelt: ./soeg-events.sh [del-af-navn]  (fx ./soeg-events.sh montmartre = kun den) —
# eller automatisk hver morgen via launchd (install-events.sh).
# Faste programkilder (JavaScript-sider som søgningen ikke kan læse) står i event-kilder.tsv.
# Log: ~/Library/Logs/hoved-events.log
API="https://lightcrew-api.thomas-5c5.workers.dev"
# API'et er privat — nøglefil som synk-kontakter.sh (samme nøgle som worker-secret KONTAKT_NOEGLE)
NOEGLE_FIL="$HOME/.config/hoved/noegle"
[ -f "$NOEGLE_FIL" ] || { echo "❌ Mangler $NOEGLE_FIL"; exit 1; }
NOEGLE=$(cat "$NOEGLE_FIL")
# livstegn til bogen (System → Forbindelse; System-fanen pulserer rødt hvis det udebliver eller fejler)
puls(){ curl -s -m 15 -X POST "$API/api/hoved/puls/events" -H "Authorization: Bearer $NOEGLE" -H 'Content-Type: application/json' \
  --data "$(/usr/bin/python3 -c 'import json,sys;print(json.dumps({"ok":sys.argv[1]=="true","besked":sys.argv[2]}))' "$1" "$2")" >/dev/null 2>&1 || true; }
TOTAL_NYE=0
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
IDAG=$(date +%F)
FILTER="${1:-}"
KILDER="$(cd "$(dirname "$0")" && pwd)/event-kilder.tsv"
UA="Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
echo "=== $(date '+%F %T') søg events ==="

curl -s "$API/api/foelger" -H "Authorization: Bearer $NOEGLE" > "$TMP/foelger.json" || { echo "❌ Kunne ikke hente de fulgte"; exit 1; }
ANTAL=$(/usr/bin/python3 -c 'import json,sys; print(len(json.load(open(sys.argv[1]))))' "$TMP/foelger.json" 2>/dev/null)
[ -z "$ANTAL" ] && { echo "❌ Uventet svar fra /api/foelger"; cat "$TMP/foelger.json"; exit 1; }
[ "$ANTAL" = "0" ] && { echo "Følger ingen endnu — tilføj på Event-siden i bogen"; exit 0; }
echo "🎭 Søger events for $ANTAL fulgte (i dag: $IDAG)…"

# claude CLI (samme søgemønster som synk-kontakter.sh)
CLAUDE_BIN="$(/bin/zsh -lc 'command -v claude' 2>/dev/null | tail -1)"
if [ -z "$CLAUDE_BIN" ]; then
  for c in "$HOME/.claude/local/claude" "$HOME/.local/bin/claude" \
           /opt/homebrew/bin/claude /usr/local/bin/claude \
           "$HOME/.npm-global/bin/claude" "$HOME/Library/Application Support/Claude/claude"; do
    [ -x "$c" ] && CLAUDE_BIN="$c" && break
  done
fi
# Fast sti (~/.config/hoved/claude, lagt af hoved-auto.sh) foretrækkes — samme CLI som "kør hoved"
STABIL="$HOME/.config/hoved/claude"; [ -x "$STABIL" ] && CLAUDE_BIN="$STABIL"
[ -x "$CLAUDE_BIN" ] || { echo "❌ claude CLI ikke fundet"; exit 1; }

/usr/bin/python3 -c '
import json,sys
for f in json.load(open(sys.argv[1])):
    print(str(f["id"])+"\t"+f["type"]+"\t"+f["navn"])
' "$TMP/foelger.json" > "$TMP/liste.tsv"

while IFS=$'\t' read -r FID FTYPE FNAVN; do
  if [ -n "$FILTER" ] && ! print -r -- "$FNAVN" | grep -qi -- "$FILTER"; then continue; fi
  echo "— $FNAVN ($FTYPE)…"
  # Fast programkilde? Hent siden som tekst (cookie-jar + browser-UA klarer fx billetten.dk's kø-omdirigering)
  KILDE_URL=""; KILDE_TEKST=""
  if [ -f "$KILDER" ]; then
    KILDE_URL=$(grep -v '^#' "$KILDER" | while IFS=$'\t' read -r NOEGLE URL; do
      [ -n "$NOEGLE" ] && print -r -- "$FNAVN" | grep -qi -- "$NOEGLE" && { print -r -- "$URL"; break; }; done)
  fi
  if [ -n "$KILDE_URL" ]; then
    rm -f "$TMP/jar"
    if curl -sL -c "$TMP/jar" -b "$TMP/jar" --max-redirs 8 -A "$UA" -o "$TMP/kilde.html" "$KILDE_URL" && [ -s "$TMP/kilde.html" ]; then
      KILDE_TEKST=$(/usr/bin/python3 - "$TMP/kilde.html" <<'PY'
import re,html,sys
s=open(sys.argv[1],encoding='utf-8',errors='ignore').read()
t=re.sub(r'<script.*?</script>|<style.*?</style>','',s,flags=re.S)
t=html.unescape(re.sub(r'<[^>]+>','\n',t)); t=re.sub(r'[ \t]+',' ',t); t=re.sub(r'\n\s*\n+','\n',t).strip()
print(t[:14000])
PY
)
      echo "  kilde: $KILDE_URL ($(print -r -- "$KILDE_TEKST" | wc -c | tr -d ' ') tegn)"
    else
      echo "  ⚠️ kunne ikke hente $KILDE_URL — søger på nettet i stedet"
    fi
  fi
  MAKS=15; [ -n "$KILDE_TEKST" ] && MAKS=40
  { echo "Søg på nettet efter KOMMENDE events for \"$FNAVN\" ($FTYPE, Danmark). I dag er $IDAG."
    if [ -n "$KILDE_TEKST" ]; then
      echo "PRIMÆR KILDE — stedets egen programside ($KILDE_URL) hentet i dag som tekst. Tag ALLE kommende events herfra; websøgning er kun til supplement:"
      echo "----- START PROGRAMSIDE -----"; print -r -- "$KILDE_TEKST"; echo "----- SLUT PROGRAMSIDE -----"
      echo "Datoer kan stå som 'Lør. 19/12/26' (dag/måned/år) eller 'Onsdag 3. feb. 2027'. Står der et datointerval (fx 'Fre. 05/02/27 - Lør. 06/02/27'), så lav ét event pr. dato i intervallet, dog højst 4 datoer. sted = \"$FNAVN\", url = $KILDE_URL, kilde = $(print -r -- "$KILDE_URL" | sed -E 's#https?://##; s#/.*##')."
    fi
    echo "band → kommende koncerter/turnédatoer. spillested → programmet/plakaten de næste par måneder: start på stedets EGEN hjemmeside/program-side og tag alle datoer dér."
    echo "museum → udstillinger: brug åbningsdatoen hvis den er fremtidig, ellers udstillingens slutdato."
    echo "restaurant/popup → særlige arrangementer, popup-datoer, events."
    echo "Svar KUN med et JSON-array, ingen markdown og ingen forklaring, på formen:"
    echo '[{"titel":"…","sted":"…","dato":"ÅÅÅÅ-MM-DD","url":"…","kilde":"…"}]'
    echo "Højst $MAKS events (de nærmeste først), kun dato >= $IDAG, kun events du faktisk fandt på nettet eller i programsiden (gæt aldrig datoer)."
    echo "kilde = sitet du fandt det på (fx vega.dk). Tomt array [] hvis intet findes."
  } | "$CLAUDE_BIN" -p --model sonnet --allowedTools "WebSearch,WebFetch" > "$TMP/svar.txt" 2>"$TMP/fejl.txt"
  if [ ! -s "$TMP/svar.txt" ]; then
    echo "  ⚠️ intet svar fra claude: $(head -c 300 "$TMP/fejl.txt" | tr '\n' ' ')"
    if grep -qi 'authenticate\|not logged in\|time limit' "$TMP/fejl.txt"; then
      echo "❌ claude er logget ud — kør 'claude auth login' i Terminal (eller 'claude setup-token' til ubemandede kørsler), og kør scriptet igen"
      osascript -e 'display notification "Kør »claude auth login« i Terminal, så event-søgningen virker igen." with title "Paperhead: Events kan ikke søges (claude logget ud)"' 2>/dev/null || true
      puls false "claude er logget ud — kør claude auth login"
      exit 2
    fi
  fi

  /usr/bin/python3 - "$TMP/svar.txt" "$FID" "$IDAG" > "$TMP/post.json" <<'PY'
import json,re,sys
raa=open(sys.argv[1],encoding='utf-8').read()
m=re.search(r'\[.*\]',raa,re.S)
evs=[]
if m:
    try: evs=json.loads(m.group(0))
    except Exception: evs=[]
ud=[]
for e in evs:
    if not isinstance(e,dict): continue
    dato=str(e.get('dato','')).strip()
    if not e.get('titel') or not re.match(r'^\d{4}-\d{2}-\d{2}$',dato) or dato<sys.argv[3]: continue
    ud.append({'titel':str(e['titel']).strip(),'sted':str(e.get('sted','')).strip(),'dato':dato,
               'url':str(e.get('url','')).strip(),'kilde':str(e.get('kilde','')).strip(),
               'foelger_id':int(sys.argv[2])})
json.dump({'events':ud},sys.stdout)
print('\n  fundet: '+str(len(ud)),file=sys.stderr)
PY

  SVAR=$(curl -s -X POST "$API/api/events" -H "Authorization: Bearer $NOEGLE" -H 'Content-Type: application/json' --data-binary @"$TMP/post.json")
  echo "  → $SVAR"
  N=$(print -r -- "$SVAR" | sed -nE 's/.*"nye":([0-9]+).*/\1/p'); TOTAL_NYE=$((TOTAL_NYE + ${N:-0}))
done < "$TMP/liste.tsv"
[ -z "$FILTER" ] && puls true "$TOTAL_NYE nye events"
echo "✅ Færdig — se fanen 🎭 Events i bogen"
