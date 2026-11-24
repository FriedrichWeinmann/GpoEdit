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

$preferenceType = {
	param ( $CommandName, $ParameterName, $WordToComplete, $CommandAst, $FakeBoundParameters)

	$script:_PreferenceConfig.Values | ForEach-Object {
		@{
			Text    = $_.Name
			Tooltip = '{0} ({1})' -f $_.Name, ($_.Scopes -join ', ')
		}
	} | Sort-Object { $_.Text } | ConvertTo-TabCompletion -WordToComplete $WordToComplete
}

Register-ArgumentCompleter -CommandName Set-GpePreferenceSetting -ParameterName Type -ScriptBlock $preferenceType
Register-ArgumentCompleter -CommandName Remove-GpePreferenceSetting -ParameterName Type -ScriptBlock $preferenceType