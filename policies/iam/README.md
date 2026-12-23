# CloudOps monitoring IAM policy

cloudops-monitor-readonly.json allows ecs:DescribeServices for:
arn:aws:ecs:ap-southeast-2:895770859713:service/CloudOps-Cluster/cloudops-service

It supports the read-only ECS verification and sampling scripts.
It does not grant ECS write actions, access to other services, or
permission to launch AWS CloudShell.

## Policy simulation — 23 December 2026

AWS IAM SimulateCustomPolicy returned:

| Action | Resource | Decision |
|---|---|---|
| ecs:DescribeServices | CloudOps-Cluster/cloudops-service | allowed |
| ecs:UpdateService | CloudOps-Cluster/cloudops-service | implicitDeny |
| ecs:DescribeServices | CloudOps-Cluster/other-service | implicitDeny |

The other-service ARN was hypothetical. The simulation did not execute
ECS operations or attach the policy to an identity.

These results apply to this policy alone. An implicit deny means no
matching allow was found; another policy could grant that permission.
An identity's complete effective permissions have not been verified.

The policy passed a local JSON syntax check.
