# Part 5 — Shuffle: enrichment, TheHive alert and email

Goal: a working pipeline. **Wazuh alert → Shuffle → SHA256 extraction → VirusTotal reputation →
TheHive alert → email to the analyst.**

Node-by-node reference: [`shuffle/workflow.md`](../shuffle/workflow.md).

## 1. Create the workflow and webhook

1. Sign up at **shuffler.io** → **Workflows → +** → name `SOC Automation Project`, any use case → Done.
2. **Triggers** tab → drag **Webhook** onto the canvas → name it `Wazuh-Alerts` → **copy the Webhook URI**.
3. Click the default `Change Me` node: action **Repeat back to me**, call = **+ → Execution Argument**
   (`$exec`) → Save. For now it just echoes the alert, so you can see the data.

## 2. Point Wazuh at Shuffle

On the Wazuh manager, `nano /var/ossec/etc/ossec.conf` and paste right after the `</global>` tag
([section B](../configs/wazuh/ossec-manager-snippets.xml)), indenting with spaces like the blocks above:

```xml
<integration>
  <name>shuffle</name>
  <hook_url>https://shuffler.io/api/v1/hooks/webhook_XXXXXXXX</hook_url>
  <rule_id>100002</rule_id>
  <alert_format>json</alert_format>
</integration>
```

- The template ships with `<level>3</level>`, which sends **every** alert of that level. Replace it with
  `<rule_id>100002</rule_id>` so only the Mimikatz rule is sent.
- When pasting the URI, check for a doubled scheme (`http://https://…`). In the video this broke the
  integration until it was fixed.

```bash
systemctl restart wazuh-manager
systemctl status wazuh-manager
```

In Shuffle select the webhook → **Start**. On Windows run `.\youareawesome.exe` again. Open
**executions** (the running-man icon at the bottom) and you'll see the full Wazuh alert under *Execution Argument*.

No Windows VM handy? `python3 scripts/send_test_alert.py <WEBHOOK_URI>` posts a sample alert.

## 3. Extract the SHA256

The `hashes` field looks like `SHA1=…,MD5=…,SHA256=…,IMPHASH=…`. VirusTotal needs just the hash value.

`Change Me` → action **Regex capture group** → rename the node **`SHA256_Regex`**:
- Input data: **+ → Execution Argument → `hashes`** (`$exec.text.win.eventdata.hashes`)
- Regex: `SHA256=([0-9A-Fa-f]{64})`

Save → re-run the execution → the output is just the SHA256. (The video had ChatGPT write the regex.
AI is a fine helper for regex.)

## 4. VirusTotal reputation

1. Sign up at virustotal.com → copy your **API key**.
2. Shuffle **Apps** → search **VirusTotal** → activate → drag it in (it auto-connects) → rename `VirusTotal`.
3. Action **Get a hash report**. If only one action shows, wait a minute or refresh while the app finishes activating.
4. Authenticate (**VirusTotal v3**, paste the API key). Set the hash/id to **`SHA256_Regex` → list**
   (`$sha256_regex.group_0.#`), **not** the default `$exec.all_fields.agent.ip`.
5. Save → re-run. In the output, go to `body → data → attributes → last_analysis_stats → malicious`
   (the video got 63 of 71 engines).

**Troubleshooting: VirusTotal returns 404.** The app may call `/api/v3/files/{id}/report`, but VirusTotal's
API documentation for *Get a file report by hash* uses `/api/v3/files/{id}`. Fix it: **Apps → VirusTotal →
open its app page → Fork** → find **Get a hash report** → change the path to `/files/{id}` → Submit/Save.
Put the forked app on the workflow, re-authenticate and set the id again.

## 5. TheHive: organization, users, API key

Log in to `http://<THEHIVE_IP>:9000` as `admin@thehive.local` / `secret`:

1. **+** → organization **`mydfir`**, description `SOC Automation Project` → open it.
2. Add user 1: type **Normal**, login `mydfir@test.com`, name `mydfir`, profile **analyst**.
3. Add user 2: type **Service**, login `shuffle@test.com`, name `SOAR`, profile **analyst**.
   (In production, give a service account a least-privilege custom profile.)
4. `mydfir@test.com` → **Preview → Set a new password**.
5. `shuffle@test.com` → **Preview → Create API key** → copy it somewhere safe.
6. Log out, then log in as `mydfir@test.com`. You'll see empty **Cases** and **Alerts**.

## 6. Create the TheHive alert from Shuffle

1. **Apps** → **TheHive 5** → drag it in → **connect `VirusTotal` → `TheHive`** (connecting makes earlier
   nodes' outputs appear under **+**).
2. Authenticate: the API key from step 5, URL `http://<THEHIVE_IP>:9000`.
3. Action **Create alert**. Fields, also in [`shuffle/thehive_alert_body.json`](../shuffle/thehive_alert_body.json):

| Field | Value |
|-------|-------|
| Date | `$exec.text.win.eventdata.utcTime` |
| Description | `Mimikatz Detected on host: $exec.text.win.system.computer from user: $exec.text.win.eventdata.user` |
| Flag | `false` |
| PAP | `2` |
| Severity | `2` |
| Source | `Wazuh` |
| Sourceref | `Rule: 100002` |
| Status | `New` |
| Summary | `Mimikatz activity detected on host: $exec.text.win.system.computer and the process ID is: $exec.text.win.eventdata.processId and the command line is: $exec.text.win.eventdata.commandLine` |
| Tags | `["T1003"]` (must be an array) |
| Title | `$exec.title` |
| TLP | `2` |
| Type | `Internal` |

4. **Firewall:** Shuffle's cloud must reach TheHive. On DigitalOcean go to **Networking → Firewalls → your firewall
   → new inbound rule → Custom, TCP 9000, source All IPv4** (remove IPv6). This is a **temporary** rule
   for testing; remove it when you're done.
5. Save → re-run. TheHive (as `mydfir`) → **Alerts** → **"Mimikatz Usage Detected"**, with your
   description and summary filled in.

## 7. Email the analyst

1. **Apps** → **Email** → drag in → **connect `VirusTotal` → `Email`**.
2. Recipient: any valid inbox. A disposable mailbox (the video uses SquareX) keeps your personal address out of it.
3. Subject `Mimikatz Detected!`. Body ([`shuffle/email_template.txt`](../shuffle/email_template.txt)):
   ```
   Time: $exec.text.win.eventdata.utcTime
   Title: $exec.title
   Host: $exec.text.win.system.computer
   ```
4. Save → re-run → the email arrives from Shuffle with the time, title and host.

## End-to-end test

On Windows: `.\youareawesome.exe`. Within a minute or so you should see:

- [ ] Wazuh: "Mimikatz Usage Detected" (rule 100002)
- [ ] Shuffle: new execution; `SHA256_Regex` output is the hash
- [ ] VirusTotal node: `last_analysis_stats.malicious` > 0
- [ ] TheHive: new alert in org `mydfir`
- [ ] Analyst inbox: "Mimikatz Detected!" email

Next (optional): [automated response with Wazuh active response](06-active-response.md).
