resource "oci_core_vcn" "hub_vcn" {
  compartment_id = oci_identity_compartment.network_comp.id
  cidr_blocks    = [var.hub_vcn_cidr]
  display_name   = "oci-hub-vcn"
  dns_label      = "hubvcn"
}

resource "oci_core_internet_gateway" "hub_igw" {
  compartment_id = oci_identity_compartment.network_comp.id
  vcn_id         = oci_core_vcn.hub_vcn.id
  display_name   = "hub-igw"
  enabled        = true
}

resource "oci_core_nat_gateway" "hub_nat" {
  compartment_id = oci_identity_compartment.network_comp.id
  vcn_id         = oci_core_vcn.hub_vcn.id
  display_name   = "hub-nat-gw"
}

resource "oci_core_drg" "core_drg" {
  compartment_id = oci_identity_compartment.network_comp.id
  display_name   = "enterprise-core-drg"
}

resource "oci_core_drg_attachment" "hub_drg_attach" {
  drg_id       = oci_core_drg.core_drg.id
  vcn_id       = oci_core_vcn.hub_vcn.id
  display_name = "hub-vcn-drg-attachment"
}

resource "oci_core_route_table" "hub_public_rt" {
  compartment_id = oci_identity_compartment.network_comp.id
  vcn_id         = oci_core_vcn.hub_vcn.id
  display_name   = "hub-public-rt"

  route_rules {
    destination       = "0.0.0.0/0"
    destination_type  = "CIDR_BLOCK"
    network_entity_id = oci_core_internet_gateway.hub_igw.id
  }

  route_rules {
    destination       = var.spoke_vcn_cidr
    destination_type  = "CIDR_BLOCK"
    network_entity_id = oci_core_drg.core_drg.id
  }
}

resource "oci_core_subnet" "hub_lb_subnet" {
  compartment_id             = oci_identity_compartment.network_comp.id
  vcn_id                     = oci_core_vcn.hub_vcn.id
  cidr_block                 = "10.0.10.0/24"
  display_name               = "hub-lb-public-subnet"
  dns_label                  = "hublb"
  prohibit_public_ip_on_vnic = false
  route_table_id             = oci_core_route_table.hub_public_rt.id
  security_list_ids          = [oci_core_security_list.hub_lb_sl.id]
}