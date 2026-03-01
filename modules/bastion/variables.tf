variable "compartment_id" {
  description = "OCID of the compartment where the Bastion will be created"
  type        = string
}

variable "target_subnet_id" {
  description = "OCID of the subnet containing the target instances. The Bastion service will be associated with this subnet."
  type        = string
}

variable "name" {
  description = "Name for the Bastion resource. Cannot be changed after creation."
  type        = string
  default     = "lz-bastion"
}

variable "environment" {
  description = "Environment label used for tagging (e.g., dev, prod)"
  type        = string
  default     = "dev"
}

variable "client_cidr_allow_list" {
  description = <<-EOT
    List of CIDR blocks allowed to initiate Bastion sessions.
    Restrict to your office IP, VPN range, or specific admin workstation CIDRs.
    Do NOT use 0.0.0.0/0 — this defeats the purpose of access restriction.
  EOT
  type        = list(string)
  default     = []

  validation {
    condition     = length(var.client_cidr_allow_list) > 0
    error_message = "At least one client CIDR must be specified. Do not leave this empty — it would allow sessions from any IP."
  }

  validation {
    condition = !contains(var.client_cidr_allow_list, "0.0.0.0/0")
    error_message = "0.0.0.0/0 is not allowed in client_cidr_allow_list. Restrict to specific office/VPN CIDRs."
  }
}

variable "max_session_ttl_seconds" {
  description = "Maximum session duration in seconds. OCI Bastion hard limit is 10800 (3 hours)."
  type        = number
  default     = 3600  # 1 hour default

  validation {
    condition     = var.max_session_ttl_seconds >= 1800 && var.max_session_ttl_seconds <= 10800
    error_message = "max_session_ttl_seconds must be between 1800 (30 min) and 10800 (3 hours)."
  }
}

variable "create_sessions" {
  description = "Whether to pre-create Managed SSH sessions for target instances. Useful for automated pipelines."
  type        = bool
  default     = false
}

variable "target_instances" {
  description = <<-EOT
    Map of instances to create sessions for (only used if create_sessions = true).

    Fields:
    - instance_id:    OCID of the target compute instance
    - private_ip:     Private IP address of the instance
    - ssh_public_key: SSH public key content for the session
    - os_user:        OS user to connect as (e.g., "opc" for Oracle Linux)
  EOT
  type = map(object({
    instance_id    = string
    private_ip     = string
    ssh_public_key = string
    os_user        = optional(string, "opc")
  }))
  default = {}
}

variable "tags" {
  description = "Free-form tags to apply to Bastion resources"
  type        = map(string)
  default     = {}
}
