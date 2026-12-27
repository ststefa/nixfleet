# Site policy

One checkout manages one site. [site-defaults.nix](site-defaults.nix) selects the policies applied to every registered host.

- [Common settings](common/) define administrator access, packages, network and operating preferences.
- [Services](services/) configure shared infrastructure such as the Git remote and OpenBao address.
- [Roles](roles/) supply site values for features that hosts opt into.

## Administrator access

Each host names its primary administrator with `mainUser`. The [user module](../modules/common/users.nix) creates a regular account in the `wheel` group. The site supplies [authorized SSH keys](common/users.nix) and [sudo policy](common/sudo.nix). The current policy allows passwordless sudo for wheel members, so a shared administrator key grants privileged access across the hosts that trust it.

Keep human access separate from the host's read-only Git deploy key and its [OpenBao identity](../docs/secrets.md). When rotating an administrator key, verify a second login and sudo access before removing the old key.

## Main user settings

[Home Manager](common/home.nix) manages shared settings for each host's `mainUser`, including [Git configuration](common/git.nix). Each host's selected release determines both Nixpkgs and Home Manager. Keep `home.stateVersion` at its original value when updating Home Manager.

Home Manager replaces existing Git configuration at `~/.gitconfig` and `~/.config/git/config`. Set the user's Git name and email in the Home Manager configuration. Existing files that conflict with other Home Manager-managed files are moved aside with a `.backup` suffix.

Nix uses XDG directories for user profiles and channels. The main user's obsolete `~/.nix-profile` link is removed during Home Manager activation only if it points to the default profile location and its target is missing. Existing profiles and older channel files are left in place.

## Package selection

The [shared package list](common/packages.nix) gives hosts a common set of tools. To add a tool on one host, use `environment.systemPackages`. To omit a shared tool, use `nixfleet.common.packages.exclude`. This filters only the shared contribution. A service or another module can still install the same package.

Packages normally come from the host's selected Nixpkgs release. A host can select individual packages from the separately locked unstable input while keeping its base release unchanged. Such packages still follow [automated updates](../docs/deployment.md#automated-nixpkgs-updates).

## Changing shared policy

Keep machine-specific choices under [hosts](../hosts/) and reusable behavior under [modules](../modules/). Before changing a shared default, inspect a representative host with `just config` and evaluate the fleet with `just eval`. See [configuration scope](../docs/module-options.md).
