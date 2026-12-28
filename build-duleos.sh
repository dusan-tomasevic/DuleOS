#!/bin/bash
# DuleOS builder - pokreni na Debian 13 (trixie):  sudo bash build-duleos.sh
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "Pokreni sa sudo"; exit 1; }
apt-get update && apt-get install -y live-build

mkdir -p duleos && cd duleos
lb clean --purge 2>/dev/null || true
lb config \
  --distribution trixie --architectures amd64 \
  --binary-images iso-hybrid \
  --archive-areas "main contrib non-free-firmware" \
  --debian-installer none \
  --iso-volume DuleOS --iso-application DuleOS \
  --bootappend-live "boot=live components username=dule hostname=duleos"

mkdir -p config/package-lists config/includes.chroot/{usr/local/bin,usr/share/backgrounds,etc/lightdm,etc/skel/.config/autostart,etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml,usr/share/applications}
I=config/includes.chroot

cat > config/package-lists/duleos.list.chroot <<'PKG'
task-xfce-desktop
lightdm
lightdm-gtk-greeter
network-manager-gnome
firmware-linux
firmware-iwlwifi
firmware-realtek
calamares
calamares-settings-debian
arc-theme
papirus-icon-theme
librsvg2-common
firefox-esr
geany
git
curl
build-essential
nodejs
npm
python3
python3-gi
gir1.2-gtk-3.0
php-cli
sqlite3
default-jdk
rustc
cargo
lua5.4
PKG

cat > $I/usr/share/backgrounds/duleos.svg <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080">
  <defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#0f172a"/><stop offset="1" stop-color="#1e3a8a"/>
  </linearGradient></defs>
  <rect width="1920" height="1080" fill="url(#g)"/>
  <text x="960" y="570" text-anchor="middle" font-family="sans-serif" font-size="110" font-weight="bold" fill="#e2e8f0">Dule<tspan fill="#38bdf8">OS</tspan></text>
</svg>
SVG

cat > $I/etc/lightdm/lightdm-gtk-greeter.conf <<'CFG'
[greeter]
background=/usr/share/backgrounds/duleos.svg
theme-name=Arc-Dark
icon-theme-name=Papirus-Dark
CFG

cat > $I/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml <<'XML'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="Arc-Dark"/>
    <property name="IconThemeName" type="string" value="Papirus-Dark"/>
  </property>
</channel>
XML

cat > $I/usr/local/bin/duleos-wallpaper <<'SH'
#!/bin/sh
sleep 3
for m in $(xrandr | awk '/ connected/{print $1}'); do
  p=/backdrop/screen0/monitor$m/workspace0
  xfconf-query -c xfce4-desktop -p $p/last-image -n -t string -s /usr/share/backgrounds/duleos.svg
  xfconf-query -c xfce4-desktop -p $p/image-style -n -t int -s 5
done
SH

cat > $I/usr/local/bin/duleos-welcome <<'PY'
#!/usr/bin/env python3
import os, subprocess, gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk

def term(cmd):
    subprocess.Popen(["xfce4-terminal", "--hold", "-x", "bash", "-c", cmd])

def vscode(_):
    term("curl -L -o /tmp/code.deb 'https://code.visualstudio.com/sha/download?build=stable&os=linux-deb-x64'"
         " && sudo apt update && sudo apt install -y /tmp/code.deb")

def server(_):
    d = os.path.expanduser("~/Projekti")
    os.makedirs(d, exist_ok=True)
    term(f"cd '{d}' && echo 'http://localhost:8000' && python3 -m http.server 8000 --bind 127.0.0.1")

def install(_):
    subprocess.Popen(["pkexec", "calamares"])

win = Gtk.Window(title="Dobrodošao u DuleOS")
win.set_default_size(380, 260)
win.set_border_width(20)
box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
title = Gtk.Label()
title.set_markup("<span size='xx-large' weight='bold'>DuleOS</span>")
box.pack_start(title, False, False, 8)
for text, fn in [("Instaliraj VS Code", vscode), ("Pokreni lokalni server", server),
                 ("Instaliraj DuleOS na disk", install)]:
    b = Gtk.Button(label=text)
    b.connect("clicked", fn)
    box.pack_start(b, False, False, 0)
win.add(box)
win.connect("destroy", Gtk.main_quit)
win.show_all()
Gtk.main()
PY
chmod +x $I/usr/local/bin/duleos-*

for n in welcome wallpaper; do
cat > $I/etc/skel/.config/autostart/duleos-$n.desktop <<DESK
[Desktop Entry]
Type=Application
Name=DuleOS $n
Exec=/usr/local/bin/duleos-$n
DESK
done
cp $I/etc/skel/.config/autostart/duleos-welcome.desktop $I/usr/share/applications/

lb build
echo "Gotovo: $(pwd)/*.iso"
