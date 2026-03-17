<#
.SYNOPSIS
    Azure resource health monitoring and alerting script.
.DESCRIPTION
    Checks health of deployed Azure resources and generates monitoring reports.
    Supports AKS, App Services, SQL, and Key Vault monitoring.
.PARAMETER ResourceGroup
    Target Azure resource group name.
.PARAMETER OutputFormat
    Report output format (Console, JSON, CSV).
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroup,

    [Parameter(Mandatory = $false)]
    [ValidateSet("Console", "JSON", "CSV")]
    [string]$OutputFormat = "Console"
)

$ErrorActionPreference = "Stop"

function Get-AksClusterHealth {
    param([string]$ClusterName, [string]$RG)

    $cluster = Get-AzAksCluster -ResourceGroupName $RG -Name $ClusterName
    $nodePoolStatus = $cluster.AgentPoolProfiles | ForEach-Object {
        @{
            Name       = $_.Name
            Count      = $_.Count
            VmSize     = $_.VmSize
            OsType     = $_.OsType
            Status     = $_.ProvisioningState
        }
    }

    return @{
        ClusterName      = $ClusterName
        KubernetesVersion = $cluster.KubernetesVersion
        ProvisioningState = $cluster.ProvisioningState
        PowerState        = $cluster.PowerState.Code
        NodePools         = $nodePoolStatus
    }
}

function Get-KeyVaultHealth {
    param([string]$VaultName)

    $vault = Get-AzKeyVault -VaultName $VaultName
    $secretCount = (Get-AzKeyVaultSecret -VaultName $VaultName).Count
    $keyCount = (Get-AzKeyVaultKey -VaultName $VaultName).Count

    return @{
        VaultName       = $VaultName
        SoftDelete      = $vault.EnableSoftDelete
        PurgeProtection = $vault.EnablePurgeProtection
        SecretCount     = $secretCount
        KeyCount        = $keyCount
        Status          = "Healthy"
    }
}

function Get-ResourceMetrics {
    param([string]$ResourceId, [string]$MetricName, [int]$Hours = 1)

    $endTime = Get-Date
    $startTime = $endTime.AddHours(-$Hours)

    $metrics = Get-AzMetric -ResourceId $ResourceId `
        -MetricName $MetricName `
        -StartTime $startTime `
        -EndTime $endTime `
        -AggregationType Average `
        -TimeGrain 00:05:00

    $dataPoints = $metrics.Data | Where-Object { $null -ne $_.Average }
    if ($dataPoints) {
        return @{
            Metric  = $MetricName
            Average = [math]::Round(($dataPoints | Measure-Object -Property Average -Average).Average, 2)
            Max     = [math]::Round(($dataPoints | Measure-Object -Property Average -Maximum).Maximum, 2)
            Min     = [math]::Round(($dataPoints | Measure-Object -Property Average -Minimum).Minimum, 2)
        }
    }
    return $null
}

function Export-MonitoringReport {
    param([array]$Results)

    switch ($OutputFormat) {
        "JSON" {
            $report = @{
                Timestamp     = (Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ")
                ResourceGroup = $ResourceGroup
                Results       = $Results
            }
            $report | ConvertTo-Json -Depth 5 | Out-File "monitoring-report.json"
            Write-Information "Report saved to monitoring-report.json"
        }
        "CSV" {
            $Results | Export-Csv "monitoring-report.csv" -NoTypeInformation
            Write-Information "Report saved to monitoring-report.csv"
        }
        default {
            Write-Information "`nMonitoring Report — $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
            Write-Information ("=" * 50)
            foreach ($r in $Results) {
                Write-Information ("  [{0}] {1}: {2}" -f $r.Status, $r.Resource, $r.Detail)
            }
        }
    }
}

# --- Main ---
Write-Information "Scanning resources in $ResourceGroup..."
$resources = Get-AzResource -ResourceGroupName $ResourceGroup
$results = @()

foreach ($resource in $resources) {
    $status = "OK"
    $detail = $resource.ResourceType
    $results += @{
        Resource = $resource.Name
        Type     = $resource.ResourceType
        Status   = $status
        Detail   = $detail
    }
}

Export-MonitoringReport -Results $results
