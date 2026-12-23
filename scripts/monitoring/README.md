# Task count monitor

Run from the repository root:

```bash
bash scripts/monitoring/monitor-task-counts.sh <<'SAMPLES'
1 0
1 0
missing missing
1 1
0 0
SAMPLES
```

Each input line contains the desired count followed by the running count.
Counts must be nonnegative integers without leading zeros, with at most
ten digits. Missing or invalid values are treated as missing data.

- Two consecutive shortfalls print one alert.
- Further shortfalls do not repeat an active alert.
- Missing data resets the streak but preserves an active alert.
- Running counts meeting or exceeding a positive desired count clear
  an active alert and print a recovery message.
- Desired count zero means paused and clears state without reporting recovery.

State lasts for one invocation only. Alerts are printed to standard output;
they do not change the process exit code or send notifications.

This script reads supplied samples. It does not query AWS, modify resources,
or verify application health.

Run the automated tests:

```bash
bash scripts/monitoring/test-monitor-task-counts.sh
```

## Read-only ECS observations

The sampler requires Bash, Python 3, AWS CLI, and permission to describe
the service. It queries `cloudops-service` in `CloudOps-Cluster`, in
`ap-southeast-2`, and validates the response using the deployment parser.
That parser is scoped to the CloudOps account and task-definition family.

```bash
bash scripts/monitoring/sample-ecs-task-counts.sh
echo "Sampler exit code: $?"
```

A valid observation prints `DESIRED RUNNING` and exits `0`. Query,
parsing, or setup failures print `missing missing` and exit `1`.
Diagnostics go to standard error. Unexpected arguments return `2`.

To take three observations, with five seconds between completed samples,
feed them into one monitor process:

```bash
(
    for observation in 1 2 3; do
        bash scripts/monitoring/sample-ecs-task-counts.sh || true
        if [ "$observation" -lt 3 ]; then
            sleep 5 || exit 1
        fi
    done
) | bash scripts/monitoring/monitor-task-counts.sh
```

The loop continues after a failed sample so the monitor can process its
missing-data record. One monitor process preserves alert state across
the observations. The pipeline's exit status is not an availability gate.

These commands read configuration without starting or modifying tasks.
Task counts do not prove HTTP availability. A desired count of zero is
reported as paused. Alerts are printed locally; no notifications are sent.

Sampler and integration tests use fake AWS responses:

```bash
bash scripts/monitoring/test-sample-ecs-task-counts.sh
```
