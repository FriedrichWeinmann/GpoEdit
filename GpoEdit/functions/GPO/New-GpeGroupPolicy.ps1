function New-GpeGroupPolicy {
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