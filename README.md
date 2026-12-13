# OCI Enterprise High-Availability Blueprint

Production-style **Oracle Cloud Infrastructure (OCI)** Hub-and-Spoke architecture provisioned with **Terraform** and configured with **Ansible** using zero-downtime rolling deployments—paired with a local **Docker (Oracle Linux 9)** simulation stack so the full Terraform → Ansible lifecycle can be tested end-to-end without cloud spend.

---

## Architecture Overview

### Hub-and-Spoke Network & Compartment Topology

```mermaid
flowchart TB
    Internet(("Internet"))

    subgraph OCI["OCI Tenancy"]
        subgraph NetComp["Network-Comp · Hub VCN (10.0.0.0/16)"]
            IGW["Internet Gateway"]
            NAT["NAT Gateway"]
            FLB["OCI Flexible Load Balancer<br/>Public Subnet: 10.0.10.0/24<br/>HTTP/HTTPS 80/443"]
            DRG["Dynamic Routing Gateway (DRG)"]
        end

        subgraph AppComp["App-Comp · Spoke VCN (10.1.0.0/16)"]
            SGW["Service Gateway<br/>(Oracle Services Network)"]
            subgraph AppSub["Private App Subnet: 10.1.10.0/24"]
                APP1["oci-app-01<br/>OL9 · AD/FD Spread"]
                APP2["oci-app-02<br/>OL9 · AD/FD Spread"]
                APPN["oci-app-0N<br/>OL9 · AD/FD Spread"]
            end
        end

        subgraph DataComp["Data-AI-Comp"]
            DATA["Reserved Compartment<br/>Database & Self-Hosted AI"]
        end
    end

    Internet --> IGW --> FLB
    FLB -->|"HTTP :80 via DRG"| DRG
    DRG --> APP1
    DRG --> APP2
    DRG --> APPN
    AppSub --> SGW
```

**Key Design Highlights**
- **Compartment Isolation:** Separate `Network-Comp`, `App-Comp`, and `Data-AI-Comp` compartments ([compartments.tf](terraform/oci/compartments.tf)).
- **Hub-and-Spoke Routing:** Public Hub VCN (`10.0.0.0/16`) connected to Private App Spoke VCN (`10.1.0.0/16`) via an enterprise **DRG** with least-privilege Security Lists ([network_hub.tf](terraform/oci/network_hub.tf), [network_spoke.tf](terraform/oci/network_spoke.tf), [security.tf](terraform/oci/security.tf)).
- **Multi-AD & Multi-FD Compute Spreading:** Regional subnets + dynamic modulo placement across all available **Availability Domains** and **3 Fault Domains** per AD ([compute_lb.tf](terraform/oci/compute_lb.tf)).
- **Dual-Target Terraform → Ansible Handoff:** Both `terraform/local/` (Docker OL9 nodes) and `terraform/oci/` (live OCI instances) generate `ansible/inventory.generated.ini` for seamless Ansible provisioning.

---

## Zero-Downtime Rolling Deployment Flow (`serial: 1`)

Ansible ([ansible/site.yml](ansible/site.yml)) applies baseline hardening (`common_hardening`), configures the reverse proxy tier (`nginx_lb`), and rolls out updates across `app_servers` **one node at a time** (`serial: 1`, `max_fail_percentage: 0`):

```mermaid
flowchart LR
    A["1. Baseline Hardening<br/>(common_hardening)<br/>All Hosts"] --> B["2. Provision LB Tier<br/>(nginx_lb)<br/>loadbalancers"]
    B --> C["3. Drain Node in LB<br/>mark server down +<br/>nginx -t && reload"]
    C --> D["4. Deploy App Tier<br/>(app_tier)<br/>serial: 1"]
    D --> E["5. Health Gate<br/>HTTP 200 + target<br/>app_release_version"]
    E --> F["6. Restore Node in LB<br/>remove down +<br/>nginx -t && reload"]
    F -->|"Next app_server"| C
```

If any node fails the local HTTP 200 + version assertion, `max_fail_percentage: 0` immediately halts the rollout before touching remaining Fault Domains.

---

## Repository Structure

```text
.
├── terraform/
│   ├── oci/                     # Live OCI Hub-Spoke, DRG, FLB, Multi-AD/FD OL9 compute
│   └── local/                   # Local Docker provider mirror (kreuzwerker/docker) + Ansible handoff
└── ansible/
    ├── ansible.cfg              # Ansible defaults (strict host_key_checking=True)
    ├── docker-compose.yml       # Local control node (Terraform + Ansible) & OL9 containers
    ├── Dockerfile.control       # Python 3.12 + ansible-core + Terraform 1.17.3
    ├── Dockerfile.ol9           # Oracle Linux 9 target image with OpenSSH
    ├── site.yml                 # Master playbook (hardening, LB, zero-downtime rolling deploy)
    ├── group_vars/              # Shared vars (all, app_servers, loadbalancers)
    └── roles/
        ├── common_hardening/    # Admin user provisioning + SSH daemon hardening
        ├── nginx_lb/            # Nginx reverse proxy & upstream drain template
        └── app_tier/            # App tier Nginx & Fault Domain health endpoint
```

---

## Quick Start

### 1. Local Docker Simulation (Terraform → Ansible End-to-End)

Start the control node (`oci-control`, preloaded with Terraform + Ansible):
```bash
cd ansible
docker compose up -d
```

Provision the local Oracle Linux 9 containers via Terraform and automatically hand off to Ansible:
```bash
docker exec oci-control bash -c "cd /workspace/terraform/local && terraform init && terraform apply -auto-approve"
```

Verify load balancing across Fault Domains (`FD-1`, `FD-2`):
```bash
for i in {1..4}; do curl -s http://localhost:8088; echo; done
```

Scale out to 3 Fault Domains (`FD-1`–`FD-3`) or run a zero-downtime rolling release:
```bash
# Add FD-3 via Terraform
docker exec oci-control bash -c "cd /workspace/terraform/local && terraform apply -var='app_node_count=3' -auto-approve"

# Zero-downtime rolling update via Ansible
docker exec oci-control bash -c "cd /workspace/ansible && ansible-playbook -i inventory.generated.ini site.yml -e app_release_version=1.0.3"
```

*(Alternatively, to run standalone Ansible against Compose-managed nodes without Terraform: `docker compose up -d` inside `ansible/` and run `ansible-playbook site.yml` inside `oci-control`.)*

---

### 2. OCI Cloud Validation & Deployment

Validate the OCI Terraform blueprint offline:
```bash
docker exec oci-control bash -c "cd /workspace/terraform/oci && terraform init && terraform validate"
```

Deploy to a real OCI tenancy:
1. Copy `terraform/oci/terraform.tfvars.example` to `terraform/oci/terraform.tfvars` and populate your `tenancy_ocid`, `user_ocid`, `fingerprint`, `private_key_path`, `region`, and `ssh_public_key`.
2. Mount your OCI API key into `oci-control` (e.g., `~/.oci:/root/.oci:ro`) and run:
   ```bash
   docker exec oci-control bash -c "cd /workspace/terraform/oci && terraform plan && terraform apply"
   ```
