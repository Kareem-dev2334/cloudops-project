#!/bin/bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
test_dir=$(mktemp -d)
trap 'rm -rf -- "$test_dir"' EXIT

mkdir "$test_dir/bin"
cp "$script_dir/verify-current-ecs.sh" "$test_dir/"

cat > "$test_dir/bin/aws" <<'EOF'
#!/bin/bash
echo "Simulated AWS query failure" >&2
exit 42
EOF
chmod u+x "$test_dir/bin/aws"

cat > "$test_dir/verify-ecs-snapshot.sh" <<'EOF'
#!/bin/bash
echo "called" >> "$VERIFIER_CALLS_FILE"
exit 0
EOF

status=0
output=$(
    PATH="$test_dir/bin:$PATH" \
    VERIFIER_CALLS_FILE="$test_dir/verifier-calls.log" \
        bash "$test_dir/verify-current-ecs.sh" 6 2>&1
) || status=$?

printf '%s\n' "$output"

test "$status" -eq 1
grep -Fxq \
    "Keep the change open: AWS query failed (exit 42)" \
    <<< "$output"
test ! -e "$test_dir/verifier-calls.log"

echo "AWS query failure test passed"

cp "$script_dir/verify-ecs-snapshot.sh" \
   "$script_dir/parse-ecs-snapshot.py" \
   "$script_dir/verify-paused-rollback.sh" \
   "$test_dir/"

cat > "$test_dir/bin/aws" <<'EOF'
#!/bin/bash
cat "$TEST_SNAPSHOT_FILE"
EOF

cat > "$test_dir/input.json" <<'JSON'
{
  "Services": [{
    "TaskDefinition": "arn:aws:ecs:ap-southeast-2:895770859713:task-definition/cloudops-task:6",
    "Desired": 0,
    "Running": 0,
    "Pending": 0,
    "Deployments": [{
      "Status": "PRIMARY",
      "TaskDefinition": "arn:aws:ecs:ap-southeast-2:895770859713:task-definition/cloudops-task:6",
      "Rollout": "COMPLETED"
    }]
  }],
  "Failures": []
}
JSON

check_case() {
    local revision="$1"
    local expected_status="$2"
    local expected_message="$3"
    local status=0
    local output

    output=$(
        PATH="$test_dir/bin:$PATH" \
        TEST_SNAPSHOT_FILE="$test_dir/input.json" \
            bash "$test_dir/verify-current-ecs.sh" "$revision" 2>&1
    ) || status=$?

    printf '%s\n' "$output"
    test "$status" -eq "$expected_status"
    grep -Fxq "$expected_message" <<< "$output"
}

check_case 6 0 \
    "Rollback configuration verified; live recovery not tested"

check_case 7 1 \
    "Keep the change open: expected revision 7, found 6"

printf '%s\n' '{"Services":[],"Failures":[]}' > "$test_dir/input.json"

check_case 6 1 \
    "Keep the change open: snapshot parsing failed"

echo "Current ECS verification tests passed"

cat > "$test_dir/verify-ecs-snapshot.sh" <<'EOF'
#!/bin/bash
echo "called" >> "$VERIFIER_CALLS_FILE"
exit 0
EOF

cat > "$test_dir/bin/aws" <<'EOF'
#!/bin/bash
cat <<'JSON'
{
  "Services": [{
    "TaskDefinition": "arn:aws:ecs:ap-southeast-2:895770859713:task-definition/cloudops-task:6",
    "Desired": 0,
    "Running": 0,
    "Pending": 0,
    "Deployments": [{
      "Status": "PRIMARY",
      "TaskDefinition": "arn:aws:ecs:ap-southeast-2:895770859713:task-definition/cloudops-task:6",
      "Rollout": "COMPLETED"
    }]
  }],
  "Failures": []
}
JSON
echo "Simulated query failure after JSON output" >&2
exit 42
EOF

status=0
output=$(
    PATH="$test_dir/bin:$PATH" \
    VERIFIER_CALLS_FILE="$test_dir/verifier-calls.log" \
        bash "$test_dir/verify-current-ecs.sh" 6 2>&1
) || status=$?

printf '%s\n' "$output"
test "$status" -eq 1
grep -Fxq \
    "Keep the change open: AWS query failed (exit 42)" \
    <<< "$output"
test ! -e "$test_dir/verifier-calls.log"

echo "Failed query output rejection test passed"

cp "$script_dir/verify-ecs-snapshot.sh" "$test_dir/"

cat > "$test_dir/bin/aws" <<'EOF'
#!/bin/bash
printf '%s\n' 'this is not JSON'
exit 0
EOF

status=0
output=$(
    PATH="$test_dir/bin:$PATH" \
        bash "$test_dir/verify-current-ecs.sh" 6 2>&1
) || status=$?

printf '%s\n' "$output"
test "$status" -eq 1
grep -Fq "Snapshot rejected:" <<< "$output"
grep -Fxq \
    "Keep the change open: snapshot parsing failed" \
    <<< "$output"

if grep -Fq "Rollback configuration verified" <<< "$output"; then
    echo "Unexpected verification success" >&2
    exit 1
fi

echo "Invalid JSON rejection test passed"

cat > "$test_dir/bin/aws" <<'EOF'
#!/bin/bash
printf '%s\n' '{"Services":[],"Failures":[{"reason":"MISSING"}]}'
exit 0
EOF

status=0
output=$(
    PATH="$test_dir/bin:$PATH" \
        bash "$test_dir/verify-current-ecs.sh" 6 2>&1
) || status=$?

printf '%s\n' "$output"
test "$status" -eq 1
grep -Fxq \
    "Snapshot rejected: API failures are present or the Failures field is invalid" \
    <<< "$output"
grep -Fxq \
    "Keep the change open: snapshot parsing failed" \
    <<< "$output"

if grep -Fq "Rollback configuration verified" <<< "$output"; then
    echo "Unexpected verification success" >&2
    exit 1
fi

echo "API failure rejection test passed"
