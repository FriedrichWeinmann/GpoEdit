function Write-IniFile {
	<#
	.SYNOPSIS
		Writes structured data to an INI file.

	.DESCRIPTION
		Formats nested section data according to ordering and spacing configuration, then writes the resulting INI text with the requested encoding.

	.PARAMETER Data
		Section data to write. Each section contains name-value entries and may include default formatting data.

	.PARAMETER Path
		Path of the INI file to create or replace.

	.PARAMETER Encoding
		Text encoding used to write the file. The platform default is used when omitted, unless a byte order mark identifies the encoding.
		On PowerShell 7, instead of the platform default, it defaults to UTF8.

	.PARAMETER Config
		Formatting configuration that controls section order, alphabetical sorting, spacing, and extra line breaks.

	.PARAMETER HeaderOverride
		Allows providing custom data conversion logic for specific headers in the ini file.
		This allows custom-converting entries, and thus being more user friendly about the values we can accept.

		Each scriptblock receives three arguments:
		+ The name of the entry
		+ The value of the entry
		+ The default joining string between key and value - " = " or "=". Whether to use it is up to the implementer.

		If it fails, you should throw a terminating error, so that the command knows and reports it failed (for that setting).
		If it succeedes, you should return the entire line that makes up the entry within the Ini file.

	.EXAMPLE
		PS C:\> Write-IniFile -Data $data -Path '.\GptTmpl.inf' -Encoding ([System.Text.Encoding]::Unicode) -Config $config

		Formats the supplied sections using the configuration and writes a UTF-16 security template.
	#>
	[CmdletBinding()]
	param (
		[Parameter(Mandatory = $true)]
		$Data,

		[Parameter(Mandatory = $true)]
		[string]
		$Path,

		[System.Text.Encoding]
		$Encoding,

		[hashtable]
		$Config,

		[hashtable]
		$HeaderOverride
	)
	begin {
		function Write-IniSection {
			[CmdletBinding()]
			param (
				[System.Collections.Generic.List[string]]
				$Lines,

				[Parameter(Mandatory = $true)]
				[string]
				$Name,

				[AllowNull()]
				$Defaults,
				
				[Parameter(Mandatory = $true)]
				[AllowNull()]
				$Data,
				
				[AllowNull()]
				$Override,

				[AllowNull()]
				$HeaderOverride
			)

			$Lines.Add("[$Name]")

			$spaceAfter = $false
			if ($null -ne $Defaults.SpaceAfter) { $spaceAfter = $Defaults.SpaceAfter -as [bool] }
			if ($null -ne $Override.SpaceAfter) { $spaceAfter = $Override.SpaceAfter -as [bool] }
			$space = $true
			if ($null -ne $Defaults.Space) { $space = $Defaults.Space -as [bool] }
			if ($null -ne $Override.Space) { $space = $Override.Space -as [bool] }
			$alphabetical = $false
			if ($null -ne $Defaults.Alphabetical) { $alphabetical = $Defaults.Alphabetical -as [bool] }
			if ($null -ne $Override.Alphabetical) { $alphabetical = $Override.Alphabetical -as [bool] }
			$extraLinebreak = $false
			if ($null -ne $Defaults.ExtraLinebreak) { $extraLinebreak = $Defaults.ExtraLinebreak -as [bool] }
			if ($null -ne $Override.ExtraLinebreak) { $extraLinebreak = $Override.ExtraLinebreak -as [bool] }

			if (-not $Data -or $Data.Count -lt 1) {
				if ($spaceAfter) { $Lines.Add("") }
				return
			}

			$entries = $Data.Keys
			if ($alphabetical) { $entries = $entries | Sort-Object }
			$joiner = ' = '
			if ($space) { $joiner = '=' }

			foreach ($entry in $entries) {
				if ($HeaderOverride.$Name) {
					try { $line = & $HeaderOverride.$Name $entry $Data.$entry, $joiner }
					catch {
						Write-Error "Error writing $Name > $($entry): Failed to calculate value - $_"
						continue
					}
					$Lines.Add($Line)
				}
				else {
					$Lines.Add(('{0}{1}{2}' -f $entry, $joiner, $Data.$entry))
				}
				if ($extraLinebreak) { $Lines.Add("") }
			}

			if ($spaceAfter -and -not $extraLinebreak) { $Lines.Add("") }
		}
	}
	process {
		$lines = [System.Collections.Generic.List[string]]::new()
		$file = [System.IO.FileInfo]$Path

		foreach ($entry in $Config.Order.First) {
			Write-IniSection -Lines $lines -Name $entry -Defaults $Data.Default -Data $Data.$entry -Override $Config.Types.$entry -HeaderOverride $HeaderOverride
		}

		$sectionNames = $Data.Keys | Where-Object {
			(
				-not $Config.Order.First -or
				$Config.Order.First -notcontains $_
			) -and
			(
				-not $Config.Order.Last -or
				$Config.Order.Last -notcontains $_
			)
		}
		if ($Config.Order.Alphabetical) { $sectionNames = $sectionNames | Sort-Object }
		foreach ($sectionName in $sectionNames) {
			Write-IniSection -Lines $lines -Name $sectionName -Defaults $Data.Default -Data $Data.$sectionName -Override $Config.Types.$sectionName -HeaderOverride $HeaderOverride
		}

		foreach ($entry in $Config.Order.Last) {
			Write-IniSection -Lines $lines -Name $entry -Defaults $Data.Default -Data $Data.$entry -Override $Config.Types.$entry -HeaderOverride $HeaderOverride
		}

		$text = $lines -join "`n"
		if ($Encoding) { [System.IO.File]::WriteAllText($file.FullName, $text, $Encoding) }
		else { [System.IO.File]::WriteAllText($file.FullName, $text) }
	}
}