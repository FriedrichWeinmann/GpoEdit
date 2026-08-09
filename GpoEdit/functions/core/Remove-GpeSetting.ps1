function Remove-GpeSetting {
	<#
	.SYNOPSIS
		Removes a setting from a Group Policy Object.

	.DESCRIPTION
		Removes a setting from a Group Policy Object.
		The operation can run in remote GpoEdit sessions.

	.PARAMETER Provider
		Names of the registered GPO Settings Plugin / Extension to work with.
		The provider defines any additional dynamic parameters.
		Use Get-GpeProvider to list available Providers.

	.PARAMETER GpName
		Name or pattern of the Group Policy objects from which to remove the setting.

	.PARAMETER GpObject
		Group Policy objects from which to remove the setting, such as objects returned by Get-GpeGroupPolicy.

	.PARAMETER Session
		Remote GpoEdit sessions in which to run the removal operation.
		Establish a GpoEdit session using New-GpeSession.

	.EXAMPLE
		PS C:\> Get-GpeGroupPolicy -Name 'Workstations' | Remove-GpeSetting -Provider Registry -Hive LocalMachine -Path SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging -Name EnableScriptBlockInvocationLogging

		Removes the specified registry value from the Workstations Group Policy object.
	#>
	[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSUseShouldProcessForStateChangingFunctions", "")]
	[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSUseUsingScopeModifierInNewRunspaces", "")]
	[CmdletBinding()]
	param (
		[Parameter(Mandatory = $true)]
		[ValidateScript({
				if ($script:gpoContentProvider[$_]) { return $true }

				Write-Warning "GPO Content Provider not found: $_"
				throw "GPO Content Provider not found: $_"
			})]
		[string]
		$Provider,

		[string]
		$GpName,

		[Parameter(ValueFromPipeline = $true)]
		$GpObject,

		[System.Management.Automation.Runspaces.PSSession[]]
		$Session
	)
	
	dynamicparam {
		if ($Provider -and $script:gpoContentProvider[$Provider].Parameters) {
			$results = [System.Management.Automation.RuntimeDefinedParameterDictionary]::new()

			foreach ($pair in $script:gpoContentProvider[$Provider].Parameters.GetEnumerator()) {
				$attribute = [System.Management.Automation.ParameterAttribute]::new()
				$attribute.ParameterSetName = '__AllParameterSets'
				$attribute.Mandatory = $pair.Value
				$attributes = [System.Collections.ObjectModel.Collection[System.Attribute]]::new()
				$attributes.Add($attribute)
				$parameter = [System.Management.Automation.RuntimeDefinedParameter]::new($pair.Key, [object], $attributes)
				$results.Add($pair.Key, $parameter)
			}

			$results
		}
	}
	begin {
		if ($Session) { return }

		$providerObject = $script:gpoContentProvider[$Provider]
		
		$parameters = @{ Value = $Value }

		foreach ($parameter in $providerObject.Parameters.Keys) {
			if ($PSBoundParameters.Keys -notcontains $parameter) { continue }
			$parameters[$parameter] = $PSBoundParameters[$parameter]
		}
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

				Remove-GpeSetting @__Param
			} -ArgumentList $param
			return
		}

		$byName = @()
		$byObject = $GpObject
		if ($GpName) { $byName = Get-GpeGroupPolicy -Name $GpName }

		$allGpo = @($byName) + @($byObject)
		
		foreach ($gpo in $allGpo) {
			try { & $providerObject.Remove $gpo $parameters }
			catch { Write-Error $_ }
		}
	}
}