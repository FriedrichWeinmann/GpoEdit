function Resolve-PreferenceType {
	<#
	.SYNOPSIS
		Resolves the configuration of a Group Policy Preferences type.

	.DESCRIPTION
		Resolves the configuration of a Group Policy Preferences type and validates, that it may be defined on the specified side of the GPO.
		Throws an exception if the type is unknown or not valid for the specified scope.

	.PARAMETER Scope
		The side of the GPO the setting applies to: Machine or User.

	.PARAMETER Type
		The Group Policy Preferences type, such as Services or ScheduledTasks.

	.EXAMPLE
		PS C:\> Resolve-PreferenceType -Scope Machine -Type Services

		Returns the configuration for the Services preferences on the computer side of the GPO.
	#>
	[CmdletBinding()]
	param (
		[Parameter(Mandatory = $true)]
		[string]
		$Scope,

		[Parameter(Mandatory = $true)]
		[string]
		$Type
	)

	$config = $script:_PreferenceConfig[$Type]
	if (-not $config) {
		throw "Unknown preference type: $Type. Legal values: $($script:_PreferenceConfig.Keys -join ', ')"
	}

	$scopeName = switch ($Scope) {
		'Machine' { 'Machine' }
		'User' { 'User' }
		default { throw "Invalid scope: $Scope. Legal values: Machine, User" }
	}
	if ($config.Scopes -notcontains $scopeName) {
		throw "Preference type $($config.Name) cannot be defined for $scopeName. Supported: $($config.Scopes -join ', ')"
	}

	[PSCustomObject]@{
		Scope   = $scopeName
		Machine = $scopeName -eq 'Machine'
		Type    = $config.Name
		Config  = $config
	}
}
