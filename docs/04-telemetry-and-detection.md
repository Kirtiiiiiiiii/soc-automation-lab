# Part 4 — Telemetry and a custom Mimikatz detection

Goal: send Sysmon telemetry from Windows 10 to Wazuh, generate Mimikatz activity, and trigger a
custom alert you wrote, even when the binary is renamed.

> Lab VM only. Mimikatz is a credential-dumping tool used by attackers and red teamers.

## 1. Ship Sysmon logs from the Windows agent

Wazuh needs process-creation telemetry to see Mimikatz: either **Sysmon** (installed in Part 2) or
Windows Security event **4688**. This lab uses Sysmon.

1. Go to `C:\Program Files (x86)\ossec-agent\` and **copy `ossec.conf` to `ossec-backup.conf`**.
2. Get Sysmon's channel name: **Event Viewer → Applications and Services Logs → Microsoft → Windows →
   Sysmon → right-click *Operational* → Properties → Full Name**:
   `Microsoft-Windows-Sysmon/Operational`.
3. Open **Notepad as Administrator** (the file needs admin rights) → File → Open → `ossec.conf`.
4. In the **Log analysis** section, add a `<localfile>` block for Sysmon
   ([`configs/windows/ossec-agent-sysmon.xml`](../configs/windows/ossec-agent-sysmon.xml)):
   ```xml
   <localfile>
     <location>Microsoft-Windows-Sysmon/Operational</location>
     <log_format>eventchannel</log_format>
   </localfile>
   ```
   Optional (as in the video): delete the **Application**, **Security** and **System** `<localfile>`
   blocks so only Sysmon is forwarded. Keep the active-response section.
   *(Want PowerShell logs as well? Add another block with `Microsoft-Windows-PowerShell/Operational`.)*
5. Save, then **Services → Wazuh → Restart**. Restart the service after every config change.
6. Wazuh dashboard → **Discover / Events** (alerts index) → search `sysmon`. Events can take a few minutes to show up.

## 2. Download and run Mimikatz

1. **Windows Security → Virus & threat protection → Manage settings → Exclusions → Add or remove
   exclusions → Add an exclusion → Folder → Downloads**. Alternatively, turn Defender off on this VM.
2. If Chrome blocks the download: **Settings → Privacy and security → Security → No protection**.
   Turn it back on afterwards.
3. Download Mimikatz from the official `gentilkiwi/mimikatz` GitHub releases into **Downloads** and **Extract all**.
4. Open an **Admin PowerShell**:
   ```powershell
   cd $env:USERPROFILE\Downloads\mimikatz_trunk\x64
   .\mimikatz.exe
   ```
5. Search `mimikatz` in the dashboard. **You probably won't see anything yet.** By default Wazuh
   stores only events that trigger a rule. Fix that in step 3, and add your own rule in step 4.

## 3. Make the manager log everything (archives)

On the Wazuh manager:

```bash
cp /var/ossec/etc/ossec.conf ~/ossec-backup.conf
nano /var/ossec/etc/ossec.conf
```

In the `<global>` block set ([section A](../configs/wazuh/ossec-manager-snippets.xml)):

```xml
<logall>yes</logall>
<logall_json>yes</logall_json>
```

```bash
systemctl restart wazuh-manager
ls /var/ossec/logs/archives/        # archives.json and archives.log appear here
```

Have Filebeat ship the archives to the indexer:

```bash
nano /etc/filebeat/filebeat.yml     # under the wazuh module: archives: enabled: true
systemctl restart filebeat
```

Create the index pattern in the dashboard: **☰ → Stack Management → Index Patterns → Create index
pattern** → name `wazuh-archives-**` → Next → time field **`timestamp`** → Create.
Then **☰ → Discover** → choose `wazuh-archives-**` in the index drop-down.

### Troubleshooting: no Mimikatz events

```bash
cat /var/ossec/logs/archives/archives.json | grep -i mimikatz
```

- **Nothing in archives:** no event was generated. Run `mimikatz.exe` again and check **Event Viewer →
  Sysmon/Operational** for an **Event ID 1** (process creation) that mentions Mimikatz. Also check the
  agent's `ossec.conf` from step 1.
- **It's in archives but not in the dashboard:** wait, ingestion takes a while. In a lab you can force
  it with `systemctl restart wazuh-manager` (not something to do in production).

In Discover, open the **Event ID 1** event and look at its fields. Use **`data.win.eventdata.originalFileName`**
(taken from the binary's PE header), **not** `image`. An attacker can rename `mimikatz.exe` to
`mimicow.exe` and slip past a rule on `image`, but `originalFileName` stays `mimikatz.exe`.

## 4. Write the custom rule

Wazuh's built-in rules live in `/var/ossec/ruleset/rules/`, and the dashboard can show them:

1. **Home ▾ → Management → Rules → Manage rule files** → search `sysmon` → open
   **`0800-sysmon_id_1.xml`** (the eye icon). These are Wazuh's rules for Sysmon Event ID 1.
2. Copy one `<rule>…</rule>` as a template.
3. Go to **Custom rules** → `local_rules.xml` → edit (pencil). Paste it **below** the existing rule
   `100001`, using the same indentation (**spaces**).
4. Edit it into ([`configs/wazuh/local_rules.xml`](../configs/wazuh/local_rules.xml)):

   ```xml
   <rule id="100002" level="15">
     <if_group>sysmon_event1</if_group>
     <field name="win.eventdata.originalFileName" type="pcre2">(?i)mimikatz\.exe</field>
     <description>Mimikatz Usage Detected</description>
     <mitre>
       <id>T1003</id>
     </mitre>
   </rule>
   ```

   | Part | Why |
   |------|-----|
   | `id="100002"` | Custom rules start at 100000; `100001` is already used by the example |
   | `level="15"` | Severity. 15 is the maximum |
   | `originalFileName` | **Case-sensitive field name**: capital F and N, or the rule never fires |
   | `(?i)` | Makes the *value* match case-insensitive |
   | `no_full_log` removed | So the alert keeps the full log |
   | `T1003` | MITRE ATT&CK: OS Credential Dumping |

5. **Save → Confirm** the manager restart when prompted.

## 5. Test it, with a renamed binary

1. **Security events**: confirm there's no Mimikatz alert yet.
2. Rename `mimikatz.exe` to `youareawesome.exe`, then in the Admin PowerShell:
   ```powershell
   .\youareawesome.exe
   ```
3. Refresh **Security events**: **"Mimikatz Usage Detected"** (rule 100002, level 15) appears. The
   event's `originalFileName` still shows `mimikatz.exe` even though the image name changed.

## Checkpoint

- [ ] Sysmon events searchable in the Wazuh dashboard
- [ ] `wazuh-archives-**` index pattern exists and shows Mimikatz Event ID 1
- [ ] Rule `100002` in `local_rules.xml`; the manager restarted
- [ ] Running the **renamed** binary raises "Mimikatz Usage Detected"

Next: [Part 5 — Shuffle automation](05-shuffle-automation.md): send this alert to Shuffle and TheHive,
and email the analyst.
