data "oci_identity_availability_domains" "ads" {
  compartment_id = var.tenancy_ocid
}

data "oci_core_images" "ol9" {
  compartment_id           = oci_identity_compartment.app_comp.id
  operating_system         = "Oracle Linux"
  operating_system_version = "9"
  shape                    = "VM.Standard.E4.Flex"
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"
}

locals {
  ad_list  = data.oci_identity_availability_domains.ads.availability_domains
  ad_count = length(local.ad_list)
}

resource "oci_core_instance" "app_nodes" {
  count               = var.app_node_count
  compartment_id      = oci_identity_compartment.app_comp.id
  availability_domain = local.ad_list[count.index % local.ad_count].name
  fault_domain        = "FAULT-DOMAIN-${(floor(count.index / local.ad_count) % 3) + 1}"
  display_name        = format("oci-app-%02d", count.index + 1)
  shape               = "VM.Standard.E4.Flex"

  shape_config {
    ocpus         = 1
    memory_in_gbs = 8
  }

  source_details {
    source_type = "image"
    source_id   = data.oci_core_images.ol9.images[0].id
  }

  create_vnic_details {
    subnet_id        = oci_core_subnet.spoke_app_subnet.id
    assign_public_ip = false
  }

  metadata = {
    ssh_authorized_keys = var.ssh_public_key
  }
}

resource "oci_load_balancer_load_balancer" "enterprise_lb" {
  compartment_id = oci_identity_compartment.network_comp.id
  display_name   = "oci-enterprise-flb"
  shape          = "flexible"
  subnet_ids     = [oci_core_subnet.hub_lb_subnet.id]
  is_private     = false

  shape_details {
    minimum_bandwidth_in_mbps = 10
    maximum_bandwidth_in_mbps = 100
  }
}

resource "oci_load_balancer_backend_set" "app_backend_set" {
  load_balancer_id = oci_load_balancer_load_balancer.enterprise_lb.id
  name             = "app-backend-set"
  policy           = "ROUND_ROBIN"

  health_checker {
    protocol          = "HTTP"
    port              = 80
    url_path          = "/"
    return_code       = 200
    interval_ms       = 5000
    timeout_in_millis = 2000
    retries           = 2
  }
}

resource "oci_load_balancer_backend" "app_backends" {
  count            = var.app_node_count
  load_balancer_id = oci_load_balancer_load_balancer.enterprise_lb.id
  backendset_name  = oci_load_balancer_backend_set.app_backend_set.name
  ip_address       = oci_core_instance.app_nodes[count.index].private_ip
  port             = 80
  weight           = 1
}

resource "oci_load_balancer_listener" "http_listener" {
  load_balancer_id         = oci_load_balancer_load_balancer.enterprise_lb.id
  name                     = "http-listener"
  default_backend_set_name = oci_load_balancer_backend_set.app_backend_set.name
  port                     = 80
  protocol                 = "HTTP"
}