#!/bin/bash
# Reference copy of the deploy script — the "live" version is installed on the
# EC2 instance by Terraform's user_data. Update this file and re-apply Terraform
# (or edit /opt/deploy.sh on the instance directly) if you need to change logic.
set -euo pipefail

SHA=$1
APP_NAME="ehi-app"
S3_BUCKET="ehi-ci-cd-artifacts-718780249654"
APP_DIR="/opt/$APP_NAME"
RELEASE_DIR="/opt/releases/$SHA"

echo "Deploying $SHA..."

mkdir -p "$RELEASE_DIR"
aws s3 cp "s3://$S3_BUCKET/releases/$SHA.tar.gz" /tmp/release.tar.gz
tar -xzf /tmp/release.tar.gz -C "$RELEASE_DIR"
rm /tmp/release.tar.gz

chown -R ec2-user:ec2-user "$RELEASE_DIR"

# Atomic symlink swap — enables instant rollback
ln -sfn "$RELEASE_DIR" "$APP_DIR"

systemctl restart "$APP_NAME"

# Keep only last 5 releases
ls -dt /opt/releases/*/ | tail -n +6 | xargs -r rm -rf

echo "Deployed $SHA successfully"
