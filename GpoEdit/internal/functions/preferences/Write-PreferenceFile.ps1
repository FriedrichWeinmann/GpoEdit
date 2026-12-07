function Write-PreferenceFile {
	<#
	.SYNOPSIS
		Writes a Group Policy Preferences XML file.

	.DESCRIPTION
		Writes a Group Policy Preferences XML file as UTF-8, creating the parent folder if needed.

	.PARAMETER Document
		The XML document to write.

	.PARAMETER Path
		Path to the file to write to.

	.EXAMPLE
		PS C:\> Write-PreferenceFile -Document $document -Path "$($gpo.Path)\Machine\Preferences\Services\Services.xml"

		Writes the services preferences to the computer side of the specified GPO.
	#>
	[CmdletBinding()]
	param (
		[Parameter(Mandatory = $true)]
		[System.Xml.XmlDocument]
		$Document,

		[Parameter(Mandatory = $true)]
		[string]
		$Path
	)

	$folder = Split-Path -Path $Path
	if (-not (Test-Path -LiteralPath $folder)) {
		$null = New-Item -Path $folder -ItemType Directory -Force
	}

	$settings = [System.Xml.XmlWriterSettings]::new()
	$settings.Encoding = [System.Text.UTF8Encoding]::new($false)
	$settings.Indent = $false

	$writer = [System.Xml.XmlWriter]::Create($Path, $settings)
	try { $Document.Save($writer) }
	finally { $writer.Dispose() }
}
