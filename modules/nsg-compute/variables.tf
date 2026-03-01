variable "compartment_id" {
  description = "OCID of the compartment where the NSG will be created"
  type        = string
}

variable "vcn_id" {
  description = "OCID of the VCN the NSG belongs to"
  type        = string
}

variable "display_name" {
  description = "Display name for the NSG (e.g., 'app-tier-nsg', 'db-tier-nsg')"
  type        = string
}

variable "allow_bastion_ssh" {
  description = "Whether to create an SSH ingress rule restricted to the Bastion CIDR. Set false if no SSH access needed."
  type        = bool
  default     = true
}

variable "bastion_cidr" {
  description = "CIDR block of the subnet where OCI Bastion Service resides. SSH ingress is restricted to this CIDR."
  type        = string
  default     = "10.0.0.0/28"  # Override with your bastion subnet CIDR
}

variable "ingress_rules" {
  description = <<-EOT
    List of custom ingress rules. Each rule opens a single TCP port from a source CIDR.

    Fields:
    - port:        TCP destination port (e.g., 443, 8080)
    - source_cidr: Source CIDR block (e.g., "0.0.0.0/0" for public, or private CIDR for internal)
    - description: Human-readable rule description
  EOT
  type = list(object({
    port        = number
    source_cidr = string
    description = string
  }))
  default = []
}

variable "egress_rules" {
  description = <<-EOT
    List of custom egress rules. Each rule allows TCP traffic to a destination CIDR on a specific port.

    Fields:
    - port:             TCP destination port
    - destination_cidr: Destination CIDR block
    - description:      Human-readable rule description
  EOT
  type = list(object({
    port             = number
    destination_cidr = string
    description      = string
  }))
  default = []
}

variable "defined_tags" {
  description = "Defined tags to apply to the NSG"
  type        = map(string)
  default     = {}
}

variable "tags" {
  description = "Free-form tags to apply to the NSG"
  type        = map(string)
  default     = {}
}
