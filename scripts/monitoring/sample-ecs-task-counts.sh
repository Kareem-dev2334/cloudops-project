#!/bin/bash

if [ "$#" -ne 0 ]; then
    echo "Usage: $0" >&2
    exit 2
fi

missing_sample() {
    echo "Sample unavailable: $*" >&2
    printf '%s\n' 'missing missing'
    exit 1
}

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd) ||
    missing_sample "cannot locate script directory"

parser="$script_dir/../deployment/parse-ecs-snapshot.py"

if [ ! -f "$parser" ]; then
    missing_sample "snapshot parser is missing"
fi

snapshot_file=$(mktemp) || missing_sample "cannot create temporary file"
trap 'rm -f -- "$snapshot_file"' EXIT

if ! aws ecs describe-services \
    --cluster CloudOps-Cluster \
    --services cloudops-service \
    --region ap-southeast-2 \
    --query '{Services:services[].{TaskDefinition:taskDefinition,Desired:desiredCount,Running:runningCount,Pending:pendingCount,Deployments:deployments[].{Status:status,TaskDefinition:taskDefinition,Rollout:rolloutState}},Failures:failures}' \
    --output json \
    --no-cli-pager > "$snapshot_file"; then
    missing_sample "AWS query failed"
fi

if fields=$(python3 "$parser" "$snapshot_file"); then
    IFS=$'\t' read -r revision desired running pending rollout <<< "$fields"
else
    missing_sample "snapshot parsing failed"
fi

if [[ ! "$desired" =~ ^(0|[1-9][0-9]{0,9})$ ]] ||
   [[ ! "$running" =~ ^(0|[1-9][0-9]{0,9})$ ]]; then
    missing_sample "counts exceed the monitor's supported range"
fi

printf '%s %s\n' "$desired" "$running"
