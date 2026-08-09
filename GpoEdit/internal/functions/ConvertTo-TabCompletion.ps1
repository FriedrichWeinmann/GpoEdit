function ConvertTo-TabCompletion {
	<#
	.SYNOPSIS
		Converts values into PowerShell completion results.

	.DESCRIPTION
		Filters input values by the current word fragment and creates parameter-value completion results. Values containing spaces are quoted for insertion, and an input object's ToolTip property is honored when present.

	.PARAMETER InputObject
		Text or an object with Text and optional ToolTip properties to convert.

	.PARAMETER WordToComplete
		Current command-line fragment used to filter completion candidates.

	.EXAMPLE
		PS C:\> 'Domain Security' | ConvertTo-TabCompletion -WordToComplete 'Dom'

		Creates a completion result that inserts the matching value in quotes because it contains a space.
	#>
	[OutputType([System.Management.Automation.CompletionResult])]
	[CmdletBinding()]
	param (
		[Parameter(ValueFromPipeline = $true)]
		$InputObject,

		[string]
		$WordToComplete
	)
	process {
		$text = $InputObject.Text
		if ($InputObject -is [string]) { $text = $InputObject }

		if (-not $text) { return }
		if ($text -notlike "$($wordToComplete.Trim('''"'))*") { return }

		$tooltip = $text
		if ($InputObject.ToolTip) { $tooltip = $InputObject.Tooltip }

		$insertText = $text
		if ($text -match '\s') { $insertText = "'$text'" }

		[System.Management.Automation.CompletionResult]::new(
			$insertText,
			$text,
			'ParameterValue',
			$tooltip # Tooltip
		)
	}
}