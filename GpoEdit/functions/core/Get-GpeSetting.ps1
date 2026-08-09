function Get-GpeSetting {
	[CmdletBinding()]
	Param (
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
		}
	}
}
