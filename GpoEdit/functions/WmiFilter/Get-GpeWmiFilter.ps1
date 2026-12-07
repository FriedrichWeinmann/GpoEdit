function Get-GpeWmiFilter {
	<#
	.SYNOPSIS
		Searches Active Directory for Group Policy WMI filters.

	.DESCRIPTION
		Retrieves Group Policy WMI filters from Active Directory and filters them by name and, optionally, ID.
		Returns filter objects with their names, IDs, descriptions, authors, distinguished names, and parsed WMI conditions.

	.PARAMETER Name
		Name of the WMI filter to match. Supports wildcards.
		Defaults to: '*'

	.PARAMETER ID
		One or more WMI filter GUIDs to match in addition to the name filter.

	.PARAMETER Server
		Domain controller or LDAP server to query.
		If omitted, uses the current directory context.

	.PARAMETER Credential
		Credentials to use for the AD request.
		If omitted, uses the calling identity.

	.EXAMPLE
		PS C:\> Get-GpeWmiFilter -Name 'Windows 11*' -Server 'dc01.contoso.com'

		Returns WMI filters whose names begin with 'Windows 11' from the domain queried through dc01.contoso.com, including their parsed WMI conditions.
	#>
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