<#
.SYNOPSIS
    Lists Windows laptops that haven't checked in to Intune for a while.
.DESCRIPTION
    A laptop that stops checking in also stops getting updates. This lists
    them, oldest first. It only reads. It never changes a device.
.PARAMETER Days
    How many days without a check-in counts as quiet. The default is 14.
.PARAMETER Path
    Also save the list to this CSV file.
.EXAMPLE
    ./Get-QuietLaptop.ps1
.EXAMPLE
    ./Get-QuietLaptop.ps1 -Days 30 -Path ./quiet-laptops.csv
.NOTES
    Permission needed: DeviceManagementManagedDevices.Read.All
#>
#Requires -Modules Microsoft.Graph.Authentication, Microsoft.Graph.DeviceManagement
[CmdletBinding()]
param(
    [ValidateRange(1, 3650)]
    [int]$Days = 14,

    [string]$Path
)

$ErrorActionPreference = 'Stop'
Connect-MgGraph -Scopes 'DeviceManagementManagedDevices.Read.All' -NoWelcome

$now = (Get-Date).ToUniversalTime()
$cutoff = $now.AddDays(-$Days)

$quiet = @(
    Get-MgDeviceManagementManagedDevice -All -Filter "operatingSystem eq 'Windows'" |
        Where-Object LastSyncDateTime -LT $cutoff |
        Sort-Object LastSyncDateTime |
        Select-Object DeviceName, UserPrincipalName, OSVersion, LastSyncDateTime,
            @{ Name = 'DaysQuiet'; Expression = { [int][math]::Floor(($now - $_.LastSyncDateTime).TotalDays) } }
)

if ($Path) { $quiet | Export-Csv -Path $Path -NoTypeInformation -Encoding utf8 }
Write-Verbose "$($quiet.Count) laptops have been quiet for more than $Days days."
$quiet
