# ============================================================================
# Example: minimal
# Description: SSH hardening + NSG only. No Bastion, VSS, or OSMS.
#              Useful for quick validation or non-critical instances.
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

module "ssh_hardening" {
  source = "../../modules/ssh-hardening"

  allow_password_auth   = false
  allow_ssh_in_firewall = true   # Allow SSH in minimal example (no Bastion)
  allowed_ports         = [443]
}

module "nsg" {
  source = "../../modules/nsg-compute"

  compartment_id = var.compartment_id
  vcn_id         = var.vcn_id
  display_name   = "lz-nsg-minimal"

  allow_bastion_ssh = false

  ingress_rules = [
    {
      port        = 22
      source_cidr = var.ssh_allowed_cidr
      description = "SSH from admin CIDR"
    },
    {
      port        = 443
      source_cidr = "0.0.0.0/0"
      description = "HTTPS from internet"
    }
  ]
}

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

resource "oci_core_instance" "this" {
  compartment_id      = var.compartment_id
  availability_domain = data.oci_identity_availability_domains.ads.availability_domains[0].name
  display_name        = "lz-instance-minimal"
  shape               = "VM.Standard.E4.Flex"

  shape_config {
    ocpus         = 1
    memory_in_gbs = 8
  }

  source_details {
    source_type = "image"
    source_id   = data.oci_core_images.oracle_linux_9.images[0].id
  }

  create_vnic_details {
    subnet_id        = var.public_subnet_id
    nsg_ids          = [module.nsg.nsg_id]
    assign_public_ip = true
  }

  metadata = {
    ssh_authorized_keys = var.ssh_public_key
    user_data           = module.ssh_hardening.user_data_base64
  }

  agent_config {
    is_management_disabled = false
    is_monitoring_disabled = false
  }
}

output "instance_public_ip"  { value = oci_core_instance.this.public_ip }
output "instance_private_ip" { value = oci_core_instance.this.private_ip }
output "nsg_id"              { value = module.nsg.nsg_id }
output "hardening_summary"   { value = module.ssh_hardening.hardening_summary }
