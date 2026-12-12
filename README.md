# SOC Automation Lab — Wazuh + Shuffle + TheHive

[![validate](https://github.com/Kirtiiiiiiiii/soc-automation-lab/actions/workflows/validate.yml/badge.svg)](https://github.com/Kirtiiiiiiiii/soc-automation-lab/actions/workflows/validate.yml)

A home-lab Security Operations Center that **detects, enriches, triages, alerts and responds automatically**.

- A **Windows 10** endpoint runs **Sysmon** and the **Wazuh agent**.
- When **Mimikatz** runs, even renamed, a custom Wazuh rule (`100002`, level 15, MITRE T1003) fires.
- **Shuffle** (SOAR) receives the alert, extracts the SHA256, checks it on **VirusTotal**, opens an alert
  in **TheHive** (case management) and **emails the SOC analyst**.
- Extension: for SSH brute force on an **Ubuntu** agent, Shuffle asks the analyst whether to block the
  source IP, and on *yes* **Wazuh active response** drops it with `iptables`.

Based on MyDFIR's 5-part *SOC Automation Project (Home Lab)* series.

## Architecture

```mermaid
flowchart LR
    W[Windows 10 client<br/>Sysmon + Wazuh agent] -- 1. send events --> I((Internet))
    I -- 2. receive events --> WM[Wazuh Manager]
    WM -- 3. send alert --> S[Shuffle SOAR]
    S -- 4. enrich IOCs --> VT[VirusTotal]
    S -- 5. create alert --> H[TheHive]
    S -- 6. send email --> A[SOC Analyst]
    A -- 7. approve response --> S
    S -- 8. response action --> WM
    WM -- 9. perform response --> W
```

| # | Flow |
|---|------|
| 1–2 | Wazuh agent ships Sysmon telemetry to the Wazuh manager |
| 3 | Rule `100002` (Mimikatz) fires; the manager's `shuffle` integration posts the alert to a webhook |
| 4 | Shuffle regex-extracts the SHA256 and gets its VirusTotal report |
| 5 | Shuffle creates an alert in TheHive (org `mydfir`) |
| 6 | Shuffle emails the analyst (time, title, host) |
| 7–9 | Analyst clicks "block" in a User Input email; Shuffle calls the Wazuh API (`firewall-drop0`); the agent drops the IP |

## Components

| Host | Where | Spec | Role |
|------|-------|------|------|
| Windows 10 client | VirtualBox (local), or cloud on Apple Silicon | 4 GB RAM | Endpoint: Sysmon + Wazuh agent |
| Wazuh | DigitalOcean droplet, Ubuntu 22.04 | 8 GB RAM, ≥50 GB | SIEM / XDR: manager, indexer, dashboard |
| TheHive | DigitalOcean droplet, Ubuntu 22.04 | 8 GB RAM, ≥50 GB | Case management (Cassandra + Elasticsearch) |
| Shuffle | shuffler.io (cloud) | — | SOAR workflow |
| Ubuntu agent (optional) | Cloud VM | 1 GB RAM, 25 GB | Brute-force target for the active-response demo |

## Build guide

| Part | Doc | What you do |
|------|-----|-------------|
| 1 | [Architecture](docs/01-architecture.md) | Draw the logical diagram and data flow |
| 2 | [Install](docs/02-install.md) | Windows 10 + Sysmon, cloud firewall, install Wazuh and TheHive |
| 3 | [Configure](docs/03-configure.md) | Cassandra, Elasticsearch, TheHive; Wazuh credentials; enroll the agent |
| 4 | [Telemetry & detection](docs/04-telemetry-and-detection.md) | Ingest Sysmon, archive everything, write and test the Mimikatz rule |
| 5 | [Shuffle automation](docs/05-shuffle-automation.md) | Webhook → regex → VirusTotal → TheHive → email |
| 5+ | [Active response](docs/06-active-response.md) | Wazuh API + User Input to block an IP, plus the video's homework |

Each doc ends with a **checkpoint** list so you know the part is done.

## Repo layout

```
docs/                                 # step-by-step guide, Parts 1–5
configs/
  windows/ossec-agent-sysmon.xml      # agent: collect the Sysmon channel
  wazuh/local_rules.xml               # custom Mimikatz detection (rule 100002)
  wazuh/ossec-manager-snippets.xml    # logall, Shuffle integrations, active response
  wazuh/filebeat-archives.yml         # enable archives in Filebeat
  thehive/cassandra.yaml.snippet      # values to change in cassandra.yaml
  thehive/elasticsearch.yml           # single-node Elasticsearch for TheHive
  thehive/jvm.options                 # Elasticsearch 2 GB heap (fixes TheHive login failures)
  thehive/application.conf.snippet    # TheHive hostname / cluster / baseUrl
scripts/
  install_wazuh.sh                    # all-in-one Wazuh install
  install_thehive.sh                  # Java, Cassandra, Elasticsearch, TheHive 5 (checksum-verified)
  configure_thehive.sh                # applies the TheHive configs using your IP
  install_sysmon.ps1                  # Windows: Sysmon + sysmon-modular config
  install_wazuh_agent.ps1             # Windows: agent install + Sysmon channel
  send_test_alert.py                  # post a sample alert to your Shuffle webhook
  validate.py                         # config checks (run in CI)
shuffle/
  workflow.md                         # node-by-node workflows (Mimikatz + IP block)
  thehive_alert_body.json             # TheHive "Create alert" fields
  email_template.txt                  # analyst email
samples/
  wazuh_mimikatz_alert.json           # sample rule-100002 alert
  wazuh_ssh_bruteforce_alert.json     # sample level-5 SSH alert with srcip
```

## Quick start

```bash
# Wazuh droplet
git clone https://github.com/Kirtiiiiiiiii/soc-automation-lab && cd soc-automation-lab
sudo bash scripts/install_wazuh.sh               # save the admin password it prints

# TheHive droplet
git clone https://github.com/Kirtiiiiiiiii/soc-automation-lab && cd soc-automation-lab
sudo bash scripts/install_thehive.sh
sudo bash scripts/configure_thehive.sh <THEHIVE_PUBLIC_IP>
```

```powershell
# Windows 10 VM (Admin PowerShell)
.\scripts\install_sysmon.ps1
.\scripts\install_wazuh_agent.ps1 -WazuhManager <WAZUH_PUBLIC_IP> -AgentName mydfir
```

Then add the rule (Part 4) and build the Shuffle workflow (Part 5).

### Test without running Mimikatz

```bash
python3 scripts/send_test_alert.py https://shuffler.io/api/v1/hooks/webhook_XXXX               # Mimikatz alert
python3 scripts/send_test_alert.py https://shuffler.io/api/v1/hooks/webhook_YYYY --sample ssh   # SSH brute-force alert
python3 scripts/send_test_alert.py --dry-run                                                    # just print it
```

The sample hashes and IPs are placeholders (documentation ranges), so VirusTotal returns "not found".
That still exercises webhook → regex → TheHive → email.

```bash
python3 scripts/validate.py     # also runs in GitHub Actions on every push
```

## Firewall summary

| Port | Host | Source | Why |
|------|------|--------|-----|
| All TCP/UDP | Wazuh, TheHive | **your IP** | SSH, dashboard (443), agent (1514/1515) |
| 9000/TCP | TheHive | All IPv4 (**temporary**) | Shuffle cloud creates alerts |
| 55000/TCP | Wazuh | Shuffle | Wazuh API for active response |

Close the temporary rules when you're done testing.

## Security notes

- Run Mimikatz only inside the isolated lab VM. Re-enable Defender and browser protection afterwards.
- Never commit API keys, webhook URLs or passwords. Copy `.env.example` to `.env` (git-ignored).
- Change TheHive's default `admin@thehive.local` / `secret` password.
- Tear down droplets when you're not using them to avoid charges.

## Skills demonstrated

SIEM/XDR deployment (Wazuh) · endpoint telemetry (Sysmon) · custom detection engineering (PCRE2,
MITRE ATT&CK T1003) · log pipeline tuning (archives, Filebeat, index patterns) · SOAR workflow design
(Shuffle) · threat-intel enrichment (VirusTotal API) · case management (TheHive 5) · automated
response (Wazuh active response, API/JWT) · cloud networking and firewalling.

## License

MIT. See [LICENSE](LICENSE).
