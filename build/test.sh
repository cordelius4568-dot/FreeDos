#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
truncate -s 1G work/test.img
timeout 900 qemu-system-x86_64 -accel kvm -accel tcg -m 4G -smp 2 -nic none -display none -no-reboot \
  -serial file:out/qemu-test.log -kernel out/vmlinuz -initrd out/initrd.zst \
  -append "console=ttyS0 metro.test panic=-1" -drive file=work/test.img,if=virtio,format=raw || true
cat out/qemu-test.log
grep -q METRO-TEST-OK out/qemu-test.log
