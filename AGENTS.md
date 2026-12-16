# AGENTS.md

Guidance for working in this repo. Setup, secrets and deploy steps are in
`README.md`.

## What this is

IaC for a self-hosted Grafana on the M900 Proxmox box: LXC 112
`hosted-grafana-m900` at `192.168.1.252`, LAN only, at
`https://grafana.gsej.co.uk` through `../hosted-caddy`. Its data source is
`../hosted-victorialogs`. Same pattern as `../hosted-victorialogs`' `infra/` and
`ansible/`.

## Rules

- **Never print secret files:** `ansible/secrets/.env`,
  `ansible/secrets/deploy_key`, `~/.config/homelab/secrets.env`, any Terraform
  state, or `.env` on the box.
- **Keep the image and the plugin pinned** in `docker-compose.yml`; read the
  release notes before moving them.
- **Keep it LAN only:** hosted-caddy's `grafana.gsej.co.uk` block answers 404 to
  non-private addresses; never forward :3000 at the router.
- **Dashboards are code:** change the JSON in `dashboards/`, not only the UI.
  Keep the data source uid `victorialogs`; the dashboards refer to it.
- Applying Terraform or running the playbook needs the user's go-ahead each time,
  separate from approval to change the repo.

## Related repos

- `../hosted-victorialogs`: the data source; `scripts/` has the same LogsQL.
- `../hosted-caddy`: the HTTPS route, and the access log the dashboard shows.
- `../proxmox`: host-level config and backups (`backup-full.sh`).
- `../ubiquiti-network`: `ip-allocation.md` (`.252`), `public-services.md`.
