locals {
  # Bare IP (without the CIDR suffix) for outputs and the Ansible inventory.
  container_ip = split("/", var.container_ip_cidr)[0]
}

resource "proxmox_download_file" "os_template" {
  content_type = "vztmpl"
  datastore_id = var.template_datastore_id
  node_name    = var.proxmox_node
  url          = var.template_url

  # Keeps this repo standalone: another service's Terraform may have already
  # fetched the same template to this datastore, so adopt that existing file
  # instead of erroring rather than depending on another repo running first.
  overwrite_unmanaged = true
}

resource "proxmox_virtual_environment_container" "grafana" {
  node_name = var.proxmox_node
  vm_id     = var.container_id

  # Unprivileged: no device passthrough is needed. nesting + keyctl are still
  # needed for Docker-in-LXC (both require root@pam auth — see providers.tf).
  unprivileged = true

  features {
    nesting = true
    keyctl  = true
  }

  operating_system {
    template_file_id = proxmox_download_file.os_template.id
    type             = "ubuntu"
  }

  cpu {
    cores = var.cpu_cores
  }

  memory {
    dedicated = var.memory_mb
    swap      = 512
  }

  disk {
    datastore_id = var.datastore_id
    size         = var.rootfs_size_gb
  }

  network_interface {
    name   = "eth0"
    bridge = var.network_bridge
  }

  initialization {
    hostname = var.hostname

    ip_config {
      ipv4 {
        address = var.container_ip_cidr
        gateway = var.container_gateway
      }
    }

    dns {
      servers = var.dns_servers
    }

    user_account {
      keys = [trimspace(file(pathexpand(var.ssh_public_key_path)))]
    }
  }

  start_on_boot = true
  started       = true

  tags = ["hosted-grafana", "terraform"]

  # Root has no usable password: use the deploy key, or `pct enter` from the host.
  lifecycle {
    ignore_changes = [
      initialization[0].user_account,
      # The template only matters at creation. Without this, another repo removing
      # the shared template file makes Terraform plan to replace this container.
      operating_system[0].template_file_id,
    ]
  }
}
