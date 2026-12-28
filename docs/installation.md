# Join a machine to Nixfleet

Choose the starting point that matches the machine. Both paths finish with the same checks and handover to Comin.

| Starting point | Procedure |
| --- | --- |
| New machine with a disk you can erase | Start below with the installer USB drive |
| Existing NixOS installation | [Migrate the installed system](../hosts/example/README.md) and preserve its filesystems |
| Fleet configuration already active | [Commission the host](#commission-the-host) |

## Install from scratch

This example uses an x86_64 machine with UEFI, wired DHCP and one unencrypted system disk. For other hardware, choose compatible installation media, [boot](storage.md#boot-profiles) and [network](network.md) profiles. Check the [Raspberry Pi firmware requirements](storage.md#keeping-a-compatible-nixos-release-on-raspberry-pi) before adapting this procedure to a board.

The examples use these two machines:

| Machine | Example name | Purpose |
| --- | --- | --- |
| Workstation | `tux-terminal` | Contains the Nixfleet checkout and initiates the installation over SSH. |
| Target | `servus` | The machine being installed. It first runs the USB live system as `nixos` at `192.168.10.50`, then boots the installed system with administrator `admin`. |

Replace `tux-terminal`, `servus`, `admin` and the example address with your own values. The live address may change after installation. On `tux-terminal`, use a current checkout with Git, SSH, Nix and Just. Keep console access to `servus` until the installed machine accepts a second SSH login.

### 1. Prepare the USB drive on the workstation

On **`tux-terminal`**, download the [NixOS minimal ISO](https://nixos.org/download/) for the target architecture. Set `iso` to the downloaded file. Compare the SHA-256 digest with the published checksum for that exact image. Stop if they differ. Keep the same shell for the USB writing command so that `iso` remains set.

```sh
iso="$HOME/Downloads/nixos-minimal.iso"
sha256sum "$iso"
```

**Writing the image erases the entire USB drive.** Compare the device list before and after inserting it. Verify the size and model and select the whole removable device. Replace the placeholders only after identifying the stick.

On **`tux-terminal` running macOS**, use `diskutil list external physical` to identify the USB disk attached to `tux-terminal`. Use its raw device for the write.

```sh
diskutil unmountDisk /dev/diskN &&
  sudo dd if="$iso" of=/dev/rdiskN bs=4m &&
  sync && diskutil eject /dev/diskN
```

On **`tux-terminal` running Linux**, run `lsblk -o NAME,SIZE,MODEL,TRAN,MOUNTPOINTS` to identify the USB disk attached to `tux-terminal`. Unmount each mounted partition on the stick before writing.

```sh
sudo dd if="$iso" of=/dev/sdX bs=4M status=progress conv=fsync
```

### 2. Boot the live system and identify the target

Move the USB drive to **`servus`**, connect Ethernet and select the USB drive's UEFI entry in its firmware boot menu. Run the following at **`servus`'s live console**. Verify that the EFI directory exists, the network has a route and DNS works.

```sh
ls /sys/firmware/efi
ip -br address
ip route
getent hosts cache.nixos.org
lsblk -o NAME,SIZE,MODEL,SERIAL,TRAN,FSTYPE,UUID,MOUNTPOINTS
ls -l /dev/disk/by-id/
```

Record the Ethernet interface and the whole system disk's stable `by-id` path. Match the model, size and serial. Exclude the installer, mounted disks and partition links. Back up any data you need before continuing.

Still at **`servus`'s live console**, set a password for the live user and display the host key fingerprint for temporary SSH access on a trusted network.

```sh
sudo passwd nixos
sudo systemctl start sshd
sudo ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
```

### 3. Prepare the host on the workstation

On **`tux-terminal`**, from the repository root, use `servus`'s live address and verify the SSH fingerprint against the one displayed on its console. The separate known-hosts file keeps the temporary identity apart from the installed machine. The SSH command runs `nixos-generate-config` on `servus`; the `>` redirection writes its output into the checkout on `tux-terminal`.

```sh
live=nixos@192.168.10.50
live_keys=$(mktemp)
ssh -o UserKnownHostsFile="$live_keys" "$live" hostname
cp -R hosts/example hosts/servus
ssh -o UserKnownHostsFile="$live_keys" "$live" \
  'sudo nixos-generate-config --show-hardware-config --no-filesystems' \
  > hosts/servus/hardware-configuration.nix
```

On **`tux-terminal`**, inspect the generated file. The copied `configuration.nix` imports it directly. Keep the actual hardware and initrd settings. Disko will supply the filesystem mounts. Review the copied `network.nix` against the recorded interface and set `system.stateVersion` in `configuration.nix` to the NixOS release being installed from the flake. The ISO version can differ. The standard profile matches `enp1s0` by default. See the [interface override](../hosts/example/network.nix) if your interface has another name.

On **`tux-terminal`**, create `hosts/servus/disk-config.nix` with the disk identifier recorded on `servus`. This layout gives the EFI partition 1 GiB and uses the rest for the root filesystem. Keep [additional disks](storage.md#add-a-data-disk) separate.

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

Still on **`tux-terminal`**, edit the copied `hosts/servus/configuration.nix`: add `inputs` to the module arguments, add the two Disko entries to its existing `imports` list, and set the temporary overrides below. Keep the existing boot, network and firewall imports. The overrides keep activation under manual control during setup.

```nix
# Add to the existing imports list:
inputs.disko.nixosModules.disko
./disk-config.nix

# Add to the module configuration:
nixfleet.services.comin.deployConfirmer.mode = "manual";
nixfleet.services.comin.reboot.enable = false;
```

On **`tux-terminal`**, check that the selected administrator's public key is authorized on the installed host. This key is for your later SSH login to `servus`; it is separate from the key Comin will use to access the Git server.

Next, commit the host configuration on **`tux-terminal`** and use your existing Git server credentials to push it. Follow [Register and publish](../hosts/example/README.md#register-and-publish), substituting `servus` for that guide's `my-host`. The overrides above are already in place. A push to `main` is also visible to existing fleet hosts. Continue only after reviewing the commit and a successful push.

**`servus` does not need its own Git server credentials yet.** The next step transfers the committed files from `tux-terminal` to the live system. After the installed host first boots, Comin creates a separate SSH key on `servus`; register its public key for read-only access to the repository during [commissioning](#authorize-git-and-provision-secrets). Keep the private key on the host. Defer other services that require credentials until the host can retrieve them.

### 4. Transfer the published revision

On **`tux-terminal`**, use the same shell as in step 3 so that `live` and `live_keys` remain set. Record the commit and checksum. The archive contains only committed files. This lets the installer build the chosen revision before the host has a deploy key. The last command opens a shell on the live system of `servus`.

```sh
git rev-parse HEAD
archive=$(mktemp)
git archive --format=tar.gz -o "$archive" HEAD
sha256sum "$archive"
scp -o UserKnownHostsFile="$live_keys" "$archive" "$live:nixfleet.tar.gz"
ssh -o UserKnownHostsFile="$live_keys" "$live"
```

In the **SSH session on `servus`'s live system**, compare `sha256sum nixfleet.tar.gz` with the digest recorded on `tux-terminal`. Continue only on a match. Run the following in that same SSH session:

```sh
host=servus
mkdir ~/nixfleet-install && tar -xzf nixfleet.tar.gz -C ~/nixfleet-install
cd ~/nixfleet-install
cat hosts/${host}/disk-config.nix
```

### 5. Inspect and initialize the disks

Continue in the **SSH session on `servus`'s live system**, from `~/nixfleet-install`. Disko can use the host's NixOS configuration to combine its imported disk definitions in one plan. Review every Disko file imported by `hosts/${host}/configuration.nix`; the plan includes all disks declared by the host, including additional disks.

Disko does not automatically mount filesystems declared separately through NixOS `fileSystems` during installation. A host may therefore need Disko mount hooks for additional mounts, such as bind mounts from a data disk. For an example, see the hooks and `fileSystems` declarations in [wy-lsv6's data disk configuration](../hosts/wy-lsv6/data-disk.nix) and its [storage guide](../hosts/wy-lsv6/storage.md). Review the generated mount script and verify the resulting mounts before installing.

First generate and inspect the scripts for `destroy` and `format,mount`. Each successful dry run prints the path to its generated script on the last line of standard output; it does not run the script.

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run \
  --inputs-from "path:$PWD" disko -- \
  --mode destroy --dry-run --flake "path:$PWD#${host}"
sudo nix --extra-experimental-features 'nix-command flakes' run \
  --inputs-from "path:$PWD" disko -- \
  --mode format,mount --dry-run --flake "path:$PWD#${host}"
```

Review both scripts without running them and compare every target with the actual hardware. Resolve each configured device with `readlink -f` and repeat `lsblk` from step 2. Stop unless all targets are verified disks intended for initialization and `/mnt` is free. If any included disk contains data to preserve, do not run the commands; use a separately reviewed plan instead. See [additional disks](storage.md#add-a-data-disk).

**The following `destroy` command erases the existing partition tables on all selected disks. It also recursively unmounts filesystems under `/mnt`, including mounts from other disks. Run it only after verifying the complete plan and accepting data destruction.**

First destroy the selected disks:

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run \
  --inputs-from "path:$PWD" disko -- \
  --mode destroy --flake "path:$PWD#${host}"
```

Only after `destroy` succeeds, create the partition tables and filesystems and mount the declared filesystems in dependency order:

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run \
  --inputs-from "path:$PWD" disko -- \
  --mode format,mount --flake "path:$PWD#${host}"
```

Verify `findmnt /mnt` and `findmnt /mnt/boot` against `lsblk -f`. Expect ext4 and vfat on the intended system disk. Ensure all other filesystems required by the host are mounted under `/mnt`. If installation fails later, fix the failure and reuse the mounts. After restarting the live environment, restore the reviewed source and use only `--mode mount` with the same flake for the existing layout.

### 6. Install and boot

From the same directory in the **SSH session on `servus`'s live system**, install the host directly from the flake. Set the installed root password when prompted and keep it available for console recovery.

```sh
sudo nixos-install --flake "path:$PWD#${host}"
```

You'll be prompted to set a password for the root account in the installation process.

Only after a successful installation, run `sudo poweroff` on **`servus`**, remove its USB drive and start it from its system disk. At **`servus`'s installed console**, log in as root and run `ip -br address` and `ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub` to verify its address and new SSH host key fingerprint. On **`tux-terminal`**, configure the SSH alias `servus` with that installed address and administrator `admin`, then run `ssh servus` and verify the new fingerprint against the console. The fleet commands use this alias. The old live SSH session has ended.

## Commission the host

Start here after the first installed boot or after [migrating an existing host](../hosts/example/README.md#test-the-migration). `tux-terminal` remains the workstation; `servus` now means the installed system, reached through `ssh servus`. Keep manual confirmation enabled and automatic reboots disabled until verification is complete.

### Check the running system

In an **SSH session on the installed `servus`**, verify the hostname, mounts, DNS, sudo and required services. From a separate shell on `tux-terminal`, test a second SSH connection before closing the original session. Comin may report authentication failures until you register its public key.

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

From **`tux-terminal`**, register the public key displayed by `servus` on the Git server for read-only access to the fleet repository, for example as a **read-only deploy key** named for this host. Comin generated this key on the installed host; it is not the administrator login key or your personal Git server key. Leave its private key on `servus`. Verify the Git server's SSH host key against the [site policy](../site/services/comin.nix).

From **`tux-terminal`**, [provision `servus`'s OpenBao AppRole](secrets.md#provision-the-host-identity). On **`servus`**, confirm that required files exist and their consumers can read them. Keep wired access until any Wi-Fi credentials have been delivered.

### Verify the first managed deployment

In the **SSH session on the installed `servus`**, request a fetch and wait for the intended build to finish.

```sh
sudo comin fetch
sudo comin status
sudo comin confirmation show
```

On **`servus`**, compare the pending commit with the revision published from `tux-terminal`. If the branch advanced, review the intervening changes on `tux-terminal` before proceeding. When the expected deployment awaits approval, run `sudo comin confirmation accept` on `servus`. Check the **Deployer** result there with `sudo comin status`. If no approval appears, check the [deployment state](deployment.md#follow-a-deployment) before taking action.

Reboot **`servus`** in a maintenance window. Verify SSH, mounts, required services and the booted kernel. On **`tux-terminal`**, run `git fetch origin` and `just status origin/main`. The host should report `applied` or `already current`. Keep recovery media and backups until these checks pass.

### Enable normal operation

On **`tux-terminal`**, remove the two temporary overrides in `hosts/servus/configuration.nix` to adopt the site's [activation and reboot policies](lifecycle.md#choose-when-changes-take-effect). Run `just eval`, review and publish the change from `tux-terminal`. On **`servus`**, approve this transition under the still-active manual policy. Verify the new revision and any required reboot before enabling additional roles.

Further reading includes the [NixOS installation manual](https://nixos.org/manual/nixos/stable/#ch-installation) and the [Disko quick start](https://github.com/nix-community/disko/blob/master/docs/quickstart.md).
