# Alpha FMC Azure DevOps POC

Production-ready Azure DevOps pipeline templates, ARM/Bicep infrastructure-as-code, AKS cluster configuration, and PowerShell automation scripts for financial services consulting delivery.

## Project Structure

```
POC_Project/
├── pipelines/              # Azure Pipelines YAML templates
│   ├── ci-pipeline.yml     # Multi-stage CI pipeline with build, test, security scan
│   ├── cd-pipeline.yml     # CD pipeline with environment-specific deployments
│   └── infra-pipeline.yml  # Infrastructure provisioning pipeline
├── infra/
│   ├── arm/                # ARM templates for Azure resources
│   │   └── main.json       # App Service + Azure SQL + Key Vault
│   └── bicep/              # Bicep templates (modern IaC)
│       ├── main.bicep       # Main deployment orchestration
│       └── modules/         # Reusable Bicep modules
├── aks/                    # AKS cluster configuration
│   ├── cluster-config.yaml # AKS cluster specification
│   ├── hpa.yaml            # Horizontal Pod Autoscaler
│   └── helm-values.yaml    # Helm chart values for app deployment
├── scripts/                # PowerShell automation
│   ├── Deploy-Infrastructure.ps1   # Azure resource provisioning
│   ├── Monitor-Resources.ps1       # Health check and monitoring
│   └── Manage-Compliance.ps1       # Compliance audit automation
├── tests/                  # Validation tests
│   ├── test_pipelines.py   # Pipeline YAML validation
│   ├── test_arm.py         # ARM template validation
│   └── test_scripts.py     # PowerShell script validation
└── README.md
```

## Key Features

- **Multi-stage Azure Pipelines** with build, test, security scanning, and environment-specific deployments
- **ARM/Bicep templates** for App Service, Azure SQL, Key Vault, and VNet provisioning with parameterised configurations
- **AKS cluster configuration** with Horizontal Pod Autoscaler, pod identity, and Helm-based deployments
- **PowerShell automation** for infrastructure lifecycle management, compliance auditing, and cost monitoring
- **Consulting-ready** templates designed for multi-client financial services delivery

## Technologies

Azure DevOps | Azure Pipelines | ARM Templates | Bicep | Terraform | AKS | Docker | Helm | PowerShell | Python | Azure Monitor | Key Vault | Azure AD RBAC

## Usage

1. Import pipeline YAML files into Azure DevOps project
2. Customise parameters in ARM/Bicep templates per client environment
3. Apply AKS configurations with `kubectl apply`
4. Schedule PowerShell scripts for ongoing automation

## Author

Sai Kiran Goud Variganti — [GitHub](https://github.com/saikirangvariganti)
