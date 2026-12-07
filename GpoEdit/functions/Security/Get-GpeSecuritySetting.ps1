function Get-GpeSecuritySetting {
	<#
	.SYNOPSIS
		Gets security settings from Group Policy objects.

	.DESCRIPTION
		Reads each Group Policy object's security template and returns its configured security settings as GpoEdit entries. Privilege rights are returned as collections of account identifiers.

	.PARAMETER GpObject
		Group Policy objects whose security settings are read.

	.EXAMPLE
		PS C:\> Get-GpeGroupPolicy -Name 'Domain Security' | Get-GpeSecuritySetting

		Reads the security template settings from the Domain Security Group Policy object.
	#>
	[CmdletBinding()]
	param (
		[Parameter(ValueFromPipeline = $true)]
		$GpObject
	)
	begin {
		$encoding = [System.Text.Encoding]::GetEncoding("UTF-16LE")
	}
	process {
		foreach ($object in $GpObject) {
			if (-not $object.Path) {
				Write-Error "No path found on input object: $object" -TargetObject $object
				continue
			}
			if (-not (Test-Path -Path $object.Path)) {
				Write-Error "Path not found on GPO: $object - $($object.Path)" -TargetObject $object
				continue
			}

			$secPolPath = Join-Path -Path $object.Path -ChildPath 'Machine\Microsoft\Windows NT\SecEdit\GptTmpl.inf'
			if (-not (Test-Path -Path $secPolPath)) {
				Write-Verbose "No Security Settings found on $object"
				continue
			}

			$settings = Read-IniFile -Path $secPolPath -Encoding $encoding -AllowEmpty -HeaderOverride $script:_SecurityIniReadOverrides
			foreach ($node in $settings.Keys) {
				if ($node -in 'Unicode', 'Version') { continue }

				
				foreach ($entry in $settings.$node.Keys) {
					switch ($node) {
						'Privilege Rights' {
							$value = $settings.$node.$entry -split ',' -replace '^\s+|\s+$' -replace '^\*'
							if (-not $settings.$node.$entry) { $value = @() }
						}
						default { $value = $settings.$node.$entry }
					}
					New-GpeEntry -GpObject $object -Provider Security -Type $node -Identity $entry -Value { $this.Data.Value } -Data @{
						Type  = $node
						Name  = $entry
						Value = $value
					}
				}
			}
		}
	}
}