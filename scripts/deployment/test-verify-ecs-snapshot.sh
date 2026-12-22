#!/bin/bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
test_dir=$(mktemp -d)
trap 'rm -rf -- "$test_dir"' EXIT

python3 - "$test_dir" <<'PY'
import copy
import json
import sys
from pathlib import Path

directory = Path(sys.argv[1])
arn = (
    "arn:aws:ecs:ap-southeast-2:895770859713:"
    "task-definition/cloudops-task:6"
)

completed = {
    "Services": [{
        "TaskDefinition": arn,
        "Desired": 0,
        "Running": 0,
        "Pending": 0,
        "Deployments": [{
            "Status": "PRIMARY",
            "TaskDefinition": arn,
            "Rollout": "COMPLETED",
        }],
    }],
    "Failures": [],
}

failed = copy.deepcopy(completed)
failed["Services"][0]["Deployments"][0]["Rollout"] = "FAILED"

fixtures = {
    "completed": completed,
    "failed": failed,
    "no-service": {"Services": [], "Failures": []},
}

for name, fixture in fixtures.items():
    (directory / f"{name}.json").write_text(json.dumps(fixture))
PY

check_case() {
    local fixture="$1"
    local expected_status="$2"
    local expected_message="$3"
    local status=0

    bash "$script_dir/verify-ecs-snapshot.sh" \
        6 "$test_dir/$fixture.json" \
        > "$test_dir/output.log" 2>&1 || status=$?

    test "$status" -eq "$expected_status"
    grep -Fx -- "$expected_message" "$test_dir/output.log"

    if [ "$expected_status" -ne 0 ]; then
        if grep -Fq 'Rollback configuration verified' "$test_dir/output.log"; then
            echo "Unexpected success message" >&2
            return 1
        fi
    fi
}

check_case completed 0 \
    "Rollback configuration verified; live recovery not tested"

check_case failed 1 \
    "Keep the change open: rollout state is FAILED"

check_case no-service 1 \
    "Keep the change open: snapshot parsing failed"

echo "ECS snapshot tests passed"
