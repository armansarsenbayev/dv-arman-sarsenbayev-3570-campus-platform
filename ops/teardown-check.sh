#!/usr/bin/env bash
# teardown-check.sh: after `terraform destroy`, list everything that still exists in AWS for
# this project (name prefix or tag Project=<prefix>). Optionally delete runtime leftovers that
# Terraform does not own (EBS snapshots, loose volumes, S3 objects, ECR images, saved queries).
set -euo pipefail
export AWS_PAGER=""

usage() {
  cat <<EOF
Usage: $(basename "$0") [-p PREFIX] [-r REGION] [--delete] [-h]

Lists project resources that still exist after terraform destroy.
The state bucket PREFIX-tfstate (infra/bootstrap) is kept on purpose and only reported.

  -p PREFIX   name prefix and Project tag (default: dv-arman-sarsenbayev-3570)
  -r REGION   AWS region (default: \$AWS_DEFAULT_REGION or us-east-1)
  --delete    after a typed confirmation, delete runtime leftovers (snapshots, available
              volumes, S3 buckets, ECR repositories, log groups, SSM parameters, saved queries).
              Network, VMs and the ALB are Terraform's job: run terraform destroy for them.
  -h          show this help

Exit codes: 0 nothing left, 1 something is left (or deletion failed), 2 wrong usage.
EOF
}

PREFIX="dv-arman-sarsenbayev-3570"
REGION="${AWS_DEFAULT_REGION:-us-east-1}"
DELETE=0
while [ $# -gt 0 ]; do
  case "$1" in
    -p) PREFIX="${2:?}"; shift 2 ;;
    -r) REGION="${2:?}"; shift 2 ;;
    --delete) DELETE=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "teardown-check: ERROR: unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
done
command -v aws >/dev/null || { echo "teardown-check: ERROR: aws CLI not found" >&2; exit 1; }
aws sts get-caller-identity --region "$REGION" >/dev/null 2>&1 \
  || { echo "teardown-check: ERROR: no valid AWS credentials (Learner Lab session expired?)" >&2; exit 1; }

A=(aws --region "$REGION" --output text)
LEFT=0
# check TITLE LIST: print the list, count it as leftovers when not empty
check() {
  local title="$1" list="$2"
  list=$(printf '%s\n' "$list" | grep -v -e '^None$' -e '^$' || true)
  if [ -z "$list" ]; then
    printf '%-26s none\n' "$title"
  else
    printf '%-26s %s left:\n' "$title" "$(printf '%s\n' "$list" | wc -l)"
    printf '%s\n' "$list" | sed 's/^/    /'
    LEFT=$((LEFT + $(printf '%s\n' "$list" | wc -l)))
  fi
}
TAG="Name=tag:Project,Values=$PREFIX"

echo "teardown-check: prefix $PREFIX, region $REGION, $(date -u +%FT%TZ)"
INST=$("${A[@]}" ec2 describe-instances --filters "$TAG" "Name=instance-state-name,Values=pending,running,stopping,stopped,shutting-down" --query 'Reservations[].Instances[].[InstanceId,State.Name]')
check "EC2 instances" "$INST"
VOLS=$("${A[@]}" ec2 describe-volumes --filters "$TAG" --query 'Volumes[].[VolumeId,State,Size]')
check "EBS volumes" "$VOLS"
SNAPS=$("${A[@]}" ec2 describe-snapshots --owner-ids self --filters "$TAG" --query 'Snapshots[].[SnapshotId,VolumeSize]')
check "EBS snapshots" "$SNAPS"
check "NAT gateways" "$("${A[@]}" ec2 describe-nat-gateways --filter "$TAG" "Name=state,Values=pending,available,deleting" --query 'NatGateways[].[NatGatewayId,State]')"
check "Elastic IPs" "$("${A[@]}" ec2 describe-addresses --filters "$TAG" --query 'Addresses[].[AllocationId,PublicIp]')"
check "VPCs" "$("${A[@]}" ec2 describe-vpcs --filters "$TAG" --query 'Vpcs[].[VpcId,CidrBlock]')"
check "Security groups" "$("${A[@]}" ec2 describe-security-groups --filters "$TAG" --query 'SecurityGroups[].[GroupId,GroupName]')"
check "Load balancers" "$("${A[@]}" elbv2 describe-load-balancers --query "LoadBalancers[?starts_with(LoadBalancerName,'$PREFIX')].LoadBalancerName")"
check "Target groups" "$("${A[@]}" elbv2 describe-target-groups --query "TargetGroups[?starts_with(TargetGroupName,'$PREFIX')].TargetGroupName")"
check "ACM certificates" "$("${A[@]}" acm list-certificates --query "CertificateSummaryList[?contains(DomainName,'$PREFIX')].CertificateArn")"
BUCKETS=$("${A[@]}" s3api list-buckets --query "Buckets[?starts_with(Name,'$PREFIX')].Name" | tr '\t' '\n' | grep -vx "$PREFIX-tfstate" || true)
check "S3 buckets" "$BUCKETS"
REPOS=$("${A[@]}" ecr describe-repositories --query "repositories[?starts_with(repositoryName,'$PREFIX')].repositoryName" 2>/dev/null | tr '\t' '\n' || true)
check "ECR repositories" "$REPOS"
LOGS=$("${A[@]}" logs describe-log-groups --log-group-name-prefix "/$PREFIX" --query 'logGroups[].logGroupName' | tr '\t' '\n')
check "CloudWatch log groups" "$LOGS"
QUERIES=$("${A[@]}" logs describe-query-definitions --query-definition-name-prefix "$PREFIX" --query 'queryDefinitions[].[queryDefinitionId,name]')
check "Saved Logs queries" "$QUERIES"
PARAMS=$("${A[@]}" ssm get-parameters-by-path --path "/$PREFIX" --recursive --query 'Parameters[].Name' | tr '\t' '\n')
check "SSM parameters" "$PARAMS"
check "CloudWatch alarms" "$("${A[@]}" cloudwatch describe-alarms --alarm-name-prefix "$PREFIX" --query 'MetricAlarms[].AlarmName')"
check "SNS topics" "$("${A[@]}" sns list-topics --query "Topics[?contains(TopicArn,'$PREFIX')].TopicArn")"

STATE=$("${A[@]}" s3api list-buckets --query "Buckets[?Name=='$PREFIX-tfstate'].Name")
echo "kept on purpose:           ${STATE:-none} (remote state + DR copy of the last backup, infra/bootstrap)"

if [ "$DELETE" -eq 1 ] && [ "$LEFT" -gt 0 ]; then
  if [ -n "$INST" ]; then
    echo "teardown-check: ERROR: VMs still exist, run terraform destroy first" >&2; exit 1
  fi
  read -r -p "Type the prefix ($PREFIX) to delete the runtime leftovers listed above: " ANSWER
  [ "$ANSWER" = "$PREFIX" ] || { echo "teardown-check: not confirmed, nothing deleted" >&2; exit 1; }
  for s in $(printf '%s\n' "$SNAPS" | awk '{print $1}'); do "${A[@]}" ec2 delete-snapshot --snapshot-id "$s"; echo "deleted snapshot $s"; done
  for v in $(printf '%s\n' "$VOLS" | awk '$2=="available"{print $1}'); do "${A[@]}" ec2 delete-volume --volume-id "$v"; echo "deleted volume $v"; done
  for b in $BUCKETS; do bash "$(dirname "$0")/../scripts/delete-bucket.sh" "$b"; done
  for r in $REPOS; do "${A[@]}" ecr delete-repository --repository-name "$r" --force >/dev/null; echo "deleted ECR $r"; done
  for g in $LOGS; do "${A[@]}" logs delete-log-group --log-group-name "$g"; echo "deleted log group $g"; done
  for q in $(printf '%s\n' "$QUERIES" | awk '{print $1}'); do "${A[@]}" logs delete-query-definition --query-definition-id "$q" >/dev/null; echo "deleted saved query $q"; done
  for p in $PARAMS; do "${A[@]}" ssm delete-parameter --name "$p"; echo "deleted parameter $p"; done
  echo "teardown-check: run again without --delete to confirm nothing is left"
  exit 1
fi

if [ "$LEFT" -eq 0 ]; then
  echo "teardown-check: OK, nothing left"
else
  echo "teardown-check: $LEFT resource(s) left"
  exit 1
fi
