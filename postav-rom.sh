#!/usr/bin/env bash
# Z obrazu dArkOS4Clone udela obraz pro ODROID-GO Super, ktery startuje do GeForce NOW.
#   sudo ./postav-rom.sh dArkOS4Clone-XXXXXXXX.img.xz OpenNOW.zip [vystup.img]
# OpenNOW.zip: https://github.com/OpenCloudGaming/OpenNOW-4Handhelds/releases
# (misto ZIPu lze zadat i slozku "build" z vlastni kompilace)
set -euo pipefail
die() { echo "CHYBA: $*" >&2; exit 1; }
info() { echo "-> $*"; }

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
P="$HERE/payload"
KERNEL=4.4.189
DTB=rk3326-rgb10max1-linux.dtb

[ $# -ge 2 ] || die "pouziti: sudo $0 <dArkOS4Clone.img|.img.xz> <OpenNOW.zip|slozka> [vystup.img]"
SRC=$1; CLIENT=$2; OUT=${3:-OGS-GeForceNOW.img}
[ "$(id -u)" -eq 0 ] || die "spust pres sudo"
[ -f "$SRC" ] || die "soubor $SRC neexistuje"
for t in partx mount umount fdtget fdtput xz unzip; do
  command -v "$t" >/dev/null || die "chybi $t (sudo apt install device-tree-compiler xz-utils unzip btrfs-progs)"
done
[ -e "$CLIENT" ] || die "$CLIENT neexistuje"
[ -f "$P/stream.json" ] || die "chybi slozka payload, rozbal cely archiv"
[ ! -e "$OUT" ] || die "$OUT uz existuje, smaz ho nebo zadej jiny nazev"

MNT=$(mktemp -d); OK=; MADE=
cleanup() {
  set +e
  mountpoint -q "$MNT/root" && umount "$MNT/root"
  mountpoint -q "$MNT/boot" && umount "$MNT/boot"
  rmdir "$MNT/root" "$MNT/boot" "$MNT" 2>/dev/null
  rm -rf "$MNT.app"
  [ -z "$OK" ] && [ -n "$MADE" ] && rm -f "$OUT"
  return 0
}
trap cleanup EXIT

if [ -d "$CLIENT" ]; then APPSRC=$CLIENT
else mkdir "$MNT.app"; unzip -q "$CLIENT" -d "$MNT.app" || die "ZIP klienta nejde rozbalit"; APPSRC=$MNT.app; fi
BIN=$(find "$APPSRC" -type f -name opennow-handheld -print -quit)
[ -n "$BIN" ] || die "v klientovi neni opennow-handheld, stahni ZIP s hotovou aplikaci, ne zdrojovy kod"
APP=$(dirname "$BIN")
for f in opennow-core libraries/libopennow_streamer_ffi.so libraries/librockchip_mpp.so.1; do
  [ -f "$APP/$f" ] || die "v klientovi chybi $f"
done

info "pripravuji $OUT"; MADE=1
case "$SRC" in
  *.xz) xz -dc -T0 "$SRC" > "$OUT" ;;
  *)    cp --sparse=always "$SRC" "$OUT" ;;
esac

# Oddily pripojuju pres offset, funguje to i v kontejneru bez podpory /dev/loopXpY.
part() { # cislo oddilu, slozka
  local start size
  read -r start size < <(partx -g -b -o START,SIZE -n "$1" "$OUT" 2>/dev/null) || true
  [ -n "${size:-}" ] || die "v obrazu neni oddil $1, tohle neni dArkOS4Clone"
  mkdir "$2"
  mount -o "loop,offset=$((start * 512)),sizelimit=$size" "$OUT" "$2"
}
part 1 "$MNT/boot"
part 2 "$MNT/root"
B=$MNT/boot; R=$MNT/root

# Zavadec ma dve podoby: novejsi vydani pouzivaji extlinux, starsi (vcetne 20261126) boot.ini.
if [ -f "$B/consoles/dtb/$KERNEL/$DTB" ]; then
  LAYOUT=extlinux
  T="$B/consoles/dtb/$KERNEL/$DTB"; IMG="$B/consoles/kernel/$KERNEL/Image"; CONF="$B/consoles/conf/rgb10max1/extlinux.conf"
elif [ -f "$B/consoles/rgb10max1/$DTB" ]; then
  LAYOUT=bootini
  T="$B/consoles/rgb10max1/$DTB"; IMG="$B/consoles/kernel/original/Image"; CONF="$B/consoles/rgb10max1/boot.ini"
else
  die "obraz neobsahuje $DTB. Pouzij dArkOS4Clone 20261126 nebo novejsi"
fi
[ -f "$IMG" ] || die "obraz neobsahuje kernel 4.4"
[ -f "$CONF" ] || die "obraz neobsahuje zavadec pro RGB10 Max"
[ -f "$B/uInitrd" ] || die "obraz neobsahuje uInitrd"
[ -d "$R/opt/system" ] && [ -f "$R/etc/systemd/system/emulationstation.service" ] || die "nenasel jsem system dArkOS"
[ -e "$R/lib/ld-linux-aarch64.so.1" ] || [ -e "$R/usr/lib/ld-linux-aarch64.so.1" ] || die "system neni ARM64"
# ArkOS ma glibc 2.30, klient potrebuje 2.36.
grep -aq 'GLIBC_2\.36' "$R/usr/lib/aarch64-linux-gnu/libc.so.6" ||
  die "system ma prilis starou glibc. Stahni variantu dArkOS4Clone, ne ArkOS4Clone"

info "zavadec ($LAYOUT), kernel 4.4 a device tree pro OGS"
cp "$IMG" "$B/Image"
# OGS ma Select/Start na gpio3 PB1/PB4 (viz rk3326-odroid-go3.dts), RGB10 Max je ma prohozene s F/F2.
J=/odroidgo3-joypad
key() { # uzel, stitek, ktery v nem musi byt, novy kod
  local label; label=$(fdtget "$T" "$J/$1" label) || die "v DTB chybi tlacitko $1"
  [ "$label" = "$2" ] || die "tlacitko $1 je '$label', cekal jsem '$2'"
  fdtput -t x "$T" "$J/$1" linux,code "$3"
}
key sw13 "GPIO BTN_F"  2c0   # cerne vlevo od displeje  -> Select
key sw14 "GPIO BTN_F2" 2c1   # cerne vpravo od displeje -> Start
key sw19 "BTN_SELECT"  2c4   # dole vlevo -> F (hotkey)
key sw22 "BTN_START"   2c5   # dole vlevo -> F2

if [ "$LAYOUT" = extlinux ]; then
  mkdir -p "$B/extlinux"
  sed -E "s|^([[:space:]]*FDT[[:space:]]+).*|\\1/consoles/dtb/$KERNEL/$DTB|" "$CONF" > "$B/extlinux/extlinux.conf"
  grep -q "/consoles/dtb/$KERNEL/$DTB" "$B/extlinux/extlinux.conf" || die "extlinux.conf ma neznamy format"
else
  grep -q "$DTB" "$CONF" || die "boot.ini ma neznamy format"
  cp "$CONF" "$B/boot.ini"
  cp "$T" "$B/$DTB"
fi

info "klient GeForce NOW"
UIDGID=$(stat -c %u:%g "$R/home/ark")
need=$(du -sm "$APP" | cut -f1); free=$(df -Pm "$R" | awk 'NR==2{print $4}')
[ "$free" -gt $((need + 50)) ] || die "v systemovem oddilu je jen $free MB volnych"
rm -rf "$R/opt/opennow"
cp -r "$APP" "$R/opt/opennow"
install -m 644 "$P/stream.json" "$R/opt/opennow/stream.json"
install -m 755 "$P/gfn-run.sh" "$P/gfn-boot.sh" "$R/opt/opennow/"
chmod 755 "$R/opt/opennow/opennow-handheld" "$R/opt/opennow/opennow-core"
install -m 755 "$P/GeForce NOW.sh" "$P/GeForce NOW - autostart.sh" "$R/opt/system/"
mkdir -p "$R/opt/opennow/data"
chown -R "$UIDGID" "$R/opt/opennow" "$R/opt/system/GeForce NOW.sh" "$R/opt/system/GeForce NOW - autostart.sh"
chmod 700 "$R/opt/opennow/data"
mkdir -p "$R/etc/systemd/system/emulationstation.service.d"
install -m 644 "$P/10-geforcenow.conf" "$R/etc/systemd/system/emulationstation.service.d/"

[ -e "$R/usr/share/zoneinfo/Europe/Prague" ] && ln -sfn /usr/share/zoneinfo/Europe/Prague "$R/etc/localtime"

sync
umount "$R"; umount "$B"
OK=1
info "hotovo: $OUT ($(du -h --apparent-size "$OUT" | cut -f1))"
