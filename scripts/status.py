#!/usr/bin/env python3
"""Show comin deployment progress without changing any host state."""

import concurrent.futures
import json
import subprocess
import sys


def run(args, **kwargs):
    return subprocess.run(args, text=True, capture_output=True, check=True, **kwargs)


def commit(generation):
    generation = generation or {}
    return ((generation.get("source") or {}).get("git") or {}).get(
        "selected_commit_id"
    ) or generation.get("selected_commit_id")


def classify(status, running, target):
    builder = status.get("builder") or {}
    deployer = status.get("deployer") or {}
    deployment = deployer.get("deployment") or {}
    deployed = deployment.get("generation") or {}
    generation = builder.get("generation") or {}
    if commit(generation) != target:
        generation = next(
            (g for g in (status.get("store") or {}).get("generations", [])
             if commit(g) == target), {}
        )

    if status.get("is_suspended") or builder.get("is_suspended") or deployer.get("is_suspended"):
        return "pausiert", ""
    if deployer.get("is_deploying"):
        return "deployt" if commit(deployed) == target else "deployt anderen Commit", ""
    if generation.get("eval_err") or generation.get("eval_status") in ("failed", "error"):
        return "Eval fehlgeschlagen", generation.get("eval_err", "")
    if generation.get("build_err") or generation.get("build_status") in ("failed", "error"):
        return "Build fehlgeschlagen", generation.get("build_err", "")
    if commit(deployed) == target and (deployment.get("error_msg") or deployment.get("status") in ("failed", "error")):
        return "Deployment fehlgeschlagen", deployment.get("error_msg", "")

    output = generation.get("out_path")
    if deployment.get("status") == "done" and commit(deployed) == target and deployed.get("out_path") == running:
        return "angewendet (test)" if deployment.get("operation") == "test" else "angewendet", ""
    if output and output == running and generation.get("eval_status") == "evaluated":
        return "bereits aktuell", ""
    if commit(builder.get("generation")) == target:
        if builder.get("is_evaluating"):
            return "evaluiert", ""
        if builder.get("is_building"):
            return "baut", ""
    if commit(deployed) == target and deployment.get("status") == "done" and deployment.get("operation") == "boot":
        return "Neustart ausstehend", ""
    for key in ("build_confirmer", "deploy_confirmer"):
        confirmer = status.get(key) or {}
        if generation.get("uuid") and confirmer.get("submitted") == generation["uuid"] and confirmer.get("confirmed") != generation["uuid"]:
            return "Bestätigung fehlt", ""

    fetcher = (status.get("fetcher") or {}).get("git_repository_status") or {}
    errors = [fetcher.get("error_msg", "")]
    errors.extend(remote.get("fetch_error_msg", "") for remote in fetcher.get("remotes", []))
    if any(errors):
        return "Fetch fehlgeschlagen", next(error for error in errors if error)
    if not generation:
        return "wartet auf Commit", ""
    return "wartet auf Deployment", ""


def inspect(host, target):
    command = "sudo -n comin status --json && printf '\\n' && readlink -f /run/current-system"
    try:
        result = run([
            "ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=8",
            "-o", "ServerAliveInterval=5", "-o", "ServerAliveCountMax=2",
            host, command,
        ], timeout=30)
        payload = result.stdout.lstrip()
        status, end = json.JSONDecoder().raw_decode(payload)
        running = payload[end:].strip()
        if not running.startswith("/nix/store/") or "\n" in running:
            raise ValueError("Invalid /run/current-system response")
        state, detail = classify(status, running, target)
        reboot = status.get("need_to_reboot")
        return (host, target[:8], state, "ja" if reboot is True else "nein" if reboot is False else "?"), detail
    except subprocess.CalledProcessError as error:
        return (host, target[:8], "Abfrage fehlgeschlagen", "?"), error.stderr.strip()
    except subprocess.TimeoutExpired:
        return (host, target[:8], "nicht erreichbar", "?"), "SSH status query timed out after 30 seconds"
    except (ValueError, TypeError, KeyError, AttributeError) as error:
        return (host, target[:8], "ungültige Statusdaten", "?"), str(error)


def main():
    target = run(["git", "rev-parse", "--verify", (sys.argv[1] if len(sys.argv) > 1 else "HEAD") + "^{commit}"]).stdout.strip()
    hosts = json.loads(run([
        "nix", "--extra-experimental-features", "nix-command flakes", "eval",
        "--json", "--no-update-lock-file", "path:.#nixosConfigurations",
        "--apply", "builtins.attrNames",
    ]).stdout)
    if run(["git", "status", "--porcelain"]).stdout:
        print("Hinweis: Uncommittete Änderungen gehören nicht zum Ziel-Commit.\n")
    print(f"Ziel: {target}\n")
    with concurrent.futures.ThreadPoolExecutor(max_workers=min(8, len(hosts)) or 1) as pool:
        results = list(pool.map(lambda host: inspect(host, target), sorted(hosts)))
    rows = [("HOST", "ZIEL-COMMIT", "ZUSTAND", "REBOOT")] + [row for row, _ in results]
    widths = [max(len(row[i]) for row in rows) for i in range(4)]
    for row in rows:
        print("  ".join(value.ljust(width) for value, width in zip(row, widths)).rstrip())
    for row, detail in results:
        if detail:
            print(f"\n{row[0]}: {' '.join(detail.split())[:500]}")


if __name__ == "__main__":
    try:
        main()
    except (subprocess.CalledProcessError, OSError, ValueError) as error:
        print(getattr(error, "stderr", None) or str(error), file=sys.stderr)
        sys.exit(1)
