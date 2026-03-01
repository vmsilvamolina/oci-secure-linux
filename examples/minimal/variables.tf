variable "tenancy_ocid"     { type = string }
variable "user_ocid"        { type = string }
variable "fingerprint"      { type = string }
variable "private_key_path" { type = string }
variable "region"           { type = string }
variable "compartment_id"   { type = string }
variable "vcn_id"           { type = string }
variable "public_subnet_id" { type = string }
variable "ssh_public_key"   { type = string }

variable "ssh_allowed_cidr" {
  description = "CIDR allowed for SSH access (e.g., your office IP /32)"
  type        = string
}
