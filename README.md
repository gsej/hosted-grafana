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
| `ansible/` | Installs Docker, clones this repo, delivers `.env`, starts Grafana, restarts it when the repo changed, then checks it's healthy, refuses anonymous requests and its data source works |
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

| Secret | Where | Used by |
|---|---|---|
| Deploy key | `ansible/secrets/deploy_key` (gitignored; `.pub` is committed) | Terraform (injects the public key), Ansible |
| Grafana admin login, VictoriaLogs login | `ansible/secrets/.env` (gitignored; copy `env.sample`) | Grafana, and the playbook's last check |
| `TF_VAR_proxmox_m900_password` | `~/.config/homelab/secrets.env` | `infra/` |

The master copy of each is in Dashlane. The admin password in `.env` is only
used when Grafana's database is first created; to change it later, see
`env.sample`.

## First build

1. `cp ansible/secrets/env.sample ansible/secrets/.env`, set a real admin
   password and copy in the VictoriaLogs login. Save the password, and the
   deploy key, in Dashlane.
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
