function Set-GpeSecuritySetting {
	<#
	.SYNOPSIS
		Sets a security setting in Group Policy objects.

	.DESCRIPTION
		Creates or updates a named entry in a section of each supplied Group Policy object's security template. Account identifiers for Privilege Rights entries are normalized with the required prefix.

	.PARAMETER GpObject
		Group Policy objects in which to set the security setting.

	.PARAMETER Type
		Name of the security template section containing the setting.

	.PARAMETER Name
		Name of the security setting to set.

	.PARAMETER Value
		Value to assign. Empty strings, empty collections, and null values are accepted.

	.EXAMPLE
		PS C:\> Get-GpeGroupPolicy -Name 'Domain Security' | Set-GpeSecuritySetting -Type 'System Access' -Name 'MinimumPasswordLength' -Value 14

		Sets MinimumPasswordLength to 14 in the Domain Security policy template.
	#>
	[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSUseShouldProcessForStateChangingFunctions", "")]
	[CmdletBinding()]
	param (
		[Parameter(ValueFromPipeline = $true)]
		$GpObject,

		[Parameter(Mandatory = $true)]
		[string]
		$Type,
		
		[Parameter(Mandatory = $true)]
		[string]
		$Name,
		
		[Parameter(Mandatory = $true)]
		[AllowEmptyCollection()]
		[AllowEmptyString()]
		[AllowNull()]
		$Value
	)
	begin {
		$dc = [System.DirectoryServices.ActiveDirectory.Domain]::GetCurrentDomain().PdcRoleOwner
		if (-not $dc) {
			$ctx = [System.DirectoryServices.ActiveDirectory.DirectoryContext]::new([System.DirectoryServices.ActiveDirectory.DirectoryContextType]::DirectoryServer, $env:COMPUTERNAME)
			$dc = [System.DirectoryServices.ActiveDirectory.DomainController]::GetDomainController($ctx)
		}

		$encoding = [System.Text.Encoding]::GetEncoding("UTF-16LE")
	}
	process {
		foreach ($object in $GpObject) {
			if (-not $object.Path) {
				Write-Error "No path found on input object: $object" -TargetObject $object
				continue
			}
			if (-not (Test-Path -Path $object.Path)) {
				Write-Error "Path not found on GPO: $object - $($object.Path)" -TargetObject $object
				continue
			}

			$secPolDirectory = Join-Path -Path $object.Path -ChildPath 'Machine\Microsoft\Windows NT\SecEdit'
			$secPolPath = Join-Path -Path $secPolDirectory -ChildPath 'GptTmpl.inf'

			if (-not (Test-Path -Path $secPolDirectory)) {
				$null = New-Item -Path $secPolDirectory -ItemType Directory -Force
			}

			if (Test-Path -Path $secPolPath) {
				$data = Read-IniFile -Path $secPolPath -Encoding $encoding -AllowEmpty -HeaderOverride $script:_SecurityIniReadOverrides
			}
			else {
				$data = [ordered]@{
					Unicode = [ordered]@{
						Unicode = 'yes'
					}
					Version = [ordered]@{
						signature = '"$CHICAGO$"'
						Revision  = 1
					}
				}
			}

			if (-not $data[$Type]) { $data[$Type] = [ordered]@{ } }

			switch ($Type) {
				'Privilege Rights' {
					$values = foreach ($entry in $Value -split ",") {
						$stringValue = "$entry".Trim()
						if (-not $stringValue) { $stringValue }
						elseif ($stringValue -match '^\*') { $stringValue }
						else { "*$stringValue" }
					}
					$data[$Type][$Name] = $values -join ',' -replace ',,', ',' -replace '^,|,$'
				}
				default { $data[$Type][$Name] = $Value }
			}

			try {
				Write-IniFile -Data $data -Path $secPolPath -Encoding $encoding -Config $script:_SecurityConfig -HeaderOverride $script:_SecurityIniWriteOverrides

				$gpo = [Microsoft.GroupPolicy.GroupPolicyObject]::new()
				$gpo.OpenDSGpo($dc, $object.ID, $false, $true)
				# Increments the GPO version and registers the CSE, so that clients apply the change
				$gpo.Save(
					$true, # Yes, this is a Machine Policy. We do not support User-mode security settings, which are marginal at best
					$true, # Yes, we do not want to undo the last add
					'{827D319E-6EAC-11D2-A4EA-00C04F79F83A}', # The ID of the Security Extension
					$script:_ModuleGUID # The ID of the editor that did the change
				)
				$gpo.Dispose()
			}
			catch {
				Write-Error "Failed to update GPO $($object.DisplayName) ($($object.ID)): Security > $Name : $Value | $_" -TargetObject$object
			}
		}
	}
}