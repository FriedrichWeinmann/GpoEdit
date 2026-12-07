function Remove-GpePreferenceSetting {
	<#
	.SYNOPSIS
		Removes a Group Policy Preferences item from Group Policy objects.

	.DESCRIPTION
		Removes a Group Policy Preferences item (such as a service, scheduled task or start menu setting) from each supplied Group Policy object.
		Then increments the GPO version.
		If no items of that preference type remain, the settings file is deleted and the matching Client-Side Extension is unregistered from the GPO.

		Items are identified by their uid if specified, otherwise by their name (and item type, if specified).

	.PARAMETER GpObject
		Group Policy objects from which to remove the preference item.

	.PARAMETER Scope
		The side of the GPO the item is defined in: Machine or User.

	.PARAMETER Type
		The Group Policy Preferences type, such as Services, ScheduledTasks or StartMenuTaskbar.

	.PARAMETER Name
		Name of the preference item to remove.

	.PARAMETER ItemType
		The element name of the preference item, such as NTService, TaskV2 or ImmediateTaskV2.
		Only items of this kind are removed, if specified.

	.PARAMETER Uid
		The unique ID of the preference item to remove.
		If specified, the item is identified by it, rather than by name.

	.EXAMPLE
		PS C:\> Get-GpeGroupPolicy -Name 'Workstations' | Remove-GpePreferenceSetting -Scope Machine -Type Services -Name Spooler

		Removes the preference item configuring the print spooler service from the Workstations Group Policy object.
	#>
	[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSUseShouldProcessForStateChangingFunctions", "")]
	[CmdletBinding()]
	param (
		[Parameter(ValueFromPipeline = $true)]
		$GpObject,

		[Parameter(Mandatory = $true)]
		[ValidateSet('Machine', 'User')]
		[string]
		$Scope,

		[Parameter(Mandatory = $true)]
		[string]
		$Type,

		[Parameter(Mandatory = $true)]
		[string]
		$Name,

		[string]
		$ItemType,

		[string]
		$Uid
	)
	begin {
		$typeInfo = Resolve-PreferenceType -Scope $Scope -Type $Type
		$config = $typeInfo.Config

		$dc = [System.DirectoryServices.ActiveDirectory.Domain]::GetCurrentDomain().PdcRoleOwner
		if (-not $dc) {
			$ctx = [System.DirectoryServices.ActiveDirectory.DirectoryContext]::new([System.DirectoryServices.ActiveDirectory.DirectoryContextType]::DirectoryServer, $env:COMPUTERNAME)
			$dc = [System.DirectoryServices.ActiveDirectory.DomainController]::GetDomainController($ctx)
		}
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

			$filePath = Join-Path -Path $object.Path -ChildPath "$($typeInfo.Scope)\Preferences\$($config.Path)"
			try {
				$document = Read-PreferenceFile -Path $filePath
				if (-not $document) { continue }
				$root = $document.DocumentElement

				$found = @(
					foreach ($node in $root.ChildNodes) {
						if ($node.NodeType -ne 'Element') { continue }
						if ($Uid) {
							if ($node.GetAttribute('uid') -eq $Uid) { $node }
							continue
						}
						if ($node.GetAttribute('name') -ne $Name) { continue }
						if ($ItemType -and $node.LocalName -ne $ItemType) { continue }
						$node
					}
				)
				if ($found.Count -eq 0) { continue }
				if ($found.Count -gt 1) {
					Write-Error "Ambiguous preference item: $($found.Count) $($typeInfo.Type) items named '$Name' found in $object. Specify the Uid to select the item to remove." -TargetObject $object
					continue
				}
				$null = $root.RemoveChild($found[0])

				$remaining = @($root.ChildNodes).Where{ $_.NodeType -eq 'Element' }
				if ($remaining.Count -gt 0) { Write-PreferenceFile -Document $document -Path $filePath }
				else { Remove-Item -LiteralPath $filePath -Force }

				$gpo = [Microsoft.GroupPolicy.GroupPolicyObject]::new()
				$gpo.OpenDSGpo($dc, $object.ID, $false, $true)
				# Increments the GPO version and - if no items remain - unregisters the CSE
				$gpo.Save($typeInfo.Machine, ($remaining.Count -gt 0), $config.CSE, $script:_ModuleGUID)
				$gpo.Dispose()
			}
			catch {
				Write-Error "Failed to remove $($typeInfo.Type) preference item '$Name' from $object : $_" -TargetObject $object
			}
		}
	}
}
