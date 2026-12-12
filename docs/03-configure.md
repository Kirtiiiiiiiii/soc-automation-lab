# Part 3 — Configure TheHive and enroll the Wazuh agent

## TheHive

The script does all of the steps below:

```bash
sudo bash scripts/configure_thehive.sh <THEHIVE_PUBLIC_IP>
```

Manual equivalent:

### Cassandra — `/etc/cassandra/cassandra.yaml`
See [`configs/thehive/cassandra.yaml.snippet`](../configs/thehive/cassandra.yaml.snippet).
Set `cluster_name`, `listen_address`, `rpc_address` and the seed to the public IP, then:

```bash
systemctl stop cassandra
rm -rf /var/lib/cassandra/*
systemctl start cassandra && systemctl status cassandra
```

### Elasticsearch — `/etc/elasticsearch/elasticsearch.yml`
Use [`configs/thehive/elasticsearch.yml`](../configs/thehive/elasticsearch.yml) (replace `THEHIVE_IP`).
Cap the heap so it fits in 8 GB with Cassandra and TheHive:
copy [`configs/thehive/jvm.options`](../configs/thehive/jvm.options) to `/etc/elasticsearch/jvm.options.d/jvm.options`.

```bash
systemctl enable --now elasticsearch
```

### TheHive — `/etc/thehive/application.conf`

```bash
chown -R thehive:thehive /opt/thp
```

Set the hostname, cluster name and `application.baseUrl` per
[`configs/thehive/application.conf.snippet`](../configs/thehive/application.conf.snippet), then
`systemctl enable --now thehive`.

Log in at `http://<THEHIVE_IP>:9000` with `admin@thehive.local` / `secret`. Change it.

**Troubleshooting:** if login fails, check `systemctl status elasticsearch` first. It usually means
Elasticsearch ran out of memory, which the `jvm.options` file fixes.

## Wazuh agent

1. Wazuh dashboard → **Agents → Deploy new agent** → Windows, server address `<WAZUH_IP>`, name `mydfir`.
2. On Windows (Admin PowerShell):
   ```powershell
   .\scripts\install_wazuh_agent.ps1 -WazuhManager <WAZUH_IP> -AgentName mydfir
   ```
3. The agent shows **Active** in the dashboard within a minute.
