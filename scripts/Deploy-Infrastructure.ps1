<#
.SYNOPSIS
    Azure infrastructure deployment and validation script.
.DESCRIPTION
    Deploys Azure resources using Bicep templates and validates deployment state.
    Designed for Alpha FMC consulting delivery with multi-client support.
.PARAMETER ResourceGroup
    Target Azure resource group name.
.PARAMETER Environment
    Deployment environment (dev, staging, production).
.PARAMETER Validate
    Run post-deployment validation only (skip deployment).
.PARAMETER TemplateFile
    Path to Bicep template file.
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroup,

    [Parameter(Mandatory = $false)]
    [ValidateSet("dev", "staging", "production")]
    [string]$Environment = "dev",

    [Parameter(Mandatory = $false)]
    [switch]$Validate,

    [Parameter(Mandatory = $false)]
    [string]$TemplateFile = "infra/bicep/main.bicep"
)

$ErrorActionPreference = "Stop"
$InformationPreference = "Continue"

function Write-StepHeader {
    param([string]$Message)
    Write-Information ""
    Write-Information ("=" * 60)
    Write-Information $Message
    Write-Information ("=" * 60)
}

function Test-ResourceGroupExists {
    param([string]$Name)
    try {
        $rg = Get-AzResourceGroup -Name $Name -ErrorAction SilentlyContinue
        return ($null -ne $rg)
    }
    catch {
        return $false
    }
}

function Deploy-BicepTemplate {
    Write-StepHeader "Deploying Infrastructure — $Environment"

    if (-not (Test-ResourceGroupExists -Name $ResourceGroup)) {
        Write-Information "Creating resource group: $ResourceGroup"
        New-AzResourceGroup -Name $ResourceGroup -Location "uksouth" -Tag @{
            Environment = $Environment
            ManagedBy   = "AzureDevOps"
            Client      = "AlphaFMC"
        }
    }

    $paramFile = "infra/bicep/parameters.$Environment.json"
    $deployParams = @{
        ResourceGroupName = $ResourceGroup
        TemplateFile      = $TemplateFile
        Name              = "deploy-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    }

    if (Test-Path $paramFile) {
        $deployParams.TemplateParameterFile = $paramFile
    }

    Write-Information "Running what-if analysis..."
    New-AzResourceGroupDeployment @deployParams -WhatIf

    Write-Information "Deploying resources..."
    $result = New-AzResourceGroupDeployment @deployParams
    Write-Information "Deployment status: $($result.ProvisioningState)"

    return $result
}

function Test-DeployedResources {
    Write-StepHeader "Validating Deployed Resources — $ResourceGroup"

    $resources = Get-AzResource -ResourceGroupName $ResourceGroup
    $checks = @()

    # Check AKS cluster
    $aks = $resources | Where-Object { $_.ResourceType -eq "Microsoft.ContainerService/managedClusters" }
    $checks += @{
        Resource = "AKS Cluster"
        Status   = if ($aks) { "PASS" } else { "FAIL" }
        Detail   = if ($aks) { $aks.Name } else { "Not found" }
    }

    # Check Container Registry
    $acr = $resources | Where-Object { $_.ResourceType -eq "Microsoft.ContainerRegistry/registries" }
    $checks += @{
        Resource = "Container Registry"
        Status   = if ($acr) { "PASS" } else { "FAIL" }
        Detail   = if ($acr) { $acr.Name } else { "Not found" }
    }

    # Check Key Vault
    $kv = $resources | Where-Object { $_.ResourceType -eq "Microsoft.KeyVault/vaults" }
    $checks += @{
        Resource = "Key Vault"
        Status   = if ($kv) { "PASS" } else { "FAIL" }
        Detail   = if ($kv) { $kv.Name } else { "Not found" }
    }

    # Check Log Analytics
    $la = $resources | Where-Object { $_.ResourceType -eq "Microsoft.OperationalInsights/workspaces" }
    $checks += @{
        Resource = "Log Analytics"
        Status   = if ($la) { "PASS" } else { "FAIL" }
        Detail   = if ($la) { $la.Name } else { "Not found" }
    }

    # Display results
    Write-Information ""
    Write-Information "Validation Results:"
    Write-Information ("-" * 50)
    foreach ($check in $checks) {
        $icon = if ($check.Status -eq "PASS") { "[OK]" } else { "[!!]" }
        Write-Information ("  {0} {1}: {2}" -f $icon, $check.Resource, $check.Detail)
    }

    $failCount = ($checks | Where-Object { $_.Status -eq "FAIL" }).Count
    if ($failCount -gt 0) {
        Write-Warning "$failCount validation check(s) failed"
        return $false
    }

    Write-Information ""
    Write-Information "All validation checks PASSED."
    return $true
}

# --- Main Execution ---
if ($Validate) {
    $result = Test-DeployedResources
    if (-not $result) { exit 1 }
}
else {
    Deploy-BicepTemplate
    Test-DeployedResources
}
