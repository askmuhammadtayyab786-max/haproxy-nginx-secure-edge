#!/usr/bin/env bash
# Host firewall: only 80/443 public, SSH only from the jump server.
set -euo pipefail
ufw default deny incoming
ufw default allow outgoing
ufw allow 80/tcp
ufw allow 443/tcp
ufw allow from <JUMP_SERVER_IP> to any port 22 proto tcp
ufw --force enable
ufw status verbose
