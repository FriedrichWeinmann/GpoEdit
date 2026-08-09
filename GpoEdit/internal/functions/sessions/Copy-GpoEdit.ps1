function Copy-GpoEdit {
	<#
	.SYNOPSIS
		Deploys GpoEdit into a remote session.

	.DESCRIPTION
		Creates a temporary module directory in a remote session, copies and imports the current GpoEdit module there, marks it as session-deployed, and registers trusted local providers remotely.

	.PARAMETER ToSession
		PowerShell session into which GpoEdit is deployed.

	.EXAMPLE
		PS C:\> Copy-GpoEdit -ToSession $session

		Copies the current GpoEdit module into the remote session and imports it for subsequent operations.
	#>
	[CmdletBinding()]
	param (
		[System.Management.Automation.Runspaces.PSSession]
		$ToSession
	)
	process {
		$copyTarget = Invoke-Command -Session $ToSession -ScriptBlock {
			Get-ChildItem -Path ([System.IO.Path]::GetTempPath()) -Filter 'GpoEdit-*' -Directory | Where-Object LastWriteTime -lt (Get-Date).AddDays(-1) | Remove-Item -Force -Recurse -ErrorAction SilentlyContinue
			$_GPOEDIT_TempPath = Join-Path -Path ([System.IO.Path]::GetTempPath()) -ChildPath "GpoEdit-$(Get-Random)"
			try {
				[PSCustomObject]@{
					Path    = (New-Item -Path $_GPOEDIT_TempPath -ItemType Directory).FullName
					Success = $true
					Error   = $null
				}
			}
			catch {
				[PSCustomObject]@{
					Path    = ''
					Success = $false
					Error   = $_
				}
			}
		}

		if (-not $copyTarget.Success) {
			Write-Error $copyTarget.Error
			return
		}

		try { Copy-Item -Path "$script:ModuleRoot\*" -Destination $copyTarget.Path -Recurse -ToSession $ToSession -ErrorAction Stop }
		catch {
			Write-Error $_
			return
		}

		$result = Invoke-Command -Session $ToSession -ScriptBlock {
			Remove-Module GpoEdit -Force -ErrorAction SilentlyContinue
			try {
				Import-Module "$($args[0].Path)\GpoEdit.psd1" -Force -ErrorAction Stop
				[PSCustomObject]@{
					Success = $true
					Error   = $null
				}
			}
			catch {
				[PSCustomObject]@{
					Success = $false
					Error   = $_
				}
			}
		} -ArgumentList @{ Path = $copyTarget.Path }

		if (-not $result.Success) {
			Write-Error $result.Error
			return
		}

		Invoke-Command -Session $ToSession -ScriptBlock {
			& (Get-Module GpoEdit) { $script:_IsInGpeSession = $true }
			$args[0].Providers | ForEach-Object {
				Register-GpeProvider -Name $_.Name -Get ([scriptblock]::Create($_.Get)) -Set ([scriptblock]::Create($_.Set)) -Remove ([scriptblock]::Create($_.Remove)) -Parameters $_.Parameters -Description $_.Description -ExtensionID $_.ExtensionID
			}
		} -ArgumentList @{ Providers = Get-GpeProvider -Safe }
	}
}