$script:_SecurityConfig = @{
	Order   = @{
		# The Sections to write first (and in this order)
		First        = @('Unicode', 'Version')

		# Whether to write the sections not in First and Last in an alphabetical order, rather than in the provided order
		Alphabetical = $true

		# The Sections to write last (and in this order)
		Last         = @()
	}
	# Default Settings for sections
	Default = @{
		# Whether to put a space around the "="
		Space          = $true
		# Whether values in this section should be added in alphabetical order or not
		Alphabetical   = $false
		# Whether to add an empty line between values
		ExtraLinebreak = $false
		# Whether to add an empty line at the end of a section
		SpaceAfter     = $false
	}
	Types   = @{
		<#
				Space: Whether to put a space around the "=" (default: Yes)
				Alphabetical: Whether values in this section should be added in alphabetical order or not (default: No)
				ExtraLinebreak: Whether to add an empty line between values (default: No)
				#>
		Unicode            = @{
			Space = $false
		}
		Version            = @{
			Space = $false
		}
		'System Access'    = @{
			Space        = $true
			Alphabetical = $true
		}
		'Kerberos Policy'  = @{
			Space        = $true
			Alphabetical = $true
		}
		'Event Audit'      = @{
			Space        = $true
			Alphabetical = $true
		}
		'System Log'       = @{
			Space        = $true
			Alphabetical = $true
		}
		'Registry Values'  = @{
			Space        = $false
			Alphabetical = $true
		}
		'Privilege Rights' = @{
			Space        = $false
			Alphabetical = $true
		}
	}
}

$script:_SecurityIniReadOverrides = @{
	'Service General Setting' = {
		param (
			$Line,
			$Result
		)

		$statusMap = @{
			'2' = 'Automatic'
			'3' = 'Manual'
			'4' = 'Disabled'
		}

		$service, $status, $sddl = $Line -split ",", 3
		$statusAct = $statusMap[$status]
		if (-not $statusAct) { $statusAct = $status }

		$rights = $null
		$audit = $null
		if ($sddl.Trim('"')) {
			$acl = [System.Security.AccessControl.FileSecurity]::new()
			$acl.SetSecurityDescriptorSddlForm($sddl.Trim('"'))
			$rights = $acl.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier])
			$audit = $acl.GetAuditRules($true, $true, [System.Security.Principal.SecurityIdentifier])
		}

		$Result[$service.Trim('"')] = [ordered]@{
			Service = $service.Trim('"')
			Status  = $statusAct
			Rights  = $rights
			Audit   = $audit
			Sddl    = $sddl.Trim('"')
		}
	}
}

$script:_SecurityIniWriteOverrides = @{
	'Service General Setting' = {
		param (
			$Name,
			$Value,
			$Joiner
		)

		# In Case somebody specifies the raw value
		if ($Value -is [string]) { return $Value }

		if (-not $Value.Service -or -not $Value.Status) { throw "Invalid settings, 'Service' and 'Status' must be specified!" }

		$statusMap = @{
			Automatic = 2
			Manual    = 3
			Disabled  = 4
		}
		$statusCode = $statusMap[$Value.Status]
		if ($Value.Status -as [int]) { $statusCode = $Value.Status }
		if (-not $statusCode) {
			Write-Error "Service Status for service '$($Value.Service)': '$($Value.Status)' is not recognized as a legal status, defaulting to 'Automatic (2)'!"
			$statusCode = 2
		}
				
		$sddlString = ''
		if ($Value.Sddl) { $sddlString = $Value.Sddl }
		elseif ($Value.Rights) {
			$acl = [System.Security.AccessControl.FileSecurity]::new()
			foreach ($right in $Value.Rights) { $acl.AddAccessRule($right) }
			foreach ($rule in $Value.Audit) { $acl.AddAuditRule($rule) }
			$sddlString = $acl.GetSecurityDescriptorSddlForm('Access,Audit')
		}

		'"{0}",{1},"{2}"' -f $Value.Service, $statusCode, $sddlString
	}
}

Register-GpeComparisonPolicy -Provider Security -Type 'Service General Setting' -KeysToIgnore Rights,Audit