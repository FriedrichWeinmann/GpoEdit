# GpoEdit

> This Module is part of the [Active Directory Management Framework](https://admf.one) Project.

This module is an extensible tool to read and write the settings in Active Directory Group Policy objects.

Highlights:

+ Read & Write Settings in GPOs
+ Supports Credentials & Remoting
+ Copy settings across GPOs & Domains
+ Compare settings between two domains
+ Find all GPOs that define a specific setting

## Installation

To install the module, run:

```powershell
Install-Module -Name 'GpoEdit' -Scope CurrentUser
```

Alternatively, if you have any trouble getting modules installed, this might work instead:

```powershell
Invoke-WebRequest 'https://raw.githubusercontent.com/PowershellFrameworkCollective/PSFramework.NuGet/refs/heads/master/bootstrap.ps1' -UseBasicParsing | Invoke-Expression
Install-PSFModule -Name 'GpoEdit'
```

## Profit

> Get all Settings from a GPO

```powershell
Get-GpeSetting -GpName "Tier 0 Hardening"
```

> Get all Settings from all GPOs

```powershell
Get-GpeGroupPolicy | Get-GpeSetting
```

> Change A Setting in a Remote Forest

```powershell
$session = New-GpeSession -ComputerName dc1.contoso.com -Credential $cred
Set-GpeSetting -Provider Security -GpName 'Server Baseline' -Type 'System Log' -Name MaximumLogSize -Value 40960 -Session $session
Remove-GpeSession -Session $session
```

> Compare Settings between Group Policies

```powershell
$session1 = New-GpeSession -ComputerName dc1.contoso.com -Credential $cred
$session2 = New-GpeSession -ComputerName dc1.fabrikam.org -Credential $cred2
Compare-GpeSetting -SessionA $session1 -PolicyNameA 'T0 Security Baselines' -SessionB $session2 -PolicyNameB 'T0 Security Baselines'
Remove-GpeSession -Session $session1, $session2
```

## Supported Scope

This module is still under development, not everything that can be deployed in default GPOs can currently be modified.

Supported Extensions / Plugins:

+ Registry (All the things covered in ADMX Files)
+ Security (User Rights Assignments, Audit Setting, etc.)
+ Preferences (Group Policy Preferences)
