# ============================================================================
# Example: full
# Description: All five modules integrated — SSH hardening, NSG, Bastion,
#              Vulnerability Scanning, and OS Management — applied to a
#              private Oracle Linux instance with no public IP.
# ============================================================================

terraform {
  required_providers {
    oci = {
      source  = "oracle/oci"
      version = ">= 5.0"
    }
  }
  required_version = ">= 1.5"
}

provider "oci" {
  tenancy_ocid     = var.tenancy_ocid
  user_ocid        = var.user_ocid
  fingerprint      = var.fingerprint
  private_key_path = var.private_key_path
  region           = var.region
}

locals {
  environment = "prod"
  common_tags = {
    "managed-by"  = "terraform"
    "environment" = local.environment
    "project"     = "oci-secure-linux"
  }
}

# ---------------------------------------------------------------------------
# 1. SSH Hardening — generates the cloud-init script
# ---------------------------------------------------------------------------
module "ssh_hardening" {
  source = "../../modules/ssh-hardening"

  allow_password_auth   = false   # Key-based SSH only
  max_auth_tries        = 3
  login_grace_time      = 60
  max_sessions          = 2
  client_alive_interval = 300
  client_alive_count_max = 0

  allow_tcp_forwarding  = false
  allow_ssh_in_firewall = false   # No direct SSH — use Bastion
  allowed_ports         = [443, 8080]
  disable_ipv6          = false
}

# ---------------------------------------------------------------------------
# 2. NSG — least-privilege network rules
# ---------------------------------------------------------------------------
module "nsg" {
  source = "../../modules/nsg-compute"

  compartment_id = var.compartment_id
  vcn_id         = var.vcn_id
  display_name   = "lz-nsg-${local.environment}"

  allow_bastion_ssh = true
  bastion_cidr      = var.bastion_subnet_cidr

  ingress_rules = [
    {
      port        = 443
      source_cidr = "0.0.0.0/0"
      description = "HTTPS from internet via load balancer"
    }
  ]

  egress_rules = [
    {
      port             = 1521
      destination_cidr = var.db_subnet_cidr
      description      = "Oracle DB connection to DB subnet"
    }
  ]

  tags = local.common_tags
}

# ---------------------------------------------------------------------------
# 3. Compute Instance — private, no public IP
# ---------------------------------------------------------------------------
data "oci_core_images" "oracle_linux_9" {
  compartment_id           = var.compartment_id
  operating_system         = "Oracle Linux"
  operating_system_version = "9"
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"
  state                    = "AVAILABLE"
}

data "oci_identity_availability_domains" "ads" {
  compartment_id = var.tenancy_ocid
}

resource "oci_core_instance" "app" {
  compartment_id      = var.compartment_id
  availability_domain = data.oci_identity_availability_domains.ads.availability_domains[0].name
  display_name        = "lz-instance-${local.environment}"
  shape               = var.instance_shape

  shape_config {
    ocpus         = var.instance_ocpus
    memory_in_gbs = var.instance_memory_gbs
  }

  source_details {
    source_type = "image"
    source_id   = data.oci_core_images.oracle_linux_9.images[0].id
  }

  create_vnic_details {
    subnet_id              = var.private_subnet_id
    nsg_ids                = [module.nsg.nsg_id]
    assign_public_ip       = false   # Private instance — access via Bastion
    hostname_label         = "lz-app-${local.environment}"
  }

  # SSH key + cloud-init hardening script
  metadata = {
    ssh_authorized_keys = var.ssh_public_key
    user_data           = module.ssh_hardening.user_data_base64
  }

  # Enable all security-related OCI agent plugins
  agent_config {
    is_management_disabled = false
    is_monitoring_disabled = false

    plugins_config {
      name          = "Bastion"
      desired_state = "ENABLED"
    }
    plugins_config {
      name          = "Vulnerability Scanning"
      desired_state = "ENABLED"
    }
    plugins_config {
      name          = "OS Management Service Agent"
      desired_state = "ENABLED"
    }
    plugins_config {
      name          = "Custom Logs Monitoring"
      desired_state = "ENABLED"
    }
    plugins_config {
      name          = "Compute Instance Monitoring"
      desired_state = "ENABLED"
    }
  }

  freeform_tags = local.common_tags
}

# ---------------------------------------------------------------------------
# 4. OCI Bastion Service
# ---------------------------------------------------------------------------
module "bastion" {
  source = "../../modules/bastion"

  compartment_id   = var.compartment_id
  target_subnet_id = var.private_subnet_id
  name             = "lz-bastion-${local.environment}"
  environment      = local.environment

  client_cidr_allow_list  = var.bastion_allowed_cidrs
  max_session_ttl_seconds = 3600

  tags = local.common_tags
}

# ---------------------------------------------------------------------------
# 5. Vulnerability Scanning
# ---------------------------------------------------------------------------
module "vss" {
  source = "../../modules/vulnerability-scanning"

  compartment_id        = var.compartment_id
  target_compartment_id = var.compartment_id
  environment           = local.environment

  scan_level               = "STANDARD"
  cis_benchmark_scan_level = "MEDIUM"
  port_scan_level          = "STANDARD"
  schedule_type            = "DAILY"

  tags = local.common_tags
}

# ---------------------------------------------------------------------------
# 6. OS Management — automated patching
# ---------------------------------------------------------------------------
module "os_mgmt" {
  source = "../../modules/os-management"

  compartment_id = var.compartment_id
  environment    = local.environment

  patch_interval_type  = "WEEK"
  patch_interval_value = 1

  enable_bugfix_patching = true
  bugfix_interval_type   = "MONTH"
  bugfix_interval_value  = 1

  tags = local.common_tags
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------
output "instance_private_ip" {
  description = "Private IP of the deployed instance"
  value       = oci_core_instance.app.private_ip
}

output "instance_id" {
  description = "OCID of the deployed instance"
  value       = oci_core_instance.app.id
}

output "nsg_id" {
  description = "NSG OCID attached to the instance"
  value       = module.nsg.nsg_id
}

output "bastion_id" {
  description = "Bastion service OCID"
  value       = module.bastion.bastion_id
}

output "ssh_connect_instructions" {
  description = "How to create and use a Bastion session to SSH into the instance"
  value       = <<-EOT
    1. Create a Bastion session (via OCI CLI or Console):
       oci bastion session create-managed-ssh \
         --bastion-id ${module.bastion.bastion_id} \
         --target-resource-id ${oci_core_instance.app.id} \
         --target-os-username opc \
         --ssh-public-key-file ~/.ssh/id_rsa.pub \
         --session-ttl 3600

    2. Get the SSH command from the session:
       oci bastion session get --session-id <session-ocid> \
         --query 'data."ssh-metadata".command' --raw-output

    3. Connect using the provided SSH command.
  EOT
}

output "hardening_summary" {
  description = "SSH hardening settings applied to the instance"
  value       = module.ssh_hardening.hardening_summary
}

output "patch_schedule_summary" {
  description = "OS patching schedule"
  value       = module.os_mgmt.patch_schedule_summary
}

output "vss_scan_configuration" {
  description = "Vulnerability scanning configuration"
  value       = module.vss.scan_configuration
}
