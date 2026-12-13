resource "tls_private_key" "local_ssh" {
  count     = var.ssh_public_key == "" ? 1 : 0
  algorithm = "ED25519"
}

resource "local_sensitive_file" "ssh_private_key" {
  count           = var.ssh_public_key == "" ? 1 : 0
  filename        = "${path.module}/.ssh/id_ed25519"
  content         = tls_private_key.local_ssh[0].private_key_openssh
  file_permission = "0600"
}

resource "local_file" "ssh_public_key" {
  count           = var.ssh_public_key == "" ? 1 : 0
  filename        = "${path.module}/.ssh/id_ed25519.pub"
  content         = tls_private_key.local_ssh[0].public_key_openssh
  file_permission = "0644"
}

locals {
  ssh_public_key       = var.ssh_public_key != "" ? var.ssh_public_key : tls_private_key.local_ssh[0].public_key_openssh
  ssh_private_key_path = var.ssh_public_key != "" ? var.ssh_private_key_path : abspath(local_sensitive_file.ssh_private_key[0].filename)
}

data "docker_network" "vcn" {
  count = var.create_docker_network ? 0 : 1
  name  = var.docker_network_name
}

resource "docker_network" "vcn" {
  count = var.create_docker_network ? 1 : 0
  name  = var.docker_network_name
}

locals {
  vcn_network_name = var.create_docker_network ? docker_network.vcn[0].name : data.docker_network.vcn[0].name
}

resource "docker_image" "ol9_node" {
  name         = var.node_image_name
  keep_locally = true

  triggers = {
    dockerfile_sha = filesha256("${path.module}/../../ansible/Dockerfile.ol9")
  }

  build {
    context    = abspath("${path.module}/../../ansible")
    dockerfile = "Dockerfile.ol9"
  }
}

resource "docker_container" "lb" {
  name     = "oci-lb-01"
  hostname = "oci-lb-01"
  image    = docker_image.ol9_node.image_id
  restart  = "unless-stopped"

  ports {
    internal = 80
    external = var.lb_host_port
  }

  networks_advanced {
    name = local.vcn_network_name
  }

  upload {
    content     = local.ssh_public_key
    file        = "/root/.ssh/authorized_keys"
    permissions = "0600"
  }
}

resource "docker_container" "app_nodes" {
  count    = var.app_node_count
  name     = format("oci-app-%02d", count.index + 1)
  hostname = format("oci-app-%02d", count.index + 1)
  image    = docker_image.ol9_node.image_id
  restart  = "unless-stopped"

  networks_advanced {
    name = local.vcn_network_name
  }

  upload {
    content     = local.ssh_public_key
    file        = "/root/.ssh/authorized_keys"
    permissions = "0600"
  }
}
