function Test-FullLanguageMode {
	<#
	.SYNOPSIS
		Tests whether a script block uses Full Language mode.

	.DESCRIPTION
		Reads a script block's internal LanguageMode property and returns true when the value is FullLanguage.

	.PARAMETER Code
		Script block whose language mode is inspected.

	.EXAMPLE
		PS C:\> Test-FullLanguageMode -Code { Get-Item . }

		Returns whether the supplied script block was created in Full Language mode.
	#>
	[CmdletBinding()]
	param (
		[Parameter(Mandatory = $true)]
		[Scriptblock]
		$Code
	)
	process {
		$method = [scriptblock].GetProperty("LanguageMode", [System.Reflection.BindingFlags]'Instance, NonPublic')
		$method.GetValue($Code) -eq 'FullLanguage'
	}
}