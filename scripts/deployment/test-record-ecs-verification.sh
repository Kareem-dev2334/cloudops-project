#!/bin/bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
test_dir=$(mktemp -d)
trap 'rm -rf -- "$test_dir"' EXIT

cp "$script_dir/record-ecs-verification.sh" "$test_dir/"

cat > "$test_dir/verify-current-ecs.sh" <<'EOF'
#!/bin/bash
echo "Simulated verification exit: $FAKE_VERIFY_STATUS"
exit "$FAKE_VERIFY_STATUS"
EOF

check_case() {
    local verifier_status="$1"
    local expected_status="$2"
    local evidence_path="$3"
    local status=0
    local output

    output=$(
        FAKE_VERIFY_STATUS="$verifier_status" \
        ECS_VERIFICATION_LOG_FILE="$evidence_path" \
            bash "$test_dir/record-ecs-verification.sh" 6 2>&1
    ) || status=$?

    printf '%s\n' "$output"
    test "$status" -eq "$expected_status"
    grep -Fxq "Simulated verification exit: $verifier_status" <<< "$output"

    if [ -d "$evidence_path" ]; then
        grep -Fq "Could not write verification evidence:" <<< "$output"
    else
        grep -Fxq "Expected revision: 6" "$evidence_path"
        grep -Fxq "Simulated verification exit: $verifier_status" "$evidence_path"
        grep -Fxq "Verification exit code: $verifier_status" "$evidence_path"
        grep -Eq \
            '^Started UTC: [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' \
            "$evidence_path"
    fi
}

check_case 0 0 "$test_dir/success.log"
check_case 1 1 "$test_dir/failure.log"

mkdir "$test_dir/unwritable-log"
check_case 0 1 "$test_dir/unwritable-log"
check_case 2 2 "$test_dir/unwritable-log"

echo "ECS evidence recording tests passed"
