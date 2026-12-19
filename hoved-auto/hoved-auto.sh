#!/bin/bash
# Kører "kør hoved" headless i Claude Code — kaldes af launchd (se install.sh).
# Log: ~/Library/Logs/hoved-auto.log
#
# Påmindelser/TCC: macOS giver Automation-tilladelse (Reminders, Notes …) pr. program-STI.
# Claude-CLI'en ligger i ~/.local/share/claude/versions/<version> og skifter sti ved hver
# opdatering → hver ny version skal godkendes igen i en dialog, som ingen ser i launchd-
# kørslen. Indtil den klikkes, hænger alle AppleEvents til Reminders (timeout -1712), selv om
# "version" svarer (det besvares lokalt uden AppleEvent). Derfor kopieres CLI'en til en FAST
# sti (~/.config/hoved/claude) og køres derfra: signaturen (Anthropic) er den samme for alle
# versioner, så én godkendelse holder — også efter opdateringer.

set -u
REPO="$(cd "$(dirname "$0")/.." && pwd)"
LOG="$HOME/Library/Logs/hoved-auto.log"
LOCK="/tmp/hoved-auto.lock"
STABIL="$HOME/.config/hoved/claude"          # fast sti → fast TCC-identitet
UDSKRIFT="$(mktemp -t hoved-auto)"

log() { echo "$(date '+%F %T') $*" >> "$LOG"; }

# launchd har minimal PATH — spørg en login-shell (samme PATH som Terminal)
CLAUDE_BIN="$(/bin/zsh -lc 'command -v claude' 2>/dev/null | tail -1)"
if [ -z "$CLAUDE_BIN" ]; then
  for c in "$HOME/.local/bin/claude" "$HOME/.claude/local/claude" \
           /opt/homebrew/bin/claude /usr/local/bin/claude \
           "$HOME/.npm-global/bin/claude" "$HOME/Library/Application Support/Claude/claude"; do
    [ -x "$c" ] && CLAUDE_BIN="$c" && break
  done
fi
if [ -z "$CLAUDE_BIN" ]; then
  log "claude CLI ikke fundet — kør 'which claude' i Terminal; er den tom, installér CLI'en (npm install -g @anthropic-ai/claude-code)"
  exit 1
fi

# Kopiér den aktuelle version til den faste sti, når den har skiftet (symlinket følges)
KILDE="$(readlink -f "$CLAUDE_BIN" 2>/dev/null || echo "$CLAUDE_BIN")"
if [ ! -x "$STABIL" ] || [ "$(cat "$STABIL.kilde" 2>/dev/null)" != "$KILDE" ]; then
  mkdir -p "$(dirname "$STABIL")"
  if cp -f "$KILDE" "$STABIL.ny" && chmod 755 "$STABIL.ny" && codesign -v "$STABIL.ny" 2>/dev/null; then
    mv -f "$STABIL.ny" "$STABIL" && echo "$KILDE" > "$STABIL.kilde"
    log "claude kopieret til fast sti: $KILDE → $STABIL (TCC-godkendelsen følger stien)"
  else
    rm -f "$STABIL.ny"; log "kunne ikke kopiere $KILDE — kører direkte (ny TCC-dialog ved hver opdatering)"
  fi
fi
[ -x "$STABIL" ] && CLAUDE_RUN="$STABIL" || CLAUDE_RUN="$CLAUDE_BIN"

# undgå overlappende kørsler
if ! mkdir "$LOCK" 2>/dev/null; then
  log "springer over — kører allerede"; exit 0
fi
trap 'rmdir "$LOCK"; rm -f "$UDSKRIFT"' EXIT

koer() {
  cd "$REPO" && "$CLAUDE_RUN" -p "kør hoved" \
    --allowedTools "Skill" "Read" "WebSearch" "WebFetch" \
      "Bash(curl:*)" "Bash(osascript:*)" "Bash(gh:*)" \
    --max-turns 60 > "$UDSKRIFT" 2>&1
}

{
  echo "=== $(date '+%F %T') kør hoved ($(basename "$CLAUDE_RUN")) ==="
  koer; RC=$?
  # Lige efter opvågning kan nøgleringen være låst → "Not logged in". Vent lidt og prøv igen én gang.
  if grep -q "Not logged in" "$UDSKRIFT"; then
    echo "$(date '+%F %T') ikke logget ind (nøglering låst?) — prøver igen om 90 s"
    sleep 90; koer; RC=$?
  fi
  cat "$UDSKRIFT"
  # AppleEvent-timeout = Automation-dialogen venter på et klik (ny sti/version) eller Reminders hænger
  if grep -q -- "-1712\|−1712" "$UDSKRIFT"; then
    echo "$(date '+%F %T') ⚠️ Påmindelser svarede ikke (-1712): godkend Automation-dialogen for »claude« (Systemindstillinger → Anonymitet og sikkerhed → Automatisering), eller genstart Påmindelser"
    osascript -e 'display notification "Godkend Automation-dialogen for claude → Påmindelser (eller genstart Påmindelser), så leveres noterne ved næste kørsel." with title "Hoved: Påmindelser svarer ikke (-1712)"' 2>/dev/null || true
  fi
  # livstegn til bogen (System → Forbindelse; System-fanen pulserer rødt hvis kørslen udebliver eller fejler)
  if [ -f "$HOME/.config/hoved/noegle" ]; then
    BESKED=""; [ "$RC" != "0" ] && BESKED="$(grep -m1 -iE 'Failed to authenticate|Not logged in|error' "$UDSKRIFT" 2>/dev/null | head -c 200)"
    curl -s -m 15 -X POST "https://lightcrew-api.thomas-5c5.workers.dev/api/hoved/puls/koerhoved" \
      -H "Authorization: Bearer $(cat "$HOME/.config/hoved/noegle")" -H 'Content-Type: application/json' \
      --data "$(/usr/bin/python3 -c 'import json,sys;print(json.dumps({"ok":sys.argv[1]=="0","besked":sys.argv[2]}))' "$RC" "$BESKED")" >/dev/null 2>&1 || true
  fi
  echo "=== $(date '+%F %T') færdig (exit $RC) ==="
} >> "$LOG" 2>&1
