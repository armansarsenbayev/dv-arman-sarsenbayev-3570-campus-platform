# ADR 0001: k3s on two EC2 nodes instead of EKS

- Status: accepted
- Date: 2026-12-18

## Context

My variant says `cluster = managed-k8s-if-credits`. The only cloud I have is AWS Academy
Learner Lab. It has a small budget (about $50 for the whole course) and it cannot create
IAM roles, so the EKS cluster role and node role cannot be made. The EKS control plane
alone costs $0.10 per hour, which is a large part of the budget.

## Decision

Use the fallback `k3s-2-nodes`:

- k3s server (control plane and workloads) on a `t3.medium` in the private subnet `app-a`, IP `10.221.10.10`
- k3s agent on a `t3.small` in the private subnet `app-b` (other AZ)
- both built only by Terraform and user data, both use `LabInstanceProfile`
- the agent joins with a token from SSM Parameter Store (checked: non-empty, at least 32 characters)
- Traefik (built into k3s) is the ingress, exposed as NodePort 30080 behind the public ALB

## Consequences

- Cheap and fully automated; the same manifests would work on EKS.
- The control plane is a single node: if the server dies, the API is gone (workloads on the
  agent keep running). For a student project this is accepted; a real system would use
  3 servers or EKS.
- The node failure drill drains the agent, because the server also runs the control plane.
