function Read-IniFile {
	[OutputType([hashtable])]
	[CmdletBinding()]
	param (
		[Parameter(Mandatory = $true)]
		[ValidateScript({
			if (Test-Path -Path $_ -PathType Leaf) { return $true }

			Write-Warning "Path not found or not a file: $_"
			throw "Path not found or not a file: $_"
		})]
		[string]
		$Path,

		[System.Text.Encoding]
		$Encoding,

		[switch]
		$AllowEmpty
	)
	process {
		$file = Get-Item -LiteralPath $Path -ErrorAction Stop
		if ($Encoding) { $lines = [System.IO.File]::ReadAllLines($file.FullName, $Encoding) }
		else { $lines = [System.IO.File]::ReadAllLines($file.FullName) }

		$result = [ordered]@{}
		$currentHeader = ''

		foreach ($line in $lines) {
			if (-not $line) { continue }
			if ($line.Trim() -like ';*') { continue }

			if ($line.Trim() -match '^\[(.+)\]$') {
				$currentHeader = $Matches.1
				if (-not $result[$currentHeader]) { $result[$currentHeader] = [ordered]@{ } }
				continue
			}

			if (-not $currentHeader) {
				Write-Error "Invalid line: Content before declaring an ini header: $line"
				continue
			}

			if ($line -notmatch "=") {
				Write-Error "Invalid line: Not a name/value pair: $line"
				continue
			}

			$name, $value = $line -split "=",2
			if (-not $name.Trim() -or (-not $value.Trim() -and -not $AllowEmpty)) {
				Write-Error "Invalid line: Not a name/value pair: $line"
				continue
			}

			$result[$currentHeader][$name.Trim()] = $value.Trim()
		}

		$result
	}
}