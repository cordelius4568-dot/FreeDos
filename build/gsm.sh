#!/bin/sh
# Inside the builder chroot: GNOME System Monitor, without web links or Help.
set -eu
cd /src
unzip -qo gnome-system-monitor-51_1.zip
cd gnome-system-monitor-51.1
# web links and remote screenshots in the About data
sed -i -e '/<url type=/d' -e '/<screenshots>/,/<\/screenshots>/d' data/org.gnome.SystemMonitor.metainfo.xml.in.in
sed -i '/<vendor_url>/d' data/org.gnome.gnome-system-monitor.policy.in.in
# Help menu entries and the F1 shortcut
awk '/<item>/{buf=$0; initem=1; next}
     initem{buf=buf ORS $0; if(/<\/item>/){initem=0; if(buf !~ /app\.help/) print buf}; next}
     {print}' data/menus.ui > menus.tmp && mv menus.tmp data/menus.ui
sed -i '/set_accel_for_action ("app.help"/d' src/application.cpp
sed -i "/^subdir('help')/d" meson.build
if grep -qE '<url |app\.help' data/*.in data/menus.ui; then echo "links left"; exit 1; fi
meson setup _b --prefix=/usr --buildtype=release -Db_lto=false -Dsystemd=false -Ddevelopment=false
meson compile -C _b
DESTDIR=/out meson install -C _b --no-rebuild
