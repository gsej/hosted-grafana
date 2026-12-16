output "container_id" {
  description = "VMID of the Grafana container"
  value       = proxmox_virtual_environment_container.grafana.vm_id
}

output "container_ip" {
  description = "IPv4 address of the container"
  value       = local.container_ip
}

output "web_ui_url" {
  description = "Grafana (LAN only; HTTPS through hosted-caddy, plain HTTP at http://<container_ip>:3000/)"
  value       = "https://grafana.gsej.co.uk/"
}
