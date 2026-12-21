#!/bin/bash
# First boot only (cloud-init). Everything the server needs is here, so a replaced
# server rebuilds itself with no manual steps.
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y docker.io docker-compose-v2

systemctl enable --now docker
usermod -aG docker ubuntu
