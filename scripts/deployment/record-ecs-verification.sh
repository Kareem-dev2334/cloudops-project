#!/bin/bash

if [ "$#" -ne 1 ]; then
    echo "Usage: $0 EXPECTED_REV" >&2
    exit 2
fi

if [[ ! "$1" =~ ^[1-9][0-9]*$ ]]; then
    echo "Expected revision must be a positive integer" >&2
    exit 2
fi

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd) || exit 1

if [ ! -f "$script_dir/verify-current-ecs.sh" ]; then
    echo "Missing helper: $script_dir/verify-current-ecs.sh" >&2
    exit 1
fi

state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/cloudops"
evidence_file="${ECS_VERIFICATION_LOG_FILE:-$state_dir/ecs-verification.log}"

mkdir -p -- "$(dirname -- "$evidence_file")" || exit 1
started_at=$(date -u '+%Y-%m-%dT%H:%M:%SZ') || exit 1

status=0
output=$(bash "$script_dir/verify-current-ecs.sh" "$1" 2>&1) || status=$?

printf '%s\n' "$output"

if ! printf \
    'Started UTC: %s\nExpected revision: %s\n%s\nVerification exit code: %s\n---\n' \
    "$started_at" "$1" "$output" "$status" >> "$evidence_file"; then
    echo "Could not write verification evidence: $evidence_file" >&2
    if [ "$status" -eq 0 ]; then
        status=1
    fi
fi

exit "$status"
