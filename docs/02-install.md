# Part 2 — Install the components

Goal for this part: **one Windows 10 VM with Sysmon, one Wazuh server, one TheHive server.**
Configuration comes in Part 3.

> **Apple Silicon (M1/M2/M3) Mac?** You can't run the Windows 10 x64 VM locally. Create the Windows
> host in the cloud instead, and put it behind the same firewall.

## 1. Windows 10 VM

1. Download **VirtualBox 7** from virtualbox.org for your host OS.
2. Verify the installer before running it. Compare its hash with the SHA256 checksums listed on the
   VirtualBox download page:
   ```powershell
   Get-FileHash .\VirtualBox-7.*.exe -Algorithm SHA256
   ```
3. Install VirtualBox (defaults are fine).
4. Get the Windows 10 ISO: download Microsoft's **Media Creation Tool** → accept → *Create installation
   media* → recommended options → **ISO file**.
5. VirtualBox → **New** → name it, select the ISO, give it ≥4 GB RAM and ≥50 GB disk → finish.
6. Inside the installer pick **Custom: Install Windows only**.

## 2. Sysmon (inside the Windows VM)

Automated: run [`scripts/install_sysmon.ps1`](../scripts/install_sysmon.ps1) in an **Admin PowerShell**.

Manual (as in the video):
1. Download **Sysmon** from Microsoft Sysinternals.
2. Get the config: Olaf Hartong's **sysmon-modular** repo on GitHub → `sysmonconfig.xml` → **Raw** →
   right-click → **Save as** `sysmonconfig.xml`.
3. Extract `Sysmon.zip` and move `sysmonconfig.xml` into the extracted folder.
4. Open PowerShell **as Administrator**, then `cd "<path to extracted Sysmon>"`.
5. Check it isn't already installed: **Services** has no `Sysmon64`, and **Event Viewer → Applications and
   Services Logs → Microsoft → Windows** has no `Sysmon` folder.
6. Install with the config (use the 64-bit binary):
   ```powershell
   .\Sysmon64.exe -i sysmonconfig.xml
   ```
7. Verify: `Sysmon64` now appears in **Services**, and **Event Viewer → … → Windows → Sysmon → Operational**
   has events.

## 3. Cloud firewall (do this first)

The video uses DigitalOcean (new accounts get trial credit; a card is required). Create the firewall
**before** exposing anything, or internet scanners will start hitting SSH immediately.

**Networking → Firewalls → Create firewall** (name e.g. `firewall`). Inbound rules:

| Type | Ports | Source |
|------|-------|--------|
| All TCP | all | **your public IP only** |
| All UDP | all | **your public IP only** |

Remove the default "SSH from anywhere" rule. Find your public IP by searching "what is my IP address".
After the droplets exist: **Firewall → Droplets → Add droplet** → add `wazuh` and `thehive`.

> Later (Part 5) Shuffle's cloud servers have to reach TheHive on 9000, and Wazuh has to reach Shuffle.
> Add only those rules then, rather than opening everything.

## 4. Wazuh droplet

1. **Create → Droplets** → your nearest region → **Ubuntu 22.04 (LTS) x64**.
2. Size: **Basic → Premium Intel → 8 GB RAM / 160 GB SSD** (≈$48/mo; ≥50 GB disk is what you need).
3. Authentication: SSH key, or a strong password stored in a password manager.
4. Hostname: `wazuh` → **Create droplet** → attach it to the firewall.
5. Connect with PuTTY or `ssh root@<WAZUH_IP>`, or use **Access → Launch Droplet Console**.
6. Update, then install:
   ```bash
   apt-get update && apt-get upgrade -y      # press Enter on any prompts
   sudo bash scripts/install_wazuh.sh        # or: curl -sO https://packages.wazuh.com/4.14/wazuh-install.sh && bash ./wazuh-install.sh -a
   ```
7. **Copy the `admin` username and password** printed at the end.
   Lost them? `tar -O -xvf wazuh-install-files.tar wazuh-install-files/wazuh-passwords.txt`
8. Browse to `https://<WAZUH_IP>` → **Advanced → Proceed** (self-signed cert) → log in as `admin`.

## 5. TheHive droplet

1. Create another droplet with the same settings (Ubuntu 22.04, 8 GB RAM), hostname `thehive`, and attach it to the firewall.
2. SSH in, `apt-get update && apt-get upgrade -y`, then install the four components:
   **Java → Cassandra → Elasticsearch → TheHive**:
   ```bash
   git clone https://github.com/Kirtiiiiiiiii/soc-automation-lab && cd soc-automation-lab
   sudo bash scripts/install_thehive.sh
   ```
   Press Enter on any prompts. Installing Wazuh and TheHive takes about 10–15 minutes in total.

## Checkpoint

- [ ] Windows 10 VM running, `Sysmon64` service present, Sysmon/Operational log has events
- [ ] Wazuh dashboard reachable at `https://<WAZUH_IP>` and you can log in
- [ ] TheHive VM has `cassandra`, `elasticsearch` and `thehive` packages installed
- [ ] Both droplets attached to a firewall that only allows your IP

Next: [Part 3 — Configure](03-configure.md).
