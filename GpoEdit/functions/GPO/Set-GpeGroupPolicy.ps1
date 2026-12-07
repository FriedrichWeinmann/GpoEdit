function Set-GpeGroupPolicy {
	<#
	.SYNOPSIS
		Updates a Group Policy object's properties.

	.DESCRIPTION
		Finds a Group Policy object by ID or display name and updates its settings.
		Changes are applied in the current domain, through a selected domain controller, or in one or more remote sessions.
		Properties not specified are left unchanged.

		Use PassThru to return result objects reporting the outcome of each operation.

	.PARAMETER Name
		Directory ID or display name of the Group Policy object to update.

	.PARAMETER DisplayName
		New display name of the Group Policy object.
		The target domain may not already have a GPO of that name.

	.PARAMETER Comment
		The comment to assign to the GPO.
		Specify an empty string to clear the comment text.

	.PARAMETER Sections
		What sections to enable on the GPO: User, Computer, or both.
		Specify None to disable both sections. Sections not included are disabled.

	.PARAMETER WmiFilter
		Name or GUID of the WMI filter to assign to the GPO.
		Specify an empty string to remove the currently assigned filter.

	.PARAMETER Server
		Domain or domain controller through which to update the Group Policy object.
		When a domain is specified, its PDC Emulator is used.

	.PARAMETER Credential
		Credential used to resolve and connect to the specified server.

	.PARAMETER Session
		Remote sessions in which to update the Group Policy object.
		Expects to be a session to a Domain Controller.

	.PARAMETER PassThru
		Return result objects for the changes applied.
		Mostly useful for troubleshooting in remoting situations.

	.EXAMPLE
		PS C:\> Set-GpeGroupPolicy -Name 'Workstation Baseline' -Comment 'Security baseline for managed workstations.'

		Updates the comment of 'Workstation Baseline' in the current domain without changing its other properties.

	.EXAMPLE
		PS C:\> Set-GpeGroupPolicy -Name 'Workstation Baseline' -Sections Computer -Server 'contoso.com'

		Enables computer settings and disables user settings on 'Workstation Baseline' in contoso.com through its PDC Emulator.

	.EXAMPLE
		PS C:\> $session = New-PSSession -ComputerName 'dc01.contoso.com'
		PS C:\> Set-GpeGroupPolicy -Name 'Workstation Baseline' -WmiFilter 'Windows 11 Workstations' -Session $session -PassThru

		Assigns the existing 'Windows 11 Workstations' WMI filter to the GPO in the remote session's domain and returns a result object reporting the outcome.
	#>
	[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSUseShouldProcessForStateChangingFunctions", "")]
	[CmdletBinding(DefaultParameterSetName = 'Default')]
	param (
		[Parameter(Mandatory = $true)]
		[Alias('ID')]
		[string]
		$Name,

		[string]
		$DisplayName,

		[AllowEmptyString()]
		[string]
		$Comment,
		
		[ValidateSet('User', 'Computer', 'None')]
		[string[]]
		$Sections,
		
		[AllowEmptyString()]
		[string]
		$WmiFilter,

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

			#region Functions
			function New-DirectoryEntry {
				<#
        .SYNOPSIS
            Generates a new directoryy entry object.
        
        .DESCRIPTION
            Generates a new directoryy entry object.
        
        .PARAMETER Path
            The LDAP path to bind to.
        
        .PARAMETER Server
            The server to connect to.
        
        .PARAMETER Credential
            The credentials to use for the connection.
        
        .EXAMPLE
            PS C:\> New-DirectoryEntry

            Creates a directory entry in the default context.

        .EXAMPLE
            PS C:\> New-DirectoryEntry -Server dc1.contoso.com -Credential $cred

            Creates a directory entry in the default context of the target server.
            The connection is established to just that server using the specified credentials.
    #>
				[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '')]
				[CmdletBinding()]
				param (
					[string]
					$Path,
		
					[AllowEmptyString()]
					[string]
					$Server,
		
					[PSCredential]
					[AllowNull()]
					$Credential
				)
	
				if (-not $Path) { $resolvedPath = '' }
				elseif ($Path -like 'LDAP://*') { $resolvedPath = $Path }
				elseif ($Path -notlike '*=*') { $resolvedPath = 'LDAP://DC={0}' -f ($Path -split '\.' -join ',DC=') }
				else { $resolvedPath = "LDAP://$($Path)" }
	
				if ($Server -and ($resolvedPath -notlike "LDAP://$($Server)/*")) {
					$resolvedPath = ('LDAP://{0}/{1}' -f $Server, $resolvedPath.Replace('LDAP://', '')).Trim('/')
				}
	
				if (($null -eq $Credential) -or ($Credential -eq [PSCredential]::Empty)) {
					if ($resolvedPath) { New-Object System.DirectoryServices.DirectoryEntry($resolvedPath) }
					else {
						$entry = New-Object System.DirectoryServices.DirectoryEntry
						New-Object System.DirectoryServices.DirectoryEntry(('LDAP://{0}' -f $entry.distinguishedName[0]))
					}
				}
				else {
					if ($resolvedPath) { New-Object System.DirectoryServices.DirectoryEntry($resolvedPath, $Credential.UserName, $Credential.GetNetworkCredential().Password) }
					else { New-Object System.DirectoryServices.DirectoryEntry(('LDAP://DC={0}' -f ($env:USERDNSDOMAIN -split '\.' -join ',DC=')), $Credential.UserName, $Credential.GetNetworkCredential().Password) }
				}
			}
		
			function Get-LdapObject {
				<#
					.SYNOPSIS
						Use LDAP to search in Active Directory

					.DESCRIPTION
						Utilizes LDAP to perform swift and efficient LDAP Queries.

					.PARAMETER LdapFilter
						The search filter to use when searching for objects.
						Must be a valid LDAP filter.

					.PARAMETER Property
						The properties to retrieve.
						Keep bandwidth in mind and only request what is needed.

					.PARAMETER SearchRoot
						The root path to search in.
						This generally expects either the distinguished name of the Organizational unit or the DNS name of the domain.
						Alternatively, any legal LDAP protocol address can be specified.

					.PARAMETER Configuration
						Rather than searching in a specified path, switch to the configuration naming context.

					.PARAMETER Raw
						Return the raw AD object without processing it for PowerShell convenience.

					.PARAMETER NoMethod
						Do not add a ToString method to the objects returned.
						This offers greater convenience but also adds a low per-object performance overhead.

					.PARAMETER PageSize
						Rather than searching in a specified path, switch to the schema naming context.

					.PARAMETER MaxSize
						The maximum number of items to return.

					.PARAMETER SearchScope
						Whether to search all OUs beneath the target root, only directly beneath it or only the root itself.
				
					.PARAMETER AddProperty
						Add additional properties to the output object.
						Use to optimize performance, avoiding needing to use Add-Member.

					.PARAMETER Server
						The server to contact for this query.

					.PARAMETER Credential
						The credentials to use for authenticating this query.
				
					.PARAMETER TypeName
						The name to give the output object

					.EXAMPLE
						PS C:\> Get-LdapObject -LdapFilter '(PrimaryGroupID=516)'
						
						Searches for all objects with primary group ID 516 (hint: Domain Controllers).
				#>
				[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSReviewUnusedParameter", "")]
				[Alias('ldap')]
				[CmdletBinding(DefaultParameterSetName = 'SearchRoot')]
				param (
					[Parameter(Mandatory = $true, Position = 0)]
					[string]
					$LdapFilter,
		
					[Alias('Properties')]
					[string[]]
					$Property = '*',
		
					[Parameter(ParameterSetName = 'SearchRoot')]
					[Alias('SearchBase')]
					[string]
					$SearchRoot,
		
					[Parameter(ParameterSetName = 'Configuration')]
					[switch]
					$Configuration,
		
					[switch]
					$Raw,

					[switch]
					$NoMethod,
		
					[ValidateRange(1, 1000)]
					[int]
					$PageSize = 1000,
		
					[Alias('SizeLimit')]
					[int]
					$MaxSize,
		
					[System.DirectoryServices.SearchScope]
					$SearchScope = 'Subtree',
		
					[System.Collections.Hashtable]
					$AddProperty,
		
					[string]
					$Server,
		
					[PSCredential]
					$Credential,
		
					[Parameter(DontShow = $true)]
					[string]
					$TypeName
				)
	
				begin {
					#region Utility Functions
					function Get-PropertyName {
						<#
			.SYNOPSIS
				Returns the preferred output name for an LDAP property.

			.DESCRIPTION
				Preserves the casing requested by the caller, uses canonical casing for
				common Active Directory properties, and title-cases all other names.

			.PARAMETER Key
				The property name returned by the DirectorySearcher.

			.PARAMETER Property
				The property names originally requested by the caller.

			.EXAMPLE
				PS C:\> Get-PropertyName -Key 'samaccountname' -Property 'samAccountName'

				Returns samAccountName, preserving the caller's requested casing.
			#>
						[OutputType([string])]
						[CmdletBinding()]
						param (
							[string]
							$Key,
				
							[string[]]
							$Property
						)
			
						if ($hit = @($Property).Where{ $_ -eq $Key }) { return $hit[0] }
						if ($Key -eq 'ObjectClass') { return 'ObjectClass' }
						if ($Key -eq 'ObjectGuid') { return 'ObjectGuid' }
						if ($Key -eq 'ObjectSID') { return 'ObjectSID' }
						if ($Key -eq 'DistinguishedName') { return 'DistinguishedName' }
						if ($Key -eq 'SamAccountName') { return 'SamAccountName' }
						$script:culture.TextInfo.ToTitleCase($Key)
					}
					#endregion Utility Functions
		
					$script:culture = Get-Culture

					#region Prepare Searcher
					$searcher = New-Object system.directoryservices.directorysearcher
					$searcher.PageSize = $PageSize
					$searcher.SearchScope = $SearchScope
		
					if ($MaxSize -gt 0) {
						$Searcher.SizeLimit = $MaxSize
					}
		
					if ($SearchRoot) {
						$searcher.SearchRoot = New-DirectoryEntry -Path $SearchRoot -Server $Server -Credential $Credential
					}
					else {
						$searcher.SearchRoot = New-DirectoryEntry -Server $Server -Credential $Credential
					}
					if ($Configuration) {
						$searcher.SearchRoot = New-DirectoryEntry -Path ('LDAP://CN=Configuration,{0}' -f $searcher.SearchRoot.distinguishedName[0]) -Server $Server -Credential $Credential
					}
		
					Write-Verbose "Searching $($SearchScope) in $($searcher.SearchRoot.Path)"
		
					if ($Credential) {
						$searcher.SearchRoot = New-Object System.DirectoryServices.DirectoryEntry($searcher.SearchRoot.Path, $Credential.UserName, $Credential.GetNetworkCredential().Password)
					}
		
					$searcher.Filter = $LdapFilter
		
					foreach ($propertyName in $Property) {
						$null = $searcher.PropertiesToLoad.Add($propertyName)
					}
		
					Write-Verbose "Search filter: $LdapFilter"
					#endregion Prepare Searcher

					#region Processor
					$processor = {
						$ldapobject = $_
						if ($Raw) {
							$ldapobject
							continue
						}
						#region Process/Refine Output Object
						$resultHash = @{ }
						foreach ($key in $ldapobject.Properties.Keys) {
							$resultHash[(Get-PropertyName -Key $key -Property $Property)] = switch ($key) {
								'ObjectClass' { $ldapobject.Properties[$key][@($ldapobject.Properties[$key]).Count - 1] }
								'ObjectGuid' { [guid]::new(([byte[]]($($ldapobject.Properties[$key])))) }
								'ObjectSID' { [System.Security.Principal.SecurityIdentifier]::new(([byte[]]($($ldapobject.Properties[$key]))), 0) }
						
								default { $($ldapobject.Properties[$key]) }
							}
						}
						if ($resultHash.ContainsKey('ObjectClass')) { $resultHash['PSTypeName'] = $resultHash['ObjectClass'] }
						if ($TypeName) { $resultHash['PSTypeName'] = $TypeName }
						if ($AddProperty) { $resultHash += $AddProperty }
						[pscustomobject]$resultHash
						#endregion Process/Refine Output Object
					}
					#endregion Processor
				}
				process {
					try {
						if ($NoMethod) {
							$searcher.FindAll() | ForEach-Object $processor
						}
						else {
							$searcher.FindAll() | ForEach-Object $processor | Add-Member -MemberType ScriptMethod -Name ToString -Value {
								if ($this.DistinguishedName) { return $this.DistinguishedName }
								return $this.AdsPath
							} -PassThru -Force
						}
					}
					catch {
						throw
					}
				}
			}
			
			function Set-LdapObject {
				<#
				.SYNOPSIS
					Modifies attributes on an LDAP object.

				.DESCRIPTION
					Binds to an LDAP object and applies requested replace, add, remove, and clear operations through System.DirectoryServices.DirectoryEntry.
					All queued changes are committed together by calling SetInfo.

				.PARAMETER Identity
					The LDAP path or distinguished name of the object to modify.

				.PARAMETER Replace
					A hashtable whose keys are LDAP attribute names and whose values replace the current attribute values.
					A null value clears the attribute.

				.PARAMETER Add
					A hashtable whose values are appended to the named multivalued LDAP attributes.

				.PARAMETER Remove
					A hashtable whose values are removed from the named multivalued LDAP attributes.

				.PARAMETER Clear
					One or more LDAP attribute names whose values are cleared.

				.PARAMETER Server
					The domain controller or LDAP server to which the function binds.

				.PARAMETER Credential
					The credential used for the LDAP bind. The current session credentials are used when this parameter is omitted.

				.EXAMPLE
					PS C:\> Set-LdapObject -Identity 'CN=Alice,OU=Users,DC=contoso,DC=com' -Replace @{ 'msDS-SupportedEncryptionTypes' = 24 } -Server dc01.contoso.com

					Sets the user's supported Kerberos encryption type value to 24 through the specified domain controller.

				.EXAMPLE
					PS C:\> Set-LdapObject -Identity $userDn -Add @{ proxyAddresses = 'smtp:alias@contoso.com' } -Remove @{ memberOf = $groupDn } -Clear description

					Appends a proxy address, removes a group value, and clears the description attribute in one commit.
				#>
				[CmdletBinding(SupportsShouldProcess = $true)]
				param (
					[Parameter(Mandatory = $true)]
					[string]
					$Identity,

					[Parameter()]
					[hashtable]
					$Replace,

					[Parameter()]
					[hashtable]
					$Add,

					[Parameter()]
					[hashtable]
					$Remove,

					[Parameter()]
					[string[]]
					$Clear,
		
					[string]
					$Server,
		
					[PSCredential]
					$Credential
				)

				begin {
					$adsOp = @{
						Clear  = 1
						Update = 2
						Append = 3
						Delete = 4
					}
				}

				process {
					$param = @{}
					if ($Server) { $param.Server = $Server }
					if ($Credential) { $param.Credential = $Credential }

					try {
						$entry = New-DirectoryEntry @param -Path $Identity
						$null = $entry.NativeObject
					}
					catch {
						throw "Failed to acces LDAP object '$Identity': $_"
					}

					if (-not $PSCmdlet.ShouldProcess($Identity, 'Modify LDAP attributes')) { return }

					#region Replace
					foreach ($attribute in $Replace.Keys) {
						$value = $Replace[$attribute]

						if ($null -eq $value) {
							$entry.PutEx(
								$adsOp.Clear,
								$attribute,
								$null
							)
						}
						elseif ($value -is [array]) {
							$entry.PutEx(
								$adsOp.Update,
								$attribute,
								@($value)
							)
						}
						else {
							$entry.Put($attribute, $value)
						}
					}
					#endregion Replace

					#region Add
					foreach ($attribute in $Add.Keys) {
						$entry.PutEx(
							$adsOp.Append,
							$attribute,
							@($Add[$attribute])
						)
					}
					#endregion Add

					#region Remove
					foreach ($attribute in $Remove.Keys) {
						$entry.PutEx(
							$adsOp.Delete,
							$attribute,
							@($Remove[$attribute])
						)
					}
					#endregion Remove

					#region Clear
					foreach ($attribute in $Clear) {
						$entry.PutEx(
							$adsOp.Clear,
							$attribute,
							$null
						)
					}
					#endregion Clear

					try { $entry.SetInfo() }
					catch { throw "Error updating '$Identity': $_" }
				}
			}
			#endregion Functions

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

			if (Get-Module GpoEdit) { $editorID = & (Get-Module GpoEdit) { $_ModuleGUID } }
			else { $editorID = [guid]::NewGuid() }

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
			$null = $searcher.PropertiesToLoad.Add('gPCFileSysPath')
			$null = $searcher.PropertiesToLoad.Add('gPCWQLFilter')
			$null = $searcher.PropertiesToLoad.Add('distinguishedname')
			$found = $searcher.FindOne()

			if (-not $found) {
				$result.Error = "$ID | Object not found"
				return $result
			}
			$result.GpoName = $($found.Properties.displayName)
			$result.GpoID = $($found.Properties.cn)

			if ($Data.DisplayName -or $Data.WmiFilter) {
				$update = @{ }

				# Update DisplayName if needed
				if ($Data.DisplayName) {
					$searcher.Filter = "(&(objectCategory=groupPolicyContainer)(displayName=$($Data.DisplayName)))"
					$newNameMatch = $searcher.FindOne()
					if ($newNameMatch) {
						$result.Error = "$($result.GpoName) | Error updating GPO DisplayName: GPO with name '$($Data.DisplayName)' already exists!"
						return $result
					}
					$update['displayName'] = $Data.DisplayName
				}
				# Update WMI Filter if needed
				if ($Data.WmiFilter) {
					if ($Data.WmiFilter -as [guid]) { $update['gPCWQLFilter'] = '[{0};{{{1}}};0]' -f $result.Domain, ($Data.WmiFilter -as [guid]) }
					else {
						$searcher.Filter = "(&(objectCategory=msWMI-Som)(msWMI-Name=$($Data.WmiFilter)))"
						$null = $searcher.PropertiesToLoad.Clear()
						$null = $searcher.PropertiesToLoad.Add('mswmi-id')
						$filterRes = $searcher.FindOne()
						if (-not $filterRes) {
							$result.Error = "$($result.GpoName) | WMI Filter not found: $($Data.WmiFilter)"
							return $result
						}
						$update['gPCWQLFilter'] = '[{0};{{{1}}};0]' -f $result.Domain, ($($filterRes.Properties.'mswmi-id') -as [guid])
					}
				}
				try { $null = Set-LdapObject -Identity $($found.Properties.distinguishedname) -Replace $update -ErrorAction Stop }
				catch {
					$result.Error = "$($result.GpoName) | Failed to update DisplayName or WMI Filter: $_"
					return $result
				}
			}
			if (-not $Data.WmiFilter -and $Data.Keys -contains 'WmiFilter') {
				try { $null = Set-LdapObject -Identity $($found.Properties.distinguishedname) -Clear gPCWQLFilter -ErrorAction Stop }
				catch {
					$result.Error = "$($result.GpoName) | Failed to clear the WMI Filter: $_"
					return $result
				}
			}

			# Update Sections if needed
			if ($Data.Sections) {
				$gpo = [Microsoft.GroupPolicy.GroupPolicyObject]::new()
				try { $gpo.OpenDSGpo($dc, $result.GpoID, $false, $false) }
				catch {
					$result.Error = "$($result.GpoName) | Failed to access GPO: $_"
					return $result
				}
				$gpo.IsUserEnabled = $Data.Sections -contains 'User'
				$gpo.IsComputerEnabled = $Data.Sections -contains 'Computer'
				try { $gpo.Save($true, $false, [guid]::Empty, $editorID) }
				catch {
					$result.Error = "$($result.GpoName) | Failed to modify GPO: $_"
					return $result
				}
			}
			
			# Update Comment if needed
			if ($Data.Keys -contains 'Comment') {
				$commentPath = Join-Path -Path $($found.Properties.gpcfilesyspath) -ChildPath 'GPO.cmt'
				if (-not $Data.Comment) {
					try { Remove-Item -LiteralPath $commentPath -ErrorAction Stop }
					catch {
						$result.Error = "$($result.GpoName) | Failed to clear comment: $_"
						return $result
					}
				}

				$encoding = [System.Text.Encoding]::GetEncoding('UTF-16LE')
				try { [System.IO.File]::WriteAllText($commentPath, $Data.Comment, $encoding) }
				catch {
					$result.Error = "$($result.GpoName) | Failed to clear comment: $_"
					return $result
				}
			}

			$result.Success = $true
			$result
		}
		#endregion Remote Code
	}
	process {
		$data = @{
			ID = $Name
		}
		if ($DisplayName) { $data.DisplayName = $DisplayName }
		if ($PSBoundParameters.Keys -contains 'Comment') { $data.Comment = $Comment }
		if ($PSBoundParameters.Keys -contains 'WmiFilter') { $data.WmiFilter = $WmiFilter }
		if ($Sections) { $data.Sections = $Sections }
		if ($data.Count -lt 2) {
			Write-Error 'No changes specified! Provide at least one of DisplayName, Comment, Sections, or WMIFilter parameter!'
			return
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