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

	.PARAMETER Credential
		Credentials to use for the AD request.
		Will be ignore for trying to access the comments files.

	.EXAMPLE
		PS C:\> Get-GpeGroupPolicy

		List all Group Policy objects in the current domain.
	#>
	[CmdletBinding()]
	Param (
		[string]
		$Name = '*',

		[string]
		$Server,

		[PSCredential]
		$Credential
	)
	process {
		$param = @{
			Property   = 'CN', 'DisplayName', 'DistinguishedName', 'GpcFileSysPath', 'GpcMachineExtensionNames', 'VersionNumber', 'GpcUserExtensionNames', 'GpcWQLFilter'
			LdapFilter = '(objectCategory=groupPolicyContainer)'
		}
		if ($Server) { $param.Server = $Server }
		if ($Credential) { $param.Credential = $Credential }
		$gpos = Get-LdapObject @param

		foreach ($gpo in $gpos) {
			if ($gpo.CN -notlike $Name -and $gpo.DisplayName -notlike $Name) { continue }

			$commentPath = Join-Path -Path $gpo.GpcFileSysPath -ChildPath GPO.CMT

			$item = [PSCustomObject]@{
				PSTypeName        = 'GpoEdit.GroupPolicy'
				ID                = $gpo.CN
				DisplayName       = $gpo.DisplayName
				Comment           = (Get-Content -Path $commentPath -ErrorAction Ignore) -join "`n"
				Version           = $gpo.VersionNumber
				WMIFilter         = $gpo.GpcWQLFilter

				DistinguishedName = $gpo.DistinguishedName
				Path              = $gpo.GpcFileSysPath

				MachineExtensions = Resolve-GpeExtension -String $gpo.GpcMachineExtensionNames
				UserExtensions    = Resolve-GpeExtension -String $gpo.GpcUserExtensionNames
			}
			Add-Member -InputObject $item -MemberType ScriptMethod -Name ToString -Value { $this.DisplayName } -Force -PassThru
		}
	}
}