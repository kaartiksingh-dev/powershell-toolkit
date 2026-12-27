# PowerShell toolkit

Small scripts for looking after Intune, Entra ID and file shares. Each one answers a single question.

**They only read.** None of them changes a device, an account or a file. The only thing they write is a CSV, and only when you ask for one.

| Script | The question it answers |
| --- | --- |
| [Get-QuietLaptop](scripts/Get-QuietLaptop.ps1) | Which Windows laptops have stopped checking in? |
| [Get-ExpiringAppSecret](scripts/Get-ExpiringAppSecret.ps1) | Which app secrets and certificates are about to expire? |
| [Get-InactiveUser](scripts/Get-InactiveUser.ps1) | Which enabled accounts is nobody using? |
| [Compare-FolderCopy](scripts/Compare-FolderCopy.ps1) | Did every file arrive after a big move? |

## Get started

You need [PowerShell 7](https://learn.microsoft.com/powershell/scripting/install/installing-powershell). The first three scripts also need parts of Microsoft Graph PowerShell:

```powershell
Install-Module Microsoft.Graph.Authentication, Microsoft.Graph.DeviceManagement, Microsoft.Graph.Applications, Microsoft.Graph.Users -Scope CurrentUser
```

Then run one:

```powershell
./scripts/Get-QuietLaptop.ps1 -Days 30
```

Add `-Path` to save the result for Excel:

```powershell
./scripts/Get-InactiveUser.ps1 -Days 120 -Path ./inactive-users.csv
```

Every script has built-in help:

```powershell
Get-Help ./scripts/Compare-FolderCopy.ps1 -Full
```

## Permissions

The first time you run a Graph script, it asks you to sign in and agree to read-only access. An admin may need to approve it.

| Script | Permission |
| --- | --- |
| Get-QuietLaptop | `DeviceManagementManagedDevices.Read.All` |
| Get-ExpiringAppSecret | `Application.Read.All` |
| Get-InactiveUser | `User.Read.All` and `AuditLog.Read.All`, plus an Entra ID P1 or P2 licence |
| Compare-FolderCopy | None |

## Tests

The tests use made-up data, so you don't need a Microsoft 365 tenant. They run on every change.

```powershell
Invoke-Pester ./tests
```

## Good to know

- Check the results before you act on them. A quiet laptop may only be in a drawer.
- The CSV files can hold names and email addresses, so keep them somewhere safe. Git ignores them here.
- I wrote these with Claude as my coding assistant.

Made by [Kaartik Singh](https://github.com/kaartiksingh-dev). Free to use under the [MIT licence](LICENSE).
