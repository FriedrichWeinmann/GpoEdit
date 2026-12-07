function Get-GpePreferenceSetting {
	<#
	.SYNOPSIS
		Gets Group Policy Preferences settings from Group Policy objects.

	.DESCRIPTION
		Reads the Group Policy Preferences XML files (such as Services, ScheduledTasks or StartMenuTaskbar) from both the computer and the user side of each supplied Group Policy object.
		Returns one GpoEdit entry per preference item.

		The value of each entry is either a hashtable of the attributes of its Properties element, or - if the item contains nested elements - the raw XML of the item content.
		Item-level targeting is returned as the raw XML of the Filters element.

	.PARAMETER GpObject
		Group Policy objects whose preferences are read.

	.EXAMPLE
		PS C:\> Get-GpeGroupPolicy -Name 'Workstations' | Get-GpePreferenceSetting

		Reads all preference items from the Workstations Group Policy object.
	#>
	[CmdletBinding()]
	param (
		[Parameter(ValueFromPipeline = $true)]
		$GpObject
	)

	begin {
		$identityAttributes = 'clsid', 'name', 'uid', 'changed', 'desc'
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

			foreach ($scope in 'Machine', 'User') {
				foreach ($config in $script:_PreferenceConfig.Values) {
					$filePath = Join-Path -Path $object.Path -ChildPath "$scope\Preferences\$($config.Path)"
					try { $document = Read-PreferenceFile -Path $filePath }
					catch {
						Write-Error "Failed to read $filePath on $object : $_" -TargetObject $object
						continue
					}
					if (-not $document) { continue }

					foreach ($item in $document.DocumentElement.ChildNodes) {
						if ($item.NodeType -ne 'Element') { continue }

						$options = @{}
						foreach ($attribute in $item.Attributes) {
							if ($attribute.Name -in $identityAttributes) { continue }
							$options[$attribute.Name] = $attribute.Value
						}

						$filters = $null
						$content = foreach ($child in $item.ChildNodes) {
							if ($child.NodeType -ne 'Element') { continue }
							if ($child.LocalName -eq 'Filters') {
								$filters = $child.OuterXml
								continue
							}
							$child
						}

						$value = $null
						$simple = @($content).Count -eq 1 -and $content.LocalName -eq 'Properties' -and -not $content.HasChildNodes
						if ($simple) {
							$value = @{}
							foreach ($attribute in $content.Attributes) { $value[$attribute.Name] = $attribute.Value }
						}
						elseif ($content) {
							$value = ($content | ForEach-Object OuterXml) -join ''
						}

						New-GpeEntry -GpObject $object -Provider Preferences -Type $config.Name -Identity ('{0}:{1}>{2}' -f $scope, $config.Name, $item.GetAttribute('name')) -Value { $this.Data.Value } -Data @{
							Scope       = $scope
							Type        = $config.Name
							ItemType    = $item.LocalName
							Name        = $item.GetAttribute('name')
							Uid         = $item.GetAttribute('uid')
							Clsid       = $item.GetAttribute('clsid')
							Changed     = $item.GetAttribute('changed')
							Description = $item.GetAttribute('desc')
							Options     = $options
							Value       = $value
							Filters     = $filters
							Path        = $filePath
						}
					}
				}
			}
		}
	}
}
