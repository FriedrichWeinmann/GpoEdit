function Remove-GpeSecuritySetting {
	[CmdletBinding()]
	param (
		[Parameter(ValueFromPipeline = $true)]
		$GpObject,

		[Parameter(Mandatory = $true)]
		[string]
		$Type,
		
		[Parameter(Mandatory = $true)]
		[string]
		$Name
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
				return
			}

			if (-not (Test-Path -Path $secPolPath)) {
				return
			}
			$data = Read-IniFile -Path $secPolPath -Encoding $encoding -AllowEmpty
			
			if (-not $data[$Type]) { return }
			if (-not $data[$Type].Keys -contains $Name) { return }

			$data[$Type].Remove($Name)
			if ($data[$Type].Count -lt 1) {
				$data.Remove($Type)
			}

			Write-IniFile -Data $data -Path $secPolPath -Encoding $encoding -Config $script:_SecurityConfig
		}
	}
}