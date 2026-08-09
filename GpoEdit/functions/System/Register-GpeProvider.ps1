function Register-GpeProvider {
	<#
	.SYNOPSIS
		Register the logic to read and write a particular aspect of a Group Policy Object's settings.
	
	.DESCRIPTION
		Register the logic to read and write a particular aspect of a Group Policy Object's settings.
		Since each GPO extension has its own way of defining settings and there is no unified API for GPO, each extension must be implemented in its own respective way.
	
	.PARAMETER Name
		The name of the provider.
		Must be unique.
	
	.PARAMETER Get
		The logic used to read from a group policy object.
		This script receives one input: A Group Policy object as returned by Get-GpeGroupPolicy.
		Should return objects created by New-GpeEntry.
	
	.PARAMETER Set
		The logic used to write settings to a group policy object.
		This script receives two inputs:
		- A Group Policy object
		- A Parameters hashtable, describing the settings to write.

	.PARAMETER Remove
		The logic used to clear a setting from a group policy object.
		This script receives two inputs:
		- A Group Policy object
		- A Parameters hashtable, describing the setting to delete.
	
	.PARAMETER Parameters
		The parameters the write operation supports.
		Expects a hashtable with ...
		- the key being the name of the parameter
		- the value being a boolean, describing whether the parameter is mandatory or not.
	
	.PARAMETER Description
		Describe the provider, what it does and what a user needs to know about it.

	.PARAMETER ExtensionID
		The ID of the Client Side Group Policy extension this plugin matches to.
		Used to determine, whether a group policy object contains an unmanaged aspect or not.
	
	.EXAMPLE
		PS C:\> Register-GpeProvider -Name Registry -Get $get -Set $set -Remove $remove -Parameters $param -Description 'Read or write registry-based settings' -ExtensionID $guid

		Registers the registry provider to read and write GPO settings based on registry values.
	#>
	[CmdletBinding()]
	param (
		[Parameter(Mandatory = $true)]
		[string]
		$Name,

		[Parameter(Mandatory = $true)]
		[scriptblock]
		$Get,

		[scriptblock]
		$Set,

		[scriptblock]
		$Remove,
		
		[Parameter(Mandatory = $true)]
		[hashtable]
		$Parameters,

		[string]
		$Description,

		[Parameter(Mandatory = $true)]
		[guid[]]
		$ExtensionID
	)

	begin {
		$illegalParams = 'Provider', 'GpName', 'Value', 'GpObject', 'Session'
		foreach ($parameter in $illegalParams) {
			if ($Parameters.Keys -contains $parameter) { throw "Reserved Parameter: $parameter" }
		}
	}
	process {
		$script:gpoContentProvider[$Name] = [PSCustomObject]@{
			PSTypeName  = 'GpoEdit.Provider'
			Name        = $Name
			Description = $Description
			Get         = $Get
			Set         = $Set
			Remove      = $Remove
			Parameters  = $Parameters
			ExtensionID = $ExtensionID
		}
	}
}