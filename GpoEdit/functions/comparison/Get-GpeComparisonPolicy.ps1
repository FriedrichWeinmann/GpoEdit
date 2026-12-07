function Get-GpeComparisonPolicy {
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