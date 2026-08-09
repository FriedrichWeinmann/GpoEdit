function Remove-GpeSession {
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
		}

		if ($ModuleOnly) { return }

		$Session | Remove-PSSession
	}
}