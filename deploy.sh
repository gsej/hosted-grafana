#!/usr/bin/env bash
# Redeploy Grafana to the M900 Proxmox LXC.
#
# Re-runs the Ansible playbook, which updates the box's clone to origin/master,
# delivers .env, pulls the pinned image, restarts Grafana if anything changed,
# and checks it's healthy and its data source works.
# Idempotent. Grafana's database is in a Docker volume and is not touched.
#
# Prerequisites:
# - The code must already be pushed to origin/master — the box deploys from its
#   own clone, not this checkout.
# - KeePassXC unlocked: the admin and VictoriaLogs passwords come from its Secret
#   Service, and the SSH deploy key from its SSH agent. See "Secrets" in README.md.
set -euo pipefail

KEEPASS_HINT="is KeePassXC unlocked, and is the entry in the homelab group?"

if ! GRAFANA_ADMIN_PASSWORD="$(secret-tool lookup Title hosted-grafana.admin.password)" || [[ -z "$GRAFANA_ADMIN_PASSWORD" ]]; then
  echo "Couldn't read hosted-grafana.admin.password from KeePassXC: $KEEPASS_HINT" >&2
  exit 1
fi
if ! VICTORIALOGS_PASSWORD="$(secret-tool lookup Title hosted-victorialogs.logs.password)" || [[ -z "$VICTORIALOGS_PASSWORD" ]]; then
  echo "Couldn't read hosted-victorialogs.logs.password from KeePassXC: $KEEPASS_HINT" >&2
  exit 1
fi
export GRAFANA_ADMIN_PASSWORD VICTORIALOGS_PASSWORD

cd "$(dirname "$0")/ansible"
ansible-playbook -i m900-inventory.ini site.yml
