function Get-GpeSetting {
	<#
	.SYNOPSIS
		Retrieves settings from Group Policy objects.

	.DESCRIPTION
		Retrieves settings from Group Policy objects.
		The operation can run in remote GpoEdit sessions.

	.PARAMETER Provider
		Names of the registered GPO Settings Plugin / Extension to work with.
		By default, all providers are queried.

	.PARAMETER GpName
		Name or pattern of the Group Policy objects to query.

	.PARAMETER GpObject
		Group Policy objects to query, such as objects returned by Get-GpeGroupPolicy.

	.PARAMETER Session
		Remote GpoEdit sessions in which to run the query.
		Establish a GpoEdit session using New-GpeSession.

	.EXAMPLE
		PS C:\> Get-GpeGroupPolicy -Name 'Workstations' | Get-GpeSetting -Provider Registry

		Gets registry settings from the Workstations Group Policy object.
	#>
	[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseUsingScopeModifierInNewRunspaces', '')]
	[CmdletBinding()]
	param (
		[string[]]
		$Provider,

		[string]
		$GpName,

		[Parameter(ValueFromPipeline = $true)]
		$GpObject,

		[System.Management.Automation.Runspaces.PSSession[]]
		$Session
	)
	
	begin {
		if ($Session) { return }
		$providers = Get-GpeProvider | Where-Object {
			-not $Provider -or
			$_.Name -in $Provider
		}
		$allProviders = Get-GpeProvider
	}
	process {
		if ($Session) {
			$param = @{}
			foreach ($key in $PSBoundParameters.Keys) {
				if ($key -eq 'Session') { continue }
				$param[$key] = $PSBoundParameters[$key]
			}
			Invoke-Command -Session $Session -ScriptBlock {
				param ($__Param)

				Get-GpeSetting @__Param
			} -ArgumentList $param
			return
		}
		
		$byName = @()
		$byObject = $GpObject
		if ($GpName) { $byName = Get-GpeGroupPolicy -Name $GpName }

		$allGpo = @($byName) + @($byObject)

		foreach ($gpo in $allGpo) {
			foreach ($providerObject in $providers) {
				& $providerObject.Get $gpo
			}
			if ($Provider) { continue }

			foreach ($extension in $gpo.MachineExtensions, $gpo.UserExtensions | Write-Output) {
				if (-not $extension) { continue }
				if ($extension.Guid -in $allProviders.ExtensionID) { continue }
				if ($extension.Name -eq 'Core GPO Engine') { continue }

				New-GpeEntry -GpObject $gpo -Provider $extension.Name -Type 'NotImplemented' -Identity 'This GPO Extension has no matching Provider implemented' -Value { 'Unknown settings' } -Data @{}
			}
		}
	}
}
