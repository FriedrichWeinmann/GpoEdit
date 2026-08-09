function Set-GpeSetting {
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
		
		[Parameter(Mandatory = $true)]
		[AllowNull()]
		$Value,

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

				Set-GpeSetting @__Param
			} -ArgumentList $param
			return
		}

		$byName = @()
		$byObject = $GpObject
		if ($GpName) { $byName = Get-GpeGroupPolicy -Name $GpName }

		$allGpo = @($byName) + @($byObject)
		
		foreach ($gpo in $allGpo) {
			try { & $providerObject.Set $gpo $parameters }
			catch { Write-Error $_ }
		}
	}
}
