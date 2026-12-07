function Get-GpeComparisonPolicy {
	<#
	.SYNOPSIS
		Retrieves registered comparison policies for Group Policy settings.

	.DESCRIPTION
		Retrieves comparison policies registered in the current GpoEdit module session.

	.PARAMETER Provider
		Name or wildcard pattern of the provider the setting is coming from.
		Defaults to: '*'

	.PARAMETER Type
		Name or wildcard pattern of the setting type within the provider.
		Defaults to: '*'

	.EXAMPLE
		PS C:\> Get-GpeComparisonPolicy -Provider Security -Type 'Service*'

		Returns registered comparison policies for service-related setting types from the Security provider.
	#>
	[CmdletBinding()]
	param (
		[string]
		$Provider = '*',

		[string]
		$Type = '*'
	)
	process {
		$($script:_GPComparisonPolicies.Values) | Where-Object {
			$_.Provider -like $Provider -and
			$_.Type -like $Type
		}
	}
}