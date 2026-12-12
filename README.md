# SOC Automation Lab — Wazuh + Shuffle + TheHive

A home-lab Security Operations Center that **detects, enriches, triages and alerts automatically**.
A Windows 10 endpoint runs Sysmon and the Wazuh agent. When Mimikatz runs, Wazuh raises a custom
high-severity alert. Shuffle (SOAR) receives the alert, pulls out the file hash and checks it on VirusTotal,
then opens an alert in TheHive (case management) and emails the SOC analyst.

Based on MyDFIR's *SOC Automation Project (Home Lab)* series (Parts 1–5).

## Architecture

```mermaid
flowchart LR
    W[Windows 10 client<br/>Sysmon + Wazuh agent] -- 1. send events --> I((Internet))
    I -- 2. receive events --> WM[Wazuh Manager]
    WM -- 3. send alert --> S[Shuffle SOAR]
    S -- 4. enrich IOCs --> VT[VirusTotal]
    S -- 5. create alert --> H[TheHive]
    S -- 6. send email --> A[SOC Analyst]
    A -- 7. respond --> S
    S -- 8. response action --> WM
    WM -- 9. perform response --> W
```

| # | Flow |
|---|------|
| 1–2 | Wazuh agent ships Sysmon telemetry to the Wazuh manager |
| 3 | Custom rule `100002` (Mimikatz) fires and the manager's integration posts the alert to a Shuffle webhook |
| 4 | Shuffle extracts the SHA256 and queries VirusTotal |
| 5 | Shuffle creates an alert in TheHive |
| 6 | Shuffle emails the analyst with the details |
| 7–9 | (Extension) analyst approves a response action, executed by Wazuh active response |

## Components

| Host | Where | Spec | Role |
|------|-------|------|------|
| Windows 10 client | VirtualBox / VMware (local) | 4 GB RAM | Endpoint: Sysmon + Wazuh agent |
| Wazuh | Cloud VM (e.g. DigitalOcean), Ubuntu 22.04 | 8 GB RAM, 50 GB disk | SIEM / XDR manager + dashboard |
| TheHive | Cloud VM, Ubuntu 22.04 | 8 GB RAM, 50 GB disk | Case management (Cassandra + Elasticsearch) |
| Shuffle | shuffler.io (cloud) | — | SOAR workflow |

## Build guide

| Part | Doc | What you do |
|------|-----|-------------|
| 1 | [docs/01-architecture.md](docs/01-architecture.md) | Draw the logical diagram and data flow |
| 2 | [docs/02-install.md](docs/02-install.md) | Windows 10 + Sysmon, cloud firewall, install Wazuh and TheHive |
| 3 | [docs/03-configure.md](docs/03-configure.md) | Configure Cassandra, Elasticsearch, TheHive; enroll the Wazuh agent |
| 4 | [docs/04-telemetry-and-detection.md](docs/04-telemetry-and-detection.md) | Ingest Sysmon, enable archives, write the Mimikatz rule |
| 5 | [docs/05-shuffle-automation.md](docs/05-shuffle-automation.md) | Build the Shuffle workflow: VirusTotal, TheHive, email |
| + | [docs/06-active-response.md](docs/06-active-response.md) | Optional: automated response (block an IP) |

## Repo layout

```
configs/
  windows/ossec-agent-sysmon.xml      # agent: collect Sysmon channel
  wazuh/local_rules.xml               # custom Mimikatz detection (rule 100002)
  wazuh/ossec-manager-snippets.xml    # logall + Shuffle integration
  wazuh/filebeat-archives.yml         # enable archives in Filebeat
  thehive/cassandra.yaml.snippet      # values to change in cassandra.yaml
  thehive/elasticsearch.yml           # single-node ES for TheHive
  thehive/jvm.options                 # ES heap limits
  thehive/application.conf.snippet    # TheHive hostname / baseUrl
scripts/
  install_wazuh.sh                    # all-in-one Wazuh install
  install_thehive.sh                  # Java, Cassandra, Elasticsearch, TheHive 5
  configure_thehive.sh                # applies the configs above using your IP
  install_wazuh_agent.ps1             # Windows agent install
  install_sysmon.ps1                  # Windows Sysmon install
  send_test_alert.py                  # fires a sample Wazuh alert at your Shuffle webhook
shuffle/
  workflow.md                         # node-by-node Shuffle workflow
  thehive_alert_body.json             # TheHive "Create alert" body
  email_template.txt
samples/wazuh_mimikatz_alert.json     # sample alert payload for testing
```

## Quick start

```bash
# On the Wazuh VM
sudo bash scripts/install_wazuh.sh          # prints admin password at the end

# On the TheHive VM
sudo bash scripts/install_thehive.sh
sudo bash scripts/configure_thehive.sh <THEHIVE_PUBLIC_IP>
```

```powershell
# On the Windows 10 VM (Admin PowerShell)
.\scripts\install_sysmon.ps1
.\scripts\install_wazuh_agent.ps1 -WazuhManager <WAZUH_PUBLIC_IP> -AgentName mydfir
```

Then follow Parts 4 and 5 to add the rule and build the workflow. Test the pipeline end-to-end without
running Mimikatz:

```bash
python3 scripts/send_test_alert.py https://shuffler.io/api/v1/hooks/webhook_XXXX
```

The sample's hashes are placeholders, so VirusTotal will return "not found" for them. That still proves
the webhook → regex → TheHive → email path works.

Validate the repo locally (also runs in GitHub Actions on every push):

```bash
python3 scripts/validate.py
```

## Security notes

- Lock the cloud firewall to **your own public IP** only (SSH 22, 443 Wazuh, 9000 TheHive); open
  1514/1515 for the agent only from your IP.
- Run Mimikatz only inside the isolated lab VM. Exclude the download folder from Defender only on that VM.
- Never commit API keys, webhook URLs or passwords. Copy `.env.example` to `.env` (it is git-ignored).

## License

MIT. See [LICENSE](LICENSE).
