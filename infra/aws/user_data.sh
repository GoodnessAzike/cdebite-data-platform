#!/bin/bash
# First boot only (cloud-init). Everything the server needs is here, so a replaced
# server rebuilds itself with no manual steps. Terraform fills in the values in braces.
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y docker.io docker-compose-v2 unzip openssl

systemctl enable --now docker
usermod -aG docker ubuntu

# AWS CLI v2: logs in to ECR and reads the image tag with the server's role.
curl -sSL "https://awscli.amazonaws.com/awscli-exe-linux-aarch64.zip" -o /tmp/awscli.zip
unzip -q /tmp/awscli.zip -d /tmp && /tmp/aws/install && rm -rf /tmp/aws /tmp/awscli.zip

mkdir -p /opt/cdebite
echo "${compose_b64}" | base64 -d > /opt/cdebite/docker-compose.yml

# Settings for Airflow. Passwords and keys are generated here, once, and stay on this disk.
cat > /opt/cdebite/.env <<ENV
AIRFLOW_IMAGE=
AWS_DEFAULT_REGION=${region}
RAW_BUCKET=${raw_bucket}
LOGS_BUCKET=${logs_bucket}
ALERT_TOPIC_ARN=${topic_arn}
POSTGRES_PASSWORD=$(openssl rand -hex 24)
AIRFLOW__API_AUTH__JWT_SECRET=$(openssl rand -hex 32)
AIRFLOW__CORE__FERNET_KEY=$(openssl rand -base64 32 | tr '+/' '-_')
ENV
chmod 600 /opt/cdebite/.env

# Every boot: run the image CD last published, then start Airflow.
cat > /opt/cdebite/start.sh <<'START'
#!/bin/bash
set -euo pipefail
cd /opt/cdebite
export AWS_DEFAULT_REGION=${region}
tag=$(aws ssm get-parameter --name "${tag_param}" --query Parameter.Value --output text)
if [[ "$tag" == "none" ]]; then
  echo "No image published yet; Airflow not started."
  exit 0
fi
aws ecr get-login-password | docker login --username AWS --password-stdin "${registry}"
sed -i "s|^AIRFLOW_IMAGE=.*|AIRFLOW_IMAGE=${repository_url}:$tag|" .env
docker compose pull --quiet
docker compose up -d
START
chmod +x /opt/cdebite/start.sh

cat > /etc/systemd/system/cdebite-airflow.service <<'UNIT'
[Unit]
Description=CDEBite Airflow
After=docker.service network-online.target
Wants=network-online.target
Requires=docker.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/opt/cdebite/start.sh

[Install]
WantedBy=multi-user.target
UNIT

systemctl daemon-reload
systemctl enable --now cdebite-airflow.service
