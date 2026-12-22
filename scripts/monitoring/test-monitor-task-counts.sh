#!/bin/bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

check_case() {
    local name="$1"
    local samples="$2"
    local expected_alerts="$3"
    local expected_recoveries="$4"
    local expected_final="$5"
    local output alerts recoveries

    output=$(bash "$script_dir/monitor-task-counts.sh" <<< "$samples")
    alerts=$(grep -c '^ALERT:' <<< "$output" || true)
    recoveries=$(grep -c '^RECOVERED:' <<< "$output" || true)

    test "$alerts" -eq "$expected_alerts"
    test "$recoveries" -eq "$expected_recoveries"
    test "$(tail -n 1 <<< "$output")" = "$expected_final"

    echo "$name passed"
}

check_case "Missing data and paused state" \
    $'1 0\n1 0\nmissing missing\n1 1\n1 0\n1 0\n0 0' \
    2 1 \
    "Desired=0 Running=0 State=paused Consecutive=0 Alert=0"

check_case "Repeated shortfall suppresses duplicate alerts" \
    $'1 0\n1 0\n1 0\n1 0\n1 1' \
    1 1 \
    "Desired=1 Running=1 State=healthy Consecutive=0 Alert=0"

check_case "Missing data breaks the streak" \
    $'1 0\nmissing missing\n1 0\n1 1' \
    0 0 \
    "Desired=1 Running=1 State=healthy Consecutive=0 Alert=0"

echo "Task count monitor tests passed"
