function Remove-GpeSecuritySetting {
	<#
	.SYNOPSIS
		Removes a security setting from Group Policy objects.

	.DESCRIPTION
		Removes a named entry from a section of each supplied Group Policy object's security template. Empty sections are removed before the template is written back.

	.PARAMETER GpObject
		Group Policy objects from which to remove the security setting.

	.PARAMETER Type
		Name of the security template section containing the setting.

	.PARAMETER Name
		Name of the security setting to remove.

	.EXAMPLE
		PS C:\> Get-GpeGroupPolicy -Name 'Domain Security' | Remove-GpeSecuritySetting -Type 'System Access' -Name 'MinimumPasswordLength'

		Removes MinimumPasswordLength from the System Access section of the Domain Security policy template.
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
		$Name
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
				return
			}

			if (-not (Test-Path -Path $secPolPath)) {
				return
			}
			$data = Read-IniFile -Path $secPolPath -Encoding $encoding -AllowEmpty -HeaderOverride $script:_SecurityIniReadOverrides
			
			if (-not $data[$Type]) { return }
			if (-not $data[$Type].Keys -contains $Name) { return }

			$data[$Type].Remove($Name)
			if ($data[$Type].Count -lt 1) {
				$data.Remove($Type)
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