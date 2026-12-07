function New-GpeEntry {
	<#
	.SYNOPSIS
		Generate a new group policy entry.
	
	.DESCRIPTION
		Generate a new group policy entry.
		Used by the various GPE Providers to generate results when scanning existing Group Policy objects.
	
	.PARAMETER Provider
		Name of the provider that generated the entry
	
	.PARAMETER Type
		The type of result - a single provider may have more than a single result type.
	
	.PARAMETER Identity
		The identity of the result - each identity should point at a unique setting.
	
	.PARAMETER Value
		A Scriptblock showing the actual value of the setting.
		This is used to generate a script property, the code should use $this.Data to access actual data of the entry.
		Defaults to: {}
	
	.PARAMETER Data
		The actual payload data of the entry.
		Defaults to: @{ }

	.PARAMETER GpObject
		The Group Policy object from which the entry was read.
	
	.EXAMPLE
		PS C:\> New-GpeEntry -GpObject $gpo -Provider Registry -Type Value -Identity Foo\Bar\Whatever -Value $valueHash.Registry -Data $result

		Generates a new registry entry.
	#>
	[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '')]
	[CmdletBinding()]
	param (
		[Parameter(Mandatory = $true)]
		$GpObject,

		[Parameter(Mandatory = $true, ValueFromPipelineByPropertyName = $true)]
		[string]
		$Provider,

		[Parameter(Mandatory = $true, ValueFromPipelineByPropertyName = $true)]
		[string]
		$Type,

		[Parameter(Mandatory = $true, ValueFromPipelineByPropertyName = $true)]
		[string]
		$Identity,

		[ScriptBlock]
		$Value = {},

		[hashtable]
		$Data = @{ }
	)

	process {
		$object = [PSCustomObject]@{
			PSTypeName = 'GpoEdit.Entry'
			
			Domain     = $GpObject.Domain
			PolicyName = $GpObject.DisplayName
			Provider   = $Provider
			Type       = $Type
			Identity   = $Identity
			
			GPObject   = $GpObject
			Data       = $Data
		}
		Add-Member -InputObject $object -MemberType ScriptProperty -Name Value -Value $Value -PassThru
	}
}