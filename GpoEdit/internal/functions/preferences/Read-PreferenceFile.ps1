function Read-PreferenceFile {
	<#
	.SYNOPSIS
		Reads a Group Policy Preferences XML file.

	.DESCRIPTION
		Reads a Group Policy Preferences XML file and returns it as XML document.
		Returns nothing if the file does not exist.

	.PARAMETER Path
		Path to the XML file to read.

	.EXAMPLE
		PS C:\> Read-PreferenceFile -Path "$($gpo.Path)\Machine\Preferences\Services\Services.xml"

		Reads the services preferences of the computer side of the specified GPO.
	#>
	[OutputType([System.Xml.XmlDocument])]
	[CmdletBinding()]
	param (
		[Parameter(Mandatory = $true)]
		[string]
		$Path
	)

	if (-not (Test-Path -LiteralPath $Path)) { return }

	$document = [System.Xml.XmlDocument]::new()
	$document.XmlResolver = $null
	$document.Load($Path)
	$document
}
