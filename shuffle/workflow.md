# Shuffle workflow: `SOC Automation — Mimikatz`

```
[Webhook: Wazuh-Alerts] → [Shuffle Tools: SHA256 regex] → [VirusTotal v3: Get hash report]
        → [TheHive: Create alert] → [Email: notify analyst]
```

| # | Node | App / action | Key parameters |
|---|------|--------------|----------------|
| 1 | `Wazuh-Alerts` | Webhook trigger | Copy the URI into the Wazuh `<integration>` block; press **Start** |
| 2 | `SHA256_Regex` | Shuffle Tools → *Regex capture group* | Input: `$exec.text.win.eventdata.hashes` · Regex: `SHA256=([0-9A-Fa-f]{64})` |
| 3 | `VirusTotal` | VirusTotal v3 → *Get a hash report* | Auth: your VT API key · Id: `$sha256_regex.group_0.#` |
| 4 | `TheHive` | TheHive → *Create alert* | Auth: `shuffle@mydfir.local` API key, URL `http://<THEHIVE_IP>:9000` · Body: [`thehive_alert_body.json`](thehive_alert_body.json) |
| 5 | `Email` | Email → *Send email* | To: analyst inbox · Subject: `Mimikatz Detected!` · Body: [`email_template.txt`](email_template.txt) |

## Notes

- **Node names matter**: Shuffle variables use the lower-cased node name (`$sha256_regex`). If you name the
  node differently, change the references.
- Run once, then open the execution (the running-man icon) to inspect each node's JSON output and copy
  exact field paths with the `+` autocomplete.
- VirusTotal: `$virustotal.body.data.attributes.last_analysis_stats.malicious` gives the detection count.
- TheHive 403/401 → wrong API key, or the Shuffle user lacks the `analyst` profile in org `mydfir`.
- TheHive timeout → the cloud firewall is not allowing port 9000 inbound from Shuffle.
