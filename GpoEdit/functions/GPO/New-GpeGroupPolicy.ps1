function New-GpeGroupPolicy {
	<#
	.SYNOPSIS
		Creates a Group Policy object.

	.DESCRIPTION
		Creates a Group Policy object with the specified display name in the current domain, through a selected domain controller, or in one or more remote sessions.

	.PARAMETER Name
		Display name of the Group Policy object to create.
		The target domain may not already have a GPO of that name.

	.PARAMETER Server
		Domain or domain controller through which to create the Group Policy object.
		Defaults to the PDC Emulator is specifying a Domain.

	.PARAMETER Credential
		Credential used to resolve and connect to the specified server.

	.PARAMETER Session
		Remote sessions in which to create the Group Policy object.
		Expects to be a session to a Domain Controller.

	.EXAMPLE
		PS C:\> New-GpeGroupPolicy -Name 'Workstation Baseline'

		Creates a Group Policy object named 'Workstation Baseline' in the current domain.
	#>
	[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSUseShouldProcessForStateChangingFunctions", "")]
	[CmdletBinding()]
	param (
		[Parameter(Mandatory = $true)]
		[string]
		$Name,

		[string]
		$Server,
		
		[PSCredential]
		$Credential,
		
		[System.Management.Automation.Runspaces.PSSession[]]
		$Session
	)
	begin {
		#region Remote Code
		$code = {
			param (
				$Name
			)
			try { Add-Type -AssemblyName 'Microsoft.GroupPolicy.Management.Interop' -ErrorAction Stop }
			catch { Add-Type -Path 'C:\Windows\Microsoft.Net\assembly\GAC_64\Microsoft.GroupPolicy.Management.Interop\*\Microsoft.GroupPolicy.Management.Interop.dll' -ErrorAction Stop }
			
			$dc = [System.DirectoryServices.ActiveDirectory.Domain]::GetCurrentDomain().PdcRoleOwner
			if (-not $dc) {
				$ctx = [System.DirectoryServices.ActiveDirectory.DirectoryContext]::new([System.DirectoryServices.ActiveDirectory.DirectoryContextType]::DirectoryServer, $env:COMPUTERNAME)
				$dc = [System.DirectoryServices.ActiveDirectory.DomainController]::GetDomainController($ctx)
			}

			#region Collect AD Metadata
			$searcher = [System.DirectoryServices.DirectorySearcher]::new()
			$searcher.SearchRoot = [System.DirectoryServices.DirectoryEntry]::new("LDAP://$dc")
			$searcher.Filter = '(objectCategory=domainDNS)'
			$null = $searcher.PropertiesToLoad.Add('distinguishedName')
			$dFound = $searcher.FindOne()
			$domain = $dfound.Path -replace '^.+?DC=' -replace ',DC=', '.'
			$searcher.Filter = "(&(objectCategory=groupPolicyContainer)(displayName=$Name))"
			$null = $searcher.PropertiesToLoad.Clear()
			$null = $searcher.PropertiesToLoad.Add('displayName')
			$found = $searcher.FindOne()
			#endregion Collect AD Metadata

			if ($found) {
				[PSCustomObject]@{
					Domain  = $domain
					GpoName = $Name
					Success = $false
					Error   = "GPO $Name already exists!"
				}
				return
			}

			$gpo = [Microsoft.GroupPolicy.GroupPolicyObject]::new()
			try {
				$gpo.CreateNew([System.DirectoryServices.ActiveDirectory.Domain]::GetCurrentDomain(), $Name, $false, $true)
				
				[PSCustomObject]@{
					Domain  = $domain
					GpoName = $Name
					Success = $true
					Error   = $null
				}
				return
			}
			catch {
				[PSCustomObject]@{
					Domain  = $domain
					GpoName = $Name
					Success = $false
					Error   = $_
				}
				return
			}
		}
		#endregion Remote Code
	}
	process {
		if ($Session) {
			$results = Invoke-Command -Session $Session -ScriptBlock $code -ArgumentList $Name
			foreach ($result in $results) {
				if ($result.Success) { continue }
				Write-Error $result.Error -TargetObject $result.Domain
			}
		}

		if ($Server) {
			$targetDC = Resolve-DomainController -Server $Server -Credential $Credential
			$param = @{ ComputerName = $targetDC }
			if ($Credential) { $param.Credential = $Credential }

			$result = Invoke-Command @param -ScriptBlock $code -ArgumentList $Name
			if ($result.Success) { return }
			Write-Error $result.Error -TargetObject $result.Domain
		}

		if ($Session -or $Server) { return }

		$result = Invoke-Command -ScriptBlock $code -ArgumentList $Name
		if ($result.Success) { return }
		Write-Error $result.Error -TargetObject $result.Domain
	}
}