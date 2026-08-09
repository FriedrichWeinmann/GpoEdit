function Remove-GpeSession {
	<#
	.SYNOPSIS
		Removes GpoEdit from remote sessions.

	.DESCRIPTION
		Unloads GpoEdit in the supplied remote sessions and removes module files deployed by New-GpeSession. Unless ModuleOnly is specified, the PowerShell sessions are then closed.

	.PARAMETER Session
		Remote sessions from which to remove GpoEdit.

	.PARAMETER ModuleOnly
		Removes only the deployed module and leaves the remote sessions open.

	.PARAMETER ThrottleLimit
		Intended maximum concurrency for remote cleanup operations. The current implementation declares but does not apply this value.

	.EXAMPLE
		PS C:\> Remove-GpeSession -Session $sessions

		Unloads the deployed GpoEdit module, removes its temporary files, and closes the supplied sessions.
	#>
	[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSUseShouldProcessForStateChangingFunctions", "")]
	[CmdletBinding()]
	param (
		[Parameter(Mandatory = $true)]
		[System.Management.Automation.Runspaces.PSSession[]]
		$Session,

		[switch]
		$ModuleOnly,

		[ValidateRange(1, 50000)]
		[int]
		$ThrottleLimit = 5
	)
	process {
		Invoke-Command -Session $Session -ScriptBlock {
			if (-not (Get-Module GpoEdit)) { return }

			$_GpeRemovalData = & (Get-Module GpoEdit) {
				@{
					IsGpeSession = $script:_IsInGpeSession
					Path = $script:ModuleRoot
				}
			}

			Remove-Module -Name GpoEdit -Force
			if ($_GpeRemovalData.IsGpeSession) {
				Remove-Item -Path $_GpeRemovalData.Path -Recurse -Force
			}
		} -ThrottleLimit $ThrottleLimit

		if ($ModuleOnly) { return }

		$Session | Remove-PSSession
	}
}