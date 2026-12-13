variable "tenancy_ocid" {
    type = string
    default = "ocid1.tenancy.oc1..aaaaaaaaplaceholdertenancy"
}

variable "user_ocid" {
    type = string
    default = "ocid1.user.oc1..aaaaaaaaplaceholderuser"
}

variable "fingerprint" {
    type = string
    default = "00:11:22:33:44:55:66:77:88:99:aa:bb:cc:dd:ee:ff"
}

variable "private_key_path" {
    type = string
    default = "/root/.oci/oci_api_key.pem"
}

variable "region" {
    type = string
    default = "ap-hyderabad-1"
}

variable "app_node_count" { 
    type = number 
    default = 2
}

variable "ssh_public_key" {
    type = string
    default = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEF8BXTt332mr/wa3G2wLGBA2nIKJZfzYJ4ZyLBtzbwA root@813b2e3a84db"
}

variable "hub_vcn_cidr" {
    type = string
    default = "10.0.0.0/16"
}

variable "spoke_vcn_cidr" {
  type    = string
  default = "10.1.0.0/16"
}

variable "ssh_private_key_path" {
  description = "Path to SSH private key used by Ansible to connect to OCI app nodes"
  type        = string
  default     = ""
}

variable "run_ansible" {
  description = "Automatically execute Ansible playbook after OCI provisioning (enable only when running from a host with private VCN connectivity)"
  type        = bool
  default     = false
}