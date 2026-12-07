function Set-GpePreferenceSetting {
	<#
	.SYNOPSIS
		Sets a Group Policy Preferences item in Group Policy objects.

	.DESCRIPTION
		Creates or replaces a Group Policy Preferences item (such as a service, scheduled task or start menu setting) in each supplied Group Policy object.
		Then increments the GPO version and registers the matching Client-Side Extension on the GPO.

		Items are identified by their uid if specified, otherwise by their name (and item type, if specified).
		An existing item is replaced in full - only its uid is retained.

		Item-level targeting is not mapped explicitly: provide the legal XML of the Filters element instead.

	.PARAMETER GpObject
		Group Policy objects in which to set the preference item.

	.PARAMETER Scope
		The side of the GPO to define the item in: Machine or User.

	.PARAMETER Type
		The Group Policy Preferences type, such as Services, ScheduledTasks or StartMenuTaskbar.

	.PARAMETER Name
		Name of the preference item.

	.PARAMETER Value
		The settings of the preference item. Accepts either ...
		- a hashtable (or object), whose entries become the attributes of the Properties element.
		- an XML string (or XML node) defining the full content of the item, including the Properties element.
		  Use this for items with nested elements, such as scheduled tasks or group members.

	.PARAMETER ItemType
		The element name of the preference item, such as NTService, TaskV2 or ImmediateTaskV2.
		Only needed for preference types supporting multiple kinds of items, if the item does not already exist.

	.PARAMETER Uid
		The unique ID of the preference item.
		If specified, the item is identified by it, rather than by name.
		A new ID is generated for new items, if not specified.

	.PARAMETER Filters
		The item-level targeting, as legal XML.
		Accepts either the full Filters element or just the filter elements within it.

	.PARAMETER Description
		Description of the preference item.

	.PARAMETER Options
		Additional attributes to set on the preference item element, such as bypassErrors, userContext, removePolicy, status or disabled.
		Boolean values are converted to 1 and 0.
		Defaults to: @{}

	.EXAMPLE
		PS C:\> Get-GpeGroupPolicy -Name 'Workstations' | Set-GpePreferenceSetting -Scope Machine -Type Services -Name Spooler -Value @{ startupType = 'DISABLED'; serviceName = 'Spooler'; serviceAction = 'STOP'; timeout = 30 }

		Disables and stops the print spooler service on all computers the Workstations Group Policy object applies to.

	.EXAMPLE
		PS C:\> Set-GpePreferenceSetting -GpObject $gpo -Scope Machine -Type Services -Name Spooler -Value $properties -Filters '<FilterOs bool="AND" not="0" class="NT" version="WIN10" type="NE" edition="NE" sp="NE"/>'

		Configures the print spooler service only for computers running Windows 10.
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

		[Parameter(Mandatory = $true)]
		[AllowEmptyString()]
		[AllowNull()]
		$Value,

		[ValidatePattern('^[A-Za-z_][\w.-]*$')]
		[string]
		$ItemType,

		[string]
		$Uid,

		$Filters,

		[string]
		$Description,

		[hashtable]
		$Options = @{}
	)
	begin {
		function ConvertTo-AttributeValue {
			[OutputType([string])]
			[CmdletBinding()]
			param ($Value)

			if ($Value -is [bool]) { return ([int]$Value) -as [string] }
			if ($Value -is [System.Management.Automation.SwitchParameter]) { return ([int]$Value.IsPresent) -as [string] }
			"$Value"
		}

		$typeInfo = Resolve-PreferenceType -Scope $Scope -Type $Type
		$config = $typeInfo.Config

		#region Prepare Item Content
		$template = [System.Xml.XmlDocument]::new()
		$template.XmlResolver = $null

		if ($null -eq $Value -or '' -eq $Value) { $contentXml = '<Properties />' }
		elseif ($Value -is [System.Xml.XmlNode]) { $contentXml = $Value.OuterXml }
		elseif ($Value -is [string]) { $contentXml = $Value }
		else {
			$properties = $template.CreateElement('Properties')
			if ($Value -is [System.Collections.IDictionary]) {
				foreach ($key in $Value.Keys) { $properties.SetAttribute($key, (ConvertTo-AttributeValue $Value[$key])) }
			}
			else {
				foreach ($property in $Value.PSObject.Properties) { $properties.SetAttribute($property.Name, (ConvertTo-AttributeValue $property.Value)) }
			}
			$contentXml = $properties.OuterXml
		}

		try { $template.LoadXml("<Content>$contentXml</Content>") }
		catch { throw "Invalid XML provided as value for preference item $($Name): $_" }
		$propertiesNode = $template.DocumentElement.SelectSingleNode('Properties')
		if ($propertiesNode) { $action = $propertiesNode.GetAttribute('action') }

		$filtersXml = ''
		if ($Filters -is [System.Xml.XmlNode]) { $filtersXml = $Filters.OuterXml.Trim() }
		elseif ($Filters) { $filtersXml = "$Filters".Trim() }
		if ($filtersXml -and $filtersXml -notmatch '^<Filters[\s/>]') { $filtersXml = "<Filters>$filtersXml</Filters>" }
		if ($filtersXml) {
			try { $template.LoadXml($filtersXml) }
			catch { throw "Invalid XML provided as filters for preference item $($Name): $_" }
		}
		#endregion Prepare Item Content

		$image = switch ($action) {
			'C' { '0' }
			'R' { '1' }
			'U' { '2' }
			'D' { '3' }
			default { '0' }
		}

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
				if (-not $document) {
					$document = [System.Xml.XmlDocument]::new()
					$document.XmlResolver = $null
					$null = $document.AppendChild($document.CreateXmlDeclaration('1.0', 'utf-8', $null))
					$rootElement = $document.CreateElement($config.Root)
					$rootElement.SetAttribute('clsid', $config.Clsid)
					$null = $document.AppendChild($rootElement)
				}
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
				if ($found.Count -gt 1) {
					Write-Error "Ambiguous preference item: $($found.Count) $($typeInfo.Type) items named '$Name' found in $object. Specify the Uid to select the item to update." -TargetObject $object
					continue
				}
				$existing = $found | Select-Object -First 1

				$elementName = $ItemType
				if (-not $elementName -and $existing) { $elementName = $existing.LocalName }
				if (-not $elementName) { $elementName = $config.DefaultItem }
				if (-not $elementName) {
					Write-Error "Unable to determine item type for $($typeInfo.Type) item '$Name'. Specify the ItemType: $($config.Items.Keys -join ', ')" -TargetObject $object
					continue
				}

				$clsid = $config.Items[$elementName]
				if (-not $clsid) {
					$sibling = $root.SelectSingleNode("$elementName[@clsid]")
					if ($sibling) { $clsid = $sibling.GetAttribute('clsid') }
				}
				if (-not $clsid) { $clsid = $Options.clsid }
				if (-not $clsid) {
					Write-Error "Unknown item type for $($typeInfo.Type): $elementName. Specify a known item type ($($config.Items.Keys -join ', ')) or provide the clsid via the Options parameter." -TargetObject $object
					continue
				}

				$itemUid = $Uid
				if (-not $itemUid -and $existing) { $itemUid = $existing.GetAttribute('uid') }
				if (-not $itemUid) { $itemUid = '{{{0}}}' -f [guid]::NewGuid().ToString().ToUpper() }

				$item = $document.CreateElement($elementName)
				$item.SetAttribute('clsid', $clsid)
				$item.SetAttribute('name', $Name)
				$item.SetAttribute('image', $image)
				$item.SetAttribute('changed', (Get-Date).ToUniversalTime().ToString('yyyy-MM-dd HH:mm:ss'))
				$item.SetAttribute('uid', $itemUid)
				if ($Description) { $item.SetAttribute('desc', $Description) }
				foreach ($key in $Options.Keys) { $item.SetAttribute($key, (ConvertTo-AttributeValue $Options[$key])) }

				$content = $document.CreateDocumentFragment()
				$content.InnerXml = $contentXml
				$null = $item.AppendChild($content)
				if ($filtersXml) {
					$filterContent = $document.CreateDocumentFragment()
					$filterContent.InnerXml = $filtersXml
					$null = $item.AppendChild($filterContent)
				}

				if ($existing) { $null = $root.ReplaceChild($item, $existing) }
				else { $null = $root.AppendChild($item) }

				Write-PreferenceFile -Document $document -Path $filePath

				$gpo = [Microsoft.GroupPolicy.GroupPolicyObject]::new()
				$gpo.OpenDSGpo($dc, $object.ID, $false, $true)
				# Increments the GPO version and registers the CSE, so that clients apply the change
				$gpo.Save($typeInfo.Machine, $true, $config.CSE, $script:_ModuleGUID)
				$gpo.Dispose()
			}
			catch {
				Write-Error "Failed to set $($typeInfo.Type) preference item '$Name' in $object : $_" -TargetObject $object
			}
		}
	}
}
