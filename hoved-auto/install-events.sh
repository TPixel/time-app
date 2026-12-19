#!/bin/bash
# Installerer den automatiske event-søgning (soeg-events.sh) via launchd: hver morgen kl. 06:30.
# Kør én gang på Mac'en:  bash hoved-auto/install-events.sh
set -eu
DIR="$(cd "$(dirname "$0")" && pwd)"
PLIST="$HOME/Library/LaunchAgents/com.ditzel.hoved.events.plist"
chmod +x "$DIR/soeg-events.sh"
mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"

cat > "$PLIST" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>com.ditzel.hoved.events</string>
  <key>ProgramArguments</key>
  <array><string>/bin/zsh</string><string>$DIR/soeg-events.sh</string></array>
  <key>StartCalendarInterval</key>
  <dict><key>Hour</key><integer>6</integer><key>Minute</key><integer>30</integer></dict>
  <key>RunAtLoad</key><false/>
  <key>StandardOutPath</key><string>$HOME/Library/Logs/hoved-events.log</string>
  <key>StandardErrorPath</key><string>$HOME/Library/Logs/hoved-events.log</string>
</dict>
</plist>
PL

launchctl bootout "gui/$(id -u)/com.ditzel.hoved.events" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"
echo "✅ Installeret: event-søgningen kører nu automatisk hver morgen kl. 06:30."
echo "   Log:    ~/Library/Logs/hoved-events.log"
echo "   Stop:   launchctl bootout gui/$(id -u)/com.ditzel.hoved.events"
echo "   Kør nu: launchctl kickstart gui/$(id -u)/com.ditzel.hoved.events"
