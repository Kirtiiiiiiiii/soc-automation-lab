#!/usr/bin/env bash
# All-in-one Wazuh install (manager + indexer + dashboard) on Ubuntu 22.04/24.04.
# Usage: sudo bash install_wazuh.sh [wazuh_minor_version]   e.g. 4.14
set -euo pipefail

WAZUH_VERSION="${1:-4.14}"

if [[ $EUID -ne 0 ]]; then
  echo "Run as root (sudo)." >&2
  exit 1
fi

apt-get update -y
apt-get upgrade -y
apt-get install -y curl tar

cd /root
curl -sO "https://packages.wazuh.com/${WAZUH_VERSION}/wazuh-install.sh"
bash ./wazuh-install.sh -a

echo
echo "== Wazuh installed. Credentials (also in /root/wazuh-install-files.tar): =="
tar -O -xf wazuh-install-files.tar wazuh-install-files/wazuh-passwords.txt | grep -A1 "'admin'" || true
echo "Dashboard: https://$(curl -s ifconfig.me 2>/dev/null || hostname -I | awk '{print $1}')"
