variable "tenancy_ocid"     { type = string }
variable "user_ocid"        { type = string }
variable "fingerprint"      { type = string }
variable "private_key_path" { type = string }
variable "region"           { type = string }

variable "compartment_id" {
  description = "OCID of the compartment to deploy into"
  type        = string
}

variable "vcn_id" {
  description = "OCID of the VCN"
  type        = string
}

variable "private_subnet_id" {
  description = "OCID of the private subnet for the compute instance"
  type        = string
}

variable "bastion_subnet_cidr" {
  description = "CIDR of the subnet where the Bastion service resides (used for SSH NSG rule)"
  type        = string
  default     = "10.0.0.0/28"
}

variable "db_subnet_cidr" {
  description = "CIDR of the database subnet (for NSG egress rule to DB port)"
  type        = string
  default     = "10.0.2.0/24"
}

variable "ssh_public_key" {
  description = "SSH public key content to authorize on the instance"
  type        = string
}

variable "bastion_allowed_cidrs" {
  description = "CIDRs allowed to initiate Bastion sessions (e.g., office VPN CIDR)"
  type        = list(string)
}

variable "instance_shape" {
  description = "OCI compute shape (e.g., VM.Standard.E4.Flex)"
  type        = string
  default     = "VM.Standard.E4.Flex"
}

variable "instance_ocpus" {
  description = "Number of OCPUs for the instance"
  type        = number
  default     = 1
}

variable "instance_memory_gbs" {
  description = "Memory in GB for the instance"
  type        = number
  default     = 8
}
