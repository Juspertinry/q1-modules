#!/system/bin/sh

SKIPUNZIP=0
MODDIR=$MODPATH
. $MODPATH/ptlib.sh

ui_print " "
ui_print "  Quest 2 Passthrough Colorizer"
ui_print " "

# Colour survives an upgrade.
OLDCONF=/data/adb/modules/$MODID/tint.conf
if [ -f "$OLDCONF" ]; then
  cp -f "$OLDCONF" "$MODPATH/tint.conf"
  ui_print "  - kept your existing tint.conf"
fi

set_perm_recursive "$MODPATH" 0 0 0755 0644
[ -f "$MODPATH/system/bin/ptcolor" ] && set_perm "$MODPATH/system/bin/ptcolor" 0 0 0755

# Optional volume-key preset selector (8s timeout so unattended installs never hang).
choose_preset() {
  command -v getevent >/dev/null 2>&1 || return 0
  command -v timeout >/dev/null 2>&1 || return 0
  ui_print "  Preset selector (8s timeout to keep current):"
  ui_print "    [Vol+] Next preset   [Vol-] Confirm"
  ui_print " "
  _idx=0
  _names="Default Cool Cooler Warm Warmer"
  _show() {
    case $1 in
      0) ui_print "  > 1/5: Default (stock greyscale)" ;;
      1) ui_print "  > 2/5: Cool    (#A8C8FF, 0.50)" ;;
      2) ui_print "  > 3/5: Cooler  (#66CCFF, 0.80)" ;;
      3) ui_print "  > 4/5: Warm    (#FFD27D, 0.55)" ;;
      4) ui_print "  > 5/5: Warmer  (#FFB347, 0.80)" ;;
    esac
  }
  _first=1
  while true; do
    _ev=$(timeout 8 getevent -qlc 1 2>/dev/null)
    [ -z "$_ev" ] && { [ "$_first" = 1 ] && ui_print "  - timeout, keeping tint.conf"; return 0; }
    case "$_ev" in
      *KEY_VOLUMEUP*DOWN*)
        if [ "$_first" = 1 ]; then _first=0; else _idx=$(( (_idx + 1) % 5 )); fi
        _show "$_idx" ;;
      *KEY_VOLUMEDOWN*DOWN*)
        [ "$_first" = 1 ] && { ui_print "  - keeping tint.conf"; return 0; }
        break ;;
    esac
  done

  case $_idx in
    0) _c="#FFFFFF"; _s="0.0";  _b="1.0" ;;
    1) _c="#A8C8FF"; _s="0.50"; _b="1.05" ;;
    2) _c="#66CCFF"; _s="0.80"; _b="1.10" ;;
    3) _c="#FFD27D"; _s="0.55"; _b="1.10" ;;
    4) _c="#FFB347"; _s="0.80"; _b="1.15" ;;
  esac
  sed -i "s|^ENABLED=.*|ENABLED=1|" "$MODPATH/tint.conf"
  sed -i "s|^TINT_COLOR=.*|TINT_COLOR=$_c|" "$MODPATH/tint.conf"
  sed -i "s|^STRENGTH=.*|STRENGTH=$_s|" "$MODPATH/tint.conf"
  sed -i "s|^BRIGHTNESS=.*|BRIGHTNESS=$_b|" "$MODPATH/tint.conf"
}

choose_preset

load_config
ui_print " "
ui_print "  colour   $TINT_COLOR"
ui_print "  strength $STRENGTH   brightness $BRIGHTNESS"
ui_print " "

apply_tint
rc=$?
if [ "$ENABLED" != 1 ]; then rc=9; fi
case $rc in
  9) ui_print "  = ENABLED=0 in tint.conf, stock passthrough left in place"
     ui_print "    turn it on with: su -c 'ptcolor on'" ;;
  0) clear_shader_cache
     ui_print "  + passthrough tint applied"
     ui_print "    the tint lives in libmrengine.so's passthrough sampler,"
     ui_print "    so UI and 3D content are untouched"
     ui_print "    reboot once to mount overlay; future changes apply live" ;;
  1) ui_print "  = already up to date" ;;
  *) ui_print "  ! patch failed, module installed but inactive"
     ui_print "    see /data/adb/$MODID/ptcolor.log" ;;
esac
ui_print " "
ui_print "  Change presets any time (no reboot needed):"
ui_print "    su -c 'ptcolor preset warm'"
ui_print "    presets: default cool cooler warm warmer"
ui_print " "
