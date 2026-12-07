function Get-GpeWmiFilter {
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