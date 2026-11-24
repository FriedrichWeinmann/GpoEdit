$read = {
	param (
		$GpObject
	)

	Get-GpePreferenceSetting -GpObject $GpObject
}

$write = {
	param (
		$GpObject,

		$Parameters
	)

	$param = @{
		GpObject = $GpObject
		Scope    = $Parameters.Scope
		Type     = $Parameters.Type
		Name     = $Parameters.Name
		Value    = $Parameters.Value
	}
	foreach ($key in 'ItemType', 'Uid', 'Filters', 'Description', 'Options') {
		if ($Parameters.Keys -contains $key) { $param[$key] = $Parameters[$key] }
	}

	Set-GpePreferenceSetting @param
}
$delete = {
	param (
		$GpObject,

		$Parameters
	)

	$param = @{
		GpObject = $GpObject
		Scope    = $Parameters.Scope
		Type     = $Parameters.Type
		Name     = $Parameters.Name
	}
	foreach ($key in 'ItemType', 'Uid') {
		if ($Parameters.Keys -contains $key) { $param[$key] = $Parameters[$key] }
	}

	Remove-GpePreferenceSetting @param
}

$param = @{
	Name        = 'Preferences'
	Get         = $read
	Set         = $write
	Remove      = $delete
	Parameters  = @{
		Scope       = $true
		Type        = $true
		Name        = $true
		ItemType    = $false
		Uid         = $false
		Filters     = $false
		Description = $false
		Options     = $false
	}
	Description = 'Searches or writes Group Policy Preferences items, such as services, scheduled tasks or start menu settings. Item-level targeting is defined as XML via the Filters parameter.'
	ExtensionID = $script:_PreferenceConfig.Values.CSE
}
Register-GpeProvider @param
