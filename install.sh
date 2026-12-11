#!/bin/sh
# Install (or remove) the screenshot-to-clipboard watcher.
#   ./install.sh            install for the current user
#   ./install.sh check      install + prove the clipboard round-trip works
#   ./install.sh uninstall  remove the agent and the capture-location setting
#
# The live script is a symlink into this repo, so the repo is the source of
# truth: edit bin/screenshot-to-clipboard and the running copy changes with it.
set -eu

LABEL=com.stelios.screenshot-clipboard
DEST="$HOME/Screenshots"
BIN="$HOME/.local/bin/screenshot-to-clipboard"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
REPO=$(cd "$(dirname "$0")" && pwd)
UID_N=$(id -u)

install_all() {
  mkdir -p "$DEST" "$(dirname "$BIN")" "$(dirname "$PLIST")"
  ln -sfn "$REPO/bin/screenshot-to-clipboard" "$BIN"

  # generated, not linked: launchd can't expand $HOME in ProgramArguments
  # (a stale symlink here would send the write to a missing target)
  rm -f "$PLIST"
  cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/sh</string>
    <string>$BIN</string>
    <string>--watch</string>
  </array>
  <key>KeepAlive</key><true/>
  <key>RunAtLoad</key><true/>
  <key>ThrottleInterval</key><integer>1</integer>
  <key>ProcessType</key><string>Interactive</string>
  <key>StandardErrorPath</key><string>/tmp/$LABEL.err</string>
</dict>
</plist>
EOF

  launchctl bootout "gui/$UID_N/$LABEL" 2>/dev/null || true
  launchctl bootstrap "gui/$UID_N" "$PLIST"

  # Screenshots must live outside ~/Desktop|Documents|Downloads: launchd runs
  # without TCC consent there and would read an empty folder.
  defaults write com.apple.screencapture location "$DEST"
  # The floating thumbnail holds the file ~6s before it is saved, which is a
  # 6s window where the clipboard still holds the previous screenshot.
  defaults write com.apple.screencapture show-thumbnail -bool false
  killall SystemUIServer 2>/dev/null || true

  echo "installed: captures land in $DEST and land on the clipboard"
  echo "verify: take a screenshot (cmd-shift-4), then paste (cmd-v)"
}

check() {
  install_all
  echo "--- check: dropping a test capture into $DEST"
  src=/System/Library/Desktop\ Pictures/Solid\ Colors/Black.png
  [ -f "$src" ] || src=$(find /System/Library/Desktop\ Pictures -name '*.png' | head -1)
  sips -s format png "$src" --out "$DEST/Screenshot check.png" >/dev/null
  osascript -e 'set the clipboard to ""'
  sleep 3   # KeepAlive poll is 0.3s; allow for job start
  info=$(osascript -e 'clipboard info')
  pngf=$(osascript -l JavaScript -e 'ObjC.import("AppKit"); $.NSPasteboard.generalPasteboard.dataForType($.NSPasteboardTypePNG).isNil() ? "no" : "yes"')
  rm -f "$DEST/Screenshot check.png"
  case "$pngf:$info" in
    yes:*PNGf*) echo "PASS: clipboard holds a PNG" ;;
    *) echo "FAIL: clipboard is $info"; echo "try: launchctl kickstart -k gui/$UID_N/$LABEL; cat /tmp/$LABEL.err"; exit 1 ;;
  esac
}

uninstall_all() {
  launchctl bootout "gui/$UID_N/$LABEL" 2>/dev/null || true
  rm -f "$PLIST" "$BIN"
  defaults delete com.apple.screencapture location 2>/dev/null || true
  defaults delete com.apple.screencapture show-thumbnail 2>/dev/null || true
  killall SystemUIServer 2>/dev/null || true
  echo "removed. $DEST (with your screenshots) left alone"
}

case "${1:-install}" in
  install)   install_all ;;
  check)     check ;;
  uninstall) uninstall_all ;;
  *) echo "usage: $0 [install|check|uninstall]" >&2; exit 2 ;;
esac
