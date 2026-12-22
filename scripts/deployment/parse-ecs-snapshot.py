#!/usr/bin/env python3
import json
import re
import sys


def reject(message):
    print(f"Snapshot rejected: {message}", file=sys.stderr)
    sys.exit(1)


if len(sys.argv) != 2:
    print(f"Usage: {sys.argv[0]} SNAPSHOT_FILE", file=sys.stderr)
    sys.exit(2)

try:
    with open(sys.argv[1], encoding="utf-8") as source:
        snapshot = json.load(source)
except (OSError, ValueError) as error:
    reject(str(error))

if not isinstance(snapshot, dict):
    reject("expected a JSON object")

if snapshot.get("Failures") != []:
    reject("API failures are present or the Failures field is invalid")

services = snapshot.get("Services")
if not isinstance(services, list) or len(services) != 1:
    reject("expected exactly one service")

service = services[0]
if not isinstance(service, dict):
    reject("invalid service object")

task_definition = service.get("TaskDefinition")
if not isinstance(task_definition, str):
    reject("missing task-definition ARN")

match = re.fullmatch(
    r"arn:aws:ecs:ap-southeast-2:895770859713:"
    r"task-definition/cloudops-task:([1-9][0-9]*)",
    task_definition,
)
if not match:
    reject("unexpected task-definition ARN")

counts = [service.get(name) for name in ("Desired", "Running", "Pending")]
if any(type(value) is not int or value < 0 for value in counts):
    reject("missing or invalid task count")

deployments = service.get("Deployments")
if not isinstance(deployments, list):
    reject("missing deployments")

primary = [
    item for item in deployments
    if isinstance(item, dict) and item.get("Status") == "PRIMARY"
]
if len(primary) != 1:
    reject("expected exactly one PRIMARY deployment")

deployment = primary[0]
if deployment.get("TaskDefinition") != task_definition:
    reject("PRIMARY deployment does not match the service revision")

rollout = deployment.get("Rollout")
if rollout not in ("COMPLETED", "IN_PROGRESS", "FAILED"):
    reject("missing or invalid rollout state")

print(match.group(1), *counts, rollout, sep="\t")
