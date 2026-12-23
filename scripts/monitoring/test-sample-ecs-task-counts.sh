#!/bin/bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
test_dir=$(mktemp -d)
trap 'rm -rf -- "$test_dir"' EXIT

mkdir -p "$test_dir/bin" "$test_dir/monitoring" "$test_dir/deployment"

cp "$script_dir/sample-ecs-task-counts.sh" "$test_dir/monitoring/"
cp "$script_dir/../deployment/parse-ecs-snapshot.py" "$test_dir/deployment/"

cat > "$test_dir/bin/aws" <<'EOF'
#!/bin/bash
cat "$FAKE_AWS_RESPONSE"
exit "$FAKE_AWS_STATUS"
EOF
chmod u+x "$test_dir/bin/aws"

python3 - "$test_dir" <<'PY'
import json
import sys
from pathlib import Path

folder = Path(sys.argv[1])
arn = "arn:aws:ecs:ap-southeast-2:895770859713:task-definition/cloudops-task:6"

for name, desired, running in [
    ("healthy", 1, 1),
    ("paused", 0, 0),
    ("shortfall", 1, 0),
]:
    snapshot = {
        "Services": [{
            "TaskDefinition": arn,
            "Desired": desired,
            "Running": running,
            "Pending": 0,
            "Deployments": [{
                "Status": "PRIMARY",
                "TaskDefinition": arn,
                "Rollout": "COMPLETED",
            }],
        }],
        "Failures": [],
    }
    (folder / f"{name}.json").write_text(json.dumps(snapshot))

(folder / "invalid.json").write_text("not JSON")
(folder / "api-failure.json").write_text(json.dumps({
    "Services": [],
    "Failures": [{"reason": "MISSING"}],
}))
PY

check_case() {
    local name="$1"
    local aws_status="$2"
    local expected_status="$3"
    local expected_output="$4"
    local status=0
    local output

    output=$(
        PATH="$test_dir/bin:$PATH" \
        FAKE_AWS_RESPONSE="$test_dir/$name.json" \
        FAKE_AWS_STATUS="$aws_status" \
            bash "$test_dir/monitoring/sample-ecs-task-counts.sh" \
            2> "$test_dir/stderr.log"
    ) || status=$?

    if [ "$status" -ne "$expected_status" ] ||
       [ "$output" != "$expected_output" ]; then
        echo "FAILED: $name, AWS exit $aws_status" >&2
        echo "Sampler exit: $status; output: $output" >&2
        cat "$test_dir/stderr.log" >&2
        return 1
    fi

    echo "$name / AWS exit $aws_status passed"
}

check_case healthy 0 0 "1 1"
check_case paused 0 0 "0 0"
check_case shortfall 0 0 "1 0"
check_case healthy 42 1 "missing missing"
check_case invalid 0 1 "missing missing"
check_case api-failure 0 1 "missing missing"

echo "ECS task sampler tests passed"

cp "$script_dir/monitor-task-counts.sh" "$test_dir/monitoring/"

output=$(
    for sample in shortfall shortfall query-failure healthy; do
        response="$sample"
        aws_status=0

        if [ "$sample" = "query-failure" ]; then
            response=healthy
            aws_status=42
        fi

        PATH="$test_dir/bin:$PATH" \
        FAKE_AWS_RESPONSE="$test_dir/$response.json" \
        FAKE_AWS_STATUS="$aws_status" \
            bash "$test_dir/monitoring/sample-ecs-task-counts.sh" \
            2>> "$test_dir/stderr.log" || true
    done | bash "$test_dir/monitoring/monitor-task-counts.sh"
)

expected=$(cat <<'EXPECTED'
Desired=1 Running=0 State=shortfall Consecutive=1 Alert=0
ALERT: two consecutive task shortfalls
Desired=1 Running=0 State=shortfall Consecutive=2 Alert=1
Desired=missing Running=missing State=missing Consecutive=0 Alert=1
RECOVERED: running count meets desired count
Desired=1 Running=1 State=healthy Consecutive=0 Alert=0
EXPECTED
)

if [ "$output" != "$expected" ]; then
    echo "Sampler-to-monitor integration failed:" >&2
    printf '%s\n' "$output" >&2
    exit 1
fi

printf '%s\n' "$output"
echo "Sampler-to-monitor integration passed"
