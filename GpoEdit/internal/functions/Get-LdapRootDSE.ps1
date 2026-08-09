function Get-LdapRootDSE {
	[CmdletBinding()]
	param (
		[string]
		$Server,
		
		[PSCredential]
		$Credential
	)
	process {
		$path = 'LDAP://RootDSE'
		if ($Server) { $path = "LDAP://$Server/RootDSE" }

		if ($Credential) {
			[DirectoryServices.DirectoryEntry]::new(
				$path,
				$Credential.UserName,
				$Credential.GetNetworkCredential().Password
			)
		}
		else {
			[DirectoryServices.DirectoryEntry]::new(
				$path
			)
		}
	}
}