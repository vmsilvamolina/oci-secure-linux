# Module: ssh-hardening

Generates a `cloud-init` script that hardens Oracle Linux compute instances on OCI at the OS level. The script is base64-encoded and ready to pass as `metadata.user_data` to your `oci_core_instance` resource.

## What It Hardens

| Area | What changes |
|------|-------------|
| **SSH** | Disables password auth, root login, X11 forwarding, rhosts, weak ciphers/MACs |
| **SSH** | Sets `MaxAuthTries 3`, `LoginGraceTime 60`, idle timeout via `ClientAliveInterval` |
| **IMDS** | `iptables` rule blocks non-root access to `169.254.169.254` (credentials, boot volumes) |
| **Firewall** | `firewalld` set to `drop` zone by default; only explicitly allowed ports are opened |
| **Kernel** | SYN flood protection, disable IP forwarding, ICMP redirect blocking, ASLR enabled |
| **Services** | Disables `avahi-daemon`, `cups`, `rpcbind`, `nfs-server`, `rsyncd` |
| **Passwords** | `PASS_MAX_DAYS 90`, `PASS_MIN_DAYS 7`, `PASS_WARN_AGE 14` in `/etc/login.defs` |

## Usage

```hcl
module "ssh_hardening" {
  source = "../../modules/ssh-hardening"

  allow_password_auth   = false       # Key-based only (recommended)
  max_auth_tries        = 3
  login_grace_time      = 60
  allow_tcp_forwarding  = false
  allow_ssh_in_firewall = false       # Use OCI Bastion instead
  allowed_ports         = [443, 8080]
  disable_ipv6          = false
}

resource "oci_core_instance" "app" {
  # ...
  metadata = {
    ssh_authorized_keys = var.ssh_public_key
    user_data           = module.ssh_hardening.user_data_base64
  }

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
  }
}
```

## Inputs

| Name | Description | Type | Default |
|------|-------------|------|---------|
| `allow_password_auth` | Allow password SSH auth | `bool` | `false` |
| `max_auth_tries` | Max SSH auth attempts (CIS: ≤4) | `number` | `3` |
| `login_grace_time` | Auth grace period in seconds | `number` | `60` |
| `max_sessions` | Max SSH sessions per connection | `number` | `3` |
| `client_alive_interval` | Keepalive interval (seconds) | `number` | `300` |
| `client_alive_count_max` | Missed keepalives before disconnect | `number` | `0` |
| `allow_tcp_forwarding` | Enable SSH TCP forwarding | `bool` | `false` |
| `allow_ssh_in_firewall` | Open port 22 in firewalld | `bool` | `false` |
| `allowed_ports` | TCP ports to allow | `list(number)` | `[443]` |
| `disable_ipv6` | Disable IPv6 via sysctl | `bool` | `false` |

## Outputs

| Name | Description |
|------|-------------|
| `user_data_base64` | Base64 cloud-init script for `metadata.user_data` |
| `user_data_raw` | Raw script (for review) |
| `hardening_summary` | Map of applied settings for documentation |

## CIS Benchmark Coverage

`5.2.1` `5.2.4` `5.2.5` `5.2.7` `5.2.8` `5.2.9` `5.2.10` `5.2.11` `5.2.14` `5.2.15`

## Notes

- The cloud-init script logs all actions to `/var/log/oci-secure-init.log` on the instance.
- When using OCI Bastion Service, keep `allow_ssh_in_firewall = false`. Bastion sessions use SSH internally but bypass the need for port 22 to be open to the internet.
- For instances with iSCSI boot volumes, avoid running `firewall-cmd --reload` inside cloud-init — this module handles the iSCSI IMDS protection via direct `iptables` rules instead to avoid known OCI boot issues.
