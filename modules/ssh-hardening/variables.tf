variable "allow_password_auth" {
  description = "Whether to allow password-based SSH authentication. Strongly recommended to keep false (key-based only). CIS 5.2.11"
  type        = bool
  default     = false
}

variable "max_auth_tries" {
  description = "Maximum number of SSH authentication attempts before disconnecting. CIS recommends <= 4. CIS 5.2.7"
  type        = number
  default     = 3

  validation {
    condition     = var.max_auth_tries >= 1 && var.max_auth_tries <= 6
    error_message = "max_auth_tries must be between 1 and 6."
  }
}

variable "login_grace_time" {
  description = "Time (in seconds) the server waits for the user to authenticate before disconnecting. CIS 5.2.14"
  type        = number
  default     = 60
}

variable "max_sessions" {
  description = "Maximum number of open SSH sessions per connection. Limit to reduce resource abuse."
  type        = number
  default     = 3
}

variable "client_alive_interval" {
  description = "Seconds between SSH keepalive messages. Combined with ClientAliveCountMax, determines idle timeout."
  type        = number
  default     = 300
}

variable "client_alive_count_max" {
  description = "Number of missed keepalives before disconnecting. 0 means disconnect immediately if no response."
  type        = number
  default     = 0
}

variable "allow_tcp_forwarding" {
  description = "Whether to allow SSH TCP forwarding (port forwarding). Disable unless your application requires it."
  type        = bool
  default     = false
}

variable "allow_ssh_in_firewall" {
  description = "Whether to open port 22 in firewalld. Set to false when using OCI Bastion Service (recommended)."
  type        = bool
  default     = false
}

variable "allowed_ports" {
  description = "List of TCP ports to allow through firewalld (e.g., [443, 8080]). SSH (22) is controlled separately."
  type        = list(number)
  default     = [443]
}

variable "disable_ipv6" {
  description = "Whether to disable IPv6 via sysctl. Set to false if your application requires IPv6."
  type        = bool
  default     = false
}
