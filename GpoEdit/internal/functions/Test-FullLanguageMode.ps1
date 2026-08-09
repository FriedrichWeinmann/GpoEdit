function Test-FullLanguageMode {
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