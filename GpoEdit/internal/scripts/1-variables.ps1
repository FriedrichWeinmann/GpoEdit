# The GUID used when registering GPO changes
# Use Weird Technique because Import-PowerShellDataFile can be a bit iffy in remoting situations in rare cases.
# This module needs to run in rare cases.
$script:_ModuleGUID = (Get-Content -Path "$script:ModuleRoot\GpoEdit.psd1" | Select-String "GUID\s+= '(.+?)'").Matches[0].Groups[1].Value
if (-not $script:_ModuleGUID) { $script:_ModuleGUID = [guid]::Empty }

$script:_IsInGpeSession = $false

# The central list of plugins that provide or set GPO configuration data
$script:gpoContentProvider = @{}

# Which guid in a GPO extensions list maps to which name / DLL.
$script:gpExtensionMapping = @{
	'{35378EAC-683F-11D2-A89A-00C04FBBCFA2}' = @{ Guid = '{35378EAC-683F-11D2-A89A-00C04FBBCFA2}'; Name = 'Registry'; Binary = 'AppManagementConfiguration.dll' }
	'{169EBF44-942F-4C43-87CE-13C93996EBBE}' = @{ Guid = '{169EBF44-942F-4C43-87CE-13C93996EBBE}'; Name = 'UEV Policy'; Binary = 'appmgmts.dll' }
	'{c6dc5466-785a-11d2-84d0-00c04fb169f7}' = @{ Guid = '{c6dc5466-785a-11d2-84d0-00c04fb169f7}'; Name = 'Software Installation'; Binary = 'auditcse.dll' }
	'{f3ccc681-b74c-4060-9f26-cd84525dca2a}' = @{ Guid = '{f3ccc681-b74c-4060-9f26-cd84525dca2a}'; Name = 'Audit Policy Configuration'; Binary = 'auditcse.dll' }
	'{16be69fa-4209-4250-88cb-716cf41954e0}' = @{ Guid = '{16be69fa-4209-4250-88cb-716cf41954e0}'; Name = 'Central Access Policy Configuration'; Binary = 'cscobj.dll' }
	'{C631DF4C-088F-4156-B058-4375F0853CD8}' = @{ Guid = '{C631DF4C-088F-4156-B058-4375F0853CD8}'; Name = 'Microsoft Offline Files'; Binary = 'dggpext.dll' }
	'{F312195E-3D9D-447A-A3F5-08DFFA24735E}' = @{ Guid = '{F312195E-3D9D-447A-A3F5-08DFFA24735E}'; Name = 'Device Guard'; Binary = 'dggpext.dll' }
	'{FC491EF1-C4AA-4CE1-B329-414B101DB823}' = @{ Guid = '{FC491EF1-C4AA-4CE1-B329-414B101DB823}'; Name = 'Device Guard'; Binary = 'dmenrollengine.dll' }
	'{7909AD9E-09EE-4247-BAB9-7029D5F0A278}' = @{ Guid = '{7909AD9E-09EE-4247-BAB9-7029D5F0A278}'; Name = 'MDM Policy'; Binary = 'domgmt.dll' }
	'{CFF649BD-601D-4361-AD3D-0FC365DB4DB7}' = @{ Guid = '{CFF649BD-601D-4361-AD3D-0FC365DB4DB7}'; Name = 'Delivery Optimization GP extension '; Binary = 'dot3gpclnt.dll' }
	'{B587E2B1-4D59-4e7e-AED9-22B9DF11D053}' = @{ Guid = '{B587E2B1-4D59-4e7e-AED9-22B9DF11D053}'; Name = '802.3 Group Policy'; Binary = 'dskquota.dll' }
	'{3610eda5-77ef-11d2-8dc5-00c04fa31a66}' = @{ Guid = '{3610eda5-77ef-11d2-8dc5-00c04fa31a66}'; Name = 'Microsoft Disk Quota'; Binary = 'fdeploy.dll' }
	'{25537BA6-77A8-11D2-9B6C-0000F8080861}' = @{ Guid = '{25537BA6-77A8-11D2-9B6C-0000F8080861}'; Name = 'Folder Redirection '; Binary = 'gpprefcl.dll' }
	'{F9C77450-3A41-477E-9310-9ACD617BD9E3}' = @{ Guid = '{F9C77450-3A41-477E-9310-9ACD617BD9E3}'; Name = 'Group Policy Applications'; Binary = 'gpprefcl.dll' }
	'{728EE579-943C-4519-9EF7-AB56765798ED}' = @{ Guid = '{728EE579-943C-4519-9EF7-AB56765798ED}'; Name = 'Group Policy Data Sources'; Binary = 'gpprefcl.dll' }
	'{1A6364EB-776B-4120-ADE1-B63A406A76B5}' = @{ Guid = '{1A6364EB-776B-4120-ADE1-B63A406A76B5}'; Name = 'Group Policy Device Settings'; Binary = 'gpprefcl.dll' }
	'{0E28E245-9368-4853-AD84-6DA3BA35BB75}' = @{ Guid = '{0E28E245-9368-4853-AD84-6DA3BA35BB75}'; Name = 'Group Policy Environment'; Binary = 'gpprefcl.dll' }
	'{7150F9BF-48AD-4da4-A49C-29EF4A8369BA}' = @{ Guid = '{7150F9BF-48AD-4da4-A49C-29EF4A8369BA}'; Name = 'Group Policy Files'; Binary = 'gpprefcl.dll' }
	'{A3F3E39B-5D83-4940-B954-28315B82F0A8}' = @{ Guid = '{A3F3E39B-5D83-4940-B954-28315B82F0A8}'; Name = 'Group Policy Folder Options'; Binary = 'gpprefcl.dll' }
	'{6232C319-91AC-4931-9385-E70C2B099F0E}' = @{ Guid = '{6232C319-91AC-4931-9385-E70C2B099F0E}'; Name = 'Group Policy Folders'; Binary = 'gpprefcl.dll' }
	'{74EE6C03-5363-4554-B161-627540339CAB}' = @{ Guid = '{74EE6C03-5363-4554-B161-627540339CAB}'; Name = 'Group Policy .ini Files'; Binary = 'gpprefcl.dll' }
	'{E47248BA-94CC-49c4-BBB5-9EB7F05183D0}' = @{ Guid = '{E47248BA-94CC-49c4-BBB5-9EB7F05183D0}'; Name = 'Group Policy Internet Settings'; Binary = 'gpprefcl.dll' }
	'{3A0DBA37-F8B2-4356-83DE-3E90BD5C261F}' = @{ Guid = '{3A0DBA37-F8B2-4356-83DE-3E90BD5C261F}'; Name = 'Group Policy Network Options'; Binary = 'gpprefcl.dll' }
	'{6A4C88C6-C502-4f74-8F60-2CB23EDC24E2}' = @{ Guid = '{6A4C88C6-C502-4f74-8F60-2CB23EDC24E2}'; Name = 'Group Policy Network Shares'; Binary = 'gpprefcl.dll' }
	'{E62688F0-25FD-4c90-BFF5-F508B9D2E31F}' = @{ Guid = '{E62688F0-25FD-4c90-BFF5-F508B9D2E31F}'; Name = 'Group Policy Power Options'; Binary = 'gpprefcl.dll' }
	'{BC75B1ED-5833-4858-9BB8-CBF0B166DF9D}' = @{ Guid = '{BC75B1ED-5833-4858-9BB8-CBF0B166DF9D}'; Name = 'Group Policy Printers'; Binary = 'gpprefcl.dll' }
	'{E5094040-C46C-4115-B030-04FB2E545B00}' = @{ Guid = '{E5094040-C46C-4115-B030-04FB2E545B00}'; Name = 'Group Policy Regional Options'; Binary = 'gpprefcl.dll' }
	'{B087BE9D-ED37-454f-AF9C-04291E351182}' = @{ Guid = '{B087BE9D-ED37-454f-AF9C-04291E351182}'; Name = 'Group Policy Registry'; Binary = 'gpprefcl.dll' }
	'{AADCED64-746C-4633-A97C-D61349046527}' = @{ Guid = '{AADCED64-746C-4633-A97C-D61349046527}'; Name = 'Group Policy Scheduled Tasks'; Binary = 'gpprefcl.dll' }
	'{91FBB303-0CD5-4055-BF42-E512A681B325}' = @{ Guid = '{91FBB303-0CD5-4055-BF42-E512A681B325}'; Name = 'Group Policy Services'; Binary = 'gpprefcl.dll' }
	'{C418DD9D-0D14-4efb-8FBF-CFE535C8FAC7}' = @{ Guid = '{C418DD9D-0D14-4efb-8FBF-CFE535C8FAC7}'; Name = 'Group Policy Shortcuts'; Binary = 'gpprefcl.dll' }
	'{E4F48E54-F38D-4884-BFB9-D4D2E5729C18}' = @{ Guid = '{E4F48E54-F38D-4884-BFB9-D4D2E5729C18}'; Name = 'Group Policy Start Menu Settings'; Binary = 'gpprefcl.dll' }
	'{4B7C3B0F-E993-4E06-A241-3FBE06943684}' = @{ Guid = '{4B7C3B0F-E993-4E06-A241-3FBE06943684}'; Name = 'Per-process Mitigation Options'; Binary = 'gpprnext.dll' }
	'{8A28E2C5-8D06-49A4-A08C-632DAA493E17}' = @{ Guid = '{8A28E2C5-8D06-49A4-A08C-632DAA493E17}'; Name = 'Deployed Printer Connections'; Binary = 'gpscript.dll' }
	'{42B5FAAE-6536-11d2-AE5A-0000F87571E3}' = @{ Guid = '{42B5FAAE-6536-11d2-AE5A-0000F87571E3}'; Name = 'Scripts'; Binary = 'gptext.dll' }
	'{fbf687e6-f063-4d9f-9f4f-fd9a26acdd5f}' = @{ Guid = '{fbf687e6-f063-4d9f-9f4f-fd9a26acdd5f}'; Name = 'CP'; Binary = 'gptext.dll' }
	'{FB2CA36D-0B40-4307-821B-A13B252DE56C}' = @{ Guid = '{FB2CA36D-0B40-4307-821B-A13B252DE56C}'; Name = 'Enterprise QoS'; Binary = 'gptext.dll' }
	'{426031c0-0b47-4852-b0ca-ac3d37bfcb39}' = @{ Guid = '{426031c0-0b47-4852-b0ca-ac3d37bfcb39}'; Name = 'QoS Packet Scheduler'; Binary = 'gptext.dll' }
	'{cdeafc3d-948d-49dd-ab12-e578ba4af7aa}' = @{ Guid = '{cdeafc3d-948d-49dd-ab12-e578ba4af7aa}'; Name = 'TCPIP'; Binary = 'hvsigpext.dll' }
	'{9650FDBC-053A-4715-AD14-FC2DC65E8330}' = @{ Guid = '{9650FDBC-053A-4715-AD14-FC2DC65E8330}'; Name = 'Windows Defender Application Guard'; Binary = 'iedkcs32.dll' }
	'{CF7639F3-ABA2-41DB-97F2-81E2C5DBFC5D}' = @{ Guid = '{CF7639F3-ABA2-41DB-97F2-81E2C5DBFC5D}'; Name = 'Internet Explorer Machine Accelerators'; Binary = 'iedkcs32.dll' }
	'{7B849a69-220F-451E-B3FE-2CB811AF94AE}' = @{ Guid = '{7B849a69-220F-451E-B3FE-2CB811AF94AE}'; Name = 'Internet Explorer User Accelerators'; Binary = 'iedkcs32.dll' }
	'{4CFB60C1-FAA6-47f1-89AA-0B18730C9FD3}' = @{ Guid = '{4CFB60C1-FAA6-47f1-89AA-0B18730C9FD3}'; Name = 'Internet Explorer Zonemapping'; Binary = 'Mapsgpprefcl.dll' }
	'{5794DAFD-BE60-433f-88A2-1A31939AC01F}' = @{ Guid = '{5794DAFD-BE60-433f-88A2-1A31939AC01F}'; Name = 'Group Policy Drive'; Binary = 'polstore.dll' }
	'{e437bc1c-aa7d-11d2-a382-00c04f991e27}' = @{ Guid = '{e437bc1c-aa7d-11d2-a382-00c04f991e27}'; Name = 'IP Security'; Binary = 'pwlauncher.dll' }
	'{C34B2751-1CF4-44F5-9262-C3FC39666591}' = @{ Guid = '{C34B2751-1CF4-44F5-9262-C3FC39666591}'; Name = 'Windows To Go Hibernate Options'; Binary = 'pwlauncher.dll' }
	'{BA649533-0AAC-4E04-B9BC-4DBAE0325B12}' = @{ Guid = '{BA649533-0AAC-4E04-B9BC-4DBAE0325B12}'; Name = 'Windows To Go Startup Options'; Binary = 'scecli.dll' }
	'{827D319E-6EAC-11D2-A4EA-00C04F79F83A}' = @{ Guid = '{827D319E-6EAC-11D2-A4EA-00C04F79F83A}'; Name = 'Security'; Binary = 'srchadmin.dll' }
	'{7933F41E-56F8-41d6-A31C-4148A711EE93}' = @{ Guid = '{7933F41E-56F8-41d6-A31C-4148A711EE93}'; Name = 'Windows Search Group Policy Extension'; Binary = 'TsUsbRedirectionGroupPolicyExtension.dll' }
	'{4bcd6cde-777b-48b6-9804-43568e23545d}' = @{ Guid = '{4bcd6cde-777b-48b6-9804-43568e23545d}'; Name = 'Remote Desktop USB Redirection'; Binary = 'tsworkspace.dll' }
	'{4D2F9B6F-1E52-4711-A382-6A8B1A003DE6}' = @{ Guid = '{4D2F9B6F-1E52-4711-A382-6A8B1A003DE6}'; Name = 'RemoteApp und Desktopverbindungen'; Binary = 'wlgpclnt.dll' }
	'{0ACDD40C-75AC-47ab-BAA0-BF6DE7E7FE63}' = @{ Guid = '{0ACDD40C-75AC-47ab-BAA0-BF6DE7E7FE63}'; Name = 'Wireless Group Policy'; Binary = 'AppManagementConfiguration.dll' }
	'{2BFCC077-22D2-48DE-BDE1-2F618D9B476D}' = @{ Guid = '{2BFCC077-22D2-48DE-BDE1-2F618D9B476D}'; Name = 'AppV Policy'; Binary = 'gpprefcl.dll' }
	'{17D89FEC-5C44-4972-B12D-241CAEF74509}' = @{ Guid = '{17D89FEC-5C44-4972-B12D-241CAEF74509}'; Name = 'Group Policy Local Users and Groups'; Binary = 'gpprefcl.dll' }
	'{2A8FDC61-2347-4C87-92F6-B05EB91A201A}' = @{ Guid = '{2A8FDC61-2347-4C87-92F6-B05EB91A201A}'; Name = 'MitigationOptions'; Binary = 'WorkFoldersGPExt.dll' }
	'{4d968b55-cac2-4ff5-983f-0a54603781a3}' = @{ Guid = '{4d968b55-cac2-4ff5-983f-0a54603781a3}'; Name = 'Work Folders'; Binary = 'AppManagementConfiguration.dll' }
	'{00000000-0000-0000-0000-000000000000}' = @{ Guid = '{00000000-0000-0000-0000-000000000000}'; Name = 'Core GPO Engine'; Binary = $null }
	'{0F6B957D-509E-11D1-A7CC-0000F87571E3}' = @{ Guid = '{0F6B957D-509E-11D1-A7CC-0000F87571E3}'; Name = 'Tool Extension GUID (Computer Policy Settings)'; Binary = $null }
	'{0F6B957E-509E-11D1-A7CC-0000F87571E3}' = @{ Guid = '{0F6B957E-509E-11D1-A7CC-0000F87571E3}'; Name = 'Tool Extension GUID (User Policy Settings) – Restrict Run'; Binary = $null }
	'{1612B55C-243C-48DD-A449-FFC097B19776}' = @{ Guid = '{1612B55C-243C-48DD-A449-FFC097B19776}'; Name = 'Preference Tool CSE GUID Data Sources'; Binary = $null }
	'{1B767E9A-7BE4-4D35-85C1-2E174A7BA951}' = @{ Guid = '{1B767E9A-7BE4-4D35-85C1-2E174A7BA951}'; Name = 'Preference Tool CSE GUID Devices'; Binary = $null }
	'{2EA1A81B-48E5-45E9-8BB7-A6E3AC170006}' = @{ Guid = '{2EA1A81B-48E5-45E9-8BB7-A6E3AC170006}'; Name = 'Preference Tool CSE GUID Drives'; Binary = $null }
	'{3060E8CE-7020-11D2-842D-00C04FA372D4}' = @{ Guid = '{3060E8CE-7020-11D2-842D-00C04FA372D4}'; Name = 'Remote Installation Services.'; Binary = $null }
	'{346193F5-F2FD-4DBD-860C-B88843475FD3}' = @{ Guid = '{346193F5-F2FD-4DBD-860C-B88843475FD3}'; Name = 'ConfigMgr User State Management Extension'; Binary = $null }
	'{35141B6B-498A-4CC7-AD59-CEF93D89B2CE}' = @{ Guid = '{35141B6B-498A-4CC7-AD59-CEF93D89B2CE}'; Name = 'Preference Tool CSE GUID Environment Variables'; Binary = $null }
	'{3BAE7E51-E3F4-41D0-853D-9BB9FD47605F}' = @{ Guid = '{3BAE7E51-E3F4-41D0-853D-9BB9FD47605F}'; Name = 'Preference Tool CSE GUID Files'; Binary = $null }
	'{3BFAE46A-7F3A-467B-8CEA-6AA34DC71F53}' = @{ Guid = '{3BFAE46A-7F3A-467B-8CEA-6AA34DC71F53}'; Name = 'Preference Tool CSE GUID Folder Options'; Binary = $null }
	'{3EC4E9D3-714D-471F-88DC-4DD4471AAB47}' = @{ Guid = '{3EC4E9D3-714D-471F-88DC-4DD4471AAB47}'; Name = 'Preference Tool CSE GUID Folders'; Binary = $null }
	'{40B6664F-4972-11D1-A7CA-0000F87571E3}' = @{ Guid = '{40B6664F-4972-11D1-A7CA-0000F87571E3}'; Name = 'Scripts (Startup/Shutdown)'; Binary = $null }
	'{40B66650-4972-11D1-A7CA-0000F87571E3}' = @{ Guid = '{40B66650-4972-11D1-A7CA-0000F87571E3}'; Name = 'Scripts (Logon/Logoff) Run Restriction'; Binary = $null }
	'{47BA4403-1AA0-47F6-BDC5-298F96D1C2E3}' = @{ Guid = '{47BA4403-1AA0-47F6-BDC5-298F96D1C2E3}'; Name = 'Print Policy in PolicyMaker'; Binary = $null }
	'{516FC620-5D34-4B08-8165-6A06B623EDEB}' = @{ Guid = '{516FC620-5D34-4B08-8165-6A06B623EDEB}'; Name = 'Preference Tool CSE GUID Ini Files'; Binary = $null }
	'{53D6AB1D-2488-11D1-A28C-00C04FB94F17}' = @{ Guid = '{53D6AB1D-2488-11D1-A28C-00C04FB94F17}'; Name = 'Certificates Run Restriction'; Binary = $null }
	'{5C935941-A954-4F7C-B507-885941ECE5C4}' = @{ Guid = '{5C935941-A954-4F7C-B507-885941ECE5C4}'; Name = 'Preference Tool CSE GUID Internet Settings'; Binary = $null }
	'{79F92669-4224-476C-9C5C-6EFB4D87DF4A}' = @{ Guid = '{79F92669-4224-476C-9C5C-6EFB4D87DF4A}'; Name = 'Preference Tool CSE GUID Local users and groups'; Binary = $null }
	'{803E14A0-B4FB-11D0-A0D0-00A0C90F574B}' = @{ Guid = '{803E14A0-B4FB-11D0-A0D0-00A0C90F574B}'; Name = 'Computer Restricted Groups'; Binary = $null }
	'{88E729D6-BDC1-11D1-BD2A-00C04FB9603F}' = @{ Guid = '{88E729D6-BDC1-11D1-BD2A-00C04FB9603F}'; Name = 'Folder Redirection'; Binary = $null }
	'{942A8E4F-A261-11D1-A760-00C04FB9603F}' = @{ Guid = '{942A8E4F-A261-11D1-A760-00C04FB9603F}'; Name = 'Software Installation (Computers)'; Binary = $null }
	'{949FB894-E883-42C6-88C1-29169720E8CA}' = @{ Guid = '{949FB894-E883-42C6-88C1-29169720E8CA}'; Name = 'Preference Tool CSE GUID Network Options'; Binary = $null }
	'{9AD2BAFE-63B4-4883-A08C-C3C6196BCAFD}' = @{ Guid = '{9AD2BAFE-63B4-4883-A08C-C3C6196BCAFD}'; Name = 'Preference Tool CSE GUID Power Options'; Binary = $null }
	'{A2E30F80-D7DE-11D2-BBDE-00C04F86AE3B]' = @{ Guid = '{A2E30F80-D7DE-11D2-BBDE-00C04F86AE3B]'; Name = 'Internet Explorer Maintenance policy processing'; Binary = $null }
	'{A2E30F80-D7DE-11D2-BBDE-00C04F86AE3B}' = @{ Guid = '{A2E30F80-D7DE-11D2-BBDE-00C04F86AE3B}'; Name = 'Internet Explorer Branding'; Binary = $null }
	'{A8C42CEA-CDB8-4388-97F4-5831F933DA84}' = @{ Guid = '{A8C42CEA-CDB8-4388-97F4-5831F933DA84}'; Name = 'Preference Tool CSE GUID Printers'; Binary = $null }
	'{B1BE8D72-6EAC-11D2-A4EA-00C04F79F83A}' = @{ Guid = '{B1BE8D72-6EAC-11D2-A4EA-00C04F79F83A}'; Name = 'EFS Recovery'; Binary = $null }
	'{B9CCA4DE-E2B9-4CBD-BF7D-11B6EBFBDDF7}' = @{ Guid = '{B9CCA4DE-E2B9-4CBD-BF7D-11B6EBFBDDF7}'; Name = 'Preference Tool CSE GUID Regional Options'; Binary = $null }
	'{BACF5C8A-A3C7-11D1-A760-00C04FB9603F}' = @{ Guid = '{BACF5C8A-A3C7-11D1-A760-00C04FB9603F}'; Name = 'Software Installation (Users) Run Restriction'; Binary = $null }
	'{BEE07A6A-EC9F-4659-B8C9-0B1937907C83}' = @{ Guid = '{BEE07A6A-EC9F-4659-B8C9-0B1937907C83}'; Name = 'Preference Tool CSE GUID Registry'; Binary = $null }
	'{BFCBBEB0-9DF4-4C0C-A728-434EA66A0373}' = @{ Guid = '{BFCBBEB0-9DF4-4C0C-A728-434EA66A0373}'; Name = 'Preference Tool CSE GUID Network Shares'; Binary = $null }
	'{CAB54552-DEEA-4691-817E-ED4A4D1AFC72}' = @{ Guid = '{CAB54552-DEEA-4691-817E-ED4A4D1AFC72}'; Name = 'Preference Tool CSE GUID Scheduled Tasks'; Binary = $null }
	'{CC5746A9-9B74-4BE5-AE2E-64379C86E0E4}' = @{ Guid = '{CC5746A9-9B74-4BE5-AE2E-64379C86E0E4}'; Name = 'Preference Tool CSE GUID Services'; Binary = $null }
	'{CEFFA6E2-E3BD-421B-852C-6F6A79A59BC1}' = @{ Guid = '{CEFFA6E2-E3BD-421B-852C-6F6A79A59BC1}'; Name = 'Preference Tool CSE GUID Shortcuts'; Binary = $null }
	'{CF848D48-888D-4F45-B530-6A201E62A605}' = @{ Guid = '{CF848D48-888D-4F45-B530-6A201E62A605}'; Name = 'Preference Tool CSE GUID Start Menu'; Binary = $null }
	'{D02B1F72-3407-48AE-BA88-E8213C6761F1}' = @{ Guid = '{D02B1F72-3407-48AE-BA88-E8213C6761F1}'; Name = 'Tool Extension GUID (Computer Policy Settings)'; Binary = $null }
	'{D02B1F73-3407-48AE-BA88-E8213C6761F1}' = @{ Guid = '{D02B1F73-3407-48AE-BA88-E8213C6761F1}'; Name = 'Tool Extension GUID (User Policy Settings)'; Binary = $null }
	'{D76B9641-3288-4F75-942D-087DE603E3EA}' = @{ Guid = '{D76B9641-3288-4F75-942D-087DE603E3EA}'; Name = 'AdmPwd (LAPS)'; Binary = $null }
	'{F0DB2806-FD46-45B7-81BD-AA3744B32765}' = @{ Guid = '{F0DB2806-FD46-45B7-81BD-AA3744B32765}'; Name = 'Policy Maker'; Binary = $null }
	'{F17E8B5B-78F2-49A6-8933-7B767EDA5B41}' = @{ Guid = '{F17E8B5B-78F2-49A6-8933-7B767EDA5B41}'; Name = 'Policy Maker'; Binary = $null }
	'{F27A6DA8-D22B-4179-A042-3D715F9E75B5}' = @{ Guid = '{F27A6DA8-D22B-4179-A042-3D715F9E75B5}'; Name = 'Policy Maker'; Binary = $null }
	'{F581DAE7-8064-444A-AEB3-1875662A61CE}' = @{ Guid = '{F581DAE7-8064-444A-AEB3-1875662A61CE}'; Name = 'Policy Maker'; Binary = $null }
	'{F648C781-42C9-4ED4-BB24-AEB8853701D0}' = @{ Guid = '{F648C781-42C9-4ED4-BB24-AEB8853701D0}'; Name = 'Policy Maker'; Binary = $null }
	'{F6E72D5A-6ED3-43D9-9710-4440455F6934}' = @{ Guid = '{F6E72D5A-6ED3-43D9-9710-4440455F6934}'; Name = 'Policy Maker'; Binary = $null }
	'{FC715823-C5FB-11D1-9EEF-00A0C90347FF}' = @{ Guid = '{FC715823-C5FB-11D1-9EEF-00A0C90347FF}'; Name = 'Internet Explorer Maintenance Extension protocol'; Binary = $null }
	'{FD2D917B-6519-4BF7-8403-456C0C64312F}' = @{ Guid = '{FD2D917B-6519-4BF7-8403-456C0C64312F}'; Name = 'Policy Maker'; Binary = $null }
	'{FFC64763-70D2-45BC-8DEE-7ACAF1BA7F89}' = @{ Guid = '{FFC64763-70D2-45BC-8DEE-7ACAF1BA7F89}'; Name = 'Policy Maker'; Binary = $null }
}

# Custom Rules to compare settings
$script:_GPComparisonPolicies = @{}