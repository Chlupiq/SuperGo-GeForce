#!/bin/bash
# ExecStartPre pro emulationstation.service: jednou po startu pusti GeForce NOW.
# Po ukonceni klienta nabehne bezne menu. Vzdy konci 0, aby menu nabehlo.
MARK=/dev/shm/gfn-booted
JOY=/dev/input/by-path/platform-odroidgo3-joypad-event-joystick
[ -e "$MARK" ] && exit 0
[ -e /opt/opennow/autostart.off ] && exit 0
# Prvni start: rozsirovani karty jeste neprobehlo.
[ -e /boot/clone.sh ] && exit 0
touch "$MARK"

# Drzene R1 = preskocit GeForce NOW. evtest vraci 10, kdyz je tlacitko stisknute.
r1() { evtest --query "$JOY" EV_KEY BTN_TR >/dev/null 2>&1; [ $? -eq 10 ]; }
online() { [ -n "$(ip -4 route show default 2>/dev/null)" ]; }

say() { printf '\033c\n\n   %s\n' "$1" | sudo tee /dev/tty1 >/dev/null 2>&1; }
say "GeForce NOW: cekam na Wi-Fi (R1 = menu)"
for _ in $(seq 1 25); do
  r1 && { say ""; exit 0; }
  online && break
  sleep 1
done
r1 && { say ""; exit 0; }
if ! online; then
  say "Wi-Fi neni pripojena. Nastav ji v menu Options."
  sleep 4
  exit 0
fi
say ""
/opt/opennow/gfn-run.sh
exit 0
