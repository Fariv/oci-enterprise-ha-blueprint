locals {
  lb_ip = [
    for net in docker_container.lb.network_data : net.ip_address
    if net.network_name == local.vcn_network_name
  ][0]

  app_nodes = [
    for idx, node in docker_container.app_nodes : {
      name         = node.name
      fault_domain = "FD-${idx + 1}"
      ip = [
        for net in node.network_data : net.ip_address
        if net.network_name == local.vcn_network_name
      ][0]
    }
  ]
}

output "load_balancer_url" {
  description = "Local Load Balancer HTTP endpoint"
  value       = "http://localhost:${var.lb_host_port}"
}

output "load_balancer_ip" {
  description = "Container IP assigned to the local Load Balancer"
  value       = local.lb_ip
}

output "app_node_ips" {
  description = "Container IPs assigned to the local application nodes"
  value = {
    for node in local.app_nodes : node.name => node.ip
  }
}

output "ansible_inventory_path" {
  description = "Path to the generated Ansible inventory file"
  value       = abspath(local_file.ansible_inventory.filename)
}

resource "local_file" "ansible_inventory" {
  filename        = "${path.module}/../../ansible/inventory.generated.ini"
  file_permission = "0644"
  content = join("\n", concat(
    [
      "# Managed by Terraform (terraform/local) - do not edit manually",
      "[loadbalancers]",
      "${docker_container.lb.name} ansible_host=${local.lb_ip}",
      "",
      "[app_servers]",
    ],
    [
      for node in local.app_nodes : "${node.name} ansible_host=${node.ip} fault_domain=${node.fault_domain}"
    ],
    [
      "",
      "[all:vars]",
      "ansible_user=root",
      "ansible_ssh_private_key_file=${local.ssh_private_key_path}",
      "",
    ]
  ))
}

resource "terraform_data" "ansible_handoff" {
  count = var.run_ansible ? 1 : 0

  triggers_replace = [
    docker_container.lb.id,
    join(",", docker_container.app_nodes[*].id),
    local_file.ansible_inventory.content,
  ]

  provisioner "local-exec" {
    working_dir = "${path.module}/../../ansible"
    interpreter = ["/bin/bash", "-c"]
    command     = <<-EOT
      set -euo pipefail
      mkdir -p ~/.ssh
      chmod 700 ~/.ssh
      for host in ${local.lb_ip} ${join(" ", [for node in local.app_nodes : node.ip])}; do
        ssh-keygen -R "$host" >/dev/null 2>&1 || true
        ready=0
        for i in $(seq 1 20); do
          keys=$(ssh-keyscan -T 2 -H "$host" 2>/dev/null || true)
          if [ -n "$keys" ]; then
            printf '%s\n' "$keys" >> ~/.ssh/known_hosts
            ready=1
            break
          fi
          sleep 1
        done
        if [ "$ready" -ne 1 ]; then
          echo "Timed out waiting for SSH on $host" >&2
          exit 1
        fi
      done
      sort -u ~/.ssh/known_hosts -o ~/.ssh/known_hosts
      ansible-playbook -i inventory.generated.ini site.yml
    EOT
  }

  depends_on = [
    local_file.ansible_inventory,
    local_sensitive_file.ssh_private_key,
  ]
}
