# shellcheck shell=bash disable=SC2154
# Shared boot functions for both k3s nodes (inserted into the user data by Terraform).
# REGION and PREFIX are set by the user data before this part.
export DEBIAN_FRONTEND=noninteractive
APT="apt-get -o DPkg::Lock::Timeout=600 -y"

install_base() {
  $APT update
  $APT install curl unzip jq ca-certificates unattended-upgrades
  systemctl disable --now ssh.socket ssh.service || true # access only through SSM Session Manager
  # AWS CLI v2 from the official zip, not snap (CSS4005 lesson: the Snap Store timed out)
  for i in $(seq 1 10); do
    curl -fsSL --max-time 120 https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip -o /tmp/awscliv2.zip && break
    echo "aws cli download failed ($i), retrying"; sleep 15
  done
  unzip -qo /tmp/awscliv2.zip -d /tmp && /tmp/aws/install --update
  command -v aws >/dev/null || { echo "FATAL: aws cli not installed"; exit 1; }
}

# write_secret NAME FILE MINLEN: wait until ops/set-secrets.sh has set NAME in SSM,
# check the length, write it with umask 077. Never prints the value.
write_secret() {
  local name="$1" file="$2" min="$3" value=""
  for i in $(seq 1 90); do
    value=$(aws ssm get-parameter --region "$REGION" --name "/$PREFIX/$name" --with-decryption \
      --query Parameter.Value --output text 2>/dev/null || true)
    if [ "${#value}" -ge "$min" ] && [[ "$value" != PLACEHOLDER* ]]; then break; fi
    echo "waiting for /$PREFIX/$name (set it with ops/set-secrets.sh) ($i)"; value=""; sleep 20
  done
  [ -n "$value" ] || { echo "FATAL: /$PREFIX/$name is not set"; exit 1; }
  ( umask 077; printf '%s' "$value" > "$file" )
  echo "secret $name written, sha256 $(sha256sum "$file" | cut -c1-12)"
}

imds() {
  local t
  t=$(curl -s -X PUT http://169.254.169.254/latest/api/token -H "X-aws-ec2-metadata-token-ttl-seconds: 300")
  curl -s -H "X-aws-ec2-metadata-token: $t" "http://169.254.169.254/latest/meta-data/$1"
}
