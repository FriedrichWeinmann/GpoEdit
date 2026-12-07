function New-GpeGroupPolicy {
	<#
	.SYNOPSIS
		Creates a Group Policy object.

	.DESCRIPTION
		Creates a Group Policy object with the specified display name in the current domain, through a selected domain controller, or in one or more remote sessions.

	.PARAMETER Name
		Display name of the Group Policy object to create.
		The target domain may not already have a GPO of that name.

	.PARAMETER Comment
		The comment to assign to the GPO.

	.PARAMETER Sections
		What sections to enable on the GPO.
		Supports:
		- User - Enable user settings
		- Computer - Enable computer settings
		- None - disable both

		Defaults to: User, Computer

	.PARAMETER Server
		Domain or domain controller through which to create the Group Policy object.
		Defaults to the PDC Emulator is specifying a Domain.

	.PARAMETER Credential
		Credential used to resolve and connect to the specified server.

	.PARAMETER Session
		Remote sessions in which to create the Group Policy object.
		Expects to be a session to a Domain Controller.

	.PARAMETER PassThru
		Return result objects for the changes applied.
		Mostly useful for troubleshooting in remoting situaitons.

	.EXAMPLE
		PS C:\> New-GpeGroupPolicy -Name 'Workstation Baseline'

		Creates a Group Policy object named 'Workstation Baseline' in the current domain.

	.EXAMPLE
		PS C:\> New-GpeGroupPolicy -Name 'Workstation Baseline' -Server 'contoso.com' -Sections Computer

		Creates 'Workstation Baseline' in contoso.com through a remote connection to its PDC Emulator, with only computer settings enabled.

	.EXAMPLE
		PS C:\> $session = New-PSSession -ComputerName 'dc01.contoso.com'
		PS C:\> New-GpeGroupPolicy -Name 'Workstation Baseline' -Session $session -PassThru

		Creates 'Workstation Baseline' in the domain of the remote session and returns a result object reporting success or failure.
	#>
	[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '')]
	[CmdletBinding(DefaultParameterSetName = 'Default')]
	param (
		[Parameter(Mandatory = $true)]
		[string]
		$Name,

		[string]
		$Comment,

		[ValidateSet('User', 'Computer', 'None')]
		[string[]]
		$Sections = @('User', 'Computer'),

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
		#region Remote Code
		$code = {
			param (
				$Data
			)
			$Name = $Data.Name
			$Comment = $Data.Comment
			$Sections = $Data.Sections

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

			$result = [PSCustomObject]@{
				Domain  = $domain
				GpoName = $Name
				Success = $false
				Error   = $null
			}

			if ($found) {
				$result.Error = "GPO $Name already exists!"
				return $result
			}

			$gpo = [Microsoft.GroupPolicy.GroupPolicyObject]::new()
			if ($Sections -notcontains 'User') { $gpo.IsUserEnabled = $false }
			if ($Sections -notcontains 'Computer') { $gpo.IsComputerEnabled = $false }

			try {
				$gpo.CreateNew([System.DirectoryServices.ActiveDirectory.Domain]::GetCurrentDomain(), $Name, $false, $true)
			}
			catch {
				$result.Error = $_
				return $result
			}

			$result.Success = $true
			if (-not $Comment) {
				return $result
			}

			$null = $searcher.PropertiesToLoad.Add('gPCFileSysPath')
			$found = $searcher.FindOne()
			$limit = (Get-Date).AddSeconds(15)
			while (-not $found) {
				if ((Get-Date) -gt $limit) {
					# This is not bad enough to consider it failed - the GPO was created after all.
					$result.Error = 'Failed to write comment - timeout waiting for sysvol directory.'
					return $result
				}
				Start-Sleep -Seconds 1
				$found = $searcher.FindOne()
			}

			$commentPath = Join-Path -Path $($found.Properties.gpcfilesyspath) -ChildPath 'GPO.cmt'
			$encoding = [System.Text.Encoding]::GetEncoding('UTF-16LE')
			try { [System.IO.File]::WriteAllText($commentPath, $Comment, $encoding) }
			catch { $result.Error = $_ }
			$result
		}
		#endregion Remote Code
	}
	process {
		$data = @{
			Name     = $Name
			Comment  = $Comment
			Sections = $Sections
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