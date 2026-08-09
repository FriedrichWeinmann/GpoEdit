$read = {
	param (
		$GpObject
	)

	Get-GpeSecuritySetting -GpObject $GpObject
}

$write = {
	param (
		$GpObject,

		$Parameters
	)

	Set-GpeSecuritySetting -GpObject $GpObject -Type $Parameters.Type -Name $Parameters.Name -Value $Parameters.Value
}
$delete = {
	param (
		$GpObject,

		$Parameters
	)

	Remove-GpeSecuritySetting -GpObject $GpObject -Type $Parameters.Type -Name $Parameters.Name
}

$param = @{
	Name        = 'Security'
	Get         = $read
	Set         = $write
	Remove      = $delete
	Parameters  = @{
		Type = $true
		Name = $true
	}
	Description = 'Searches or writes SecPol entries'
	ExtensionID = @(
		'{827D319E-6EAC-11D2-A4EA-00C04F79F83A}'
	)
}
Register-GpeProvider @param