function Register-GpeComparisonPolicy {
	<#
	.SYNOPSIS
		Define a custom comparison policy used to compare GPO settings of a specific type.
	
	.DESCRIPTION
		Define a custom comparison policy used to compare GPO settings of a specific type.
		Not every setting value can be compared with a direct equality comparison.

		This is where a comparison policy allows you to define your own comparison logic.
	
	.PARAMETER Provider
		The provider the setting is coming from.
	
	.PARAMETER Type
		The type of the setting.
		This differentiate different categories of settings within a single provider.
	
	.PARAMETER Comparer
		A custom comparison scriptblock that calculates, whether two settings are equivalent.
		It receives two arguments, the two settings to be compared:

		- Setting A
		- Setting B

		The scriptblock should avoid throwing errors, any return values will be used as the difference field in the finding.
		Return nothing if the two settings are equal.
	
	.PARAMETER KeysToIgnore
		When settings have a value represented as a dictionary (such as hashtables), the default comparison is to compare the values of each key.
		Any key specified for this parameter will not be used in the comparison.

		With that a settings provider can include user-friendly processed data in the Value that is hard to compare.
	
	.EXAMPLE
		PS C:\> Register-GpeComparisonPolicy -Provider Security -Type 'Service General Setting' -KeysToIgnore Rights,Audit

		Registers a custom comparison policy for security settings spcifying service configurations, excluding the Value settings "Rights" and "Audit".
	#>
	[CmdletBinding()]
	param (
		[Parameter(Mandatory = $true)]
		[string]
		$Provider,

		[Parameter(Mandatory = $true)]
		[string]
		$Type,

		[scriptblock]
		$Comparer,

		[string[]]
		$KeysToIgnore
	)
	process {
		$script:_GPComparisonPolicies["$($Provider):$($Type)"] = [PSCustomObject]@{
			PSTypeName   = 'GpoEdit.ComparisonPolicy'
			Provider     = $Provider
			Type         = $Type
			Comparer     = $Comparer
			KeysToIgnore = $KeysToIgnore
		}
	}
}