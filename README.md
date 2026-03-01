# OCI Secure Linux Instances

> Terraform modules to harden and secure Oracle Linux compute instances on OCI — covering SSH, Network Security Groups, OCI Bastion Service, Vulnerability Scanning, and OS Management.

[![License](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)
[![OCI Provider](https://img.shields.io/badge/OCI_Provider-%3E%3D5.0-red)](https://registry.terraform.io/providers/oracle/oci/latest)

---

## Why This Exists

Securing OCI compute instances involves multiple layers that are rarely documented together:

- **OS-level hardening** — SSH configuration, firewalld rules, kernel parameters
- **OCI-level networking** — Network Security Groups with least-privilege ingress/egress
- **Zero-trust access** — OCI Bastion Service for private instances (no public IPs needed)
- **Continuous scanning** — Vulnerability Scanning Service to detect CVEs post-deployment
- **Patch management** — OS Management Service for automated, controlled patching

This repository provides production-ready Terraform modules for each layer, independently deployable and designed to be composed together.

---

## Architecture

```
Internet
    │
    │  (Only HTTPS/443 and specific app ports — never direct SSH)
    ▼
┌─────────────────────────────────────┐
│          OCI Bastion Service        │  ← Time-limited SSH sessions (max 3h)
│       (Managed, no VM to patch)     │     via IAM-controlled sessions
└───────────────┬─────────────────────┘
                │ SSH ProxyJump (port 22)
                ▼
┌───────────────────────────────────────────────────┐
│                  Private Subnet                   │
│                                                   │
│  ┌──────────────────────────────────────────┐     │
│  │         Oracle Linux Instance            │     │
│  │                                          │     │
│  │  ┌─────────────┐  ┌──────────────────┐   │     │
│  │  │ SSH Hardened│  │  firewalld rules │   │     │
│  │  │ sshd_config │  │  (iptables IMDS) │   │     │
│  │  └─────────────┘  └──────────────────┘   │     │
│  │                                          │     │
│  │  ┌─────────────┐  ┌──────────────────┐   │     │
│  │  │  OCI Agent  │  │   OS Mgmt Agent  │   │     │
│  │  │ (VSS + OSMS)│  │  (auto-patching) │   │     │
│  │  └─────────────┘  └──────────────────┘   │     │
│  └──────────────────────────────────────────┘     │
│                      ▲                            │
│                NSG rules                          │
│         (Attached at VNIC level)                  │
└───────────────────────────────────────────────────┘
```

---

## Modules

| Module | Description | CIS Controls |
|--------|-------------|--------------|
| [ssh-hardening](modules/ssh-hardening/) | `sshd_config` hardening + `cloud-init` script + IMDS iptables protection | 5.2.x |
| [nsg-compute](modules/nsg-compute/) | NSG with least-privilege ingress/egress rules for compute instances | 6.2, 6.3 |
| [bastion](modules/bastion/) | OCI Bastion Service + Managed SSH session for private instances | 6.7 |
| [vulnerability-scanning](modules/vulnerability-scanning/) | VSS scan target + recipes for CVE detection at OS and container level | 7.1 |
| [os-management](modules/os-management/) | OS Management Service group + scheduled patching policies | 7.2 |

---

## Quick Start

### Minimal — NSG + SSH hardening for a single instance

```hcl
module "nsg" {
  source = "github.com/your-org/oci-secure-linux//modules/nsg-compute"

  compartment_id = var.compartment_id
  vcn_id         = var.vcn_id
  display_name   = "my-app-nsg"

  allowed_ingress_ports = [443, 8080]
  allowed_ssh_cidrs     = []   # No direct SSH — use Bastion instead
}

module "ssh_hardening" {
  source = "github.com/your-org/oci-secure-linux//modules/ssh-hardening"
  # Outputs a cloud-init script; pass it to your compute instance as user_data
}
```

### Full — All five modules integrated

See [`examples/full/`](examples/full/).

---

## Requirements

| Tool | Version |
|------|---------|
| Terraform | >= 1.5 |
| OCI Provider | >= 5.0 |
| Oracle Linux | 8 or 9 (recommended) |

---

## Security Layers Reference

| Layer | Tool | Scope |
|-------|------|-------|
| SSH Config | `sshd_config` (via cloud-init) | Inside the OS |
| Host Firewall | `firewalld` / `iptables` | Inside the OS |
| IMDS Protection | `iptables` rule (non-root block) | Inside the OS |
| Network | OCI NSG | OCI VCN (VNIC level) |
| Access | OCI Bastion Service | OCI (no public IP needed) |
| Scanning | OCI Vulnerability Scanning | OCI Agent |
| Patching | OCI OS Management Service | OCI Agent |

---

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

Apache 2.0 — see [LICENSE](LICENSE).
