function Remove-GpeGroupPolicy {
	<#
	.SYNOPSIS
		Removes a Group Policy object.

	.DESCRIPTION
		Finds a Group Policy object by ID or display name and deletes it in the current domain, through a selected domain controller, or in one or more remote sessions.
		A missing object is treated as already removed and will not cause an error.

	.PARAMETER ID
		Directory ID or Name of the Group Policy object to remove.

	.PARAMETER Server
		Domain or domain controller through which to remove the Group Policy object.

	.PARAMETER Credential
		Credential used to resolve and connect to the specified server.

	.PARAMETER Session
		Remote sessions in which to remove the Group Policy object.
		Expects to be a session to a Domain Controller.

	.PARAMETER PassThru
		Return results objects for the changes applied.
		Mostly useful for troubleshooting in remoting situaitons.

	.EXAMPLE
		PS C:\> Get-GpeGroupPolicy -Name 'Obsolete Policy' | Remove-GpeGroupPolicy

		Removes the Group Policy object returned for 'Obsolete Policy' by passing its ID through the pipeline.

	.EXAMPLE
		PS C:\> Remove-GpeGroupPolicy -ID 'Obsolete Policy' -Server 'contoso.com'

		Removes 'Obsolete Policy' in contoso.com through a remote connection to its PDC Emulator.

	.EXAMPLE
		PS C:\> $session = New-PSSession -ComputerName 'dc01.contoso.com'
		PS C:\> Remove-GpeGroupPolicy -ID 'Obsolete Policy' -Session $session -PassThru

		Removes 'Obsolete Policy' in the domain of the remote session and returns a result object reporting the outcome.
	#>
	[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '')]
	[CmdletBinding(DefaultParameterSetName = 'Default')]
	param (
		[Parameter(Mandatory = $true, ValueFromPipelineByPropertyName = $true, ValueFromPipeline = $true)]
		[Alias('DisplayName')]
		[Alias('Name')]
		[string]
		$ID,

		[Parameter(Mandatory = $true, ParameterSetName = 'Server')]
		[string]
		$Server,
		
		[Parameter(ParameterSetName = 'Server')]
		[PSCredential]
		$Credential,
		
		[Parameter(Mandatory = $true, ParameterSetName = 'Session')]
		[System.Management.Automation.Runspaces.PSSession[]]
		$Session,

		[switch]
		$PassThru
	)
	begin {
		#region Code
		$code = {
			param (
				$Data
			)

			#region Boilerplate
			$ID = $Data.ID

			$result = [PSCustomObject]@{
				Domain  = $null
				GpoID   = ''
				GpoName = ''
				Success = $false
				Error   = $null
			}

			trap {
				$result.Success = $false
				$result.Error = $_
				return $result
			}

			#region Resolve Conversation Partner
			try { Add-Type -AssemblyName 'Microsoft.GroupPolicy.Management.Interop' -ErrorAction Stop }
			catch { Add-Type -Path 'C:\Windows\Microsoft.Net\assembly\GAC_64\Microsoft.GroupPolicy.Management.Interop\*\Microsoft.GroupPolicy.Management.Interop.dll' -ErrorAction Stop }
			
			$dc = [System.DirectoryServices.ActiveDirectory.Domain]::GetCurrentDomain().PdcRoleOwner
			if (-not $dc) {
				$ctx = [System.DirectoryServices.ActiveDirectory.DirectoryContext]::new([System.DirectoryServices.ActiveDirectory.DirectoryContextType]::DirectoryServer, $env:COMPUTERNAME)
				$dc = [System.DirectoryServices.ActiveDirectory.DomainController]::GetDomainController($ctx)
			}
			#endregion Resolve Conversation Partner
			
			#region Resolve Domain
			$searcher = [System.DirectoryServices.DirectorySearcher]::new()
			$searcher.SearchRoot = [System.DirectoryServices.DirectoryEntry]::new("LDAP://$dc")
			$searcher.Filter = '(objectCategory=domainDNS)'
			$null = $searcher.PropertiesToLoad.Add('distinguishedName')
			$dFound = $searcher.FindOne()
			$result.Domain = $dfound.Path -replace '^.+?DC=' -replace ',DC=', '.'
			#endregion Resolve Domain

			#endregion Boilerplate

			if ($ID -as [guid]) {
				$gpoID = '{{{0}}}' -f ($ID -as [guid])
				$result.GpoID = $gpoID
				$gpoName = ''
				$searcher.Filter = "(&(objectCategory=groupPolicyContainer)(CN=$gpoID))"
			}
			else {
				$gpoID = ''
				$gpoName = $ID
				$result.GpoName = $gpoName
				$searcher.Filter = "(&(objectCategory=groupPolicyContainer)(displayName=$gpoName))"
			}

			$null = $searcher.PropertiesToLoad.Clear()
			$null = $searcher.PropertiesToLoad.Add('displayName')
			$null = $searcher.PropertiesToLoad.Add('CN')
			$found = $searcher.FindOne()

			if (-not $found) {
				$result.Success = $true
				$result.Error = 'Object not found'
				return $result
			}
			$result.GpoName = $($found.Properties.displayName)
			$result.GpoID = $($found.Properties.cn)

			try {
				$gpo = [Microsoft.GroupPolicy.GroupPolicyObject]::new()
				$gpo.OpenDSGpo($dc, $result.GpoID, $false, $false)
				$gpo.Delete()
				$result.Success = $true
				
				return $result
			}
			catch {
				$result.Error = $_
				return $result
			}
		}
		#endregion Code
	}
	process {
		$data = @{
			ID = $ID
		}

		$param = @{}
		if ($Session) {
			$param = @{ Session = $Session }
		}
		if ($Server) {
			$targetDC = Resolve-DomainController -Server $Server -Credential $Credential
			$param = @{ ComputerName = $targetDC }
			if ($Credential) { $param.Credential = $Credential }
		}
		$results = Invoke-Command @param -ScriptBlock $code -ArgumentList $data
		foreach ($result in $results) {
			if ($PassThru) { $result }
			if ($result.Success) { continue }
			Write-Error $result.Error -TargetObject $result.Domain
		}
	}
}