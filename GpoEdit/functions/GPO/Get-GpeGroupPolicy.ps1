function Get-GpeGroupPolicy {
	<#
	.SYNOPSIS
		Search Active Directory for group policy objects.
	
	.DESCRIPTION
		Search Active Directory for group policy objects.
	
	.PARAMETER Name
		Name of the GPO to filter by.
		Defaults to '*'
	
	.PARAMETER Server
		Name of the server / domain to query.
		Defaults to the current user's domain.
		When targeting a domain, it will resolve to that domain's PDC Emulator.

	.PARAMETER Credential
		Credentials to use for the AD request.
		Will be ignore for trying to access the comments files.

	.PARAMETER UseRemoting
		When performing a remote query, use PowerShell remoting instead of remote LDAP.
		May be necessary to read GPO comments, as those require SMB access to the Sysvol.

	.PARAMETER Session
		Remote sessions in which to search for Group Policy objects.
		Expects to be a session to a Domain Controller.

	.EXAMPLE
		PS C:\> Get-GpeGroupPolicy

		List all Group Policy objects in the current domain.

	.EXAMPLE
		PS C:\> Get-GpeGroupPolicy -Name 'Workstation*' -Server 'contoso.com'

		Lists Group Policy objects whose display names begin with 'Workstation' by querying the PDC Emulator of contoso.com.

	.EXAMPLE
		PS C:\> $session = New-PSSession -ComputerName 'dc01.contoso.com'
		PS C:\> Get-GpeGroupPolicy -Name 'Workstation*' -Session $session

		Lists matching Group Policy objects by running the query in the remote session on dc01.contoso.com.
	#>
	[CmdletBinding()]
	param (
		[Alias('ID')]
		[string]
		$Name = '*',

		[Parameter(ParameterSetName = 'Server')]
		[string]
		$Server,

		[Parameter(ParameterSetName = 'Server')]
		[PSCredential]
		$Credential,

		[Parameter(ParameterSetName = 'Server')]
		[switch]
		$UseRemoting,
		
		[Parameter(Mandatory = $true, ParameterSetName = 'Session')]
		[System.Management.Automation.Runspaces.PSSession[]]
		$Session
	)
	begin {
		#region Main Code
		$code = {
			param (
				$Data
			)

			$Name = $Data.Name

			#region Functions
			function New-DirectoryEntry {
				<#
					.SYNOPSIS
						Creates a DirectoryEntry wrapper for an LDAP path.

					.DESCRIPTION
						Internal helper that normalizes a distinguished name, domain DNS name, or LDAP
						address and constructs a System.DirectoryServices.DirectoryEntry. Optionally
						targets a server and supplies credentials. Does not create an object in Active Directory.

					.PARAMETER Path
						The directory location. LDAP:// paths are retained; distinguished names are
						prefixed with LDAP://; DNS domain names are converted to DC components.
						If omitted, uses the default directory context.

					.PARAMETER Server
						An optional server inserted into the LDAP address. If Path is empty, the
						resulting server-only address uses that server's default context.

					.PARAMETER Credential
						Optional credentials for the DirectoryEntry. Null or PSCredential.Empty uses
						the calling identity. With credentials but neither Path nor Server, derives the
						domain path from USERDNSDOMAIN.

					.INPUTS
						None. Parameters do not accept pipeline input.

					.OUTPUTS
						System.DirectoryServices.DirectoryEntry
						The directory entry wrapper. Binding can be deferred until a property is accessed.

					.EXAMPLE
						PS C:\> New-DirectoryEntry

						Creates a wrapper for the default context within the module's session state.

					.EXAMPLE
						PS C:\> New-DirectoryEntry -Path 'OU=Accounts,DC=contoso,DC=com' -Server 'dc1.contoso.com' -Credential $credential

						Creates a wrapper targeting the Accounts OU on the specified server.

					.NOTES
						Not exported. Requires Windows directory services. Call Dispose when an entry
						created directly by a caller is no longer needed. This helper does not test
						whether the LDAP object exists or whether credentials are valid.

					.LINK
						Get-LdapObject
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
					Searches Active Directory with an LDAP filter.

				.DESCRIPTION
					Internal helper using DirectorySearcher to perform paged LDAP searches. By default,
					returns PowerShell objects, converts ObjectGuid and ObjectSID to their .NET types,
					and reduces ObjectClass to its most specific value. Other property values are
					emitted as returned by the directory. Can return raw SearchResult objects instead.

				.PARAMETER LdapFilter
					The required LDAP search filter, also accepted at position zero. Values interpolated
					into filters must already be escaped for LDAP; this helper does not escape them.

				.PARAMETER Property
					Attributes to retrieve. Defaults to *, requesting all normal attributes.
					Alias: Properties. Request only the attributes needed to reduce query cost.

				.PARAMETER SearchRoot
					The search base as a distinguished name, domain DNS name, or LDAP path. Defaults
					to the directory context selected by New-DirectoryEntry. Alias: SearchBase.
					Cannot be combined with Configuration.

				.PARAMETER Configuration
					Searches CN=Configuration beneath the default context selected for the bind
					instead of an explicit SearchRoot. Uses a separate parameter set.

				.PARAMETER Raw
					Returns System.DirectoryServices.SearchResult objects rather than converted objects.
					Property conversion, AddProperty, and TypeName are not applied. Use NoMethod as
					well to avoid adding the helper's ToString script method to raw results.

				.PARAMETER NoMethod
					Skips adding a ToString script method that returns DistinguishedName or AdsPath.
					Avoids the per-object Add-Member overhead.

				.PARAMETER PageSize
					The LDAP query page size, from 1 through 1000. Defaults to 1000. Controls paging,
					not the total number of results returned.

				.PARAMETER MaxSize
					The searcher's total result-size limit when greater than zero. Defaults to zero,
					which leaves the limit unset; directory server limits still apply. Alias: SizeLimit.

				.PARAMETER SearchScope
					Base searches only the root object; OneLevel searches its immediate children;
					Subtree searches the root and all descendants. Defaults to Subtree.

				.PARAMETER AddProperty
					A hashtable of additional properties to merge into each converted result. Keys
					must not collide with properties already in the result. Ignored with Raw.

				.PARAMETER Server
					The optional LDAP server to contact. If omitted, uses the default directory context.

				.PARAMETER Credential
					Optional credentials for the query. If omitted, uses the calling identity.

				.PARAMETER TypeName
					An optional PowerShell type name for converted objects. Overrides the default
					type name derived from ObjectClass. Hidden from normal parameter discovery.

				.INPUTS
					None. Parameters do not accept pipeline input.

				.OUTPUTS
					System.Management.Automation.PSCustomObject
					Converted directory objects by default.
					System.DirectoryServices.SearchResult
					Raw directory search results when Raw is enabled.

				.EXAMPLE
					PS C:\> Get-LdapObject -LdapFilter '(primaryGroupID=516)' -Property DNSHostName

					Retrieves writable domain-controller DNS names within the module's session state.

				.EXAMPLE
					PS C:\> Get-LdapObject -LdapFilter '(objectCategory=group)' -SearchBase 'OU=Groups,DC=contoso,DC=com' -SearchScope OneLevel -Property SamAccountName

					Searches only the immediate children of the specified OU for groups.

				.NOTES
					Not exported by the manifest. Defines the internal alias ldap. Uses Windows
					directory services and does not require the ActiveDirectory PowerShell module.

				.LINK
					New-DirectoryEntry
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
								'sIDHistory' { foreach ($sidBytes in $ldapobject.Properties[$key]) { [System.Security.Principal.SecurityIdentifier]::new(([byte[]]$sidBytes), 0) } }
								'nTSecurityDescriptor' {
									$acl = [System.DirectoryServices.ActiveDirectorySecurity]::new()
									$acl.SetSecurityDescriptorBinaryForm($($ldapobject.Properties[$key]))
									$acl
								}
						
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
			
			function Get-GpeWMiFilter {
				[CmdletBinding()]
				param (
					[string]
					$Name = '*',
					
					[Guid[]]
					$ID,

					[string]
					$Server,

					[PSCredential]
					$Credential
				)
				process {
					$param = @{
						Property   = 'DistinguishedName', 'msWMI-Name', 'msWMI-Parm1', 'msWMI-Parm2', 'msWMI-Author', 'msWMI-ID'
						LdapFilter = '(objectCategory=msWMI-Som)'
					}
					if ($Server) { $param.Server = $Server }
					if ($Credential) { $param.Credential = $Credential }
					Get-LdapObject @param | Where-Object {
						$_.'msWMI-Name' -like $Name -and
						(
							-not $ID -or
							$ID -contains ([guid]$_.'msWMI-ID')
						)
					} | ForEach-Object {
						[PSCustomObject]@{
							PSTypeName        = 'GpoEdit.WmiFilter'
							Name              = $_.'msWMI-Name'
							ID                = $_.'msWMI-ID'
							Description       = $_.'msWMI-Parm1'
							DistinguishedName = $_.DistinguishedName
							Filter            = Read-WmiFilter -FilterString $_.'msWMI-Parm2'
							Author            = $_.'msWMI-Author'
						}
					} | Add-Member -MemberType ScriptMethod -Name ToString -Value { $this.Name } -Force -PassThru
				}
			}
			
			function Read-WmiFilter {
				[CmdletBinding()]
				param (
					[string]
					$FilterString
				)
				process {
					$parts = $FilterString -split ';'
					$total = $parts[0] -as [int]

					$conditions = foreach ($index in 1..$total) {
						$base = ($index - 1) * 6 + 1
						[PSCustomObject]@{
							Syntax    = $parts[$base + 3]
							Namespace = $parts[$base + 4]
							Query     = $parts[$base + 5]
						}
					}
					$conditions | Add-Member -MemberType ScriptMethod -Name ToString -Value {
						'{0} | {1}' -f $this.Namespace, $this.Query
					} -Force -PassThru
				}
			}
			#endregion Functions

			$param = @{
				Property   = 'CN', 'DisplayName', 'DistinguishedName', 'GpcFileSysPath', 'GpcMachineExtensionNames', 'VersionNumber', 'GpcUserExtensionNames', 'GpcWQLFilter'
				LdapFilter = '(objectCategory=groupPolicyContainer)'
			}
			$adParam = @{}
			if ($Data.Server) { $adParam.Server = $Data.Server }
			if ($Data.Credential) { $adParam.Credential = $Data.Credential }
			$gpos = Get-LdapObject @param @adParam

			$domainDNS = Get-LdapObject @adParam -LdapFilter '(objectCategory=domainDNS)'
			$rootDSE = New-DirectoryEntry @adParam -Path 'LDAP://RootDSE'
			$domReference = Get-LdapObject @adParam -LdapFilter "(&(objectCategory=Crossref)(ncname=$($domainDNS.DistinguishedName)))" -SearchRoot $($rootDSE.ConfigurationNamingContext)

			foreach ($gpo in $gpos) {
				if ($gpo.DisplayName -notlike $Name -and -not ($Name -as [guid])) { continue }
				if (
					$Name -as [guid] -and
					($Name -as [guid]) -ne ($gpo.CN -as [guid])
				) { continue }


				$commentPath = Join-Path -Path $gpo.GpcFileSysPath -ChildPath GPO.CMT
				$wmiFilter = $null
				if ($gpo.GpcWQLFilter) { $wmiFilter = Get-GpeWmiFilter @adParam -Id ($gpo.GpcWQLFilter -split ';')[1] }
				if ($gpo.GpcWQLFilter -and -not $wmiFilter) { $wmiFilter = $gpo.GpcWQLFilter }

				[PSCustomObject]@{
					PSTypeName        = 'GpoEdit.GroupPolicy'
					ID                = $gpo.CN
					DisplayName       = $gpo.DisplayName
					Comment           = (Get-Content -Path $commentPath -ErrorAction Ignore) -join "`n"
					Version           = $gpo.VersionNumber
					WMIFilter         = $wmiFilter
					Domain            = $domReference.DnsRoot

					DistinguishedName = $gpo.DistinguishedName
					Path              = $gpo.GpcFileSysPath

					MachineExtensions = $gpo.GpcMachineExtensionNames
					UserExtensions    = $gpo.GpcUserExtensionNames
				}
			}
		}
		#endregion Main Code
	}
	process {
		$data = @{
			Name = $Name
		}
		$param = @{}
		if ($Session) {
			$param = @{ Session = $Session }
		}
		if ($Server) {
			$targetDC = Resolve-DomainController -Server $Server -Credential $Credential
			if ($UseRemoting) {
				$param = @{ ComputerName = $targetDC }
				if ($Credential) { $param.Credential = $Credential }
			}
			else {
				$data.Server = $targetDC
				if ($Credential) { $data.Credential = $Credential }
			}
		}
		$results = Invoke-Command @param -ScriptBlock $code -ArgumentList $data | Add-Member -MemberType ScriptMethod -Name ToString -Value { $this.DisplayName } -Force -PassThru
		foreach ($result in $results) {
			$result.MachineExtensions = Resolve-GpeExtension -String $result.MachineExtensions
			$result.UserExtensions = Resolve-GpeExtension -String $result.UserExtensions
			$result.PSObject.TypeNames.Clear()
			$result.PSObject.TypeNames.Insert(0, 'GpoEdit.GroupPolicy')
			$result.PSObject.Properties.Remove('RunspaceId')
			$result.PSObject.Properties.Remove('PSComputerName')
			$result
		}
	}
}