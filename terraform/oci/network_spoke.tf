data "oci_core_services" "all_oci_services" {
  filter {
    name   = "name"
    values = ["All .* Services In Oracle Services Network"]
    regex  = true
  }
}

resource "oci_core_vcn" "spoke_vcn" {
  compartment_id = oci_identity_compartment.app_comp.id
  cidr_blocks    = [var.spoke_vcn_cidr]
  display_name   = "oci-app-spoke-vcn"
  dns_label      = "appspoke"
}

resource "oci_core_service_gateway" "spoke_sgw" {
  compartment_id = oci_identity_compartment.app_comp.id
  vcn_id         = oci_core_vcn.spoke_vcn.id
  display_name   = "spoke-service-gw"

  services {
    service_id = data.oci_core_services.all_oci_services.services[0].id
  }
}

resource "oci_core_drg_attachment" "spoke_drg_attach" {
  drg_id       = oci_core_drg.core_drg.id
  vcn_id       = oci_core_vcn.spoke_vcn.id
  display_name = "spoke-vcn-drg-attachment"
}

resource "oci_core_route_table" "spoke_private_rt" {
  compartment_id = oci_identity_compartment.app_comp.id
  vcn_id         = oci_core_vcn.spoke_vcn.id
  display_name   = "spoke-private-rt"

  route_rules {
    destination       = var.hub_vcn_cidr
    destination_type  = "CIDR_BLOCK"
    network_entity_id = oci_core_drg.core_drg.id
  }

  route_rules {
    destination       = data.oci_core_services.all_oci_services.services[0].cidr_block
    destination_type  = "SERVICE_CIDR_BLOCK"
    network_entity_id = oci_core_service_gateway.spoke_sgw.id
  }
}

resource "oci_core_subnet" "spoke_app_subnet" {
  compartment_id             = oci_identity_compartment.app_comp.id
  vcn_id                     = oci_core_vcn.spoke_vcn.id
  cidr_block                 = "10.1.10.0/24"
  display_name               = "spoke-app-private-subnet"
  dns_label                  = "spokeapp"
  prohibit_public_ip_on_vnic = true
  route_table_id             = oci_core_route_table.spoke_private_rt.id
  security_list_ids          = [oci_core_security_list.spoke_app_sl.id]
}