# Three-Tier Web App Deployment on AWS

A complete, hands-on DevOps project: a To-Do List application (React + Node.js +
MySQL) deployed on AWS using a proper 3-tier architecture, fully provisioned with
Terraform and deployed through a CI/CD pipeline.

This single project is designed to demonstrate, end-to-end:

- **Cloud Platform (AWS):** EC2, S3, IAM, VPC, EBS, Route 53, CloudWatch, Auto Scaling, Load Balancer
- **Operating Systems:** Linux (Amazon Linux / Ubuntu), basic Windows-side Git usage
- **Networking:** TCP/IP, subnetting, routing, NAT, DNS, Security Groups, NACLs
- **Version Control:** Git & GitHub
- **IaC:** Terraform
- **CI/CD:** Jenkins and GitHub Actions
- **Containerization:** Docker
- **Scripting:** Bash and Python
- **Monitoring & Logging:** CloudWatch, Linux system logs
- **Database:** MySQL (RDS)
- **Core concepts:** virtualization, IaC, CI/CD pipelines, troubleshooting

---

## 1. Architecture Overview

```
                        Internet
                            │
                    Route 53 (DNS)
                            │
                  Public ALB (port 80)
                            │
          ┌─────────────────┴─────────────────┐
          │                                   │
   Public Subnet AZ-1                  Public Subnet AZ-2
   Frontend EC2 (Nginx + React)        Frontend EC2 (Nginx + React)
   [Auto Scaling Group: 2-4]
          │                                   │
          └─────────────────┬─────────────────┘
                             │
                  Internal ALB (port 5000)
                             │
          ┌──────────────────┴──────────────────┐
          │                                      │
   Private Subnet AZ-1                  Private Subnet AZ-2
   Backend EC2 (Node/Express)            Backend EC2 (Node/Express)
   [Auto Scaling Group: 2-4]
          │                                      │
          └──────────────────┬───────────────────┘
                              │
                  DB Subnet Group (2 AZs)
                       RDS MySQL (private, no public IP)
```

**Tier breakdown:**
- **Web tier (public subnets):** React app served by Nginx, behind a public ALB
- **App tier (private subnets):** Node.js/Express REST API, reached only via internal ALB
- **DB tier (isolated DB subnets):** RDS MySQL, reachable only from the app tier

Security Groups are layered so each tier only accepts traffic from the tier in front
of it — internet → ALB → web → app → db. Nothing reaches the database directly from
the internet.

---

## 2. Repository Structure

```
project/
├── app/
│   ├── frontend/        React app + Dockerfile + nginx.conf
│   └── backend/         Express API + Dockerfile
├── terraform/            All AWS infrastructure (IaC)
├── jenkins/Jenkinsfile   Jenkins pipeline
├── .github/workflows/    GitHub Actions pipeline
├── scripts/              Bash + Python ops scripts
├── docker-compose.yml    Local 3-tier test environment
└── README.md
```

---

## 3. Prerequisites

Install locally before starting:
- AWS account + AWS CLI (`aws configure` with your access key/secret)
- Terraform >= 1.5
- Docker + Docker Compose
- Node.js 18+
- Git + a GitHub account
- An EC2 key pair created in your target AWS region (for SSH)

---

## 4. Phase 1 — Run It Locally First (Docker)

Always validate the app works in containers before touching AWS.

```bash
git clone https://github.com/your-username/three-tier-aws-app.git
cd three-tier-aws-app
docker-compose up --build
```

- Frontend: http://localhost:8080
- Backend health check: http://localhost:5000/health
- MySQL: localhost:3306 (root/password)

Confirm you can add/complete/delete tasks in the browser before moving to AWS.

```bash
docker-compose down -v   # tear down when done testing
```

---

## 5. Phase 2 — Push Code to GitHub (Version Control)

```bash
git init
git add .
git commit -m "Initial commit: 3-tier app, Terraform, CI/CD"
git branch -M main
git remote add origin https://github.com/your-username/three-tier-aws-app.git
git push -u origin main
```

Use feature branches + pull requests for any future change:
```bash
git checkout -b feature/add-priority-field
# make changes
git add . && git commit -m "Add task priority field"
git push origin feature/add-priority-field
# open a Pull Request on GitHub, review, merge to main
```

---

## 6. Phase 3 — Provision AWS Infrastructure (Terraform)

All infra lives in `terraform/`: VPC, public/private/DB subnets across 2 AZs, an
Internet Gateway, a NAT Gateway, route tables, layered Security Groups, an RDS
MySQL instance, IAM roles for CloudWatch/SSM, Launch Templates, two Auto Scaling
Groups (frontend + backend), two Application Load Balancers (public + internal),
CloudWatch alarms, and an optional Route 53 record.

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# edit terraform.tfvars with your key_name, db_password, docker_hub_user

terraform init        # downloads AWS provider
terraform validate
terraform plan        # review what will be created
terraform apply        # type 'yes' to provision real AWS resources
```

After apply finishes, note the outputs:
```bash
terraform output frontend_alb_dns   # this is your app's public URL
terraform output rds_endpoint
```

**To tear everything down (avoid ongoing AWS charges):**
```bash
terraform destroy
```

### What each Terraform file does
| File | Purpose |
|---|---|
| `provider.tf` | AWS provider + region |
| `networking.tf` | VPC, subnets, IGW, NAT, route tables |
| `security_groups.tf` | Layered SGs: ALB → web → app → db |
| `rds.tf` | MySQL RDS instance in isolated DB subnets |
| `iam.tf` | EC2 IAM role for CloudWatch + SSM access |
| `ec2_asg.tf` | Launch templates + Auto Scaling Groups for both tiers |
| `alb.tf` | Public ALB (frontend) + internal ALB (backend) |
| `route53.tf` | Optional custom domain DNS record |
| `cloudwatch.tf` | CPU/status-check alarms |
| `outputs.tf` | Prints useful endpoints after apply |

---

## 7. Phase 4 — Containerize the App (Docker)

Each tier has its own Dockerfile:
- `app/backend/Dockerfile` — Node 18 Alpine image, includes a container `HEALTHCHECK`
  hitting `/health`
- `app/frontend/Dockerfile` — multi-stage build: compiles React, then serves the
  static build through Nginx (small final image, no Node.js in production image)

Build and push manually once, to confirm images work, before wiring up CI/CD:
```bash
docker build -t your-dockerhub-username/todo-backend:latest ./app/backend
docker build -t your-dockerhub-username/todo-frontend:latest ./app/frontend

docker login
docker push your-dockerhub-username/todo-backend:latest
docker push your-dockerhub-username/todo-frontend:latest
```

The EC2 user-data scripts in `ec2_asg.tf` pull these exact images on boot.

---

## 8. Phase 5 — CI/CD Pipeline

Two options are included — use either one (or both, for practice).

### Option A: GitHub Actions (`.github/workflows/deploy.yml`)
Add these repo secrets under **Settings → Secrets and variables → Actions**:
`DOCKERHUB_USERNAME`, `DOCKERHUB_TOKEN`, `AWS_ACCESS_KEY_ID`,
`AWS_SECRET_ACCESS_KEY`, `EC2_KEY_NAME`, `DB_PASSWORD`.

Every push to `main` will: build both Docker images → push to Docker Hub →
run `terraform apply` → trigger an EC2 instance refresh so the ASGs pull the
new images.

### Option B: Jenkins (`jenkins/Jenkinsfile`)
1. Install Jenkins on an EC2 instance (or locally) with the Docker, Git, and
   Terraform plugins/tools available on the agent.
2. Add a "Docker Hub" username/password credential with ID `dockerhub-creds`.
3. Create a new Pipeline job pointing at this repo, using `jenkins/Jenkinsfile`.
4. Trigger the build (or set up a GitHub webhook for automatic triggers on push).

Stages: checkout → build both images → run backend tests → push images →
`terraform apply` → refresh both Auto Scaling Groups.

---

## 9. Phase 6 — Monitoring & Logging

- **CloudWatch Alarms** (`cloudwatch.tf`): high CPU on the frontend ASG, high CPU
  on RDS, and EC2 status-check failures.
- **`scripts/monitor.sh`**: run via cron on each instance every 5 minutes; logs
  CPU/memory/disk to `/var/log/app_monitor.log` and pushes a custom disk-usage
  metric to CloudWatch.
- **`scripts/health_check.py`**: standalone Python troubleshooting tool — checks
  the frontend ALB, backend `/health` endpoint, and RDS port connectivity in one
  run, useful when diagnosing which tier is down.

To view logs centrally, install the CloudWatch agent (IAM permissions are already
attached via `iam.tf`) and ship `/var/log/app_monitor.log` to a CloudWatch Log Group.

---

## 10. Phase 7 — Database Backups

`scripts/backup_db.sh` dumps the MySQL database and uploads it to S3, deleting
backups older than 30 days. Schedule it with cron on a backend instance:
```bash
crontab -e
# add this line to back up daily at 2 AM:
0 2 * * * /home/ec2-user/scripts/backup_db.sh
```

---

## 11. Troubleshooting Checklist

| Symptom | Likely cause | Check |
|---|---|---|
| ALB shows "unhealthy" targets | App not listening on expected port, or SG blocking ALB | Target group health check path, Security Group inbound rules |
| Frontend loads but API calls fail | Nginx `proxy_pass` pointing to wrong backend address | `nginx.conf` `BACKEND_PRIVATE_IP` placeholder |
| Backend can't reach RDS | DB Security Group not allowing app tier, or wrong endpoint | `db_sg` ingress rules, `DB_HOST` env var |
| ASG instances keep terminating | User-data script failing, or AMI doesn't have Docker pre-installed | EC2 system log (`Get system log` in console), `/var/log/cloud-init-output.log` |
| Terraform apply fails on RDS | Password too weak/short, or subnet group AZ mismatch | RDS password policy, `db_subnet_group` AZs match VPC AZs |
| No internet from private subnet | NAT Gateway not associated with private route table | `aws_route_table.private` route to `aws_nat_gateway.nat` |

Run `python3 scripts/health_check.py` any time to get a quick top-down status of
all three tiers.

---

## 12. Cost Note

This project uses `t2.micro`/`db.t3.micro` instances to stay within AWS Free Tier
where possible, but NAT Gateway, ALBs, and multi-instance ASGs do incur hourly
charges even when idle. Run `terraform destroy` when you're done experimenting.

---

## 13. Resume / Interview Talking Points

This project lets you speak to:
- Designing a segmented VPC with public/private/DB subnets across 2 AZs
- Writing reusable, modular Terraform to provision a full 3-tier AWS environment
- Containerizing a multi-service app and using multi-stage Docker builds
- Building CI/CD pipelines in both Jenkins and GitHub Actions
- Implementing defense-in-depth with layered Security Groups
- Setting up Auto Scaling driven by CloudWatch metrics
- Writing Bash/Python scripts for monitoring, backups, and troubleshooting
