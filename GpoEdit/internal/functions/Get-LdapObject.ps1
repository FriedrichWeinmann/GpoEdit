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

	.EXAMPLE
		PS C:\> Get-LdapObject -LdapFilter '(primaryGroupID=516)' -Property DNSHostName

		Retrieves writable domain-controller DNS names within the module's session state.

	.EXAMPLE
		PS C:\> Get-LdapObject -LdapFilter '(objectCategory=group)' -SearchBase 'OU=Groups,DC=contoso,DC=com' -SearchScope OneLevel -Property SamAccountName

		Searches only the immediate children of the specified OU for groups.

	.EXAMPLE
		PS C:\> Get-LdapObject -LdapFilter '(objectClass=site)' -Configuration -Property Name

		Retrieves Active Directory sites from the configuration container of the selected directory context.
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