#!/usr/bin/env bash
# Give an image that is already in ECR a second tag, without a rebuild:
#   scripts/tag-image.sh <existing-tag> <new-tag>
# Used by the release workflow: the image built on main (git SHA tag) also gets
# the semver tag, so prod runs exactly the bytes that were tested.
set -euo pipefail
export AWS_PAGER=""
REGION="${AWS_DEFAULT_REGION:-us-east-1}"
REPO_NAME="${PREFIX:-dv-arman-sarsenbayev-3570}-campus-app"
[ $# -eq 2 ] || { echo "Usage: $(basename "$0") <existing-tag> <new-tag>" >&2; exit 2; }
FROM="$1"; TO="$2"

if aws ecr describe-images --region "$REGION" --repository-name "$REPO_NAME" --image-ids imageTag="$TO" >/dev/null 2>&1; then
  echo "tag $TO already exists (tags are immutable), nothing to do"; exit 0
fi
MANIFEST=$(aws ecr batch-get-image --region "$REGION" --repository-name "$REPO_NAME" \
  --image-ids imageTag="$FROM" --query 'images[0].imageManifest' --output text)
[ -n "$MANIFEST" ] && [ "$MANIFEST" != None ] || { echo "tag-image: ERROR: $FROM is not in ECR" >&2; exit 1; }
aws ecr put-image --region "$REGION" --repository-name "$REPO_NAME" \
  --image-tag "$TO" --image-manifest "$MANIFEST" --query 'image.imageId' --output text
echo "$REPO_NAME: $FROM is now also tagged $TO"
