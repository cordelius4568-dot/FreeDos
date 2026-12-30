#!/bin/bash
# Main build: kernel (+built-in ZFS), musl, busybox, userland, ISO.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
W=$ROOT/work; OUT=$ROOT/out
KVER=${KVER:-6.18.71}; METRO_USER=${METRO_USER:-Ahu}
ALPINE=3.25; ALPINE_REL=3.25.1
AURL=https://dl-cdn.alpinelinux.org/alpine/v$ALPINE/releases/x86_64
[[ $KVER =~ ^6\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid kernel version"; exit 1; }
[[ $METRO_USER =~ ^[A-Za-z][A-Za-z0-9_]{0,30}$ ]] || { echo "Invalid user name"; exit 1; }
[[ $METRO_USER != root && $METRO_USER != Public ]] || { echo "Reserved name"; exit 1; }
rm -rf "$W" "$OUT"; mkdir -p "$W" "$OUT"
(cd "$ROOT/sources" && sha256sum -c SHA256SUMS)

echo "== Kernel $KVER"
cd "$W"
K=https://cdn.kernel.org/pub/linux/kernel/v6.x
curl -fsSLO "$K/linux-$KVER.tar.xz"
curl -fsSL "$K/sha256sums.asc" | grep " linux-$KVER.tar.xz\$" | sha256sum -c -
tar xf "linux-$KVER.tar.xz"
KS=$W/linux-$KVER
make -C "$KS" defconfig
make -C "$KS" -j"$(nproc)" prepare
tar xf "$ROOT/sources/zfs-2.4.5.tar.gz"
(cd zfs-2.4.5 && ./configure --enable-linux-builtin --with-config=kernel \
   --with-linux="$KS" --with-linux-obj="$KS" && ./copy-builtin "$KS")
# ZFS built-in objects carry .eh_frame (unused: the kernel unwinds with ORC); discard it at link time
sed -i 's|^\tDISCARDS$|\t/DISCARD/ : { *(.eh_frame) }\n\tDISCARDS|' "$KS/arch/x86/kernel/vmlinux.lds.S"
grep -qF '*(.eh_frame)' "$KS/arch/x86/kernel/vmlinux.lds.S" || { echo "linker script patch failed"; exit 1; }
(cd "$KS" && scripts/kconfig/merge_config.sh -m .config "$ROOT/config/kernel.fragment" && make olddefconfig)
for o in ZFS FAT_DEFAULT_UTF8 LOCK_DOWN_KERNEL_FORCE_CONFIDENTIALITY BLK_DEV_INITRD RD_ZSTD UNIX DRM_SIMPLEDRM; do
  grep -qx "CONFIG_$o=y" "$KS/.config" || { echo "MISSING: $o"; exit 1; }
done
for o in INET WIRELESS WLAN BT RFKILL NETDEVICES MODULES SOUND SWAP NFC; do
  ! grep -q "^CONFIG_$o=[ym]" "$KS/.config" || { echo "SHOULD BE DISABLED: $o"; exit 1; }
done
make -C "$KS" -j"$(nproc)" bzImage
cp "$KS/.config" "$OUT/kernel.config"

echo "== Alpine (musl) root filesystems"
curl -fsSLO "$AURL/alpine-minirootfs-$ALPINE_REL-x86_64.tar.gz"
curl -fsSLO "$AURL/alpine-minirootfs-$ALPINE_REL-x86_64.tar.gz.sha256"
sha256sum -c "alpine-minirootfs-$ALPINE_REL-x86_64.tar.gz.sha256"
B=$W/builder; R=$W/rootfs
trap 'for d in "$B" "$R"; do umount -R "$d/proc" "$d/dev" 2>/dev/null || true; done' EXIT
for d in "$B" "$R"; do
  mkdir -p "$d"; tar xzf "alpine-minirootfs-$ALPINE_REL-x86_64.tar.gz" -C "$d"
  cp /etc/resolv.conf "$d/etc/resolv.conf"
  mount -t proc proc "$d/proc"; mount --rbind /dev "$d/dev"; mount --make-rslave "$d/dev"
done

chroot "$B" /sbin/apk add --no-cache build-base linux-headers bash autoconf automake libtool \
  pkgconf gettext-dev meson unzip gtk4.0-dev gtkmm4-dev glibmm2.68-dev libadwaita-dev libgtop-dev librsvg-dev polkit-dev util-linux-dev zlib-dev openssl-dev libtirpc-dev attr-dev eudev-dev gtk+3.0-dev
mkdir -p "$B/src"; cp "$ROOT"/sources/*.tar.* "$ROOT/sources/gnome-system-monitor-51_1.zip" "$ROOT/build/gsm.sh" "$B/src/"; cp "$ROOT/src/metro.c" "$ROOT/build/chroot-build.sh" "$B/src/"
chroot "$B" /bin/sh /src/chroot-build.sh
chroot "$B" /bin/sh /src/gsm.sh

chroot "$R" /sbin/apk add --no-cache xorg-server xf86-input-libinput xinit xhost setxkbmap \
  eudev dbus gtk+3.0 openbox pcmanfm mousepad zathura zathura-pdf-mupdf adwaita-icon-theme \
  font-opensans font-dejavu gtk4.0 gtkmm4 glibmm2.68 libadwaita libgtop librsvg glib tzdata kbd-bkeymaps libtirpc libuuid libblkid libcrypto3 zlib libintl

echo "== Install our own builds"
tar -C "$B/out" -cf - . | tar -C "$R" --keep-directory-symlink -xf -
# musl 1.2.6 (from source) replaces Alpine's
cp "$B/usr/lib/libc.so" "$R/lib/ld-musl-x86_64.so.1.new"
chmod 755 "$R/lib/ld-musl-x86_64.so.1.new"
mv "$R/lib/ld-musl-x86_64.so.1.new" "$R/lib/ld-musl-x86_64.so.1"
S32=$R/C/Windows/System32
mkdir -p "$S32"/{drivers,en-US,wbem} "$R"/C/Windows/{config,Logs,Temp,Microsoft.NET} \
  "$R/C/Program Files/Common Files/Metro" "$R/C/Program Files/Windows Defender" "$R/C/Users" "$R/C/USB"
install -m755 "$B/src/busybox" "$S32/busybox"
rm -f "$R/bin/busybox"; ln -s /C/Windows/System32/busybox "$R/bin/busybox"
chroot "$R" /bin/busybox --install -s
install -m755 "$B/src/metro" "$R/C/Program Files/Common Files/Metro/metro"
cp -a "$ROOT/overlay/." "$R/"
find "$S32" -maxdepth 1 -type f -exec chmod 755 {} +
ln -sf /C/Windows/System32/startup "$R/init"

echo "== Metro theme"
unzip -q "$ROOT/sources/Windows-8-Metro-master.zip" -d "$W/theme"
T=$R/usr/share/themes/Windows-8-Metro; mkdir -p "$T"
cp -a "$W"/theme/*/{gtk-3.0,openbox-3,index.theme,LICENSE.md} "$T/"
mkdir -p "$R/etc/gtk-3.0" "$R/etc/xdg/openbox"
printf '[Settings]\ngtk-theme-name=Windows-8-Metro\ngtk-font-name=Open Sans 11\ngtk-icon-theme-name=Adwaita\ngtk-recent-files-enabled=false\n' > "$R/etc/gtk-3.0/settings.ini"
sed -i -e 's|<name>Clearlooks</name>|<name>Windows-8-Metro</name>|' \
  -e 's|</keyboard>|<keybind key="W-d"><action name="ToggleShowDesktop"/></keybind></keyboard>|' "$R/etc/xdg/openbox/rc.xml"
echo '<openbox_menu xmlns="http://openbox.org/3.4/menu"><menu id="root-menu" label="Metro"/></openbox_menu>' > "$R/etc/xdg/openbox/menu.xml"

chroot "$R" /usr/bin/glib-compile-schemas /usr/share/glib-2.0/schemas

echo "== System settings"
echo "$METRO_USER" > "$R/C/Windows/config/metro-user"
ln -s /C/Windows/config/metro-user "$R/etc/metro-user"
echo "root:x:0:0:root:/root:/bin/sh" > "$R/etc/passwd.new"
grep -v '^root:' "$R/etc/passwd" >> "$R/etc/passwd.new"
echo "$METRO_USER:x:1000:1000::/C/Users/$METRO_USER:/bin/sh" >> "$R/etc/passwd.new"
mv "$R/etc/passwd.new" "$R/etc/passwd"
echo "$METRO_USER:x:1000:" >> "$R/etc/group"
sed -i 's|^root:[^:]*:|root:!:|' "$R/etc/shadow"; echo "$METRO_USER:!::0:::::" >> "$R/etc/shadow"
cp "$R/usr/share/zoneinfo/Europe/Istanbul" "$R/etc/localtime"
head -c4 /dev/urandom > "$R/etc/hostid"

echo "== Remove package manager and network tools"
rm -rf "$R/sbin/apk" "$R"/lib/libapk* "$R"/usr/lib/libapk* "$R/lib/apk" "$R/etc/apk" \
  "$R/var/cache/apk" "$R/usr/bin/ssl_client" "$R/etc/resolv.conf" "$R/etc/network"
for d in "$B" "$R"; do umount -R "$d/proc" "$d/dev"; done

echo "== Dependency check"
mount -t proc proc "$R/proc"
XORG=/usr/libexec/Xorg; [ -e "$R$XORG" ] || XORG=/usr/bin/Xorg
for f in /sbin/zfs /sbin/zpool "$XORG" /usr/bin/openbox /usr/bin/pcmanfm /usr/bin/gnome-system-monitor "/C/Program Files/Common Files/Metro/metro"; do
  [ -e "$R$f" ] || { echo "Not found: $f"; exit 1; }
  chroot "$R" /lib/ld-musl-x86_64.so.1 --list "$f" >"$W/ldd.txt" 2>&1 || { cat "$W/ldd.txt"; exit 1; }
  if grep -E "Error (loading|relocating)" "$W/ldd.txt"; then exit 1; fi
done
umount "$R/proc"

echo "== initramfs and ISO"
mkdir -p "$W/iso/boot/grub"
cp "$KS/arch/x86/boot/bzImage" "$W/iso/boot/vmlinuz"
(cd "$R" && find . -print0 | cpio --null -o -H newc --quiet | zstd -T0 -19) > "$W/iso/boot/initrd.zst"
cp "$ROOT/config/grub.cfg" "$W/iso/boot/grub/grub.cfg"
grub-mkrescue -o "$OUT/metroos-$KVER.iso" "$W/iso"
cp "$W/iso/boot/vmlinuz" "$W/iso/boot/initrd.zst" "$OUT/"
(cd "$OUT" && sha256sum * > SHA256SUMS)
