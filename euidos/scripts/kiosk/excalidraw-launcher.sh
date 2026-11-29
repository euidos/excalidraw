#!/bin/sh
# Installed on the whiteboard as /usr/local/bin/excalidraw; started at login by ~/.config/autostart/excalidraw.desktop.
# The wall shows the euidos board, https://board.euid.win, signed in as whiteboard@euidos.ai (oauth2-proxy session,
# 30 days, refreshed hourly). Its passkey for auth.euid.win lives in KeePassXC (autostart keepassxc-wall.desktop,
# ~/Passkeys/wall.kdbx + wall.keyx) and reaches Chromium through the KeePassXC-Browser extension.
# The room the wall opens (its URL, with the room's key after #) lives only on the wall, in ~/.config/excalidraw/wall-url
# (0600). WALL_URL in the environment overrides it; without either, the board's room list opens.
# --use-fake-ui-for-media-stream: grant the microphone without a prompt (the board's dictation; kiosk).
# --remote-debugging-port: CDP on localhost only, used from dev-woo over ssh for screenshots/probes.
WALL_URL=${WALL_URL:-$(cat "$HOME/.config/excalidraw/wall-url" 2>/dev/null)}
exec chromium --ozone-platform-hint=auto --app="${WALL_URL:-https://board.euid.win/}" --start-maximized \
  --use-fake-ui-for-media-stream --remote-debugging-port=9222 "$@"
