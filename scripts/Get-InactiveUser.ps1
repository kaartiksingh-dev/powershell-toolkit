<#
.SYNOPSIS
    Lists enabled accounts that nobody has signed in to for a while.
.DESCRIPTION
    Old accounts are a security risk and can waste licences. This lists the
    enabled ones with no recent sign-in. Accounts created recently are left
    out, because their owner may not have started yet. It only reads.
.PARAMETER Days
    How many days without a sign-in counts as inactive. The default is 90.
.PARAMETER IncludeGuest
    Include guest accounts too.
.PARAMETER Path
    Also save the list to this CSV file.
.EXAMPLE
    ./Get-InactiveUser.ps1 -Days 120 -Path ./inactive-users.csv
.NOTES
    Permissions needed: User.Read.All and AuditLog.Read.All
    Sign-in dates need a Microsoft Entra ID P1 or P2 licence.
#>
#Requires -Modules Microsoft.Graph.Authentication, Microsoft.Graph.Users
[CmdletBinding()]
param(
    [ValidateRange(1, 3650)]
    [int]$Days = 90,

    [switch]$IncludeGuest,

    [string]$Path
)

$ErrorActionPreference = 'Stop'
Connect-MgGraph -Scopes 'User.Read.All', 'AuditLog.Read.All' -NoWelcome

$cutoff = (Get-Date).ToUniversalTime().AddDays(-$Days)
$properties = 'id,displayName,userPrincipalName,userType,accountEnabled,createdDateTime,signInActivity'

$inactive = @(
    Get-MgUser -All -Property $properties |
        Where-Object { $_.AccountEnabled -and ($IncludeGuest -or $_.UserType -ne 'Guest') } |
        ForEach-Object {
            # Apps can sign in for a person in the background, so use the newer of the two dates.
            $last = $_.SignInActivity.LastSignInDateTime, $_.SignInActivity.LastNonInteractiveSignInDateTime |
                Where-Object { $_ } |
                Sort-Object -Descending |
                Select-Object -First 1

            if ($_.CreatedDateTime -lt $cutoff -and (-not $last -or $last -lt $cutoff)) {
                [pscustomobject]@{
                    Name       = $_.DisplayName
                    Account    = $_.UserPrincipalName
                    Type       = $_.UserType
                    Created    = $_.CreatedDateTime
                    LastSignIn = $last
                }
            }
        } |
        Sort-Object LastSignIn
)

if ($Path) { $inactive | Export-Csv -Path $Path -NoTypeInformation -Encoding utf8 }
Write-Verbose "$($inactive.Count) enabled accounts have had no sign-in for $Days days."
$inactive
