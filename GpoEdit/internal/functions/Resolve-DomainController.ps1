function Resolve-DomainController {
	<#
	.SYNOPSIS
		Resolves a domain name to a domain controller.

	.DESCRIPTION
		Determines whether the supplied server identifies a domain. Domain names and NetBIOS names are resolved to the domain's PDC emulator; explicit server names are returned unchanged.

	.PARAMETER Server
		Domain, NetBIOS domain name, or directory server to resolve.

	.PARAMETER Credential
		Credential used for LDAP discovery.

	.EXAMPLE
		PS C:\> Resolve-DomainController -Server 'contoso.com'

		Returns the DNS host name of the PDC emulator for contoso.com.
	#>
	[OutputType([string])]
	[CmdletBinding()]
	param (
		[Parameter(Mandatory = $true)]
		[string]
		$Server,
		
		[PSCredential]
		$Credential
	)
	process {
		$param = @{ Server = $Server }
		if ($Credential) { $param.Credential = $Credential }
		$rootDSE = Get-LdapRootDSE @param
		$nc = Get-LdapObject @param -SearchRoot $rootDSE.configurationNamingContext -LdapFilter "(&(objectCategory=crossRef)(Ncname=$($rootDSE.defaultNamingContext)))"
		
		if ($server -notin $nc.NetbiosName, $nc.DnsRoot, $nc.Name) { return $Server }
		
		# Fall back to the PDC Emulator
		$domain = Get-LdapObject @param -LdapFilter '(objectCategory=DomainDNS)'
		$null, $pdcDN = $domain.Fsmoroleowner -split ",",2
		(Get-LdapObject @param -LdapFilter "(distinguishedName=$pdcDN)" -SearchRoot $rootDSE.configurationNamingContext -Property Dnshostname).Dnshostname
	}
}