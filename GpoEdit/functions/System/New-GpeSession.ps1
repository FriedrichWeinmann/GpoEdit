function New-GpeSession {
	<#
	.SYNOPSIS
		Prepares remote sessions for GpoEdit operations.

	.DESCRIPTION
		Creates sessions for specified computers or accepts existing sessions, copies the current GpoEdit module into each session, imports it there, and returns the prepared sessions.
		The Module is copied into a temporary path and not fully installed on the module, avoiding to persistently modify the target system.

		Will also delete any previous temporary modules older than a day.
		Use Remove-GpeSession to clean up directly, rather than leaving the module on disk until this cleanup.

	.PARAMETER ComputerName
		Names of computers for which new PowerShell sessions are created.

	.PARAMETER Credential
		Credential used when creating sessions for the specified computers.

	.PARAMETER Options
		PowerShell session options used when creating sessions.

	.PARAMETER Session
		Existing PowerShell sessions to prepare for GpoEdit operations.

	.EXAMPLE
		PS C:\> $sessions = New-GpeSession -ComputerName 'dc01.contoso.com'

		Creates a session to dc01.contoso.com, deploys GpoEdit into it, and returns the prepared session.
	#>
	[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSUseShouldProcessForStateChangingFunctions", "")]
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