variable "compartment_id" {
  description = "OCID of the compartment where OSMS resources will be created"
  type        = string
}

variable "environment" {
  description = "Environment label for resource naming and tagging (e.g., dev, prod)"
  type        = string
}

variable "os_family" {
  description = "OS family for the managed instance group. LINUX for Oracle Linux."
  type        = string
  default     = "LINUX"

  validation {
    condition     = contains(["LINUX", "WINDOWS", "ALL"], var.os_family)
    error_message = "os_family must be LINUX, WINDOWS, or ALL."
  }
}

variable "patch_interval_type" {
  description = "Interval unit for security patch job: HOUR, DAY, WEEK, or MONTH."
  type        = string
  default     = "WEEK"

  validation {
    condition     = contains(["HOUR", "DAY", "WEEK", "MONTH"], var.patch_interval_type)
    error_message = "patch_interval_type must be HOUR, DAY, WEEK, or MONTH."
  }
}

variable "patch_interval_value" {
  description = "Interval count for security patch job. Combined with patch_interval_type (e.g., 1 WEEK = weekly)."
  type        = number
  default     = 1
}

variable "enable_bugfix_patching" {
  description = "Whether to create a separate scheduled job for bug fix patches. Recommended false for prod until tested in dev/staging."
  type        = bool
  default     = true
}

variable "bugfix_interval_type" {
  description = "Interval unit for bug fix patch job: HOUR, DAY, WEEK, or MONTH."
  type        = string
  default     = "MONTH"
}

variable "bugfix_interval_value" {
  description = "Interval count for bug fix patch job."
  type        = number
  default     = 1
}

variable "tags" {
  description = "Free-form tags to apply to OSMS resources"
  type        = map(string)
  default     = {}
}
