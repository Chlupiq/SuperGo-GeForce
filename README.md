# SuperGo-GeForce

Skript vezme hotový systém dArkOS4Clone a klienta OpenNOW a udělá z nich jeden obraz karty, který po zapnutí startuje rovnou do GeForce NOW.

**Stav:** stavba obrazu je otestovaná na zkušebním obrazu. Na skutečné konzoli to zatím nikdo nespustil. Použij jinou microSD kartu, než na které máš současný systém.

## Hotový ZIP z GitHubu

Actions → ROM GeForce NOW pro ODROID-GO Super → Run workflow. Po doběhnutí je dole na stránce běhu ke stažení ZIP `OGS-GeForceNOW` (7 dní). Zapíše ho Rufus nebo balenaEtcher.

## Co potřebuješ

- microSD aspoň 32 GB
- USB Wi-Fi adaptér na 5 GHz (konzole Wi-Fi nemá). Systém má ovladače pro RTL8821CU, RTL8812AU, RTL88x2BU a RTL8852BU.
- pro vlastní stavbu Linux nebo WSL2 s Ubuntu a asi 40 GB volného místa
- účet GeForce NOW

## Vlastní stavba

1. Stáhni nejnovější **dArkOS4Clone** (ne ArkOS4Clone): https://github.com/lcdyk0517/arkos4clone/releases
2. Stáhni ZIP klienta: https://github.com/OpenCloudGaming/OpenNOW-4Handhelds/releases
3. Ve složce s tímto README spusť:

```sh
sudo apt install device-tree-compiler xz-utils unzip
sudo bash postav-rom.sh dArkOS4Clone-20261126.img.xz OpenNOW.zip
```

4. `OGS-GeForceNOW.img` zapiš na kartu (Rufus nebo Win32 Disk Imager).

## První spuštění

1. Konzole rozšíří kartu a sama se několikrát restartuje. Nevypínej ji.
2. V menu Options nastav Wi-Fi a restartuj.
3. Naběhne GeForce NOW. Přihlásíš se kódem přes telefon.

Držením **R1** při startu GeForce NOW přeskočíš. Autostart se přepíná v Options, položka „GeForce NOW - autostart“.
Ve hře otevře **Select + X** nabídku; položka Stats ukáže skutečné FPS a datový tok.

## Nastavení výkonu

| Co | Hodnota | Proč |
|---|---|---|
| FPS | 60 | displej má 60 Hz, víc nezobrazí |
| Stream | 1280x720, H.264 | dekóduje ho hardware |
| Vykreslení | 854x480 | GPU převádí o 55 % méně pixelů než při 720p |
| Datový tok | 10 Mb/s | při sekání zkus 6 až 8 |
| CPU, GPU, RAM | plný takt | jen po dobu hraní |
| Úspora Wi-Fi | vypnutá | nižší zpoždění |

Volbu Render v nastavení klienta neměň. Hodnota 854x480 v jeho nabídce není; vrátíš ji v `/opt/opennow/stream.json`.

## Když něco nejde

- Log je v `/opt/opennow/log.txt`. Má v něm být `using Rockchip MPP` a `render limit 854x480`.
- Klient chodí jen s kernelem 4.4. Nepřepínej na 5.10.
- Aktualizace systému může přepsat opravu tlačítek. Pak postav obraz znovu.

OpenNOW je neoficiální klient, NVIDIA ho nepodporuje a může ho kdykoli přestat pouštět.
