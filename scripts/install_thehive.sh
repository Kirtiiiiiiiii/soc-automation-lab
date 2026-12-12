#!/usr/bin/env bash
# Install TheHive 5 and its dependencies on Ubuntu 22.04:
#   Java (Amazon Corretto 11), Apache Cassandra 4.0, Elasticsearch 7.x, TheHive (latest 5.x DEB).
# StrangeBee retired its APT repo, so TheHive is downloaded from thehive.download.strangebee.com
# and verified against its SHA256 checksum.
# Usage: sudo bash install_thehive.sh
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Run as root (sudo)." >&2
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y wget curl gnupg jq apt-transport-https git ca-certificates \
  ca-certificates-java software-properties-common python3-pip lsb-release

# --- Java ---
wget -qO- https://apt.corretto.aws/corretto.key | gpg --dearmor --yes -o /usr/share/keyrings/corretto.gpg
echo "deb [signed-by=/usr/share/keyrings/corretto.gpg] https://apt.corretto.aws stable main" \
  > /etc/apt/sources.list.d/corretto.sources.list
apt-get update -y
apt-get install -y java-common java-11-amazon-corretto-jdk
grep -q JAVA_HOME /etc/environment || \
  echo 'JAVA_HOME="/usr/lib/jvm/java-11-amazon-corretto"' >> /etc/environment
export JAVA_HOME="/usr/lib/jvm/java-11-amazon-corretto"

# --- Cassandra 4.0 ---
wget -qO- https://downloads.apache.org/cassandra/KEYS | gpg --dearmor --yes -o /usr/share/keyrings/cassandra-archive.gpg
echo "deb [signed-by=/usr/share/keyrings/cassandra-archive.gpg] https://debian.cassandra.apache.org 40x main" \
  > /etc/apt/sources.list.d/cassandra.sources.list
apt-get update -y
apt-get install -y cassandra

# --- Elasticsearch 7.x ---
wget -qO- https://artifacts.elastic.co/GPG-KEY-elasticsearch | gpg --dearmor --yes -o /usr/share/keyrings/elasticsearch-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/elasticsearch-keyring.gpg] https://artifacts.elastic.co/packages/7.x/apt stable main" \
  > /etc/apt/sources.list.d/elastic-7.x.list
apt-get update -y
apt-get install -y elasticsearch

# --- TheHive (latest from StrangeBee manifest) ---
MANIFEST="$(curl -fsSL https://thehive.download.strangebee.com/manifest.json)"
DEB_URL="$(jq -r '.products["thehive"].latest.deb.url' <<<"$MANIFEST")"
SUM_URL="$(jq -r '.products["thehive"].latest.deb.checksum' <<<"$MANIFEST")"
DEB_FILE="/tmp/$(basename "$DEB_URL")"
wget -qO "$DEB_FILE" "$DEB_URL"
wget -qO "$DEB_FILE.sha256" "$SUM_URL"
EXPECTED="$(awk '{print $1}' "$DEB_FILE.sha256")"
ACTUAL="$(sha256sum "$DEB_FILE" | awk '{print $1}')"
if [[ "$EXPECTED" != "$ACTUAL" ]]; then
  echo "Checksum mismatch for $DEB_FILE" >&2
  exit 1
fi
apt-get install -y "$DEB_FILE"

echo
echo "== Installed. Next: sudo bash scripts/configure_thehive.sh <THEHIVE_PUBLIC_IP> =="
