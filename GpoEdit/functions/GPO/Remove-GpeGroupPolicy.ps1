function Remove-GpeGroupPolicy {
	<#
	.SYNOPSIS
		Removes a Group Policy object.

	.DESCRIPTION
		Finds a Group Policy object by ID or display name and deletes it in the current domain, through a selected domain controller, or in one or more remote sessions. A missing object is treated as already removed.

	.PARAMETER ID
		Directory ID of the Group Policy object to remove.

	.PARAMETER Name
		Display name of the Group Policy object to remove.

	.PARAMETER Server
		Domain or domain controller through which to remove the Group Policy object.

	.PARAMETER Credential
		Credential used to resolve and connect to the specified server.

	.PARAMETER Session
		Remote sessions in which to remove the Group Policy object.
		Expects to be a session to a Domain Controller.

	.EXAMPLE
		PS C:\> Get-GpeGroupPolicy -Name 'Obsolete Policy' | Remove-GpeGroupPolicy

		Removes the Group Policy object returned for 'Obsolete Policy' by passing its ID through the pipeline.
	#>
	[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSUseShouldProcessForStateChangingFunctions", "")]
	[CmdletBinding(DefaultParameterSetName = 'ByID')]
	param (
		[Parameter(Mandatory = $true, ValueFromPipelineByPropertyName = $true, ValueFromPipeline = $true, ParameterSetName = 'ByID')]
		[string]
		$ID,

		[Parameter(Mandatory = $true, ValueFromPipelineByPropertyName = $true, ParameterSetName = 'ByName')]
		[Alias('DisplayName')]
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
		#region Code
		$code = {
			param (
				$ID,
				$Name
			)

			try { Add-Type -AssemblyName 'Microsoft.GroupPolicy.Management.Interop' -ErrorAction Stop }
			catch { Add-Type -Path 'C:\Windows\Microsoft.Net\assembly\GAC_64\Microsoft.GroupPolicy.Management.Interop\*\Microsoft.GroupPolicy.Management.Interop.dll' -ErrorAction Stop }
			
			$dc = [System.DirectoryServices.ActiveDirectory.Domain]::GetCurrentDomain().PdcRoleOwner
			if (-not $dc) {
				$ctx = [System.DirectoryServices.ActiveDirectory.DirectoryContext]::new([System.DirectoryServices.ActiveDirectory.DirectoryContextType]::DirectoryServer, $env:COMPUTERNAME)
				$dc = [System.DirectoryServices.ActiveDirectory.DomainController]::GetDomainController($ctx)
			}

			$searcher = [System.DirectoryServices.DirectorySearcher]::new()
			$searcher.SearchRoot = [System.DirectoryServices.DirectoryEntry]::new("LDAP://$dc")
			$searcher.Filter = '(objectCategory=domainDNS)'
			$null = $searcher.PropertiesToLoad.Add("distinguishedName")
			$dFound = $searcher.FindOne()
			$domain = $dfound.Path -replace '^.+?DC=' -replace ',DC=', '.'
			$searcher.SearchRoot = [System.DirectoryServices.DirectoryEntry]::new("LDAP://$dc")
			if ($ID) { $searcher.Filter = "(&(objectCategory=groupPolicyContainer)(CN=$ID))" }
			else { $searcher.Filter = "(&(objectCategory=groupPolicyContainer)(displayName=$Name))" }
			$null = $searcher.PropertiesToLoad.Clear()
			$null = $searcher.PropertiesToLoad.Add("displayName")
			$null = $searcher.PropertiesToLoad.Add("CN")
			$found = $searcher.FindOne()

			if (-not $found) {
				[PSCustomObject]@{
					Domain  = $domain
					GpoID   = $ID
					GpoName = $Name
					Success = $true
					Error   = $null
				}
				return
			}

			try {
				$gpo = [Microsoft.GroupPolicy.GroupPolicyObject]::new()
				$gpo.OpenDSGpo($dc, $($found.Properties.cn), $false, $false)
				$gpo.Delete()
				[PSCustomObject]@{
					Domain  = $domain
					GpoID   = $($found.Properties.cn)
					GpoName = $($found.Properties.displayName)
					Success = $true
					Error   = $null
				}
				return
			}
			catch {
				[PSCustomObject]@{
					Domain  = $domain
					GpoID   = $($found.Properties.cn)
					GpoName = $($found.Properties.displayName)
					Success = $false
					Error   = $_
				}
				return
			}
		}
		#endregion Code
	}
	process {
		if ($Session) {
			$results = Invoke-Command -Session $Session -ScriptBlock $code -ArgumentList $ID, $Name
			foreach ($result in $results) {
				if ($result.Success) { continue }
				Write-Error $result.Error -TargetObject $result.Domain
			}
		}

		if ($Server) {
			$targetDC = Resolve-DomainController -Server $Server -Credential $Credential
			$param = @{ ComputerName = $targetDC }
			if ($Credential) { $param.Credential = $Credential }

			$result = Invoke-Command @param -ScriptBlock $code -ArgumentList $ID, $Name
			if ($result.Success) { return }
			Write-Error $result.Error -TargetObject $result.Domain
		}

		if ($Session -or $Server) { return }

		$result = Invoke-Command -ScriptBlock $code -ArgumentList $ID, $Name
		if ($result.Success) { return }
		Write-Error $result.Error -TargetObject $result.Domain
	}
}