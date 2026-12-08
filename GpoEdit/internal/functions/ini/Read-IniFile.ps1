function Read-IniFile {
	<#
	.SYNOPSIS
		Reads an INI file into ordered dictionaries.

	.DESCRIPTION
		Parses INI sections and name-value pairs into nested hashtables.
		Blank lines and semicolon comments are ignored, while malformed content is reported as errors.

	.PARAMETER Path
		Path to the INI file to read.

	.PARAMETER Encoding
		Text encoding used to read the file. The platform default is used when omitted, unless a byte order mark identifies the encoding.
		On PowerShell 7, instead of the platform default, it defaults to UTF8.

	.PARAMETER AllowEmpty
		Allows entries whose value is empty.

	.PARAMETER HeaderOverride
		Allows providing custom data parsing logic for specific headers in the ini file.
		Each key should be the name of the header it applies to,
		each value should be a scriptblock, that calculates the name/value pair from the current line.

		Each scriptblock receives two arguments:
		+ The line of text to parse.
		+ The result hashtable the key/value pair should be added to.

		If it fails, you should throw a terminating error, so that the command knows and reports it failed (for that setting).

	.EXAMPLE
		PS C:\> $settings = Read-IniFile -Path '.\GptTmpl.inf' -Encoding ([System.Text.Encoding]::Unicode) -AllowEmpty

		Reads the security template as UTF-16 text and retains entries with empty values.
	#>
	[OutputType([System.Collections.Specialized.OrderedDictionary])]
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
		$AllowEmpty,

		[hashtable]
		$HeaderOverride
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

			if ($HeaderOverride.$currentHeader) {
				try { & $HeaderOverride.$currentHeader $line $result[$currentHeader] }
				catch {
					Write-Error "Error Processing custom processor for header $($currentHeader): $_"
					continue
				}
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