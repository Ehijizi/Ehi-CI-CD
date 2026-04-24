# Ehi-CI-CD

Node.js application with CI/CD pipeline deploying to AWS EC2 via GitHub Actions.

## What's in here

```
.
├── .github/workflows/deploy.yml   # GitHub Actions pipeline
├── terraform/                     # AWS infrastructure as code
│   ├── main.tf                    # Everything: IAM, EC2, S3, security groups
│   └── user_data.sh               # EC2 bootstrap script
├── scripts/
│   ├── deploy.sh                  # Reference copy of on-instance deploy script
│   └── rollback.sh                # Rollback to a previous release
├── systemd/
│   └── ehi-app.service            # Reference copy of systemd unit
├── index.js                       # Sample Node app (replace with yours)
└── package.json
```

## Configured values

| Setting | Value |
|---|---|
| AWS account ID | `718780249654` |
| AWS region | `eu-west-2` (London) |
| GitHub repo | `Ehi-CI-CD` |
| S3 artifact bucket | `ehi-ci-cd-artifacts-718780249654` |
| App name | `ehi-app` |
| Node version | `20` |
| App port | `3000` |

## Setup: the first time

### 1. Push this code to your GitHub repo

```bash
cd ehi-ci-cd
git init
git add .
git commit -m "Initial CI/CD pipeline setup"
git branch -M main
git remote add origin https://github.com/Ehijizi/Ehi-CI-CD.git
git push -u origin main
```

The first push will trigger the workflow, but it'll fail until you've done step 2. That's fine.

### 2. Apply the Terraform to create AWS infrastructure

You'll need [Terraform installed](https://developer.hashicorp.com/terraform/install) and AWS credentials configured locally (via `aws configure` or env vars) with enough permissions to create IAM roles, EC2 instances, and S3 buckets.

```bash
cd terraform
terraform init
terraform plan        # review what will be created
terraform apply
```

This creates:

- S3 bucket for build artifacts (versioned, lifecycle policy keeps costs low)
- GitHub OIDC identity provider
- IAM role `github-actions-deploy` that GitHub Actions assumes (no access keys needed)
- IAM role and instance profile for the EC2 instance
- Security group (ports 80 and 3000 open; no SSH — use SSM Session Manager)
- EC2 `t3.micro` instance (Amazon Linux 2023) bootstrapped with Node.js, systemd unit, and deploy script
- Tags the instance with `Role=app-server` so SSM can target it

When it finishes, note the outputs — especially `instance_public_ip`.

### 3. Configure the GitHub environment (optional but recommended)

In your GitHub repo → Settings → Environments → New environment → name it `production`. Add required reviewers if you want a manual approval gate before deploys reach production.

### 4. Re-run the workflow

Either push a new commit or go to Actions → "Build and Deploy to EC2" → Run workflow. It should now:

1. Install dependencies and run tests
2. Package the app and upload to S3
3. Tell SSM to run `/opt/deploy.sh <sha>` on the EC2 instance
4. The deploy script downloads the artifact, extracts it, swaps the symlink, and restarts the systemd service

### 5. Verify

```bash
# Get the instance public IP from Terraform output
cd terraform
terraform output instance_public_ip

# Then:
curl http://<that-ip>:3000/
curl http://<that-ip>:3000/health
```

## Connecting to the instance (no SSH needed)

Use SSM Session Manager:

```bash
aws ssm start-session --target <instance-id> --region eu-west-2
```

You can get the instance ID from `terraform output instance_id`.

## Rollback

SSH-less rollback via SSM:

```bash
aws ssm send-command \
  --document-name "AWS-RunShellScript" \
  --targets "Key=tag:Role,Values=app-server" \
  --parameters 'commands=["/opt/deploy.sh <previous-sha>"]' \
  --region eu-west-2
```

Or connect via SSM Session Manager and run `/opt/rollback.sh` (after copying `scripts/rollback.sh` onto the instance) to see available releases and pick one.

## Enabling the health check

Once you know your instance's public IP (or set up a domain), uncomment the `Health check` step at the bottom of `.github/workflows/deploy.yml` and set `HEALTH_URL`.

## Cost note

A `t3.micro` instance in eu-west-2 is roughly £6–£7/month (or free for the first year under the AWS Free Tier). S3 costs for this workload will be pence per month.

## Security notes

- No AWS access keys are stored in GitHub — authentication uses OIDC, scoped to this specific repo
- No inbound SSH on the EC2 instance — management is via SSM Session Manager
- The security group currently allows port 3000 from anywhere; for production, put an ALB or CloudFront in front and restrict the SG to just the load balancer
- Consider enabling branch protection on `main` and requiring PR review before deploys
