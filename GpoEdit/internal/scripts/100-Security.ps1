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