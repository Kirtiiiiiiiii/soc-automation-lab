#!/usr/bin/env bash
# Configure Cassandra, Elasticsearch and TheHive for a single-node lab (Part 3).
# Usage: sudo bash configure_thehive.sh <THEHIVE_PUBLIC_IP> [cluster_name]
set -euo pipefail

IP="${1:?Usage: configure_thehive.sh <THEHIVE_PUBLIC_IP> [cluster_name]}"
CLUSTER="${2:-mydfir}"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ $EUID -ne 0 ]]; then
  echo "Run as root (sudo)." >&2
  exit 1
fi
if ! [[ "$IP" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]]; then
  echo "Not an IPv4 address: $IP" >&2
  exit 1
fi

# --- Cassandra ---
CY=/etc/cassandra/cassandra.yaml
cp -n "$CY" "$CY.bak"
sed -i -E "s/^cluster_name:.*/cluster_name: '${CLUSTER}'/" "$CY"
sed -i -E "s/^listen_address:.*/listen_address: ${IP}/" "$CY"
sed -i -E "s/^rpc_address:.*/rpc_address: ${IP}/" "$CY"
sed -i -E "s/-[[:space:]]*seeds:.*/- seeds: \"${IP}:7000\"/" "$CY"
systemctl stop cassandra
rm -rf /var/lib/cassandra/*
systemctl enable --now cassandra

# --- Elasticsearch ---
ES=/etc/elasticsearch/elasticsearch.yml
cp -n "$ES" "$ES.bak"
sed "s/THEHIVE_IP/${IP}/g" "$REPO_DIR/configs/thehive/elasticsearch.yml" > "$ES"
mkdir -p /etc/elasticsearch/jvm.options.d
cp "$REPO_DIR/configs/thehive/jvm.options" /etc/elasticsearch/jvm.options.d/jvm.options
systemctl enable --now elasticsearch

# --- TheHive ---
mkdir -p /opt/thp
chown -R thehive:thehive /opt/thp
TH=/etc/thehive/application.conf
cp -n "$TH" "$TH.bak"
sed -i -E "s/hostname = \[\"[^\"]*\"\]/hostname = [\"${IP}\"]/g" "$TH"
sed -i -E "s/cluster-name = .*/cluster-name = ${CLUSTER}/" "$TH"
sed -i -E "s#^application.baseUrl = .*#application.baseUrl = \"http://${IP}:9000\"#" "$TH"
systemctl enable --now thehive

echo "Waiting for services..."
sleep 20
systemctl restart cassandra  # re-check: it sometimes stops
sleep 10
for s in cassandra elasticsearch thehive; do
  printf '%-14s %s\n' "$s" "$(systemctl is-active "$s")"
done
echo "TheHive: http://${IP}:9000  (admin@thehive.local / secret, change it)"
