#!/usr/bin/env bash
set -uo pipefail

journal_logger=$1
shift

log_line() {
    local priority=$1 message=$2
    printf '%s\n' "$message"
    # UNIT associates root's activation messages with journalctl -u, while
    # journald still records the actual originating process in its trusted fields.
    if ! printf 'UNIT=nixfleet-secrets.service\nSYSLOG_IDENTIFIER=nixfleet-secrets\nPRIORITY=%s\nMESSAGE=%s\n' \
        "$priority" "$message" | "$journal_logger" --journald; then
        printf '%s\n' 'nixfleet-secrets: journal forwarding failed; output remains in the activation log.' >&2
    fi
}

log_line 6 'Preparing persistent secret files and symlinks.'
"$@" 2>&1 | while IFS= read -r line || [ -n "$line" ]; do
    log_line 6 "$line"
done
result=${PIPESTATUS[0]}

if [ "$result" -eq 0 ]; then
    log_line 6 'Persistent secret files and symlinks prepared.'
else
    log_line 3 "Secret preparation failed (exit $result)."
fi
exit "$result"
