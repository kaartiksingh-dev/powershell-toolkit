<#
.SYNOPSIS
    Checks that a copied folder matches the original.
.DESCRIPTION
    Run this after a big file move, before you delete anything. It lists every
    file that is missing, different or extra in the copy. It only reads.
    An empty result means the two folders match.
.PARAMETER Source
    The original folder.
.PARAMETER Destination
    The copy.
.PARAMETER Hash
    Compare what is inside each file, not only its size. Slower, but certain.
.PARAMETER Path
    Also save the list to this CSV file.
.EXAMPLE
    ./Compare-FolderCopy.ps1 -Source D:\Shared -Destination E:\Shared
.EXAMPLE
    ./Compare-FolderCopy.ps1 D:\Shared E:\Shared -Hash -Path ./differences.csv
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory, Position = 0)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
    [string]$Source,

    [Parameter(Mandatory, Position = 1)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
    [string]$Destination,

    [switch]$Hash,

    [string]$Path
)

$ErrorActionPreference = 'Stop' # a folder that can't be read must not look like a match

function Get-FileTable([string]$Root) {
    $full = (Resolve-Path -LiteralPath $Root).ProviderPath.TrimEnd('\', '/')
    $table = @{}
    Get-ChildItem -LiteralPath $full -File -Recurse -Force | ForEach-Object {
        $table[$_.FullName.Substring($full.Length + 1)] = $_
    }
    $table
}

$old = Get-FileTable $Source
$new = Get-FileTable $Destination
Write-Verbose "Source: $($old.Count) files. Copy: $($new.Count) files."

$differences = @(
    foreach ($name in $old.Keys) {
        $problem = if (-not $new.ContainsKey($name)) { 'Missing' }
        elseif ($old[$name].Length -ne $new[$name].Length) { 'Different size' }
        elseif ($Hash -and (Get-FileHash -LiteralPath $old[$name].FullName).Hash -ne (Get-FileHash -LiteralPath $new[$name].FullName).Hash) { 'Different content' }

        if ($problem) {
            [pscustomobject]@{ Problem = $problem; File = $name; SourceSize = $old[$name].Length; CopySize = $new[$name].Length }
        }
    }
    foreach ($name in $new.Keys) {
        if (-not $old.ContainsKey($name)) {
            [pscustomobject]@{ Problem = 'Extra'; File = $name; SourceSize = $null; CopySize = $new[$name].Length }
        }
    }
) | Sort-Object Problem, File

if ($Path) { $differences | Export-Csv -Path $Path -NoTypeInformation -Encoding utf8 }
$differences
