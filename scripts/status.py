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
        return "suspended", ""
    if deployer.get("is_deploying"):
        return "deploying" if commit(deployed) == target else "deploying another commit", ""
    if generation.get("eval_err") or generation.get("eval_status") in ("failed", "error"):
        return "evaluation failed", generation.get("eval_err", "")
    if generation.get("build_err") or generation.get("build_status") in ("failed", "error"):
        return "build failed", generation.get("build_err", "")
    if commit(deployed) == target and (deployment.get("error_msg") or deployment.get("status") in ("failed", "error")):
        return "deployment failed", deployment.get("error_msg", "")

    output = generation.get("out_path")
    if deployment.get("status") == "done" and commit(deployed) == target and deployed.get("out_path") == running:
        return "applied (test)" if deployment.get("operation") == "test" else "applied", ""
    if output and output == running and generation.get("eval_status") == "evaluated":
        return "already current", ""
    if commit(builder.get("generation")) == target:
        if builder.get("is_evaluating"):
            return "evaluating", ""
        if builder.get("is_building"):
            return "building", ""
    if commit(deployed) == target and deployment.get("status") == "done" and deployment.get("operation") == "boot":
        return "reboot pending", ""
    for key in ("build_confirmer", "deploy_confirmer"):
        confirmer = status.get(key) or {}
        if generation.get("uuid") and confirmer.get("submitted") == generation["uuid"] and confirmer.get("confirmed") != generation["uuid"]:
            return "awaiting confirmation", ""

    fetcher = (status.get("fetcher") or {}).get("git_repository_status") or {}
    errors = [fetcher.get("error_msg", "")]
    errors.extend(remote.get("fetch_error_msg", "") for remote in fetcher.get("remotes", []))
    if any(errors):
        return "fetch failed", next(error for error in errors if error)
    if not generation:
        return "waiting for commit", ""
    return "waiting for deployment", ""


def format_uptime(seconds):
    if not seconds.isdecimal():
        return "?"
    days, remainder = divmod(int(seconds), 86400)
    hours, remainder = divmod(remainder, 3600)
    minutes, seconds = divmod(remainder, 60)
    prefix = f"{days}d " if days else ""
    return f"{prefix}{hours:02}:{minutes:02}:{seconds:02}"


def inspect(host, target):
    command = "sudo -n comin status --json && printf '\\n' && readlink -f /run/current-system && { cut -d. -f1 /proc/uptime || true; }"
    try:
        result = run([
            "ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=8",
            "-o", "ServerAliveInterval=5", "-o", "ServerAliveCountMax=2",
            host, command,
        ], timeout=30)
        payload = result.stdout.lstrip()
        status, end = json.JSONDecoder().raw_decode(payload)
        running, _, seconds = payload[end:].strip().partition("\n")
        if not running.startswith("/nix/store/"):
            raise ValueError("Invalid /run/current-system response")
        state, detail = classify(status, running, target)
        reboot = status.get("need_to_reboot")
        flag = "yes" if reboot is True else "no" if reboot is False else "?"
        return (host, target[:8], state, flag, format_uptime(seconds)), detail
    except subprocess.CalledProcessError as error:
        return (host, target[:8], "query failed", "?", "?"), error.stderr.strip()
    except subprocess.TimeoutExpired:
        return (host, target[:8], "unreachable", "?", "?"), "SSH status query timed out after 30 seconds"
    except (ValueError, TypeError, KeyError, AttributeError) as error:
        return (host, target[:8], "invalid status data", "?", "?"), str(error)


def main():
    target = run(["git", "rev-parse", "--verify", (sys.argv[1] if len(sys.argv) > 1 else "HEAD") + "^{commit}"]).stdout.strip()
    hosts = json.loads(run([
        "nix", "--extra-experimental-features", "nix-command flakes", "eval",
        "--json", "--no-update-lock-file", "path:.#nixosConfigurations",
        "--apply", "builtins.attrNames",
    ]).stdout)
    if run(["git", "status", "--porcelain"]).stdout:
        print("Note: Uncommitted changes are not part of the target commit.\n")
    print(f"Target: {target}\n")
    with concurrent.futures.ThreadPoolExecutor(max_workers=min(8, len(hosts)) or 1) as pool:
        results = list(pool.map(lambda host: inspect(host, target), sorted(hosts)))
    rows = [("HOST", "TARGET COMMIT", "STATE", "REBOOT", "UPTIME")] + [row for row, _ in results]
    widths = [max(len(row[i]) for row in rows) for i in range(len(rows[0]))]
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
