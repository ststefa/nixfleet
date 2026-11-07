# Wyse live boot rehearsal

## Scope and current status

`installers/wy-q1rs-live.nix` defines a separate minimal NixOS live image using
the locked stable input. It does not import the installed Wyse configuration or
Disko. Its filesystems are the live media and RAM overlay; no SSD filesystem or
swap device is configured. It does not run partitioning or installation services.
This is not a write blocker: root can still modify disks manually.

The image provides serial output on `ttyS0` at 115200 baud, local installer login
as `nixos` with passwordless sudo, DHCP, and root SSH access with the supplied
public key. SSH password and keyboard-interactive authentication are disabled.
The installed system's custom serial getty is unchanged.

The ISO has been evaluated locally but has not yet been built or boot-tested.

## Existing firmware and recovery path

The physical host reports 7.6 GiB RAM and Secure Boot disabled. Its current UEFI
entry is `0008`, pointing to `EFI/proxmox/shimx64.efi` on the Samsung SSD. Do not
change BootOrder or reuse the old USB entries: they refer to other media.

The first visible interface is Proxmox GRUB on the serial console. The image
therefore contains `/boot/nixfleet-live.cfg`, a direct boot script for the existing
GRUB. This avoids requiring a visible firmware menu or serial support in the
stock ISO's EFI menu. Selecting it interrupts Proxmox until the next reboot.
Shut down guests cleanly before the physical boot rehearsal.

## Build using a temporary Proxmox VM

Create a separate VM through the Proxmox web UI. Its console is available in the
browser through noVNC; a physical monitor is not required. Use an unused VM ID,
name `nixfleet-builder`, 2 vCPUs, 4096 MiB RAM, and a new 32 GiB virtual disk.
Check that the chosen storage has enough actual free capacity, including room for
ISO downloads. Use the existing LAN bridge with a VirtIO NIC. Do not pass through
the Samsung SSD, eMMC, storage controllers, or existing VM disks.

Install current Debian stable amd64 from its official installer ISO using the
virtual console. Guided partitioning may use the builder VM's entire new virtual
disk. Select SSH server and standard system utilities, without a desktop. Create
a normal user with sudo access. The builder's own firmware can use Proxmox's
default settings; it does not determine the physical host's eventual boot mode.

Inside the builder VM, as that user:

```sh
sudo apt-get update
sudo apt-get install curl xz-utils ca-certificates git sudo
curl --proto '=https' --tlsv1.2 -L https://nixos.org/nix/install -o /tmp/install-nix
sh /tmp/install-nix --daemon
```

Follow the official Nix installer's prompts, then log out and back in and check
`nix --version`. These commands belong in the VM, not on the Proxmox host.

Copy the current workspace, including uncommitted files, from the Mac. Replace
`USER` and `BUILDER_IP` with the VM's user and address:

```sh
tar -C /Users/steinert/workspace/nix/nixfleet --exclude=.git -czf /tmp/nixfleet-source.tar.gz .
scp /tmp/nixfleet-source.tar.gz USER@BUILDER_IP:~/
```

Inside the builder VM:

```sh
mkdir -p ~/nixfleet
tar -xzf ~/nixfleet-source.tar.gz -C ~/nixfleet
cd ~/nixfleet
nix --extra-experimental-features 'nix-command flakes' build \
  "path:$PWD#wy-q1rs-live" --out-link result-live --max-jobs 1 --cores 2
nix --extra-experimental-features 'nix-command flakes' build \
  "path:$PWD#nixosConfigurations.wy-q1rs.config.system.build.toplevel" \
  --no-link --max-jobs 1 --cores 2
cp -L result-live/iso/nixfleet-wy-q1rs-live.iso ~/nixfleet-wy-q1rs-live.iso
sha256sum ~/nixfleet-wy-q1rs-live.iso
```

Using `path:` includes the copied files without requiring a Git commit or staging.
Keep both pinned input revisions and `flake.lock` unchanged. If evaluation or a
build fails, stop and inspect the error rather than changing package versions.

Back on the Mac:

```sh
scp USER@BUILDER_IP:~/nixfleet-wy-q1rs-live.iso ~/Downloads/
shasum -a 256 ~/Downloads/nixfleet-wy-q1rs-live.iso
```

Compare the two hashes. The VM and its build outputs are stored on Proxmox's SSD;
copy any desired artifacts off the host before the eventual SSD replacement.

## Prepare the USB stick

Write the ISO as a raw bootable image, not as a regular file on a filesystem.
Identify the removable device and its capacity first. The write erases that USB
device. No raw-device write command is provided until the actual stick has been
identified, to avoid confusing it with an internal disk.

Insert the prepared stick into the Wyse while Proxmox is still running. Confirm
that it exposes an ISO9660 filesystem labelled `NIXFLEET_LIVE`, distinct from the
Samsung SSD and eMMC. This check also needs to be repeated inside GRUB.

## One-time boot from the existing GRUB

After cleanly shutting down guests, reboot with the serial terminal connected at
115200 8N1. Stop the Proxmox GRUB countdown and press `c` for its command line.
Enter the following read-only discovery commands:

```text
insmod part_gpt
insmod part_msdos
insmod iso9660
search --no-floppy --label NIXFLEET_LIVE --set=live
echo $live
ls ($live)/boot/nixfleet-live.cfg
```

Only if the file is found, start the live environment:

```text
configfile ($live)/boot/nixfleet-live.cfg
```

The script sets serial input/output and loads the live kernel and initrd. It does
not save a menu entry or modify the installed GRUB configuration. If discovery
fails, do not guess a drive number or change firmware settings: return to the
Proxmox menu with Escape, or reboot without the USB stick. Whether this GRUB can
access the USB media is a hardware test, not yet a confirmed result.

Booting the ISO directly through UEFI is an alternative if available. Its default
entry boots after five seconds with serial kernel output enabled; its stock EFI
menu itself may remain invisible on this serial connection.

## Checks in the live environment

At the local/serial console use the standard installer account `nixos`, with
passwordless sudo. Check:

```sh
hostname
cat /proc/cmdline
ip -br address
ip route
lsblk -o NAME,SIZE,MODEL,SERIAL,TYPE,FSTYPE,MOUNTPOINTS
findmnt
swapon --show
readlink -f /dev/disk/by-id/ata-SAMSUNG_MZNLN128HAHQ-000H1_S3T8NA1M162975
test -d /sys/firmware/efi && echo UEFI || echo BIOS
```

Expect hostname `wy-q1rs-live`, serial kernel parameters, a working LAN address,
no active swap, and no Proxmox SSD filesystems mounted. Do not mount its filesystems
or run `disko`, `nixos-install`, formatting commands, or disk-writing tests.
Record the live SSH host key fingerprint locally before connecting over SSH:

```sh
sudo ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
```

From the Mac, use its DHCP address with a separate SSH host-key alias:

```sh
ssh -o HostKeyAlias=wy-q1rs-live root@LIVE_IP
```

Compare the fingerprint before accepting it. This keeps the Proxmox host's saved
SSH identity separate. Then inspect the journal for NIC or storage errors.

## Rehearse recovery before installation

Shut down the live environment with `sudo poweroff`, remove the stick, and power
the Wyse on. Verify that Proxmox and its serial console return through the existing
boot entry. Keep the tested stick as a recovery medium.

Passing this rehearsal confirms the live kernel, serial access, networking, disk
detection and the Proxmox return path. It does not prove booting the final NixOS
installation from the SSD or the serial-login behavior of the installed system.
Those remain separate checks after an explicitly approved installation.

## Sources

- [Proxmox web interface and VM console](https://github.com/proxmox/pve-docs/blob/master/pve-gui.adoc)
- [Debian installation media](https://www.debian.org/distrib/)
- [Official Nix installation](https://nixos.org/download/)
- [NixOS live media implementation](https://github.com/NixOS/nixpkgs/blob/nixos-26.05/nixos/modules/installer/cd-dvd/iso-image.nix)
