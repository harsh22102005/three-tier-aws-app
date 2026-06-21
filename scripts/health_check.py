#!/usr/bin/env python3
"""
health_check.py
Troubleshooting utility for the 3-tier app.
Checks: frontend ALB reachability, backend /health endpoint, and RDS connectivity.
Run manually or schedule via cron for proactive monitoring.
"""

import socket
import sys
import urllib.request
import json

FRONTEND_URL = "http://your-frontend-alb-dns.elb.amazonaws.com"
BACKEND_HEALTH_URL = "http://your-backend-alb-dns.elb.amazonaws.com:5000/health"
RDS_HOST = "your-rds-endpoint.rds.amazonaws.com"
RDS_PORT = 3306


def check_http(name, url, timeout=5):
    try:
        with urllib.request.urlopen(url, timeout=timeout) as response:
            status = response.status
            print(f"[OK] {name} reachable - HTTP {status}")
            return True
    except Exception as e:
        print(f"[FAIL] {name} unreachable - {e}")
        return False


def check_tcp_port(name, host, port, timeout=5):
    try:
        with socket.create_connection((host, port), timeout=timeout):
            print(f"[OK] {name} port {port} is open")
            return True
    except Exception as e:
        print(f"[FAIL] {name} port {port} check failed - {e}")
        return False


def main():
    print("Running 3-tier health check...\n")

    results = {
        "frontend": check_http("Frontend (ALB)", FRONTEND_URL),
        "backend": check_http("Backend (/health)", BACKEND_HEALTH_URL),
        "database": check_tcp_port("Database (RDS)", RDS_HOST, RDS_PORT),
    }

    print("\nSummary:")
    print(json.dumps(results, indent=2))

    if not all(results.values()):
        print("\nOne or more tiers failed. Check security groups, ASG instance "
              "health, and CloudWatch logs for details.")
        sys.exit(1)
    else:
        print("\nAll tiers healthy.")
        sys.exit(0)


if __name__ == "__main__":
    main()
