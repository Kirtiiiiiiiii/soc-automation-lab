# Part 2 — Install the components

## 1. Windows 10 VM + Sysmon

1. Create a Windows 10 VM in VirtualBox (download the ISO with Microsoft's Media Creation Tool).
2. In the VM, open an **Admin PowerShell** and run [`scripts/install_sysmon.ps1`](../scripts/install_sysmon.ps1).
   It downloads Sysmon from Microsoft Sysinternals and Olaf Hartong's `sysmonconfig.xml`
   (sysmon-modular) and installs it.
3. Verify: **Services** shows `Sysmon64`, and **Event Viewer → Applications and Services Logs →
   Microsoft → Windows → Sysmon → Operational** has events.

## 2. Cloud VMs

Create two Ubuntu 22.04 droplets (8 GB RAM / 160 GB or ≥50 GB disk): `wazuh` and `thehive`.

Create a **cloud firewall** and attach it to both:

| Type | Port | Source |
|------|------|--------|
| SSH | 22 | your public IP |
| HTTPS | 443 | your public IP (Wazuh dashboard) |
| Custom TCP | 9000 | your public IP (TheHive) |
| Custom TCP | 1514–1515 | your public IP (Wazuh agent) |

> Shuffle cloud must reach TheHive on 9000 and Wazuh must reach Shuffle over HTTPS. In the video the
> firewall is opened to all TCP temporarily to make this work; do that only while testing, then close it
> back down.

```bash
apt-get update && apt-get upgrade -y
```

## 3. Install Wazuh (on the `wazuh` VM)

```bash
sudo bash scripts/install_wazuh.sh
```

Save the `admin` password printed at the end. Browse to `https://<WAZUH_IP>` (accept the self-signed cert).
Lost it? `sudo tar -O -xvf wazuh-install-files.tar wazuh-install-files/wazuh-passwords.txt`

## 4. Install TheHive (on the `thehive` VM)

```bash
sudo bash scripts/install_thehive.sh
```

This installs Java (Amazon Corretto 11), Apache Cassandra 4, Elasticsearch 7.x and TheHive 5.
Configuration happens in Part 3.
