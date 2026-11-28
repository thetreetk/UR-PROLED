#!/bin/zsh
# Builds UR-PROLED and installs it as a login LaunchAgent.
# Any arguments are passed to the program, e.g.  scripts/install.sh --vid 1234 --pid 5678
set -e
ROOT="${0:A:h:h}"
LABEL="com.ur-proled.agent"
DIR="$HOME/Library/Application Support/ur-proled"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LOGDIR="$HOME/Library/Logs/ur-proled"

cd "$ROOT"
swift build -c release
mkdir -p "$DIR" "$LOGDIR"
cp .build/release/ur-proled "$DIR/ur-proled"
codesign --force -s - -i "$LABEL" "$DIR/ur-proled"

ARGS="<string>$DIR/ur-proled</string>"
for a in "$@"; do ARGS="$ARGS<string>$a</string>"; done

cat > "$PLIST" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key><array>$ARGS</array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ProcessType</key><string>Interactive</string>
  <key>StandardOutPath</key><string>$LOGDIR/ur-proled.log</string>
  <key>StandardErrorPath</key><string>$LOGDIR/ur-proled.log</string>
</dict></plist>
PL

launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"
echo "Installed. Log: $LOGDIR/ur-proled.log"
echo "Now allow 'ur-proled' under System Settings > Privacy & Security > Accessibility and Input Monitoring,"
echo "then run:  launchctl kickstart -k gui/$(id -u)/$LABEL"
echo "Change gestures and shortcuts any time:  open -e ~/.config/ur-proled/config"
