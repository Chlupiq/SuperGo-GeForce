#!/bin/bash
# Spusti GeForce NOW klienta (OpenNOW) s vykonovym profilem pro ODROID-GO Super.
# Bezi jako uzivatel "ark"; sudo je v dArkOS bez hesla.
APP=/opt/opennow
LOG="$APP/log.txt"
export HOME=/home/ark
XDG_RUNTIME_DIR="/run/user/$(id -u)"; export XDG_RUNTIME_DIR
export XDG_DATA_HOME="$APP/data" OPENNOW_DATA_DIR="$APP/data"
export SDL_VIDEO_EGL_DRIVER=libEGL.so
export LD_LIBRARY_PATH="$APP/libraries${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export SDL_GAMECONTROLLER_USE_BUTTON_LABELS=0
[ -f /opt/inttools/gamecontrollerdb.txt ] &&
  export SDL_GAMECONTROLLERCONFIG_FILE=/opt/inttools/gamecontrollerdb.txt

mkdir -p "$APP/data"
cd "$APP" || exit 1

GPU=/sys/devices/platform/ff400000.gpu/devfreq/ff400000.gpu/governor
CPU=/sys/devices/system/cpu/cpufreq/policy0/scaling_governor
DMC=/sys/devices/platform/dmc/devfreq/dmc/governor
RMEM=/proc/sys/net/core/rmem_max
WLAN=$(for d in /sys/class/net/*/wireless; do [ -d "$d" ] && basename "$(dirname "$d")" && break; done)

put() { [ -e "$2" ] && echo "$1" | sudo tee "$2" >/dev/null 2>&1; return 0; }
get() { cat "$1" 2>/dev/null; }

OLD_GPU=$(get "$GPU"); OLD_CPU=$(get "$CPU"); OLD_DMC=$(get "$DMC"); OLD_RMEM=$(get "$RMEM")
restore() {
  [ -n "$OLD_GPU" ] && put "$OLD_GPU" "$GPU"
  [ -n "$OLD_CPU" ] && put "$OLD_CPU" "$CPU"
  [ -n "$OLD_DMC" ] && put "$OLD_DMC" "$DMC"
  [ -n "$OLD_RMEM" ] && put "$OLD_RMEM" "$RMEM"
  [ -n "$WLAN" ] && sudo iw dev "$WLAN" set power_save on 2>/dev/null
  return 0
}
trap restore EXIT
trap 'exit 143' TERM INT

# CPU, GPU i pamet na plny takt: kolisani taktu je videt jako cukani obrazu.
put performance "$CPU"; put performance "$GPU"; put performance "$DMC"
# Vetsi UDP buffer, at se pri spicce neztraceji pakety videa.
[ "${OLD_RMEM:-0}" -lt 4194304 ] && put 4194304 "$RMEM"
# Uspora Wi-Fi pridava desitky ms zpozdeni.
[ -n "$WLAN" ] && sudo iw dev "$WLAN" set power_save off 2>/dev/null
# Hardwarovy H.264 dekoder patri rootovi.
[ -e /dev/vpu_service ] && sudo chmod a+rw /dev/vpu_service

{
  echo "== $(date '+%F %T') kernel $(uname -r) wifi=${WLAN:-zadna}"
  echo "cpu=$(get "$CPU") gpu=$(get "$GPU") dmc=$(get "$DMC")"
  [ -e /dev/vpu_service ] || echo "CHYBA: /dev/vpu_service chybi, hardwarove dekodovani nepujde (je potreba kernel 4.4)"
} > "$LOG"

nice -n -15 ./opennow-handheld "$@" >> "$LOG" 2>&1
