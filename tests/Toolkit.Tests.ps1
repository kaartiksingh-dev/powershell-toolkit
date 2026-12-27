# Run with: Invoke-Pester ./tests
# The Microsoft Graph commands are replaced with made-up data, so no tenant is needed.

BeforeAll {
    $scripts = Join-Path $PSScriptRoot '../scripts'

    # Small stand-ins for the Graph modules, so the scripts' own module checks pass.
    $modules = Join-Path $TestDrive 'modules'
    @{
        'Microsoft.Graph.Authentication'   = 'function Connect-MgGraph { param([string[]]$Scopes, [switch]$NoWelcome) $global:AskedFor = $Scopes }'
        'Microsoft.Graph.DeviceManagement' = 'function Get-MgDeviceManagementManagedDevice { param([switch]$All, [string]$Filter) $global:Devices }'
        'Microsoft.Graph.Applications'     = 'function Get-MgApplication { param([switch]$All, [string[]]$Property) $global:Apps }'
        'Microsoft.Graph.Users'            = 'function Get-MgUser { param([switch]$All, [string[]]$Property) $global:Users }'
    }.GetEnumerator() | ForEach-Object {
        $folder = New-Item -ItemType Directory -Force (Join-Path $modules $_.Key)
        Set-Content (Join-Path $folder "$($_.Key).psm1") $_.Value
    }
    $oldModulePath = $env:PSModulePath
    $env:PSModulePath = $modules + [IO.Path]::PathSeparator + $env:PSModulePath
    'Authentication', 'DeviceManagement', 'Applications', 'Users' | ForEach-Object { Import-Module (Join-Path $modules "Microsoft.Graph.$_") -Global -Force }

    $now = (Get-Date).ToUniversalTime()
}

AfterAll {
    'DeviceManagement', 'Applications', 'Users', 'Authentication' | ForEach-Object { Remove-Module "Microsoft.Graph.$_" -Force -ErrorAction SilentlyContinue }
    $env:PSModulePath = $oldModulePath
    Remove-Variable Devices, Apps, Users, AskedFor -Scope Global -ErrorAction SilentlyContinue
}

Describe 'Get-QuietLaptop' {
    BeforeAll {
        $global:Devices = @(
            [pscustomobject]@{ DeviceName = 'LAP-1'; UserPrincipalName = 'a@example.com'; OSVersion = '10'; LastSyncDateTime = $now.AddDays(-1) }
            [pscustomobject]@{ DeviceName = 'LAP-2'; UserPrincipalName = 'b@example.com'; OSVersion = '10'; LastSyncDateTime = $now.AddDays(-20) }
            [pscustomobject]@{ DeviceName = 'LAP-3'; UserPrincipalName = 'c@example.com'; OSVersion = '10'; LastSyncDateTime = $now.AddDays(-50) }
        )
    }
    It 'lists quiet laptops, oldest first' {
        $result = & "$scripts/Get-QuietLaptop.ps1"
        $result.DeviceName | Should -Be 'LAP-3', 'LAP-2'
        $result[0].DaysQuiet | Should -Be 50
    }
    It 'respects -Days' { (& "$scripts/Get-QuietLaptop.ps1" -Days 30).DeviceName | Should -Be 'LAP-3' }
    It 'saves a CSV file' {
        $null = & "$scripts/Get-QuietLaptop.ps1" -Path "$TestDrive/quiet.csv"
        (Import-Csv "$TestDrive/quiet.csv").Count | Should -Be 2
    }
}

Describe 'Get-ExpiringAppSecret' {
    BeforeAll {
        $global:Apps = @(
            [pscustomobject]@{ DisplayName = 'Payroll'; AppId = '1'; KeyCredentials = @(); PasswordCredentials = @(
                    [pscustomobject]@{ DisplayName = 'old'; EndDateTime = $now.AddDays(-5) }
                    [pscustomobject]@{ DisplayName = 'far'; EndDateTime = $now.AddDays(300) }) }
            [pscustomobject]@{ DisplayName = 'Reports'; AppId = '2'; PasswordCredentials = @(); KeyCredentials = @(
                    [pscustomobject]@{ DisplayName = 'cert'; EndDateTime = $now.AddDays(10.5) }) }
            [pscustomobject]@{ DisplayName = 'Empty'; AppId = '3'; PasswordCredentials = @(); KeyCredentials = @() }
        )
    }
    It 'lists expired and expiring items, soonest first' {
        $result = & "$scripts/Get-ExpiringAppSecret.ps1"
        $result.Name | Should -Be 'old', 'cert'
        $result.Type | Should -Be 'Secret', 'Certificate'
        $result[1].DaysLeft | Should -Be 10
    }
}

Describe 'Get-InactiveUser' {
    BeforeAll {
        function New-TestUser($Name, $Last, $Background, $Created = -400, $Enabled = $true, $Type = 'Member') {
            [pscustomobject]@{
                DisplayName = $Name; UserPrincipalName = "$Name@example.com"; UserType = $Type; AccountEnabled = $Enabled
                CreatedDateTime = $now.AddDays($Created)
                SignInActivity = [pscustomobject]@{
                    LastSignInDateTime               = if ($null -ne $Last) { $now.AddDays($Last) }
                    LastNonInteractiveSignInDateTime = if ($null -ne $Background) { $now.AddDays($Background) }
                }
            }
        }
        $global:Users = @(
            New-TestUser active -2
            New-TestUser gone -200
            New-TestUser background -200 -3
            New-TestUser never
            New-TestUser newstarter -Created -5
            New-TestUser disabled -200 -Enabled $false
            New-TestUser guest -200 -Type Guest
        )
    }
    It 'lists only enabled, older accounts with no recent sign-in' {
        (& "$scripts/Get-InactiveUser.ps1").Name | Sort-Object | Should -Be 'gone', 'never'
    }
    It 'adds guests when asked' { (& "$scripts/Get-InactiveUser.ps1" -IncludeGuest).Name | Should -Contain 'guest' }
}

Describe 'Compare-FolderCopy' {
    BeforeEach {
        $a = "$TestDrive/a"; $b = "$TestDrive/b"
        Remove-Item $a, $b -Recurse -Force -ErrorAction SilentlyContinue
        $null = New-Item -ItemType Directory "$a/sub", "$b/sub" -Force
        foreach ($f in 'one.txt', 'sub/two [1].txt') { Set-Content -LiteralPath "$a/$f" 'same'; Set-Content -LiteralPath "$b/$f" 'same' }
    }
    It 'returns nothing when the folders match' { & "$scripts/Compare-FolderCopy.ps1" $a $b -Hash | Should -BeNullOrEmpty }
    It 'finds missing, extra and resized files' {
        Set-Content "$a/missing.txt" 'x'; Set-Content "$b/extra.txt" 'x'; Set-Content "$b/one.txt" 'much longer'
        $result = & "$scripts/Compare-FolderCopy.ps1" $a $b
        $result.Problem | Should -Be 'Different size', 'Extra', 'Missing'
        $result.File | Should -Be 'one.txt', 'extra.txt', 'missing.txt'
    }
    It 'needs -Hash to find a change of the same size' {
        Set-Content "$b/one.txt" 'SAMe'
        & "$scripts/Compare-FolderCopy.ps1" $a $b | Should -BeNullOrEmpty
        (& "$scripts/Compare-FolderCopy.ps1" $a $b -Hash).Problem | Should -Be 'Different content'
    }
}

Describe 'Every script' {
    It 'only asks for read permissions' {
        Select-String -Path "$scripts/*.ps1" -Pattern 'ReadWrite|FullControl' | Should -BeNullOrEmpty
    }
    It 'has help with an example' {
        foreach ($f in Get-ChildItem $scripts -Filter *.ps1) { (Get-Help $f.FullName).examples | Should -Not -BeNullOrEmpty }
    }
}
