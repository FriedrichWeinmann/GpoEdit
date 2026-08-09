function Set-GpeRegistrySetting {
	<#
	.SYNOPSIS
		Sets a registry value in Group Policy objects.

	.DESCRIPTION
		Creates or updates a policy registry value in each supplied Group Policy object and saves the affected user or machine side of the policy.

	.PARAMETER GpObject
		Group Policy objects in which to set the registry value.

	.PARAMETER Hive
		Registry hive containing the value.

	.PARAMETER Path
		Registry key path containing the value.

	.PARAMETER Name
		Name of the registry value to set.

	.PARAMETER Value
		Value to assign.

	.EXAMPLE
		PS C:\> Get-GpeGroupPolicy -Name 'Workstations' | Set-GpeRegistrySetting -Hive LocalMachine -Path SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging -Name EnableScriptBlockInvocationLogging -Value 1

		Sets the Enabled value in the specified machine registry path in the Workstations Group Policy object.
	#>
	[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSUseShouldProcessForStateChangingFunctions", "")]
	[CmdletBinding()]
	param (
		[Parameter(ValueFromPipeline = $true)]
		$GpObject,

		[Parameter(Mandatory = $true)]
		[ValidateSet('ClassesRoot', 'CurrentUser', 'LocalMachine', 'Users')]
		[string]
		$Hive,

		[Parameter(Mandatory = $true)]
		[string]
		$Path,

		[Parameter(Mandatory = $true)]
		[string]
		$Name,
		
		[Parameter(Mandatory = $true)]
		[AllowEmptyCollection()]
		[AllowEmptyString()]
		[AllowNull()]
		$Value
	)
	begin {
		$dc = [System.DirectoryServices.ActiveDirectory.Domain]::GetCurrentDomain().PdcRoleOwner
		if (-not $dc) {
			$ctx = [System.DirectoryServices.ActiveDirectory.DirectoryContext]::new([System.DirectoryServices.ActiveDirectory.DirectoryContextType]::DirectoryServer, $env:COMPUTERNAME)
			$dc = [System.DirectoryServices.ActiveDirectory.DomainController]::GetDomainController($ctx)
		}

		$setting = [Microsoft.GroupPolicy.PolicyRegistrySetting]::new()
		$setting.Hive = $Hive
		$setting.PolicyState = 'Set'
		$setting.KeyPath = $Path
		$setting.SetValue($Name, $Value)

	}
	process {
		foreach ($object in $GpObject) {
			$gpo = [Microsoft.GroupPolicy.GroupPolicyObject]::new()
			$gpo.OpenDSGpo($dc, $object.ID, $false, $true)
			$gpo.SetRegistrySetting($setting)
			# Docs: https://learn.microsoft.com/en-us/previous-versions/windows/desktop/wmi_v2/class-library/grouppolicyobject-save-method-boolean-boolean-guid-guid-microsoft-grouppolicy
			$gpo.Save(
				($Hive -ne 'CurrentUser'), # Whether to save to user or machine side of the GPO
				$true, # This is an ADD Operation
				$script:gpExtensionMapping.Values.Where{$_.Name -eq 'Registry'}.Guid, # What kind of setting we applied
				$script:_ModuleGUID # The ID of the editor doing the editing
			)
		}
	}
}