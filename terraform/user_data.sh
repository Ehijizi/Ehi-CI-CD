#!/bin/bash
set -euo pipefail

APP_NAME="${app_name}"
ARTIFACT_BUCKET="${artifact_bucket}"
NODE_VERSION="${node_version}"

# Update system
dnf update -y

# Install Node.js via NodeSource
curl -fsSL https://rpm.nodesource.com/setup_$${NODE_VERSION}.x | bash -
dnf install -y nodejs

# AWS CLI is pre-installed on Amazon Linux 2023, but ensure it's current
dnf install -y awscli || true

# Create app directories
mkdir -p /opt/$${APP_NAME}
mkdir -p /opt/releases
chown -R ec2-user:ec2-user /opt/$${APP_NAME} /opt/releases

# Install the deploy script
cat > /opt/deploy.sh <<'DEPLOY_SCRIPT'
#!/bin/bash
set -euo pipefail

SHA=$1
APP_NAME="__APP_NAME__"
S3_BUCKET="__S3_BUCKET__"
APP_DIR="/opt/$APP_NAME"
RELEASE_DIR="/opt/releases/$SHA"

echo "Deploying $SHA..."

mkdir -p "$RELEASE_DIR"
aws s3 cp "s3://$S3_BUCKET/releases/$SHA.tar.gz" /tmp/release.tar.gz
tar -xzf /tmp/release.tar.gz -C "$RELEASE_DIR"
rm /tmp/release.tar.gz

chown -R ec2-user:ec2-user "$RELEASE_DIR"

# Atomic symlink swap
ln -sfn "$RELEASE_DIR" "$APP_DIR"

# Restart the service
systemctl restart "$APP_NAME"

# Keep only last 5 releases
ls -dt /opt/releases/*/ | tail -n +6 | xargs -r rm -rf

echo "Deployed $SHA successfully"
DEPLOY_SCRIPT

sed -i "s|__APP_NAME__|$${APP_NAME}|g" /opt/deploy.sh
sed -i "s|__S3_BUCKET__|$${ARTIFACT_BUCKET}|g" /opt/deploy.sh
chmod +x /opt/deploy.sh

# Install the systemd unit
cat > /etc/systemd/system/$${APP_NAME}.service <<SYSTEMD_UNIT
[Unit]
Description=$${APP_NAME} Node.js application
After=network.target

[Service]
Type=simple
User=ec2-user
WorkingDirectory=/opt/$${APP_NAME}
ExecStart=/usr/bin/node /opt/$${APP_NAME}/index.js
Restart=on-failure
RestartSec=5
Environment=NODE_ENV=production
Environment=PORT=3000
StandardOutput=journal
StandardError=journal
SyslogIdentifier=$${APP_NAME}

[Install]
WantedBy=multi-user.target
SYSTEMD_UNIT

systemctl daemon-reload
systemctl enable $${APP_NAME}.service

# Note: don't start the service yet — there's no code deployed.
# The first GitHub Actions run will deploy code and the service will start then.
echo "Bootstrap complete. Awaiting first deployment."
