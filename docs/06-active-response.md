# Extension — Automated response (steps 7–9 of the diagram)

Mimikatz detection ends with notification. To close the loop, add an Ubuntu agent and let the analyst
block an attacking IP from the email.

1. Deploy a Wazuh agent on a small Ubuntu VM with SSH exposed; it will collect brute-force attempts
   (rule `5503`/`5710` group `authentication_failed`).
2. On the manager, add section **C** of
   [`configs/wazuh/ossec-manager-snippets.xml`](../configs/wazuh/ossec-manager-snippets.xml)
   (`firewall-drop` with `<timeout>no</timeout>`), restart, and check the command name with
   `/var/ossec/bin/agent_control -L` (it is usually `firewall-drop0`).
3. Create a Wazuh API token in Shuffle with an **HTTP** node:
   `curl -u wazuh-wui:<PASS> -k -X GET "https://<WAZUH_IP>:55000/security/user/authenticate?raw=true"`
4. Add a **User Input** node: email the analyst "Block IP `$exec.all_fields.data.srcip`?".
5. On approval, a **Wazuh** app node → *Run command*: agent id `$exec.all_fields.agent.id`,
   command `firewall-drop0`, arguments `["$exec.all_fields.data.srcip"]`.
6. Verify on the Ubuntu agent: `iptables --list` shows a DROP for the IP, and
   `/var/ossec/logs/active-responses.log` records it.
