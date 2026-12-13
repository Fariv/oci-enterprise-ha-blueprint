variable "docker_host" {
  description = "Docker daemon socket URI (unix:///var/run/docker.sock inside oci-control/Linux, or npipe:////./pipe/docker_engine on native Windows)"
  type        = string
  default     = "unix:///var/run/docker.sock"
}

variable "docker_network_name" {
  description = "Docker network shared with oci-control for Ansible SSH reachability"
  type        = string
  default     = "oci-vcn-net"
}

variable "create_docker_network" {
  description = "Set true if running standalone without docker-compose creating oci-vcn-net first"
  type        = bool
  default     = false
}

variable "node_image_name" {
  description = "Local Docker image tag built from ansible/Dockerfile.ol9"
  type        = string
  default     = "oci-local-ol9:latest"
}

variable "app_node_count" {
  description = "Number of backend Oracle Linux 9 app server containers to provision"
  type        = number
  default     = 2
}

variable "lb_host_port" {
  description = "Host port mapped to port 80 on the local Nginx Load Balancer container"
  type        = number
  default     = 8088
}

variable "ssh_public_key" {
  description = "Optional existing SSH public key to inject into local containers. Leave empty to auto-generate an ED25519 keypair."
  type        = string
  default     = ""
}

variable "ssh_private_key_path" {
  description = "Optional path to existing SSH private key matching ssh_public_key. Required only if ssh_public_key is set."
  type        = string
  default     = ""
}

variable "run_ansible" {
  description = "Automatically execute ansible-playbook against the generated inventory after provisioning containers"
  type        = bool
  default     = true
}
