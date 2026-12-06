#!/system/bin/sh
# Magisk Action button handler: cycles through presets live without rebooting.

MODDIR=${0%/*}
. "$MODDIR/ptlib.sh"

load_config

case "$TINT_COLOR" in
  "#FFFFFF"|"#ffffff") next="cool" ;;
  "#A8C8FF"|"#a8c8ff") next="cooler" ;;
  "#66CCFF"|"#66ccff") next="warm" ;;
  "#FFD27D"|"#ffd27d") next="warmer" ;;
  *) next="default" ;;
esac

echo "Switching passthrough preset: $next"
"$MODDIR/system/bin/ptcolor" preset "$next"
