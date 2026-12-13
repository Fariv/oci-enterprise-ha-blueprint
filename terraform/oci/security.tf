resource "oci_core_security_list" "hub_lb_sl" {
  compartment_id = oci_identity_compartment.network_comp.id
  vcn_id         = oci_core_vcn.hub_vcn.id
  display_name   = "hub-lb-security-list"

  ingress_security_rules {
    protocol = "6"
    source   = "0.0.0.0/0"
    tcp_options {
      min = 80
      max = 80
    }
  }

  ingress_security_rules {
    protocol = "6"
    source   = "0.0.0.0/0"
    tcp_options {
      min = 443
      max = 443
    }
  }

  egress_security_rules {
    protocol    = "6"
    destination = "10.1.10.0/24"
    tcp_options {
      min = 80
      max = 80
    }
  }
}

resource "oci_core_security_list" "spoke_app_sl" {
  compartment_id = oci_identity_compartment.app_comp.id
  vcn_id         = oci_core_vcn.spoke_vcn.id
  display_name   = "spoke-app-security-list"

  ingress_security_rules {
    protocol = "6"
    source   = "10.0.10.0/24"
    tcp_options {
      min = 80
      max = 80
    }
  }

  ingress_security_rules {
    protocol = "6"
    source   = var.hub_vcn_cidr
    tcp_options {
      min = 22
      max = 22
    }
  }

  egress_security_rules {
    protocol    = "all"
    destination = "0.0.0.0/0"
  }
}