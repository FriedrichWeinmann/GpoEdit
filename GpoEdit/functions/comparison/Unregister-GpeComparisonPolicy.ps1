function Unregister-GpeComparisonPolicy {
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