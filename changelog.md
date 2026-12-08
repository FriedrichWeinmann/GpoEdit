# Changelog

## 1.1.13 (2026-12-08)

+ Fix: Get-GpeSetting - fails on Windows PowerShell

## 1.1.12 (2026-12-07)

+ New: Provider "Preferences" - read and write Group Policy Preferences items (Services, Scheduled Tasks, Start Menu, ...)
+ New: Compare-GpeSetting - Compare the settings between two Group Policies
+ New: Comparison Policies - allows tuning just how specific GPO setting types are compared with each other.
+ New: Get-GpePreferenceSetting - reads Group Policy Preferences items from GPOs
+ New: Set-GpePreferenceSetting - creates or replaces Group Policy Preferences items in GPOs
+ New: Remove-GpePreferenceSetting - removes Group Policy Preferences items from GPOs
+ New: Get-GpeWmiFilter - list WMI Filters
+ New: Set-GpeGroupPolicy - change GPO metadata.
+ Upd: Get-GpeGroupPolicy - GPOs now include the name of the domain they come from
+ Upd: Get-GpeGroupPolicy - Added support for remoting, for similar behavior across commands
+ Upd: Settings Results - Added direct columns Domain and PolicyName
+ Upd: Settings Results - Added "NotImplemented" type result for each extension that is configured on a GPO that has no matching provider implementation

## 1.0.0 (2026-08-09)

+ New: Initial Release
