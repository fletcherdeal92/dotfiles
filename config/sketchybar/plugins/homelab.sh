#!/usr/bin/env bash

# Homelab status dot over Tailscale: sage = VM up + Homepage 200, gold = VM up
# but Homepage down, red = VM unreachable. Tailscale disconnected = gold dot with a
# "VPN off" label; clicking it then reconnects Tailscale instead of opening Homepage.

source "$CONFIG_DIR/colors.sh"
source "$CONFIG_DIR/helpers/hover.sh"
handle_hover

# Addresses live outside git: <dotfiles>/private/homelab.env
PRIVATE="$(cd "$CONFIG_DIR" && pwd -P)/../../private/homelab.env"
if [ ! -f "$PRIVATE" ]; then
    sketchybar --set "$NAME" icon.color="$MUTED" --set homelab.status label="No private/homelab.env"
    exit 0
fi
source "$PRIVATE"
HOST="$TAILNET_HOST"
URL="$HOMEPAGE_URL"
TAILSCALE="${TAILSCALE_BIN:-/Applications/Tailscale.app/Contents/MacOS/Tailscale}"   # override for testing
STATE="${TMPDIR:-/tmp}/sketchybar_homelab"

ts_state() { "$TAILSCALE" status --json 2>/dev/null | sed -n 's/.*"BackendState": *"\([A-Za-z]*\)".*/\1/p' | head -1; }

case "$SENDER" in
mouse.clicked)
    if [ "$BUTTON" = "right" ]; then
        sketchybar --set "$NAME" popup.drawing=toggle
        exit 0
    fi
    if [ "$(ts_state)" = "Running" ]; then
        open -a Zen "$URL"
        exit 0
    fi
    # Tailscale is off: reconnect, then fall through to a fresh check
    sketchybar --set "$NAME" label="connecting…"
    "$TAILSCALE" up >/dev/null 2>&1
    for _ in 1 2 3 4 5 6 7 8 9 10; do [ "$(ts_state)" = "Running" ] && break; sleep 1; done
    ;;
esac

state="$(ts_state)"

if [ "$state" != "Running" ]; then
    color="$GOLD"; status="Tailscale is off — click the dot to reconnect"
elif ! ping -c1 -t1 "$HOST" >/dev/null 2>&1; then
    color="$RED"; status="VM unreachable ($HOST)"
elif [ "$(curl -s -o /dev/null -w '%{http_code}' --max-time 2 "$URL")" = "200" ]; then
    color="$SAGE"; status="VM up · Homepage OK"
else
    color="$GOLD"; status="VM up · Homepage not responding"
fi

checked="$(date '+%-I:%M %p')"
[ "$(cat "$STATE" 2>/dev/null)" = "$color" ] && anim=() || anim=(--animate tanh 15)
echo "$color" > "$STATE"

if [ "$state" != "Running" ]; then
    vpn=(label="VPN off" label.drawing=on label.color="$GOLD" label.padding_right=8 icon.padding_right=4)
else
    vpn=(label="" label.drawing=off icon.padding_right=8)
fi

sketchybar "${anim[@]}" --set "$NAME" icon.color="$color" "${vpn[@]}" \
    --set homelab.status label="$status" \
    --set homelab.time label="Checked $checked"
