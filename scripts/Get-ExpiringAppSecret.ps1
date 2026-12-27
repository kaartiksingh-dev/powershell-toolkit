<#
.SYNOPSIS
    Lists app registrations whose secrets or certificates expire soon.
.DESCRIPTION
    When an app secret expires, whatever uses it stops working, often without
    a clear error. This lists the ones that are close, soonest first, and any
    that have already expired. It never shows the secret itself.
.PARAMETER Days
    How far ahead to look. The default is 30 days.
.PARAMETER Path
    Also save the list to this CSV file.
.EXAMPLE
    ./Get-ExpiringAppSecret.ps1 -Days 60
.NOTES
    Permission needed: Application.Read.All
#>
#Requires -Modules Microsoft.Graph.Authentication, Microsoft.Graph.Applications
[CmdletBinding()]
param(
    [ValidateRange(0, 3650)]
    [int]$Days = 30,

    [string]$Path
)

$ErrorActionPreference = 'Stop'
Connect-MgGraph -Scopes 'Application.Read.All' -NoWelcome

$now = (Get-Date).ToUniversalTime()
$limit = $now.AddDays($Days)

$expiring = @(
    Get-MgApplication -All -Property 'id,appId,displayName,passwordCredentials,keyCredentials' |
        ForEach-Object {
            $app = $_
            $credentials = @(
                $app.PasswordCredentials | ForEach-Object { [pscustomobject]@{ Type = 'Secret'; Item = $_ } }
                $app.KeyCredentials | ForEach-Object { [pscustomobject]@{ Type = 'Certificate'; Item = $_ } }
            )
            foreach ($credential in $credentials) {
                $end = $credential.Item.EndDateTime
                if ($end -and $end -le $limit) {
                    [pscustomobject]@{
                        App      = $app.DisplayName
                        AppId    = $app.AppId
                        Type     = $credential.Type
                        Name     = $credential.Item.DisplayName
                        Expires  = $end
                        DaysLeft = [int][math]::Floor(($end - $now).TotalDays)
                    }
                }
            }
        } |
        Sort-Object Expires
)

if ($Path) { $expiring | Export-Csv -Path $Path -NoTypeInformation -Encoding utf8 }
Write-Verbose "$($expiring.Count) secrets or certificates expire within $Days days, or already have."
$expiring
