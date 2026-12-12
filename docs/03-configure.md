# Part 3 — Configure TheHive and Wazuh, enroll the Windows agent

Goal: TheHive and Wazuh up and running, with the Windows 10 client reporting into Wazuh.

Throughout, `THEHIVE_IP` is the **public IP of the TheHive droplet**.

## Option A — one command

```bash
sudo bash scripts/configure_thehive.sh <THEHIVE_IP>      # cluster name defaults to "mydfir"
```

It does everything in Option B, including the Elasticsearch heap limit. Then skip to [Wazuh](#wazuh).

## Option B — manual (as in the video)

### 1. Cassandra (TheHive's database)

`nano /etc/cassandra/cassandra.yaml` (Ctrl+W searches in nano):

| Setting | Default | Change to |
|---------|---------|-----------|
| `cluster_name` | `'Test Cluster'` | `'mydfir'` |
| `listen_address` | `localhost` | `THEHIVE_IP` |
| `rpc_address` | `localhost` | `THEHIVE_IP` |
| `seed_provider` → `seeds` | `"127.0.0.1:7000"` | `"THEHIVE_IP:7000"` |

Save (Ctrl+X, Y). Because TheHive was installed from the package, remove Cassandra's old data:

```bash
systemctl stop cassandra
rm -rf /var/lib/cassandra/*
systemctl start cassandra
systemctl status cassandra        # Active: active (running). Press q to exit
```

### 2. Elasticsearch (indexing / querying data)

`nano /etc/elasticsearch/elasticsearch.yml`: uncomment and set the values below (full file in
[`configs/thehive/elasticsearch.yml`](../configs/thehive/elasticsearch.yml)):

```yaml
cluster.name: thehive
node.name: node-1
network.host: THEHIVE_IP
http.port: 9200
cluster.initial_master_nodes: ["node-1"]   # remove "node-2"; single node, no discovery seed needed
```

```bash
systemctl start elasticsearch
systemctl enable elasticsearch
systemctl status elasticsearch
systemctl status cassandra        # re-check, it sometimes stops
```

### 3. TheHive

TheHive's user must own its storage path (it is root-owned after install):

```bash
ls -la /opt/thp
chown -R thehive:thehive /opt/thp
ls -la /opt/thp                   # now thehive thehive
```

`nano /etc/thehive/application.conf`: in the database and index section:

| Setting | Change to |
|---------|-----------|
| `db.janusgraph.storage.hostname` | `["THEHIVE_IP"]` |
| `db.janusgraph.storage.cql.cluster-name` | `mydfir` (must match Cassandra's `cluster_name`; default `thp`) |
| `db.janusgraph.index.search.hostname` | `["THEHIVE_IP"]` |
| `application.baseUrl` | `"http://THEHIVE_IP:9000"` |

Cortex (enrichment and response) and MISP (threat intel) modules are enabled by default. Leave them as they are.

```bash
systemctl start thehive
systemctl enable thehive
systemctl status thehive
```

Browse to `http://THEHIVE_IP:9000` and log in with **`admin@thehive.local` / `secret`** (change it afterwards).

### Troubleshooting: "Authentication failed" with the default credentials

TheHive only works when **all three** services are running: `cassandra`, `elasticsearch` and `thehive`.
If login fails, Elasticsearch has usually crashed from lack of memory. Cap its heap at 2 GB:

```bash
nano /etc/elasticsearch/jvm.options.d/jvm.options     # paste configs/thehive/jvm.options
systemctl restart elasticsearch
```

```
-Dlog4j2.formatMsgNoLookups=true
-Xms2g
-Xmx2g
```

## Wazuh

### Get your credentials

You need two accounts: **`admin`** (dashboard) and the **Wazuh API user** (`wazuh-wui`, used later for
active response). On the Wazuh droplet:

```bash
ls                                   # wazuh-install-files.tar should be here
tar -xvf wazuh-install-files.tar
cd wazuh-install-files
cat wazuh-passwords.txt
```

Store both passwords in your password manager.

### Enroll the Windows 10 agent

1. Log in to `https://<WAZUH_IP>`. It shows *No agents were added*. Click **Add agent** (Deploy new agent).
2. OS **Windows**, server address **`<WAZUH_IP>`**, agent name **`mydfir`**, default group.
3. Copy the generated command, then paste and run it in an **Admin PowerShell** on the Windows VM.
4. Start the service:
   ```powershell
   net start wazuhsvc
   ```
   Or open **Services** and check that **Wazuh** is running.
5. After a few seconds the dashboard shows **1 total / 1 active agent**. Open **Security events** to
   query its events.

Alternative to steps 1–4: [`scripts/install_wazuh_agent.ps1`](../scripts/install_wazuh_agent.ps1)
(`-WazuhManager <WAZUH_IP> -AgentName mydfir`). It also adds the Sysmon log channel from Part 4.
Prefer the dashboard command if your manager version differs from the script's `-Version` default.

## Checkpoint

- [ ] `systemctl status cassandra elasticsearch thehive` shows all three active (running)
- [ ] TheHive login works at `http://THEHIVE_IP:9000`
- [ ] You have the Wazuh `admin` and API user passwords saved
- [ ] Wazuh dashboard shows the `mydfir` agent as **Active**

Next: [Part 4 — Telemetry and detection](04-telemetry-and-detection.md). Goal: generate Mimikatz
telemetry and create a custom alert for it.
