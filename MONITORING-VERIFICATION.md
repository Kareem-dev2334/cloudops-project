# CloudWatch Verification

Date: 24 October 2026
Region: ap-southeast-2

## Log retention

Log group: /ecs/cloudops-task

The initial query returned no retention policy.
A 30-day retention policy was applied and verified.

Log events older than the retention period become eligible for deletion.

## Temporary CPU alarm

Alarm name: cloudops-service-high-cpu
Namespace: AWS/ECS
Metric: CPUUtilization
Statistic: Average
ClusterName: CloudOps-Cluster
ServiceName: cloudops-service

Configuration verified:
- Threshold: greater than 80 percent.
- Period: 60 seconds.
- Evaluation periods: 2.
- Datapoints to alarm: 2.
- Missing data treatment: missing.
- Actions disabled; no notification or scaling actions configured.

The initial state was INSUFFICIENT_DATA.
The returned reason was "Unchecked: Initial alarm creation".

## Cleanup

The temporary alarm was deleted after inspection.
A describe-alarms query for its name returned an empty list.

The log group's 30-day retention policy remains configured.

## Limits

This exercise verified configuration and deletion.
It did not verify a real CPU threshold breach, notification delivery,
or application availability.

No ECS tasks or RDS instances were started for this exercise.
No CPU alarm remains deployed after cleanup.

## Read-only review — 9 November 2026

In `ap-southeast-2`, `cloudops-service` referenced `cloudops-task:6` with
zero desired, running, and pending tasks. Both containers were configured
to use `awslogs` with `/ecs/cloudops-task`. The log group had 30-day retention.

Historical logs from 26 October showed Nginx forwarding `/api/users` to
the backend as `/users`, which returned `401`. Both containers logged
`/health` returning `200`. Database connectivity was not tested, and no
ECS tasks were started during this review.

## Read-only task-count monitoring — 23 December 2026

From AWS CloudShell, the ECS sampler queried cloudops-service in
CloudOps-Cluster, in ap-southeast-2.

Three observations, separated by five-second waits, each reported:
Desired=0 Running=0 State=paused Consecutive=0 Alert=0

All observations passed through one monitor process. No alerts were printed.
The commands did not start tasks or modify AWS resources.

Automated tests used fake responses to verify shortfalls, missing data,
duplicate-alert suppression, and recovery.

The real AWS exercise verified paused-state sampling only. Task counts
do not prove HTTP availability. No notification delivery was tested.

## IAM monitoring verification — 23 December 2026

CloudShell identity was confirmed as:
arn:aws:iam::895770859713:user/cloudops-ecr-deployer

Initially, CloudShell access was unavailable. The inline policy
CloudOps-CloudShell-Session was added with the four session-launch actions
and cloudshell:PutCredentials.

The user's first ecs:DescribeServices request was denied because no
identity-based policy allowed that action. The inline policy
CloudOps-ECS-Monitor-ReadOnly was then added, allowing ecs:DescribeServices
only for:
arn:aws:ecs:ap-southeast-2:895770859713:service/CloudOps-Cluster/cloudops-service

Under the IAM user, the service query returned revision 6 with desired,
running, and pending counts all zero. The configuration verifier exited 0,
and the sampler printed 0 0.

The evidence wrapper exited 0 and recorded a UTC start time of
2026-12-23T13:41:04Z, expected revision 6, and verification exit code 0.

IAM permissions were changed during this exercise. The verification
commands did not start ECS tasks or modify service configuration.
Live application recovery was not tested.

The user retains existing ECR deployment permissions and is not a wholly
read-only identity. Earlier custom-policy simulations tested the isolated
ECS policy; they did not establish this user's complete effective access.
