# Shuffle workflows

## 1. `SOC Automation Project`: Mimikatz detection (Part 5)

```
[Webhook: Wazuh-Alerts] → [SHA256_Regex] → [VirusTotal] ─┬→ [TheHive: Create alert]
                                                         └→ [Email: notify analyst]
```

| # | Node | App / action | Key parameters |
|---|------|--------------|----------------|
| 1 | `Wazuh-Alerts` | Webhook trigger | Copy the URI into the Wazuh `<integration>` block; press **Start** |
| 2 | `SHA256_Regex` | Shuffle Tools → *Regex capture group* | Input `$exec.text.win.eventdata.hashes` · Regex `SHA256=([0-9A-Fa-f]{64})` |
| 3 | `VirusTotal` | VirusTotal v3 → *Get a hash report* | Auth: VT API key · Id `$sha256_regex.group_0.#` · Fork the app if it returns 404 (see docs/05) |
| 4 | `TheHive` | TheHive 5 → *Create alert* | Auth: `shuffle@test.com` API key, `http://<THEHIVE_IP>:9000` · Fields: [`thehive_alert_body.json`](thehive_alert_body.json) |
| 5 | `Email` | Email → *Send email* | To: analyst · Subject `Mimikatz Detected!` · Body: [`email_template.txt`](email_template.txt) |

## 2. SSH brute-force response (Part 5 demo + homework)

```
[Webhook (level ≥5)] → [Get-API (HTTP curl)] → [VirusTotal: IP report] → [User Input: email] → [Wazuh: Run command]
                                                                     └→ [TheHive: Create alert]
```

| Node | Key parameters |
|------|----------------|
| `Get-API` | `curl -u wazuh-wui:<PASS> -k -X GET "https://<WAZUH_IP>:55000/security/user/authenticate?raw=true"` |
| `VirusTotal` | *Get an IP address report* on `$exec.all_fields.data.srcip` |
| `User Input` | Email · "Would you like to block this source IP: `$exec.all_fields.data.srcip`" |
| `Wazuh` | *Run command* · API key `$get-api` · URL `https://<WAZUH_IP>:55000` · agents `$exec.all_fields.agent.id` · wait `true` · command `firewall-drop0` · alert `{"data":{"srcip":"$exec.all_fields.data.srcip"}}` |

## Tips

- **Variables come from node names**, lower-cased (`SHA256_Regex` becomes `$sha256_regex`). Rename a node
  and its references change.
- **Connect nodes** so later nodes can pick earlier outputs from the **+** menu.
- Open an execution (the running-man icon), then hover a field to preview its value and copy its exact path.
- App actions missing? The app is still activating. Wait or refresh.
- TheHive timeout: port 9000 isn't open to Shuffle. 401/403: wrong API key, or the user isn't in org `mydfir`.
- Wazuh "Run command" doesn't block anything: the IP must be in the **alert** field, not in arguments.
