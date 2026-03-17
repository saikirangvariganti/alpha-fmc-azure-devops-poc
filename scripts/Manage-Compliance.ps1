<#
.SYNOPSIS
    Azure compliance audit and remediation automation.
.DESCRIPTION
    Audits Azure resources against security and compliance baselines
    for financial services consulting clients.
.PARAMETER ResourceGroup
    Target Azure resource group.
.PARAMETER RemediateFindings
    Automatically remediate non-compliant resources.
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroup,

    [Parameter(Mandatory = $false)]
    [switch]$RemediateFindings
)

$ErrorActionPreference = "Stop"

function Test-KeyVaultCompliance {
    param([string]$VaultName)

    $vault = Get-AzKeyVault -VaultName $VaultName
    $findings = @()

    if (-not $vault.EnableSoftDelete) {
        $findings += @{
            Rule     = "KV-001"
            Severity = "HIGH"
            Finding  = "Soft delete not enabled on Key Vault: $VaultName"
            Remediation = "Enable soft delete"
        }
    }

    if (-not $vault.EnablePurgeProtection) {
        $findings += @{
            Rule     = "KV-002"
            Severity = "HIGH"
            Finding  = "Purge protection not enabled on Key Vault: $VaultName"
            Remediation = "Enable purge protection"
        }
    }

    if ($vault.NetworkAcls.DefaultAction -ne "Deny") {
        $findings += @{
            Rule     = "KV-003"
            Severity = "MEDIUM"
            Finding  = "Key Vault network access not restricted: $VaultName"
            Remediation = "Set default action to Deny"
        }
    }

    return $findings
}

function Test-StorageCompliance {
    param([string]$AccountName, [string]$RG)

    $account = Get-AzStorageAccount -ResourceGroupName $RG -Name $AccountName
    $findings = @()

    if (-not $account.EnableHttpsTrafficOnly) {
        $findings += @{
            Rule     = "SA-001"
            Severity = "HIGH"
            Finding  = "HTTPS-only not enforced on storage: $AccountName"
            Remediation = "Enable HTTPS-only traffic"
        }
    }

    if ($account.MinimumTlsVersion -ne "TLS1_2") {
        $findings += @{
            Rule     = "SA-002"
            Severity = "MEDIUM"
            Finding  = "Minimum TLS version is not 1.2: $AccountName"
            Remediation = "Set minimum TLS to 1.2"
        }
    }

    if ($account.NetworkRuleSet.DefaultAction -ne "Deny") {
        $findings += @{
            Rule     = "SA-003"
            Severity = "MEDIUM"
            Finding  = "Storage network access not restricted: $AccountName"
            Remediation = "Set default network action to Deny"
        }
    }

    return $findings
}

function Test-SqlCompliance {
    param([string]$ServerName, [string]$RG)

    $server = Get-AzSqlServer -ResourceGroupName $RG -ServerName $ServerName
    $findings = @()

    if ($server.MinimalTlsVersion -ne "1.2") {
        $findings += @{
            Rule     = "SQL-001"
            Severity = "HIGH"
            Finding  = "SQL Server minimum TLS not 1.2: $ServerName"
            Remediation = "Set minimum TLS to 1.2"
        }
    }

    if ($server.PublicNetworkAccess -ne "Disabled") {
        $findings += @{
            Rule     = "SQL-002"
            Severity = "HIGH"
            Finding  = "SQL Server public access enabled: $ServerName"
            Remediation = "Disable public network access"
        }
    }

    $auditing = Get-AzSqlServerAudit -ResourceGroupName $RG -ServerName $ServerName
    if (-not $auditing.BlobStorageTargetState -and -not $auditing.LogAnalyticsTargetState) {
        $findings += @{
            Rule     = "SQL-003"
            Severity = "MEDIUM"
            Finding  = "SQL Server auditing not configured: $ServerName"
            Remediation = "Enable auditing to Log Analytics or Blob Storage"
        }
    }

    return $findings
}

# --- Main Execution ---
Write-Information "Running compliance audit for $ResourceGroup..."
Write-Information ("=" * 60)

$allFindings = @()
$resources = Get-AzResource -ResourceGroupName $ResourceGroup

# Audit Key Vaults
$keyVaults = $resources | Where-Object { $_.ResourceType -eq "Microsoft.KeyVault/vaults" }
foreach ($kv in $keyVaults) {
    $allFindings += Test-KeyVaultCompliance -VaultName $kv.Name
}

# Audit Storage Accounts
$storageAccounts = $resources | Where-Object { $_.ResourceType -eq "Microsoft.Storage/storageAccounts" }
foreach ($sa in $storageAccounts) {
    $allFindings += Test-StorageCompliance -AccountName $sa.Name -RG $ResourceGroup
}

# Audit SQL Servers
$sqlServers = $resources | Where-Object { $_.ResourceType -eq "Microsoft.Sql/servers" }
foreach ($sql in $sqlServers) {
    $allFindings += Test-SqlCompliance -ServerName $sql.Name -RG $ResourceGroup
}

# Display results
Write-Information "`nCompliance Audit Results:"
Write-Information ("-" * 50)

if ($allFindings.Count -eq 0) {
    Write-Information "  No compliance findings. All resources COMPLIANT."
}
else {
    $highCount = ($allFindings | Where-Object { $_.Severity -eq "HIGH" }).Count
    $mediumCount = ($allFindings | Where-Object { $_.Severity -eq "MEDIUM" }).Count

    foreach ($finding in $allFindings) {
        $icon = switch ($finding.Severity) {
            "HIGH"   { "[!!]" }
            "MEDIUM" { "[!] " }
            default  { "[i] " }
        }
        Write-Information ("  {0} [{1}] {2}" -f $icon, $finding.Rule, $finding.Finding)
    }

    Write-Information ""
    Write-Information "Summary: $highCount HIGH, $mediumCount MEDIUM findings"

    if ($RemediateFindings) {
        Write-Information "`nRemediation mode enabled — applying fixes..."
        Write-Warning "Auto-remediation not implemented in POC. Review findings manually."
    }
}
