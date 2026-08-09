function New-GpeSession {
	[CmdletBinding()]
	param (
		[string[]]
		$ComputerName,

		[PSCredential]
		$Credential,

		[System.Management.Automation.Remoting.PSSessionOption]
		$Options,

		[System.Management.Automation.Runspaces.PSSession[]]
		$Session
	)
	process {
		if (-not $ComputerName -and -not $Session) { throw "Must specify either -ComputerName or -Session" }

		$newSessions = @()
		if ($ComputerName) {
			$param = @{}
			if ($Options) { $param.SessionOption = $Options }
			if ($Credential) { $param.Credential = $Credential }
			$newSessions = New-PSSession -ComputerName $ComputerName @param -ErrorAction $ErrorActionPreference
		}

		$allSessions = @($newSessions) + @($Session) | Where-Object { $_ }
		
		# Case: Error during connection or no parameter specified
		if (-not $allSessions) { return }

		foreach ($psSession in $allSessions) {
			try { Copy-GpoEdit -ToSession $psSession -ErrorAction Stop }
			catch {
				Write-Error $_
				continue
			}
			$psSession
		}
	}
}