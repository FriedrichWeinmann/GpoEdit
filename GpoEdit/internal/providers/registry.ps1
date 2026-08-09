$read = {
	param (
		$GpObject
	)

	Get-GpeRegistrySetting -GpObject $GpObject -AsEntry
}

$write = {
	param (
		$GpObject,

		$Parameters
	)

	switch ($Parameters.Hive) {
		'HKCU' { $hive = 'CurrentUser' }
		'HKEY_CURRENT_USER' { $hive = 'CurrentUser' }
		'HKLM' { $hive = 'LocalMachine' }
		'HKEY_LOCAL_MACHINE' { $hive = 'LocalMachine' }
		default { $hive = $Parameters.Hive }
	}
	
	Set-GpeRegistrySetting -GpObject $GpObject -Hive $hive -Path $Parameters.Path -Name $Parameters.Name -Value $Parameters.Value
}
$delete = {
	param (
		$GpObject,

		$Parameters
	)

	switch ($Parameters.Hive) {
		'HKCU' { $hive = 'CurrentUser' }
		'HKEY_CURRENT_USER' { $hive = 'CurrentUser' }
		'HKLM' { $hive = 'LocalMachine' }
		'HKEY_LOCAL_MACHINE' { $hive = 'LocalMachine' }
		default { $hive = $Parameters.Hive }
	}

	Remove-GpeRegistrySetting -GpObject $GpObject -Hive $hive -Path $Parameters.Path -Name $Parameters.Name
}

$param = @{
	Name        = 'Registry'
	Get         = $read
	Set         = $write
	Remove      = $delete
	Parameters  = @{
		Hive = $true
		Path = $true
		Name = $true
	}
	Description = 'Searches or writes registry entries into a group policy object, using the default GPO api'
	ExtensionID = @(
		'{35378EAC-683F-11D2-A89A-00C04FBBCFA2}'
	)
}
Register-GpeProvider @param