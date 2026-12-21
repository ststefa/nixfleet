#!/usr/bin/env python3
"""Read the local fleet inventory without connecting to any host."""

import datetime
import json
import os
from pathlib import Path
import shlex
import subprocess
import sys


COLUMNS = {
    "hosts": ("host", "architecture", "nixos", "roles"),
    "roles": ("role", "hosts"),
    "services": ("service", "hosts"),
    "secrets": ("name", "destination"),
    "inputs": ("input", "source", "ref", "revision", "age"),
    "compare": ("host", "value"),
}


def inputs(lock, today):
    nodes = lock["nodes"]
    direct = nodes[lock["root"]]["inputs"]
    for name, key in sorted(direct.items()):
        if isinstance(key, list):
            yield dict(input=name, source="follows " + "/".join(key), ref=None, revision=None, age=None)
            continue
        node = nodes[key]
        original, locked = node["original"], node["locked"]
        source = "/".join(locked[k] for k in ("owner", "repo") if k in locked)
        timestamp = locked.get("lastModified")
        date = datetime.datetime.fromtimestamp(timestamp, datetime.timezone.utc).date() if timestamp else None
        yield dict(input=name, source=source or locked.get("url", locked["type"]),
                   ref=original.get("ref", "pinned" if "rev" in original else None),
                   revision=locked.get("rev"), age=(today - date).days if date else None)


def query(command, target):
    if command == "inputs":
        today = datetime.datetime.now(datetime.timezone.utc).date()
        return list(inputs(json.loads(Path("flake.lock").read_text()), today))
    result = subprocess.run([
        "nix", "--extra-experimental-features", "nix-command flakes", "eval",
        "--impure", "--no-update-lock-file", "--json", "--file", "scripts/inventory.nix",
    ], env=dict(os.environ, NIXFLEET_QUERY=command, NIXFLEET_TARGET=target),
        text=True, stdout=subprocess.PIPE, check=True)
    data = json.loads(result.stdout)
    if command == "compare" and not any(row["found"] for row in data):
        raise ValueError(f"No host defines {target!r}")
    return data


def cell(value):
    if value is None:
        return "-"
    if isinstance(value, bool):
        return "yes" if value else "no"
    if isinstance(value, list):
        return ", ".join(map(str, value)) or "-"
    return str(value)


def table(columns, rows):
    if not rows:
        print("(none)")
        return
    lines = [[key.upper() for key in columns]]
    lines.extend([cell(row[key]) for key in columns] for row in rows)
    widths = [max(map(len, column)) for column in zip(*lines)]
    for line in lines:
        print("  ".join(s.ljust(w) for s, w in zip(line, widths)).rstrip())


def port_list(rule, protocol):
    ranges = rule[protocol + "Ranges"]
    return rule[protocol] + [f"{r['from']}-{r['to']}" for r in ranges]


def show(command, data):
    if command in ("host", "role"):
        fields = ("host", "architecture", "nixos", "kernel", "admin", "roles", "services",
                  "confirmation", "reboot") if command == "host" else (
                      "role", "description", "hosts", "declarations", "options")
        for key in fields:
            value = data[key]
            if key == "options":
                print("OPTIONS")
                for path in value:
                    print("  " + path)
            else:
                print(f"{key.upper():14} {cell(value)}")
    elif command == "disks":
        if data["disks"]:
            table(("name", "device"), data["disks"])
            print()
        table(("mount", "device", "fsType"), data["mounts"])
    elif command == "firewall":
        print(f"Firewall enabled  {cell(data['enable'])}")
        print(f"Trusted interfaces  {cell(data['trustedInterfaces'])}")
        rows = [dict(rule, tcp=port_list(rule, "tcp"), udp=port_list(rule, "udp"),
                     interfaces=rule["interfaces"] or ["all"]) for rule in data["rules"]]
        table(("name", "enable", "interfaces", "tcp", "udp", "log"), rows)
    elif command == "packages":
        for name in data:
            print(name)
    else:
        if command == "inputs":
            data = [dict(r, revision=(r["revision"] or "")[:12] or None,
                         age=f"{r['age']}d" if r["age"] is not None else None) for r in data]
        if command == "compare":
            for row in data:
                if not row["found"]:
                    row["value"] = "<missing>"
                elif not isinstance(row["value"], str):
                    row["value"] = json.dumps(row["value"], ensure_ascii=False)
        table(COLUMNS[command], data)


def main(command, *args):
    target = "" if command in ("hosts", "roles", "services", "inputs") else args[0]
    fmt = args[-1]
    if fmt not in ("", "--json"):
        if command in ("hosts", "roles") and not fmt.startswith("-"):
            raise ValueError(
                f"`just {command}` lists all {command}. "
                f"For details, use `just {command[:-1]} {shlex.quote(fmt)}`."
            )
        raise ValueError("Expected --json or no output flag")
    data = query(command, target)
    if fmt:
        print(json.dumps(data, ensure_ascii=False, indent=2))
    else:
        show(command, data)


if __name__ == "__main__":
    try:
        main(*sys.argv[1:])
    except subprocess.CalledProcessError as error:
        sys.exit(error.returncode)
    except (ValueError, OSError) as error:
        sys.exit(str(error))
