function Remove-GpeRegistrySetting {
	<#
	.SYNOPSIS
		Removes a registry value from Group Policy objects.

	.DESCRIPTION
		Deletes a policy registry value from each supplied Group Policy object and saves the affected user or machine side of the policy.

	.PARAMETER GpObject
		Group Policy objects from which to remove the registry value.

	.PARAMETER Hive
		Registry hive containing the value.

	.PARAMETER Path
		Registry key path containing the value.

	.PARAMETER Name
		Name of the registry value to remove.

	.EXAMPLE
		PS C:\> Get-GpeGroupPolicy -Name 'Workstations' | Remove-GpeRegistrySetting -Hive LocalMachine -Path 'Software\Contoso' -Name 'Enabled'

		Removes the Enabled value from the specified machine registry path in the Workstations Group Policy object.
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
		$Name
	)
	begin {
		$dc = [System.DirectoryServices.ActiveDirectory.Domain]::GetCurrentDomain().PdcRoleOwner
		if (-not $dc) {
			$ctx = [System.DirectoryServices.ActiveDirectory.DirectoryContext]::new([System.DirectoryServices.ActiveDirectory.DirectoryContextType]::DirectoryServer, $env:COMPUTERNAME)
			$dc = [System.DirectoryServices.ActiveDirectory.DomainController]::GetDomainController($ctx)
		}
	}
	process {
		foreach ($object in $GpObject) {
            $gpo = [Microsoft.GroupPolicy.GroupPolicyObject]::new()
            $gpo.OpenDSGpo($dc, $object.ID, $false, $true)
			$gpo.DeleteValue(
				$Hive,
				$Path,
				$Name
			)
			$gpo.Save(
				($Hive -ne 'CurrentUser'), # Whether to save to user or machine side of the GPO
				$false, # This is an ADD Operation
				$script:gpExtensionMapping.Values.Where{$_.Name -eq 'Registry'}.Guid, # What kind of setting we applied
				$script:_ModuleGUID # The ID of the editor doing the editing
			)
		}
	}
}