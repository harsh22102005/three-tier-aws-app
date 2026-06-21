#!/bin/bash
# setup_server.sh
# Run this on a fresh EC2 instance (Amazon Linux 2023 / Ubuntu) to prepare it
# for hosting either the frontend or backend tier manually (without Docker).
# Usage: ./setup_server.sh [frontend|backend]

set -e

ROLE=$1

if [[ -z "$ROLE" ]]; then
  echo "Usage: $0 [frontend|backend]"
  exit 1
fi

echo ">>> Updating system packages..."
sudo yum update -y || sudo apt update -y

echo ">>> Installing Node.js 18..."
curl -sL https://rpm.nodesource.com/setup_18.x | sudo bash - 2>/dev/null || \
curl -sL https://deb.nodesource.com/setup_18.x | sudo bash -
sudo yum install -y nodejs || sudo apt install -y nodejs

echo ">>> Installing Git..."
sudo yum install -y git || sudo apt install -y git

if [[ "$ROLE" == "backend" ]]; then
  echo ">>> Setting up backend tier..."
  git clone https://github.com/your-username/three-tier-aws-app.git /home/ec2-user/app
  cd /home/ec2-user/app/app/backend
  npm install
  echo "Set DB_HOST, DB_USER, DB_PASSWORD as environment variables before starting."
  echo "Run: npm start  (or use pm2 for production process management)"

elif [[ "$ROLE" == "frontend" ]]; then
  echo ">>> Installing Nginx for frontend tier..."
  sudo yum install -y nginx || sudo apt install -y nginx
  sudo systemctl enable nginx
  sudo systemctl start nginx
  git clone https://github.com/your-username/three-tier-aws-app.git /home/ec2-user/app
  cd /home/ec2-user/app/app/frontend
  npm install
  npm run build
  sudo cp -r build/* /usr/share/nginx/html/
  sudo systemctl restart nginx

else
  echo "Invalid role. Use 'frontend' or 'backend'."
  exit 1
fi

echo ">>> Setup complete for $ROLE tier."
