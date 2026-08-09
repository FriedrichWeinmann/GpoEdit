function Get-LdapRootDSE {
	<#
	.SYNOPSIS
		Gets an LDAP RootDSE directory entry.

	.DESCRIPTION
		Binds to RootDSE on the default directory server or a specified server, optionally using explicit credentials.

	.PARAMETER Server
		Directory server on which to query RootDSE.

	.PARAMETER Credential
		Credential used to bind to RootDSE.

	.EXAMPLE
		PS C:\> Get-LdapRootDSE -Server 'dc01.contoso.com'

		Returns the RootDSE directory entry from dc01.contoso.com using the current user's credentials.
	#>
	[OutputType([System.DirectoryServices.DirectoryEntry])]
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