# Join a machine to Nixfleet

Choose the starting point that matches the machine. Both paths finish with the same checks and handover to Comin.

| Starting point | Procedure |
| --- | --- |
| New machine with a disk you can erase | Start below with the installer USB drive |
| Existing NixOS installation | [Migrate the installed system](../hosts/example/README.md) and preserve its filesystems |
| Fleet configuration already active | [Commission the host](#commission-the-host) |

## Install from scratch

This example uses an x86_64 machine with UEFI, wired DHCP and one unencrypted system disk. For other hardware, choose compatible installation media, [boot](storage.md#boot-profiles) and [network](network.md) profiles. Check the [Raspberry Pi firmware requirements](storage.md#keeping-a-compatible-nixos-release-on-raspberry-pi) before adapting this procedure to a board.

Use a workstation with Git, SSH, Nix and Just. Start with a current checkout of the fleet repository. Replace `my-host`, `admin` and the example addresses throughout. Keep console access until the installed machine accepts a second SSH login.

### 1. Prepare the USB drive on the workstation

Download the [NixOS minimal ISO](https://nixos.org/download/) for the target architecture. Set `iso` to the downloaded file. Compare the SHA-256 digest with the published checksum for that exact image. Stop if they differ.

```sh
iso="$HOME/Downloads/nixos-minimal.iso"
if command -v sha256sum >/dev/null; then sha256sum "$iso"; else shasum -a 256 "$iso"; fi
```

**Writing the image erases the entire USB drive.** Compare the device list before and after inserting it. Verify the size and model and select the whole removable device. Replace the placeholders only after identifying the stick.

On macOS, use `diskutil list external physical` to identify the disk. Use its raw device for the write.

```sh
diskutil unmountDisk /dev/diskN &&
  sudo dd if="$iso" of=/dev/rdiskN bs=4m &&
  sync && diskutil eject /dev/diskN
```

On Linux, run `lsblk -o NAME,SIZE,MODEL,TRAN,MOUNTPOINTS`. Unmount each mounted partition on the stick before writing.

```sh
sudo dd if="$iso" of=/dev/sdX bs=4M status=progress conv=fsync
```

### 2. Boot the live system and identify the target

Connect Ethernet and select the USB drive's UEFI entry in the firmware boot menu. At the live console, verify that the EFI directory exists, the network has a route and DNS works.

```sh
ls /sys/firmware/efi
ip -br address
ip route
getent hosts cache.nixos.org
lsblk -o NAME,SIZE,MODEL,SERIAL,TRAN,FSTYPE,UUID,MOUNTPOINTS
ls -l /dev/disk/by-id/
```

Record the Ethernet interface and the whole system disk's stable `by-id` path. Match the model, size and serial. Exclude the installer, mounted disks and partition links. Back up any data you need before continuing.

For temporary SSH access on a trusted network, set a password for the live user and display the host key fingerprint at the console.

```sh
sudo passwd nixos
sudo systemctl start sshd
sudo ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
```

### 3. Prepare the host on the workstation

From the repository root, use the live address and verify the SSH fingerprint against the console. The separate known-hosts file keeps the temporary identity apart from the installed machine.

```sh
live=nixos@192.0.2.10
live_keys=$(mktemp)
ssh -o UserKnownHostsFile="$live_keys" "$live" hostname
cp -R hosts/example hosts/my-host
ssh -o UserKnownHostsFile="$live_keys" "$live" \
  'sudo nixos-generate-config --show-hardware-config --no-filesystems' \
  > hosts/my-host/hardware-configuration.nix
```

Inspect the generated file. Keep the actual hardware and initrd settings. Disko will supply the filesystem mounts. Review the copied `network.nix` against the recorded interface and set `system.stateVersion` in `configuration.nix` to the NixOS release being installed from the flake. The ISO version can differ. The standard profile matches `enp1s0` by default. See the [interface override](../hosts/example/network.nix) if your interface has another name.

Create `hosts/my-host/disk-config.nix` with the verified disk identifier. This layout gives the EFI partition 1 GiB and uses the rest for the root filesystem. Keep [additional disks](storage.md#add-a-data-disk) separate.

```nix
{
  disko.devices.disk.main = {
    type = "disk";
    device = "/dev/disk/by-id/REPLACE-WITH-VERIFIED-DISK";
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };
        root = {
          size = "100%";
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/";
          };
        };
      };
    };
  };
}
```

In the copied `hosts/my-host/configuration.nix`, add `inputs` to the module arguments, add the two Disko entries to its existing `imports` list, and set the temporary overrides below. Keep the existing boot, network and firewall imports. The overrides keep activation under manual control during setup.

```nix
# Add to the existing imports list:
inputs.disko.nixosModules.disko
./disk-config.nix

# Add to the module configuration:
nixfleet.services.comin.deployConfirmer.mode = "manual";
nixfleet.services.comin.reboot.enable = false;
```

Check that the selected administrator’s public key is authorized. Defer services that require credentials until the host can retrieve them. Follow [Register and publish](../hosts/example/README.md#register-and-publish) through the Git push. The overrides above are already in place. Continue only after a successful push.

### 4. Transfer the published revision

On the workstation, use the same shell as in step 3. Record the commit and checksum. The archive contains only committed files. This lets the installer build the chosen revision before the host has a deploy key.

```sh
git rev-parse HEAD
archive=$(mktemp)
git archive --format=tar.gz -o "$archive" HEAD
if command -v sha256sum >/dev/null; then sha256sum "$archive"; else shasum -a 256 "$archive"; fi
scp -o UserKnownHostsFile="$live_keys" "$archive" "$live:my-host.tar.gz"
ssh -o UserKnownHostsFile="$live_keys" "$live"
```

In the live SSH session, compare `sha256sum my-host.tar.gz` with the workstation digest. Continue only on a match.

```sh
mkdir ~/nixfleet-install && tar -xzf my-host.tar.gz -C ~/nixfleet-install
cd ~/nixfleet-install
cat hosts/my-host/disk-config.nix
```

### 5. Inspect and initialize the system disk

On the live system, run the locked Disko tool against the single disk file. The dry run builds the script and prints its path without executing it.

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run \
  --inputs-from "path:$PWD" disko -- \
  --mode destroy,format,mount --dry-run ./hosts/my-host/disk-config.nix
```

Read the printed script. Resolve the configured device with `readlink -f` and repeat `lsblk` from step 2. Stop unless the only target is the verified, unused system disk and `/mnt` is free.

**The next command destroys the existing partition table and filesystems on that disk. Run it once for a fresh installation.**

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run \
  --inputs-from "path:$PWD" disko -- \
  --mode destroy,format,mount ./hosts/my-host/disk-config.nix
```

Verify `findmnt /mnt` and `findmnt /mnt/boot` against `lsblk -f`. Expect ext4 and vfat on the intended disk. If installation fails later, fix the failure and reuse the mounts. After restarting the live environment, restore the reviewed source and use only `--mode mount` for the existing layout.

### 6. Install and boot

From the same directory on the live system, install the host directly from the flake. Set the installed root password when prompted and keep it available for console recovery.

```sh
sudo nixos-install --flake "path:$PWD#my-host"
```

Only after a successful installation, run `sudo poweroff`, remove the USB drive and start the machine from its system disk. At the installed console, log in as root and run `ip -br address` and `ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub` to verify the address and the new SSH host key fingerprint. Configure the workstation’s SSH alias `my-host` with the installed address and administrator account. Check that `ssh my-host` connects as `admin`. The fleet commands use this alias. Verify this new identity independently of the live session.

## Commission the host

Start here after the first installed boot or after [migrating an existing host](../hosts/example/README.md#test-the-migration). Keep manual confirmation enabled and automatic reboots disabled until verification is complete.

### Check the running system

On the host, verify the hostname, mounts, DNS, sudo and required services. Test a second SSH connection before closing the original session. Comin may report authentication failures until you register its public key.

```sh
hostname -s
nixos-version
findmnt /
findmnt /boot
sudo -n true
systemctl --failed
sudo systemctl status comin-ssh-key comin --no-pager
sudo cat /var/lib/comin/ssh/id_ed25519.pub
```

### Authorize Git and provision secrets

In the fleet repository's Forgejo settings, add the displayed public key as a **read-only deploy key** named for this host. Leave the private key on the machine. Verify the Git server's SSH host key against the [site policy](../site/services/comin.nix).

[Provision the host's OpenBao AppRole](secrets.md#provision-the-host-identity) from the workstation. Confirm that required files exist and their consumers can read them. Keep wired access until any Wi-Fi credentials have been delivered.

### Verify the first managed deployment

On the host, request a fetch and wait for the intended build to finish.

```sh
sudo comin fetch
sudo comin status
sudo comin confirmation show
```

Compare the pending commit with the published revision. If the branch advanced, review the intervening changes before proceeding. When the expected deployment awaits approval, run `sudo comin confirmation accept`. Check the **Deployer** result with `sudo comin status`. If no approval appears, check the [deployment state](deployment.md#follow-a-deployment) before taking action.

Reboot in a maintenance window. Verify SSH, mounts, required services and the booted kernel. From the workstation, run `git fetch origin` and `just status origin/main`. The host should report `applied` or `already current`. Keep recovery media and backups until these checks pass.

### Enable normal operation

Remove the two temporary overrides in the host's `configuration.nix` to adopt the site's [activation and reboot policies](lifecycle.md#choose-when-changes-take-effect). Run `just eval`, review and publish the change. Approve this transition under the still-active manual policy. Verify the new revision and any required reboot before enabling additional roles.

Further reading includes the [NixOS installation manual](https://nixos.org/manual/nixos/stable/#ch-installation) and the [Disko quick start](https://github.com/nix-community/disko/blob/master/docs/quickstart.md).
