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

snapshot_file=$(mktemp) || exit 1
trap 'rm -f -- "$snapshot_file"' EXIT

if aws ecs describe-services \
    --cluster CloudOps-Cluster \
    --services cloudops-service \
    --region ap-southeast-2 \
    --query '{Services:services[].{TaskDefinition:taskDefinition,Desired:desiredCount,Running:runningCount,Pending:pendingCount,Deployments:deployments[].{Status:status,TaskDefinition:taskDefinition,Rollout:rolloutState}},Failures:failures}' \
    --output json \
    --no-cli-pager > "$snapshot_file"; then

    bash "$script_dir/verify-ecs-snapshot.sh" "$1" "$snapshot_file"
    status=$?
    exit "$status"
else
    query_status=$?
    echo "Keep the change open: AWS query failed (exit $query_status)" >&2
    exit 1
fi
