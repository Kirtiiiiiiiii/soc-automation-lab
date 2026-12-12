# Part 4 — Telemetry and a custom Mimikatz detection

## 1. Ship Sysmon events from the agent

On Windows, edit `C:\Program Files (x86)\ossec-agent\ossec.conf` (back it up first) and add the block
from [`configs/windows/ossec-agent-sysmon.xml`](../configs/windows/ossec-agent-sysmon.xml).
The channel name comes from Event Viewer → Sysmon/Operational → Properties → *Full Name*.

Restart the **Wazuh** service. In the dashboard, search for `sysmon` to confirm events arrive.

## 2. Generate telemetry: Mimikatz

Lab VM only.
1. Add a Defender exclusion for your Downloads folder (or turn off real-time protection on this VM).
2. Download Mimikatz from the official `gentilkiwi/mimikatz` GitHub releases and extract it.
3. In an Admin PowerShell: `cd <path>\x64; .\mimikatz.exe`

## 3. Log everything (archives)

By default Wazuh only stores events that match a rule. To hunt for raw Mimikatz events:

1. On the manager, apply [`configs/wazuh/ossec-manager-snippets.xml`](../configs/wazuh/ossec-manager-snippets.xml)
   section **A** (`logall` / `logall_json`) to `/var/ossec/etc/ossec.conf`.
2. In `/etc/filebeat/filebeat.yml`, set `archives: enabled: true` (see
   [`configs/wazuh/filebeat-archives.yml`](../configs/wazuh/filebeat-archives.yml)).
3. `systemctl restart wazuh-manager filebeat`
4. Dashboard → **Stack Management → Index Patterns → Create** `wazuh-archives-**`, time field `timestamp`.
5. Discover → `wazuh-archives-**` → search `mimikatz`. Look at `data.win.eventdata.originalFileName`.
   Use that field (from the PE header), not `image`, so renaming the binary does not evade detection.

## 4. Custom rule

Dashboard → **Management → Rules → Manage rule files → `local_rules.xml`**, or on the manager edit
`/var/ossec/etc/rules/local_rules.xml` and append [`configs/wazuh/local_rules.xml`](../configs/wazuh/local_rules.xml).

```xml
<rule id="100002" level="15">
  <if_group>sysmon_event1</if_group>
  <field name="win.eventdata.originalFileName" type="pcre2">(?i)mimikatz\.exe</field>
  <description>Mimikatz Usage Detected</description>
  <mitre><id>T1003</id></mitre>
</rule>
```

Restart the manager. Rename `mimikatz.exe` to something else (e.g. `youareawesome.exe`) and run it.
The alert still fires in **Security events** because the rule matches the original file name.
