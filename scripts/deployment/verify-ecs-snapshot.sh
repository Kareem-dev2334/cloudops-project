#!/bin/bash

if [ "$#" -ne 2 ]; then
    echo "Usage: $0 EXPECTED_REV SNAPSHOT_FILE" >&2
    exit 2
fi

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd) || exit 1

if fields=$(python3 "$script_dir/parse-ecs-snapshot.py" "$2"); then
    IFS=$'\t' read -r actual_revision desired running pending rollout_state <<< "$fields"
else
    echo "Keep the change open: snapshot parsing failed" >&2
    exit 1
fi

bash "$script_dir/verify-paused-rollback.sh" \
    "$1" "$actual_revision" "$desired" "$running" "$pending" "$rollout_state"
status=$?
exit "$status"
