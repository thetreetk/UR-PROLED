#!/bin/zsh
# Removes the UR-PROLED LaunchAgent and installed files.
LABEL="com.ur-proled.agent"
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
rm -f "$HOME/Library/LaunchAgents/$LABEL.plist"
rm -rf "$HOME/Library/Application Support/ur-proled" "$HOME/Library/Logs/ur-proled"
echo "Removed."
