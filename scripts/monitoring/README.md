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
