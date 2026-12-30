# MetroOS: offline vault for confidential documents

## Build
1. `git push` this folder to a **private** GitHub repository (the ZFS archive exceeds the web upload limit).
2. Actions → **Build MetroOS** → Run workflow.
3. Verify `metroos-*.iso` against `SHA256SUMS`, then write it to a USB stick:
   `dd if=metroos-6.18.71.iso of=/dev/sdX bs=4M conv=fsync`

Secure Boot must be off. At least 4 GB of RAM is recommended.

## How it works
- The system boots from USB and runs entirely in RAM, so every boot is clean.
- The fixed disk holds only the encrypted ZFS pool `C` (AES-256-GCM). First boot creates it and **erases the chosen disk**.
- **Lock** takes a snapshot, exports the pool and asks for the passphrase again.
- **Win+D** returns to the Start screen.
- **Import from USB** mounts a removable drive read-only. There is no export.
- The keyboard layout is Turkish Q.

## Directories
    C:\
    ├── Windows
    │   ├── System32        busybox and system scripts
    │   │   ├── drivers     empty (drivers are built into the kernel)
    │   │   ├── en-US       empty
    │   │   └── wbem        empty
    │   ├── config          system settings
    │   ├── Logs            display log
    │   ├── Temp            temporary files
    │   └── Microsoft.NET   empty (no .NET)
    ├── Program Files
    │   ├── Common Files    Start screen (Metro)
    │   └── Windows Defender  empty (no antivirus is installed)
    └── Users
        └── Ahu          encrypted ZFS
            ├── Desktop
            └── Documents   2 copies

Everything outside `Users` lives in RAM. In Linux paths, `C:\Users` is `/C/Users`.

## Network and telemetry
System Monitor 51.1 is built from your source. No telemetry was found in it; its web links and Help entry are removed.
TCP/IP (`INET`), network drivers, Wi-Fi, Bluetooth, NFC and sound are disabled in the kernel, and the build checks this.
BusyBox has no network applets, and there is no package manager.

## Good to know
- musl, busybox and zfs are built from your archives. Xorg, GTK and the apps are prebuilt Alpine 3.25 packages
  (versions current at build time). Keep the ISO and SHA256SUMS to preserve the exact system.
- Back up the disk. `copies=2` is not a backup. A lost passphrase means lost data.
- On a system that is never updated, the main risks are physical access and files arriving by USB.
  Keep the boot stick safe and set a BIOS password.
- Snapshots accumulate: `zfs list -t snapshot`.
- ZFS (CDDL) is built into the kernel (GPL). This is for your own use; do not distribute the ISO.
