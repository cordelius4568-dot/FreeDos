#!/bin/sh
# Inside the Alpine chroot: musl -> busybox -> zfs tools -> Metro shell
set -eu
cd /src; J=$(nproc)
tar xzf musl-1.2.6.tar.gz
(cd musl-1.2.6 && ./configure --prefix=/usr --syslibdir=/lib && make -j$J && make install)

tar xjf busybox-1.38.0.tar.bz2
cd busybox-1.38.0
make defconfig
off() { sed -i "s/^CONFIG_$1=.*/# CONFIG_$1 is not set/" .config; }
# No network applets (wget, telnet, ftp, dhcp, ntp...) are built
for s in $(sed -nE 's/^(menu)?config +//p' networking/Config.in networking/udhcp/Config.in); do off "$s"; done
for s in FEATURE_MOUNT_NFS SYSLOGD KLOGD LOGGER; do off $s; done
sed -i 's/^# CONFIG_STATIC is not set/CONFIG_STATIC=y/' .config
{ yes "" || true; } | make oldconfig >/dev/null
make -j$J
cp busybox /src/busybox
cd /src

tar xzf zfs-2.4.5.tar.gz
cd zfs-2.4.5
./configure --with-config=user --prefix=/usr --sysconfdir=/etc --sbindir=/sbin --libdir=/usr/lib \
  --with-udevdir=/lib/udev --disable-systemd --disable-pyzfs
make -j$J
make install DESTDIR=/out
rm -rf /out/usr/include /out/usr/share/man /out/usr/share/zfs/zfs-tests
cd /src
gcc -O2 -Wall -fstack-protector-strong -D_FORTIFY_SOURCE=2 -fPIE -pie metro.c -o metro $(pkg-config --cflags --libs gtk+-3.0)
