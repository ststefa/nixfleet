# Where configuration belongs

Start with the narrowest scope that matches the change. A different interface on one machine belongs in its host directory. An endpoint shared by the fleet belongs in the site. A reusable way to configure a service belongs in a module.

## Host configuration

The [host list](../hosts/default.nix) registers each host explicitly. Its `host.nix` selects the architecture, administrator and release; `configuration.nix` selects local files. Choose boot and network profiles independently so machines can share network settings without sharing a disk layout or bootloader.

## Roles and site defaults

A role groups services that work together. For example, the [logging role](../modules/roles/opensearch/README.md) connects journal forwarding, storage and search. The [site](../site/README.md) supplies shared endpoints and policy. Hosts choose their role.

## How settings combine

NixOS combines definitions by priority and option type. A site can supply a preference with `lib.mkDefault` that overrides the option's declared default. An ordinary host assignment takes precedence over that preference. For a setting such as the time zone, two ordinary assignments must agree, regardless of file order.

For lists, NixOS first selects the winning priority and then combines contributions at that priority. Assigning a new list can therefore replace a site default or extend an existing list. For example, use the [package controls](../site/README.md#package-selection) to change one tool without replacing the shared selection.

## Native options and aliases

Start with the native NixOS option when it already expresses the choice. Add an alias if the same setting belongs in the fleet namespace. Both paths configure one value and share its merge rules.

A service module can hide differences between NixOS releases, as [Atuin](services.md#atuin-shell-history) does. For components that coordinate multiple services, see [how to develop a role](../modules/README.md#develop-a-new-role).

See the [configuration guide](options.md) for examples and inspection commands.
