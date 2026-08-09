function Get-GpeProvider {
	<#
	.SYNOPSIS
		Returns a list of registered GPO Setting providers.
	
	.DESCRIPTION
		Returns a list of registered GPO Setting providers.
		These are plugins matching a GPO extension that read, write or delete the settings for that extension.
		Use Register-GpeProvider to create a new one.
	
	.PARAMETER Name
		Name of the GPO Setting provider to filter by
		Defaults to: '*'

	.PARAMETER Safe
		Only return trusted GPO Setting providers.
		Providers are considered trusted if all Scriptblocks are in Full Language Mode.
		Untrusted code will run in Constrained Language Mode.
	
	.EXAMPLE
		PS C:\> Get-GpeProvider

		Returns a list of registered GPO Setting providers.
	#>
	[CmdletBinding()]
	param (
		[string]
		$Name = '*',

		[switch]
		$Safe
	)

	process {
		$script:gpoContentProvider.Values | Where-Object {
			$_.Name -Like $Name -and
			(
				-not $Safe -or
				(
					(Test-FullLanguageMode -Code $_.Get) -and
					(Test-FullLanguageMode -Code $_.Set) -and
					(Test-FullLanguageMode -Code $_.Remove)
				)
			)
		}
	}
}