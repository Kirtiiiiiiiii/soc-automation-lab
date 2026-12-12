# Part 5 (continued) — Automated response: block an attacker's IP

Closes steps 7–9 of the diagram: the analyst gets an email asking **"block this IP?"**, and on *yes*
Wazuh tells the endpoint to drop it with `iptables`. The video demos this on **Ubuntu**, because Windows
response scripts proved less reliable in testing.

## 0. Ubuntu agent (the video's homework)

- A cloud Ubuntu VM at minimum spec (1 GB RAM / 25 GB disk) with a **generated password**, and a
  firewall that **allows all inbound** so it attracts SSH brute force. Keep it separate from the lab firewall.
- Install a Wazuh agent on it. Failed SSH login alerts start appearing almost immediately.
- Find its **agent ID** in **Wazuh → Agents** (e.g. `002`; the Windows host is `001`), or under
  `agent.id` in a Shuffle execution.

## 1. Configure active response on the manager

`nano /var/ossec/etc/ossec.conf`. Ctrl+W `active-response`. The pre-built commands are listed there
(`disable-account`, `restart-wazuh`, `firewall-drop`, `host-deny`, …). Below them, add
([section C](../configs/wazuh/ossec-manager-snippets.xml)):

```xml
<active-response>
  <command>firewall-drop</command>
  <location>local</location>   <!-- run on the agent that generated the alert -->
  <level>5</level>
  <timeout>no</timeout>
</active-response>
```

```bash
systemctl restart wazuh-manager
```

### The hidden timeout suffix

Through the API, the command name has the **timeout appended**: `timeout no` becomes **`firewall-drop0`**,
and a 600-second timeout becomes `firewall-drop600`. Check it:

```bash
cd /var/ossec/bin
./agent_control -L                                   # lists available active responses -> firewall-drop0
```

### Test it from the CLI first

```bash
# On Ubuntu:  ping 8.8.8.8          (works)
./agent_control -b 8.8.8.8 -f firewall-drop0 -u 002   # -b block IP, -f command, -u agent id
# On Ubuntu:  the ping stops
iptables --list                                       # DROP rule for 8.8.8.8
cat /var/ossec/logs/active-responses.log              # shows the successful response
iptables --flush                                      # clean up afterwards
```

## 2. Wazuh API token in Shuffle

1. Firewall: allow inbound **TCP 55000** to the Wazuh droplet so Shuffle can reach the Wazuh API.
2. Get the **Wazuh API user** password (`wazuh-wui`) from `wazuh-passwords.txt` (Part 3).
3. Drag in the **HTTP** app → rename **`Get-API`** → action **curl**:
   ```
   curl -u wazuh-wui:<API_PASSWORD> -k -X GET "https://<WAZUH_IP>:55000/security/user/authenticate?raw=true"
   ```
   This returns a JWT used to authenticate the next node. Fill in your real user, password and IP;
   the defaults won't work.

## 3. Run the command from Shuffle

Drag in the **Wazuh** app → action **Run command**:

| Field | Value |
|-------|-------|
| API key | `$get-api` (the Get-API node's output) |
| URL | `https://<WAZUH_IP>:55000` |
| Agents list | `$exec.all_fields.agent.id` (dynamic) or a fixed id like `002` |
| Wait for complete | `true` |
| Command | `firewall-drop0` |
| Alert | `{"data":{"srcip":"$exec.all_fields.data.srcip"}}` |

**Gotcha from the video:** passing the IP in **arguments** (`["8.8.8.8"]`) fails. The agent's
`active-responses.log` shows *"Cannot read 'srcip' from data"*. The script reads the IP from the
**alert** object, so put it in the **Alert** field as above. Shuffle may report "AR command was sent to
all agents"; check the agent itself.

## 4. Ask the analyst first (User Input)

Workflow shape:

```
Wazuh alert → Get-API → VirusTotal (IP report on srcip) → User Input → Wazuh (Run command)
```

1. **Triggers → User Input** → connect `VirusTotal → User Input → Wazuh`.
2. Type **email**, recipient = analyst (disposable inbox for testing).
3. Message: `Would you like to block this source IP: $exec.all_fields.data.srcip`.
   (Find the variable by browsing **+ → Execution Argument** in any node, copying the `srcip` path and
   deleting it there.)
4. In the Wazuh node the IP must be the dynamic variable **inside the quotes**:
   `{"data":{"srcip":"$exec.all_fields.data.srcip"}}`.
5. Re-run. The analyst gets an email with a **"yes, block it"** link. Click it, and on Ubuntu
   `iptables --list` shows the attacker's IP dropped.

## Homework from the video

Build the full Ubuntu flow yourself:

- [ ] Ubuntu VM (1 GB / 25 GB), generated password, all inbound allowed, Wazuh agent installed
- [ ] Send **all level-5 alerts** to Shuffle: a second `<integration>` with `<level>5</level>`
      ([section D](../configs/wazuh/ossec-manager-snippets.xml))
- [ ] Enrich the source IP with VirusTotal (IP report)
- [ ] Email the analyst asking to block, **and** create an alert in TheHive
- [ ] On *yes*, the IP is added to `iptables` on the Ubuntu agent
