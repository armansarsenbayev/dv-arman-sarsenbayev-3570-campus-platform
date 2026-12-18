#!/usr/bin/env bash
# Build -> push -> deploy, from the repo root, with AWS credentials loaded.
#   scripts/release.sh                 deploy the current commit (tag = 12-char git SHA)
#   scripts/release.sh <tag> [sha]     redeploy an image that is already in ECR (rollback, release)
# 1. builds the image and pushes it to ECR (immutable tag = git SHA), unless it is there
# 2. uploads k8s/ to s3://<prefix>-files/deploy/k8s/
# 3. runs deploy-app.sh on the k3s server through SSM Run Command (no SSH, no public
#    Kubernetes API) and fails if the rollout fails (new pods never Ready).
set -euo pipefail
export AWS_PAGER=""
REGION="${AWS_DEFAULT_REGION:-us-east-1}"
PREFIX="${PREFIX:-dv-arman-sarsenbayev-3570}"
REPO_NAME="$PREFIX-campus-app"

usage() { echo "Usage: $(basename "$0") [TAG [GIT_SHA]]"; }
case "${1:-}" in -h|--help) usage; exit 0 ;; esac

TAG="${1:-$(git rev-parse --short=12 HEAD)}"
SHA="${2:-$(git rev-parse --short=12 HEAD)}"

REPO=$(aws ecr describe-repositories --region "$REGION" --repository-names "$REPO_NAME" \
  --query 'repositories[0].repositoryUri' --output text)
SERVER=$(aws ec2 describe-instances --region "$REGION" \
  --filters "Name=tag:Name,Values=$PREFIX-k3s-server" "Name=instance-state-name,Values=running" \
  --query 'Reservations[0].Instances[0].InstanceId' --output text)
[ -n "$SERVER" ] && [ "$SERVER" != None ] || { echo "release: ERROR: no running $PREFIX-k3s-server" >&2; exit 1; }

if aws ecr describe-images --region "$REGION" --repository-name "$REPO_NAME" --image-ids imageTag="$TAG" >/dev/null 2>&1; then
  echo "image $REPO:$TAG is already in ECR (immutable tags), no build"
else
  if [ -n "${1:-}" ]; then echo "release: ERROR: tag $TAG is not in ECR" >&2; exit 1; fi
  if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
    echo "release: ERROR: commit your changes first, the tag must match a commit" >&2; exit 1
  fi
  aws ecr get-login-password --region "$REGION" | docker login --username AWS --password-stdin "${REPO%%/*}"
  docker build --provenance=false -t "$REPO:$TAG" . # one plain image, no index (ECR scan works)
  docker push "$REPO:$TAG"
fi

aws s3 sync --only-show-errors --delete k8s "s3://$PREFIX-files/deploy/k8s/" --region "$REGION"

CMD=$(aws ssm send-command --region "$REGION" --instance-ids "$SERVER" \
  --document-name AWS-RunShellScript --comment "deploy $TAG" --timeout-seconds 600 \
  --parameters commands="/usr/local/bin/deploy-app.sh $TAG $SHA" \
  --query Command.CommandId --output text)
echo "deploy $TAG on $SERVER, SSM command $CMD"

STATUS=Pending
while [ "$STATUS" = Pending ] || [ "$STATUS" = InProgress ] || [ "$STATUS" = Delayed ]; do
  sleep 5
  STATUS=$(aws ssm get-command-invocation --region "$REGION" --command-id "$CMD" --instance-id "$SERVER" \
    --query Status --output text 2>/dev/null || echo Pending)
done
aws ssm get-command-invocation --region "$REGION" --command-id "$CMD" --instance-id "$SERVER" \
  --query '[StandardOutputContent, StandardErrorContent]' --output text
echo "deploy status: $STATUS"
[ "$STATUS" = Success ]
