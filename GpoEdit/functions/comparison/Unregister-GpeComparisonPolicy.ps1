function Unregister-GpeComparisonPolicy {
	<#
	.SYNOPSIS
		Removes a registered comparison policy for Group Policy settings.

	.DESCRIPTION
		Removes the comparison policy identified by its exact provider and setting type from the current GpoEdit module session.
		Subsequent comparisons for that combination use the default comparison logic instead of the removed policy.
		Does not change any Group Policy settings or return a result.

	.PARAMETER Provider
		The provider the setting is coming from.

	.PARAMETER Type
		The type of the setting within the provider.

	.EXAMPLE
		PS C:\> Unregister-GpeComparisonPolicy -Provider Security -Type 'Service General Setting'

		Removes the comparison policy for Security service configurations, so subsequent comparisons no longer ignore the Rights and Audit keys through that policy.
	#>
	[CmdletBinding()]
	param (
		[Parameter(Mandatory = $true, ValueFromPipelineByPropertyName = $true)]
		[string]
		$Provider,
		
		[Parameter(Mandatory = $true, ValueFromPipelineByPropertyName = $true)]
		[string]
		$Type
	)
	process {
		$script:_GPComparisonPolicies.Remove("$($Provider):$($Type)")
	}
}