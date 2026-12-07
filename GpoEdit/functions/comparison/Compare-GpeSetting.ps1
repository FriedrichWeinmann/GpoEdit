function Compare-GpeSetting {
	<#
	.SYNOPSIS
		Compares settings from two Group Policy objects.

	.DESCRIPTION
		Compares settings by identity and reports settings missing from either side or having different values.
		Registered comparison policies can supply custom comparison logic or dictionary keys to ignore.
		Results identify the setting, comparison type, values, and source policies on both sides.
		Equal settings are omitted unless IncludeEqual is specified.

	.PARAMETER SettingsA
		Settings for side A, such as objects returned by Get-GpeSetting.
		When supplied, these settings take precedence over PolicyNameA.

	.PARAMETER SettingsB
		Settings for side B, such as objects returned by Get-GpeSetting.
		When supplied, these settings take precedence over PolicyNameB.

	.PARAMETER IncludeEqual
		Includes settings whose values are equal on both sides.

	.PARAMETER ExcludeDifferent
		Suppresses settings with different values or missing from either side.
		Combine with IncludeEqual to return only equal settings.

	.PARAMETER PolicyNameA
		Name of the Group Policy object to lookup for side A when SettingsA is not supplied.

	.PARAMETER SessionA
		Remote GpoEdit session to use when resolving the policy and settings for side A.
		Establish a GpoEdit session using New-GpeSession.

	.PARAMETER PolicyNameB
		Name of the Group Policy object to lookup for side B when SettingsB is not supplied.

	.PARAMETER SessionB
		Remote GpoEdit session to use when resolving the policy and settings for side B.
		Establish a GpoEdit session using New-GpeSession.

	.EXAMPLE
		PS C:\> Compare-GpeSetting -SettingsA (Get-GpeSetting -GpName 'Workstations - Baseline') -SettingsB (Get-GpeSetting -GpName 'Workstations - Production')

		Retrieves settings from the baseline and production Group Policy objects and supplies them for comparison.
		The current implementation raises a parameter-binding error rather than returning comparison results.
	#>
	[CmdletBinding()]
	param (
		$SettingsA,
		
		$SettingsB,

		[switch]
		$IncludeEqual,

		[switch]
		$ExcludeDifferent,

		[string]
		$PolicyNameA,
		
		[System.Management.Automation.Runspaces.PSSession]
		$SessionA,

		[string]
		$PolicyNameB,
		
		[System.Management.Automation.Runspaces.PSSession]
		$SessionB
	)
	begin {
		function Resolve-Setting {
			[CmdletBinding()]
			param (
				[AllowNull()]
				$Settings,

				[AllowNull()]
				[string]
				$PolicyName,

				[AllowNull()]
				[System.Management.Automation.Runspaces.PSSession]
				$Session,

				[ValidateSet('SideA','SideB')]
				[string]
				$Side
			)

			if ($Settings) { return $Settings }

			if (-not $PolicyName) { throw "Neither settings nor Policy Name specified for $($Side)"}

			$param = @{ }
			if ($Session) { $param.Session = $Session }

			$policy = Get-GpeGroupPolicy -Name $PolicyName @param
			if (-not $policy) { throw "Policy $PolicyName on $Side not found!" }
			if (@($policy).Count -gt 1) { throw "Policy $PolicyName on $Side resolved to more than one policy!"}

			Get-GpeSetting @param -GpObject $policy
		}

		function New-Result {
			[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSUseShouldProcessForStateChangingFunctions", "")]
			[CmdletBinding()]
			param (
				[string]
				$Identity,

				[ValidateSet('MissingA', 'MissingB', 'Equal', 'NotEqual')]
				[string]
				$Type,

				$Difference,

				$SettingA,

				$SettingB
			)

			[PSCustomObject]@{
				PSTypeName = 'GpoEdit.SettingDelta'
				Identity   = $Identity
				Type       = $Type
				Difference = $Difference
				ValueA     = $SettingA.Value
				ValueB     = $SettingB.Value
				SettingA   = $SettingA
				SettingB   = $SettingB
				DomainA    = $SettingA.Domain
				DomainB    = $SettingB.Domain
				PolicyA    = $SettingA.PolicyName
				PolicyB    = $SettingB.PolicyName
			}
		}
	}
	process {
		try {
			$effectiveA = Resolve-Setting -Settings $SettingsA -PolicyName $PolicyNameA -Session $SessionA -Side SideA
			$effectiveB = Resolve-Setting -Settings $SettingsB -PolicyName $PolicyNameB -Session $SessionB -Side SideB
		}
		catch {
			throw
			return
		}

		foreach ($setting in $effectiveA) {
			if ($setting.Identity -notin $effectiveB.Identity) {
				if ($ExcludeDifferent) { continue }
				New-Result -Identity $setting.Identity -Type MissingB -Difference $setting.Value -SettingA $setting
				continue
			}

			$matchingB = $effectiveB | Where-Object Identity -EQ $setting.Identity
			$resultDef = @{
				Identity = $setting.Identity
				SettingA = $setting
				SettingB = $matchingB
			}

			#region Applicable Comparison Policy
			$policy = $script:_GPComparisonPolicies["$($setting.Provider):$($setting.Type)"]
			if ($policy.Comparer) {
				$changes = $Null
				try { $changes = & $policy.Comparer $setting $matchingB }
				catch {
					Write-Error "Error processing comparison logic for $($setting.Provider) > $($setting.Type) against $($setting.Identity): $_" -TargetObject $setting
					continue
				}
				if ($null -eq $changes) {
					if ($IncludeEqual) { New-Result @resultDef -Type Equal }
					continue
				}

				if (-not $ExcludeDifferent) { New-Result @resultDef -Type 'NotEqual' -Difference $changes }
				continue
			}
			#endregion Applicable Comparison Policy

			if ($setting.Value -eq $matchingB.Value) {
				if ($IncludeEqual) { New-Result @resultDef -Type Equal }
				continue
			}

			if ($null -eq $setting.Value) {
				if (-not $ExcludeDifferent) { New-Result @resultDef -Type 'NotEqual' -Difference $matchingB.Value }
				continue
			}
			if ($null -eq $matchingB.Value) {
				if (-not $ExcludeDifferent) { New-Result @resultDef -Type 'NotEqual' -Difference $setting.Value }
				continue
			}

			if ($setting.Value -as [hashtable] -and $matchingB.Value -as [hashtable]) {
				$changes = @()
				foreach ($pair in $setting.Value.GetEnumerator()) {
					if ($pair.Key -in $policy.KeysToIgnore) { continue }
					if ($matchingB.Value[$pair.Key] -ne $pair.Value) {
						$changes += [PSCustomObject]@{ Name = $pair.Key; A = $pair.Value; B = $matchingB.Value[$pair.Key] }
					}
				}
				foreach ($pair in $matchingB.Value.GetEnumerator()) {
					if ($setting.Value.Contains($pair.Key)) { continue }
					if ($pair.Key -in $policy.KeysToIgnore) { continue }
					$changes += [PSCustomObject]@{ Name = $pair.Key; A = $null; B = $pair.Value }
				}

				if (-not $changes) {
					if ($IncludeEqual) { New-Result @resultDef -Type Equal }
					continue
				}

				if (-not $ExcludeDifferent) { New-Result @resultDef -Type 'NotEqual' -Difference $changes }
				continue
			}

			# If all else didn't match, things are just different
			if ($ExcludeDifferent) { continue }
			New-Result @resultDef -Type 'NotEqual'
		}

		if ($ExcludeDifferent) { return }

		foreach ($setting in $effectiveB) {
			# If we have a match, we already processed the difference above
			if ($setting.Identity -in $effectiveA.Identity) { continue }

			New-Result -Identity $setting.Identity -Type MissingA -Difference $setting.Value -SettingB $setting
		}
	}
}