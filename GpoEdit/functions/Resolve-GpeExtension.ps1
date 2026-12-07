function Resolve-GpeExtension {
	<#
	.SYNOPSIS
		Resolves the GUID of a GPO Extension.
	
	.DESCRIPTION
		Resolves the GUID of a GPO Extension.
		Alternatively, it takes a string of enabled GPO Extensions from an AD policy objects and converts it into a list of extension objects.

		Used while reading GPO objects from AD, or when investigating GPO eventlog messages.
	
	.PARAMETER String
		GPO Extension String from an AD Group Policy Object
	
	.PARAMETER Guid
		GUID of the Client-Side GPO Extension to resolve.
	
	.EXAMPLE
		PS C:\> Resolve-GpeExtension -Guid '{00000000-0000-0000-0000-000000000000}'
		
		Resolves the GPO extension associated with '{00000000-0000-0000-0000-000000000000}'
		Which is the 'Core GPO Engine'

	.EXAMPLE
		PS C:\> Resolve-GpeExtension -String '[{B087BE9D-ED37-454F-AF9C-04291E351182}{BEE07A6A-EC9F-4659-B8C9-0B1937907C83}]'

		Returns the 'Group Policy Registry' extension object with its client-side GUID and binary, and the administrative-side GUID in its ASE property.
	#>
	[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSPossibleIncorrectUsageOfAssignmentOperator", "")]
	[CmdletBinding()]
	param (
		[Parameter(Mandatory = $true, ParameterSetName = 'String')]
		[AllowEmptyString()]
		[AllowNull()]
		[string]
		$String,

		[Parameter(Mandatory = $true, ParameterSetName = 'Guid')]
		[string]
		$Guid
	)

	if ($Guid) {
		$guidString = $Guid
		if ($guidString -notmatch '^{.+}$') { $guidString = '{{{0}}}' -f $guidString }
		$extension = $script:gpExtensionMapping[$guidString]
		if ($extension) {
			if ($extension -is [hashtable]) {
				return [PSCustomObject]$extension
			}
			else {
				return $extension
			}
		}
		[PSCustomObject]@{
			Name   = $guidString
			Guid   = $guidString
			Binary = $null
		}
		return
	}

	if (-not $String) { return }

	$ids = $String -split '\[|\]' | Where-Object { $_ } | ForEach-Object {
		$parts = $_ -split '(?={)'
		[PSCustomObject]@{
			CSE = $parts[1] # Client-Side Extension ID
			ASE = $parts[2] # Administrative-Side Extension ID
		}
	}

	foreach ($id in $ids) {
		if ($extension = $script:gpExtensionMapping[$id.CSE]) {
			$clone = $extension.Clone()
			$clone.ASE = $id.ASE
			$object = [PSCustomObject]$clone
		}
		else {
			$object = [PSCustomObject]@{
				Name   = $id.CSE
				Guid   = $id.CSE
				Binary = $null
				ASE    = $id.ASE
			}
		}
		Add-Member -InputObject $object -MemberType ScriptMethod ToString -Value { $this.Name } -Force -PassThru
	}
}