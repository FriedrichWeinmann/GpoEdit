function Set-GpeSecuritySetting {
	[CmdletBinding()]
	param (
		[Parameter(ValueFromPipeline = $true)]
		$GpObject,

		[Parameter(Mandatory = $true)]
		[string]
		$Type,
		
		[Parameter(Mandatory = $true)]
		[string]
		$Name,
		
		[Parameter(Mandatory = $true)]
		[AllowEmptyCollection()]
		[AllowEmptyString()]
		[AllowNull()]
		$Value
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

			$secPolDirectory = Join-Path -Path $object.Path -ChildPath 'Machine\Microsoft\Windows NT\SecEdit'
			$secPolPath = Join-Path -Path $secPolDirectory -ChildPath 'GptTmpl.inf'

			if (-not (Test-Path -Path $secPolDirectory)) {
				$null = New-Item -Path $secPolDirectory -ItemType Directory -Force
			}

			if (Test-Path -Path $secPolPath) {
				$data = Read-IniFile -Path $secPolPath -Encoding $encoding -AllowEmpty
			}
			else {
				$data = [ordered]@{
					Unicode = [ordered]@{
						Unicode = 'yes'
					}
					Version = [ordered]@{
						signature = '"$CHICAGO$"'
						Revision  = 1
					}
				}
			}

			if (-not $data[$Type]) { $data[$Type] = [ordered]@{ } }

			switch ($Type) {
				'Privilege Rights' {
					$values = foreach ($entry in $Value -split ",") {
						$stringValue = "$entry".Trim()
						if (-not $stringValue) { $stringValue }
						elseif ($stringValue -match '^\*') { $stringValue }
						else { "*$stringValue" }
					}
					$data[$Type][$Name] = $values -join ',' -replace ',,', ',' -replace '^,|,$'
				}
				default { $data[$Type][$Name] = $Value }
			}

			Write-IniFile -Data $data -Path $secPolPath -Encoding $encoding -Config $script:_SecurityConfig
		}
	}
}