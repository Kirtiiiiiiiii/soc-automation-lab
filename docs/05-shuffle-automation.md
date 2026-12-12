# Part 5 — Shuffle: enrichment, TheHive alert and email

Full node-by-node detail: [`shuffle/workflow.md`](../shuffle/workflow.md).

## 1. Webhook trigger
Shuffle (shuffler.io) → **Workflows → New** → drag a **Webhook** trigger, name it `Wazuh-Alerts`,
copy its URI and **Start** it.

## 2. Wazuh → Shuffle integration
Add section **B** of [`configs/wazuh/ossec-manager-snippets.xml`](../configs/wazuh/ossec-manager-snippets.xml)
to `/var/ossec/etc/ossec.conf` on the manager, with your webhook URL. Restart `wazuh-manager`.
Run Mimikatz again and confirm the execution arrives in Shuffle.

Without a Windows VM handy, test with:
```bash
python3 scripts/send_test_alert.py <WEBHOOK_URL>
```

## 3. Extract the SHA256
Shuffle Tools → **Regex capture group**
- Input: `$exec.text.win.eventdata.hashes`
- Regex: `SHA256=([0-9A-Fa-f]{64})`

## 4. VirusTotal
Add the **VirusTotal v3** app, authenticate with your API key, action **Get a hash report**,
id = `$sha256_regex.group_0.#`. Check `last_analysis_stats.malicious` in the output.

## 5. TheHive
In TheHive (as admin):
1. Create organization `mydfir`.
2. Add user `analyst@mydfir.local` (type *Normal*, profile *analyst*) and set a password.
3. Add user `shuffle@mydfir.local` (type *Service*, profile *analyst*) and **create an API key**.

In Shuffle add **TheHive** app, authenticate with that API key and URL `http://<THEHIVE_IP>:9000`,
action **Create alert**, using [`shuffle/thehive_alert_body.json`](../shuffle/thehive_alert_body.json).
TheHive's firewall must allow port 9000 from Shuffle.

## 6. Email
Add the **Email** app, recipient = analyst address (a disposable inbox like squarex works for testing),
body from [`shuffle/email_template.txt`](../shuffle/email_template.txt).

## 7. Run it
Run Mimikatz on Windows. You should see: a Wazuh alert → Shuffle execution → VirusTotal result →
a new alert in TheHive → an email in the analyst inbox.
