function Resolve-DomainController {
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