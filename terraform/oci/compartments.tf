resource "oci_identity_compartment" "network_comp" {
  compartment_id = var.tenancy_ocid
  name           = "Network-Comp"
  description    = "Shared Hub VCN, DRG, and Edge Security"
}

resource "oci_identity_compartment" "app_comp" {
  compartment_id = var.tenancy_ocid
  name           = "App-Comp"
  description    = "Private Application Spoke VCN and Multi-FD Compute"
}

resource "oci_identity_compartment" "data_ai_comp" {
  compartment_id = var.tenancy_ocid
  name           = "Data-AI-Comp"
  description    = "Database Systems and Self-Hosted AI Workloads"
}