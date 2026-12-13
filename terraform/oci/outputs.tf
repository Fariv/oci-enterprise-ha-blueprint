output "load_balancer_ips" {
  description = "Public IP addresses assigned to the OCI Flexible Load Balancer"
  value       = oci_load_balancer_load_balancer.enterprise_lb.ip_address_details[*].ip_address
}

resource "local_file" "ansible_inventory" {
  filename        = "${path.module}/generated_inventory.ini"
  file_permission = "0644"
  content         = <<-EOT
    [app_servers]
    %{for idx, inst in oci_core_instance.app_nodes~}
    ${inst.display_name} ansible_host=${inst.private_ip} fault_domain=${inst.fault_domain}
    %{endfor~}

    [all:vars]
    ansible_user=opc
  EOT
}
