# Contributing to OCI Secure Linux

Thank you for your interest in contributing! This project follows the same standards as the OCI Landing Zone Modular repository.

## Development Setup

```bash
# Install tflint
brew install tflint   # macOS
# or: curl -s https://raw.githubusercontent.com/terraform-linters/tflint/master/install_linux.sh | bash

# Install checkov
pip install checkov
```

## Code Standards

- Run `terraform fmt -recursive` before committing
- All variables must have a `description`
- All outputs must have a `description`
- Use `for_each` instead of `count` for named resources
- Document every module in its own `README.md`
- Include at least one working example in `examples/`

## Testing Against OCI

If you have access to an OCI tenancy:

```bash
cd examples/minimal
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your credentials
terraform init
terraform plan
terraform apply
# Verify hardening in the instance log:
# ssh opc@<instance-ip> "cat /var/log/oci-secure-init.log"
terraform destroy
```

## Pull Request Process

1. Fork → create branch: `feat/your-feature` or `fix/your-bug`
2. Make changes + run `terraform fmt -check -recursive && tflint --recursive`
3. Update the relevant `README.md`
4. Open PR — GitHub Actions CI must pass

## License

By contributing, you agree your changes are licensed under Apache 2.0.
