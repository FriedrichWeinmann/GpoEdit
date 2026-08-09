$provider = {
	param ( $CommandName, $ParameterName, $WordToComplete, $CommandAst, $FakeBoundParameters)

	Get-GpeProvider | ForEach-Object {
		@{
			Text    = $_.Name
			Tooltip = $_.Description
		}
	} | ConvertTo-TabCompletion -WordToComplete $WordToComplete
}

Register-ArgumentCompleter -CommandName Get-GpeSetting -ParameterName Provider -ScriptBlock $provider
Register-ArgumentCompleter -CommandName Set-GpeSetting -ParameterName Provider -ScriptBlock $provider
Register-ArgumentCompleter -CommandName Remove-GpeSetting -ParameterName Provider -ScriptBlock $provider