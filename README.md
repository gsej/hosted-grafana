# hosted-grafana

A self-hosted [Grafana](https://grafana.com/oss/grafana/) for the homelab's
dashboards. For now it has one dashboard, **App traffic**: traffic to the
me-tracker, me-glipper and me-logger apps, from hosted-caddy's access log in
VictoriaLogs (`../hosted-victorialogs`).

| | |
|---|---|
| Host | M900 Proxmox, LXC **112** `hosted-grafana-m900` @ **192.168.1.252** |
| Web UI | `https://grafana.gsej.co.uk/` (**LAN only**; HTTPS through hosted-caddy). Also plain `http://192.168.1.252:3000/` |
| Login | Grafana's `admin` user; no anonymous access, no sign-up |
| Data source | VictoriaLogs at `http://192.168.1.251:9428`, with its basic-auth login |
| Software | Grafana OSS 13.4.0 and the VictoriaLogs data source plugin 0.36.1, in Docker |

## Layout

| Path | What |
|---|---|
| `infra/` | Terraform (bpg/proxmox, `m900` workspace): the LXC |
| `ansible/` | Installs Docker, clones this repo, writes `.env`, starts Grafana, restarts it when the repo changed, then checks it's healthy, refuses anonymous requests and its data source works |
| `docker-compose.yml` | The Grafana container (pinned image and plugin, port `3000`) |
| `provisioning/` | The VictoriaLogs data source, and where to load dashboards from. Read at startup |
| `dashboards/` | The dashboards, as JSON. Reloaded within 30 seconds of a change |

## The App traffic dashboard

The **App** dropdown at the top picks the apps (all by default); the time picker
sets the range. All panels count every request that reached Caddy for those
hostnames, so scanners and bots are included.

| Panel | Shows |
|---|---|
| Requests | Requests per app, per time step |
| Total requests | Requests per app in the whole range |
| Errors (4xx and 5xx) | Responses with status 400 or above, per app and status code |
| Response time (p95) | 95th percentile of Caddy's `duration` (time to answer), per app |
| Stalls | Stall bursts per app in the whole range |
| Stall bursts | One row per stall burst: time, app, client IP, connection (client port), requests repeated, copies |

A stall burst is when, within one second on one connection, at least 2 different
requests each arrive 3 or more times: the app's requests were held up and then
arrived all at once. It's the same rule as `../hosted-victorialogs/scripts/app-stalls.sh`,
which also shows how long the app was idle before (Grafana can't). There's no stalls
graph over time: range queries group by the time step before counting, which breaks
the one-second rule and flags ordinary use.

The queries are [LogsQL](https://docs.victoriametrics.com/victorialogs/logsql/)
over `source:=caddy-access`, the same as `../hosted-victorialogs/scripts/`.

## Changing a dashboard

The repo is the master copy: Grafana won't save UI changes over a provisioned
dashboard. To change one, edit it in the UI (or **Save as** a copy to
experiment), then **Export → Export as JSON**, save it over the file in
`dashboards/`, push and deploy. Dashboards created in the UI are kept in
Grafana's database instead.

## Secrets

No secrets are stored in this repo or as files on the control machine. The scripts
read them from **KeePassXC** through Secret Service (`secret-tool`), and the SSH deploy
key comes from KeePassXC's SSH agent. KeePassXC must be unlocked. Setting KeePassXC up
is covered in the `osinstall` repo: `linux/arch/common/keepassxc.md`.

| KeePassXC entry (`homelab` group) | What | Used by |
|---|---|---|
| `hosted-grafana.admin.password` | Grafana admin password (user `admin`, `grafana_admin_user`) | `deploy.sh` → `.env` on the box; the playbook's last check signs in with it |
| `hosted-victorialogs.logs.password` | VictoriaLogs basic-auth password (user `logs`), owned by `../hosted-victorialogs` | `deploy.sh` → `.env` → the data source |
| `hosted-grafana.deploy-key` | SSH deploy private key, as an attachment loaded into the agent. The public half is committed as `ansible/secrets/deploy_key.pub`. | Ansible (SSH); Terraform injects the public key |
| `proxmox-m900.root.password` | Proxmox `root@pam` password | `infra/plan-m900.sh`, `infra/apply-m900.sh` |

To add a Secret Service entry on a new machine (it prompts for the value, input hidden):

```bash
secret-tool store --label=hosted-grafana.admin.password Title hosted-grafana.admin.password
secret-tool store --label=hosted-victorialogs.logs.password Title hosted-victorialogs.logs.password
secret-tool store --label=proxmox-m900.root.password Title proxmox-m900.root.password
```

Check one is there without printing it:
`secret-tool lookup Title hosted-grafana.admin.password >/dev/null && echo found`.

The deploy key is added in the KeePassXC UI: attach the private key to the entry, then on
its **SSH Agent** tab select that attachment. Check with `ssh-add -l` (`hosted-grafana-lxc`).

The admin password is only used when Grafana's database is first created. To change it
later, run `docker compose exec grafana grafana cli admin reset-admin-password '<new>'`
on the box, then update the KeePassXC entry to match (the playbook's last check signs
in with it).

## First build

1. Create the KeePassXC entries in [Secrets](#secrets): a real password for
   `hosted-grafana.admin.password`, and the deploy key. The VictoriaLogs password
   entry already exists (`../hosted-victorialogs`).
2. `terraform -chdir=infra init`, then `infra/plan-m900.sh` and
   `infra/apply-m900.sh`: creates the LXC.
3. Push this repo, then `./deploy.sh`: installs Docker and starts Grafana.
4. Deploy `../hosted-caddy` for `https://grafana.gsej.co.uk` (DNS: a Cloudflare
   A record, DNS only, and a local DNS record on the router → `192.168.1.227`).
5. Open the web UI and log in.

## Day to day

- **Redeploy** (after pushing): `./deploy.sh`. A changed `.env` recreates the
  container; a changed repo restarts it.
- **Upgrading Grafana or the plugin:** change the image tag or
  `GF_PLUGINS_PREINSTALL_SYNC` in `docker-compose.yml`, read the release notes
  for every version in between, then push and deploy.

## Backups

Grafana's database is in a Docker volume on the rootfs, so the proxmox repo's
`backup-full.sh` (vzdump) includes it. The data source and dashboards are in
this repo.
