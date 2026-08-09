function Write-IniFile {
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
		$Config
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
				$Override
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
				$Lines.Add(('{0}{1}{2}{3}' -f $indent, $entry, $joiner, $Data.$entry))
				if ($extraLinebreak) { $Lines.Add("") }
			}

			if ($spaceAfter -and -not $extraLinebreak) { $Lines.Add("") }
		}
	}
	process {
		$lines = [System.Collections.Generic.List[string]]::new()
		$file = [System.IO.FileInfo]$Path

		foreach ($entry in $Config.Order.First) {
			Write-IniSection -Lines $lines -Name $entry -Defaults $Data.Default -Data $Data.$entry -Override $Config.Types.$entry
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
			Write-IniSection -Lines $lines -Name $sectionName -Defaults $Data.Default -Data $Data.$sectionName -Override $Config.Types.$sectionName
		}

		foreach ($entry in $Config.Order.Last) {
			Write-IniSection -Lines $lines -Name $entry -Defaults $Data.Default -Data $Data.$entry -Override $Config.Types.$entry
		}

		$text = $lines -join "`n"
		if ($Encoding) { [System.IO.File]::WriteAllText($file.FullName, $text, $Encoding) }
		else { [System.IO.File]::WriteAllText($file.FullName, $text) }
	}
}