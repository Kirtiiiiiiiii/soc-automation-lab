# Part 1 — Logical diagram

Goal: know every piece of the lab and how data flows before installing anything.

Build the diagram in [draw.io](https://app.diagrams.net) (or use the Mermaid diagram in the README).

## Pieces

1. **Windows 10 client** with the **Wazuh agent** (and Sysmon for rich telemetry)
2. **Router / Internet**: the agent reaches the cloud-hosted manager over the internet
3. **Wazuh Manager**: receives events, runs rules, raises alerts
4. **Shuffle**: SOAR that receives alerts and orchestrates everything else
5. **OSINT enrichment**: VirusTotal hash reputation
6. **TheHive**: case management where alerts become cases
7. **Email**: notification to the SOC analyst
8. **SOC Analyst**: reviews and chooses a response action

## Data flow (numbered arrows)

| Step | From → To | Description |
|------|-----------|-------------|
| 1 | Windows 10 → Router | Send events |
| 2 | Router → Wazuh Manager | Receive events |
| 3 | Wazuh Manager → Shuffle | Send alerts |
| 4 | Shuffle → OSINT | Enrich IOCs |
| 5 | Shuffle → TheHive | Send alert to TheHive |
| 6 | Shuffle → Email | Send email to the SOC analyst |
| 7 | SOC Analyst → Email/Shuffle | Send and receive email; choose a response |
| 8 | Shuffle → Wazuh Manager | Send response action |
| 9 | Wazuh Manager → Windows 10 | Perform response action |

Tip: colour the arrows (e.g. events green, alerts red, response blue) so the diagram reads at a glance.
