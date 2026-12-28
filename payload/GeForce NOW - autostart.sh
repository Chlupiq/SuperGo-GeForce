#!/bin/bash
F=/opt/opennow/autostart.off
if [ -e "$F" ]; then rm -f "$F"; M="Autostart GeForce NOW: ZAPNUTO"; else touch "$F"; M="Autostart GeForce NOW: VYPNUTO"; fi
printf '\033c\n\n   %s\n' "$M" | sudo tee /dev/tty1 >/dev/null
sleep 3
