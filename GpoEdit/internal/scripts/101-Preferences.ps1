# Group Policy Preferences types, as defined in [MS-GPPREF]
<#
	Path: Path of the settings file, relative to the "<Scope>\Preferences" folder of the GPO
	Root: Name of the root element of the settings file
	Clsid: Clsid of the root element
	Items: The item elements valid under the root element, mapped to their respective clsid
	DefaultItem: The item element to use when not otherwise specified
	Scopes: The sides of the GPO the type may be defined in
	CSE: GUID of the Client-Side Extension processing the settings
	Tool: GUID of the administrative tool extension editing the settings
#>
$script:_PreferenceConfig = @{
	Applications         = @{
		Name        = 'Applications'
		Path        = 'Applications\Applications.xml'
		Root        = 'Applications'
		Clsid       = '{16DB8EC4-EBFC-4958-98EE-712E9DD3A966}'
		Items       = @{
			Application = '{C8535E2E-148D-494d-8E9A-71FC46649B5E}'
		}
		DefaultItem = 'Application'
		Scopes      = 'Machine', 'User'
		CSE         = '{F9C77450-3A41-477E-9310-9ACD617BD9E3}'
		Tool        = '{0DA274B5-EB93-47A7-AAFB-65BA532D3FE6}'
	}
	DataSources          = @{
		Name        = 'DataSources'
		Path        = 'DataSources\DataSources.xml'
		Root        = 'DataSources'
		Clsid       = '{380F820F-F21B-41ac-A3CC-24D4F80F067B}'
		Items       = @{
			DataSource = '{5C209626-D820-4d69-8D50-1FACD6214488}'
		}
		DefaultItem = 'DataSource'
		Scopes      = 'Machine', 'User'
		CSE         = '{728EE579-943C-4519-9EF7-AB56765798ED}'
		Tool        = '{1612B55C-243C-48DD-A449-FFC097B19776}'
	}
	Devices              = @{
		Name        = 'Devices'
		Path        = 'Devices\Devices.xml'
		Root        = 'Devices'
		Clsid       = '{4DD26924-3F32-47aa-BF33-36D51BD1E54E}'
		Items       = @{
			Device = '{2E1C95D0-85FB-403a-A57C-A508854FB7C8}'
		}
		DefaultItem = 'Device'
		Scopes      = 'Machine', 'User'
		CSE         = '{1A6364EB-776B-4120-ADE1-B63A406A76B5}'
		Tool        = '{1B767E9A-7BE4-4D35-85C1-2E174A7BA951}'
	}
	Drives               = @{
		Name        = 'Drives'
		Path        = 'Drives\Drives.xml'
		Root        = 'Drives'
		Clsid       = '{8FDDCC1A-0C3C-43cd-A6B4-71A6DF20DA8C}'
		Items       = @{
			Drive = '{935D1B74-9CB8-4e3c-9914-7DD559B7A417}'
		}
		DefaultItem = 'Drive'
		Scopes      = 'User'
		CSE         = '{5794DAFD-BE60-433f-88A2-1A31939AC01F}'
		Tool        = '{2EA1A81B-48E5-45E9-8BB7-A6E3AC170006}'
	}
	EnvironmentVariables = @{
		Name        = 'EnvironmentVariables'
		Path        = 'EnvironmentVariables\EnvironmentVariables.xml'
		Root        = 'EnvironmentVariables'
		Clsid       = '{BF141A63-327B-438a-B9BF-2C188F13B7AD}'
		Items       = @{ EnvironmentVariable = '{78570023-8373-4a19-BA80-2F150738EA19}' }
		DefaultItem = 'EnvironmentVariable'
		Scopes      = 'Machine', 'User'
		CSE         = '{0E28E245-9368-4853-AD84-6DA3BA35BB75}'
		Tool        = '{35141B6B-498A-4CC7-AD59-CEF93D89B2CE}'
	}
	Files                = @{
		Name        = 'Files'
		Path        = 'Files\Files.xml'
		Root        = 'Files'
		Clsid       = '{215B2E53-57CE-475c-80FE-9EEC14635851}'
		Items       = @{ File = '{50BE44C8-567A-4ed1-B1D0-9234FE1F38AF}' }
		DefaultItem = 'File'
		Scopes      = 'Machine', 'User'
		CSE         = '{7150F9BF-48AD-4da4-A49C-29EF4A8369BA}'
		Tool        = '{3BAE7E51-E3F4-41D0-853D-9BB9FD47605F}'
	}
	FolderOptions        = @{
		Name        = 'FolderOptions'
		Path        = 'FolderOptions\FolderOptions.xml'
		Root        = 'FolderOptions'
		Clsid       = '{8AB5F5D7-F676-48ab-A94E-1186E120EFDC}'
		Items       = @{
			GlobalFolderOptions      = '{E7632293-E3FC-4fee-9CD3-584C95D8D2A0}'
			GlobalFolderOptionsVista = '{DBF1E3CD-4CA2-407c-BE84-5F67D3BE754D}'
			OpenWith                 = '{100B9C09-906A-4f5a-9C41-1BD98B6CA022}'
			FileType                 = '{580C4D3B-7A89-44d0-92D2-C105702C7BD0}'
		}
		DefaultItem = $null
		Scopes      = 'Machine', 'User'
		CSE         = '{A3F3E39B-5D83-4940-B954-28315B82F0A8}'
		Tool        = '{3BFAE46A-7F3A-467B-8CEA-6AA34DC71F53}'
	}
	Folders              = @{
		Name        = 'Folders'
		Path        = 'Folders\Folders.xml'
		Root        = 'Folders'
		Clsid       = '{77CC39E7-3D16-4f8f-AF86-EC0BBEE2C861}'
		Items       = @{ Folder = '{07DA02F5-F9CD-4397-A550-4AE21B6B4BD3}' }
		DefaultItem = 'Folder'
		Scopes      = 'Machine', 'User'
		CSE         = '{6232C319-91AC-4931-9385-E70C2B099F0E}'
		Tool        = '{3EC4E9D3-714D-471F-88DC-4DD4471AAB47}'
	}
	Groups               = @{
		Name        = 'Groups'
		Path        = 'Groups\Groups.xml'
		Root        = 'Groups'
		Clsid       = '{3125E937-EB16-4b4c-9934-544FC6D24D26}'
		Items       = @{
			User  = '{DF5F1855-51E5-4d24-8B1A-D9BDE98BA1D1}'
			Group = '{6D4A79E4-529C-4481-ABD0-F5BD7EA93BA7}'
		}
		DefaultItem = $null
		Scopes      = 'Machine', 'User'
		CSE         = '{17D89FEC-5C44-4972-B12D-241CAEF74509}'
		Tool        = '{79F92669-4224-476C-9C5C-6EFB4D87DF4A}'
	}
	IniFiles             = @{
		Name        = 'IniFiles'
		Path        = 'IniFiles\IniFiles.xml'
		Root        = 'IniFiles'
		Clsid       = '{694C651A-08F2-47fa-A427-34C4F62BA207}'
		Items       = @{ Ini = '{EEFACE84-D3D8-4680-8D4B-BF103E759448}' }
		DefaultItem = 'Ini'
		Scopes      = 'Machine', 'User'
		CSE         = '{74EE6C03-5363-4554-B161-627540339CAB}'
		Tool        = '{516FC620-5D34-4B08-8165-6A06B623EDEB}'
	}
	InternetSettings     = @{
		Name        = 'InternetSettings'
		Path        = 'InternetSettings\InternetSettings.xml'
		Root        = 'InternetSettings'
		Clsid       = '{B611EB48-F531-42cd-A1F6-5E0D015377BA}'
		Items       = @{
			Internet = '{8C0FE68F-E8A2-4f17-99E7-C6EFED208917}'
			IE7      = '{683F7AD7-E782-4232-8A6D-F22431F12DB5}'
		}
		DefaultItem = $null
		Scopes      = 'User'
		CSE         = '{E47248BA-94CC-49C4-BBB5-9EB7F05183D0}'
		Tool        = '{5C935941-A954-4F7C-B507-885941ECE5C4}'
	}
	NetworkOptions       = @{
		Name        = 'NetworkOptions'
		Path        = 'NetworkOptions\NetworkOptions.xml'
		Root        = 'NetworkOptions'
		Clsid       = '{09686AD1-5D80-48ee-A940-690A6DF02A90}'
		Items       = @{
			VPN = '{0532F359-3205-4d32-ADB7-9AEC6402BECF}'
			DUN = '{9B0D030D-9396-49c1-8DEF-08B35B5BB79E}'
		}
		DefaultItem = $null
		Scopes      = 'Machine', 'User'
		CSE         = '{3A0DBA37-F8B2-4356-83DE-3E90BD5C261F}'
		Tool        = '{949FB894-E883-42C6-88C1-29169720E8CA}'
	}
	NetworkShares        = @{
		Name        = 'NetworkShares'
		Path        = 'NetworkShares\NetworkShares.xml'
		Root        = 'NetworkShareSettings'
		Clsid       = '{520870D8-A6E7-47e8-A8D8-E6A4E76EAEC2}'
		Items       = @{
			NetShare = '{2888C5E7-94FC-4739-90AA-2C1536D68BC0}'
		}
		DefaultItem = 'NetShare'
		Scopes      = 'Machine'
		CSE         = '{6A4C88C6-C502-4f74-8F60-2CB23EDC24E2}'
		Tool        = '{BFCBBEB0-9DF4-4C0C-A728-434EA66A0373}'
	}
	PowerOptions         = @{
		Name        = 'PowerOptions'
		Path        = 'PowerOptions\PowerOptions.xml'
		Root        = 'PowerOptions'
		Clsid       = '{7B0F9381-C3B8-4525-8167-87349B671D94}'
		Items       = @{
			GlobalPowerOptions   = '{46D0DCC4-FC14-48fb-829B-854868C7DC16}'
			PowerScheme          = '{DE828AFA-7E71-480e-8081-5447CBE87754}'
			GlobalPowerOptionsV2 = '{2B130A62-fc14-4572-91C3-5435C6A0C3FC}'
		}
		DefaultItem = $null
		Scopes      = 'Machine', 'User'
		CSE         = '{E62688F0-25FD-4c90-BFF5-F508B9D2E31F}'
		Tool        = '{9AD2BAFE-63B4-4883-A08C-C3C6196BCAFD}'
	}
	Printers             = @{
		Name        = 'Printers'
		Path        = 'Printers\Printers.xml'
		Root        = 'Printers'
		Clsid       = '{1F577D12-3D1B-471e-A1B7-060317597B9C}'
		Items       = @{
			SharedPrinter = '{9A5E9697-9095-436d-A0EE-4D128FDFBCE5}'
			PortPrinter   = '{C3A739D2-4A44-401e-9F9D-88E5E77DFB3E}'
			LocalPrinter  = '{F08996D5-568B-45f5-BB7A-D3FB1E370B0A}'
		}
		DefaultItem = $null
		Scopes      = 'Machine', 'User'
		CSE         = '{BC75B1ED-5833-4858-9BB8-CBF0B166DF9D}'
		Tool        = '{A8C42CEA-CDB8-4388-97F4-5831F933DA84}'
	}
	RegionalOptions      = @{
		Name        = 'RegionalOptions'
		Path        = 'RegionalOptions\RegionalOptions.xml'
		Root        = 'Regional'
		Clsid       = '{BDBA23C2-DE02-434e-8D89-13E53CB6710B}'
		Items       = @{
			RegionalOptions = '{C126A328-BECF-4acc-BA8D-C9C7F6B84E49}'
		}
		DefaultItem = 'RegionalOptions'
		Scopes      = 'User'
		CSE         = '{E5094040-C46C-4115-B030-04FB2E545B00}'
		Tool        = '{B9CCA4DE-E2B9-4CBD-BF7D-11B6EBFBDDF7}'
	}
	Registry             = @{
		Name        = 'Registry'
		Path        = 'Registry\Registry.xml'
		Root        = 'RegistrySettings'
		Clsid       = '{A3CCFC41-DFDB-43a5-8D26-0FE8B954DA51}'
		Items       = @{
			Registry   = '{9CD4B2F4-923D-47f5-A062-E897DD1DAD50}'
			Collection = '{53B533F5-224C-47e3-B01B-CA3B3F3FF4BF}'
		}
		DefaultItem = 'Registry'
		Scopes      = 'Machine', 'User'
		CSE         = '{B087BE9D-ED37-454f-AF9C-04291E351182}'
		Tool        = '{BEE07A6A-EC9F-4659-B8C9-0B1937907C83}'
	}
	ScheduledTasks       = @{
		Name        = 'ScheduledTasks'
		Path        = 'ScheduledTasks\ScheduledTasks.xml'
		Root        = 'ScheduledTasks'
		Clsid       = '{CC63F200-7309-4ba0-B154-A71CD118DBCC}'
		Items       = @{
			Task            = '{2DEECB1C-261F-4e13-9B21-16FB83BC03BD}'
			ImmediateTask   = '{9F030D12-DDA3-4C26-8548-B7CE9151166A}'
			TaskV2          = '{D8896631-B747-47a7-84A6-C155337F3BC8}'
			ImmediateTaskV2 = '{9756B581-76EC-4169-9AFC-0CA8D43ADB5F}'
		}
		DefaultItem = 'TaskV2'
		Scopes      = 'Machine', 'User'
		CSE         = '{AADCED64-746C-4633-A97C-D61349046527}'
		Tool        = '{CAB54552-DEEA-4691-817E-ED4A4D1AFC72}'
	}
	Services             = @{
		Name        = 'Services'
		Path        = 'Services\Services.xml'
		Root        = 'NTServices'
		Clsid       = '{2CFB484A-4E96-4b5d-A0B6-093D2F91E6AE}'
		Items       = @{
			NTService = '{AB6F0B67-341F-4e51-92F9-005FBFBA1A43}'
		}
		DefaultItem = 'NTService'
		Scopes      = 'Machine'
		CSE         = '{91FBB303-0CD5-4055-BF42-E512A681B325}'
		Tool        = '{CC5746A9-9B74-4BE5-AE2E-64379C86E0E4}'
	}
	Shortcuts            = @{
		Name        = 'Shortcuts'
		Path        = 'Shortcuts\Shortcuts.xml'
		Root        = 'Shortcuts'
		Clsid       = '{872ECB34-B2EC-401b-A585-D32574AA90EE}'
		Items       = @{
			Shortcut = '{4F2F7C55-2790-433e-8127-0739D1CFA327}'
		}
		DefaultItem = 'Shortcut'
		Scopes      = 'Machine', 'User'
		CSE         = '{C418DD9D-0D14-4efb-8FBF-CFE535C8FAC7}'
		Tool        = '{CEFFA6E2-E3BD-421B-852C-6F6A79A59BC1}'
	}
	StartMenuTaskbar     = @{
		Name        = 'StartMenuTaskbar'
		Path        = 'StartMenuTaskbar\StartMenuTaskbar.xml'
		Root        = 'StartMenuTaskbar'
		Clsid       = '{4C4059E4-2F6E-4630-9CB8-5D9A89252C3B}'
		Items       = @{
			StartMenu      = '{F722CC65-E38A-496b-BA76-49EBF9571415}'
			StartMenuVista = '{8B03851A-1210-4621-80B6-C334A4F1C941}'
		}
		DefaultItem = 'StartMenuVista'
		Scopes      = 'User'
		CSE         = '{E4F48E54-F38D-4884-BFB9-D4D2E5729C18}'
		Tool        = '{CF848D48-888D-4F45-B530-6A201E62A605}'
	}
}
