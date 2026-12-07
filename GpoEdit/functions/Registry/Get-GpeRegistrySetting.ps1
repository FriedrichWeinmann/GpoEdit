function Get-GpeRegistrySetting {
	<#
	.SYNOPSIS
		Gets registry settings from Group Policy objects.

	.DESCRIPTION
		Recursively reads registry policy values from each supplied Group Policy object. Results can be returned as registry-specific objects or generic GpoEdit entries.

	.PARAMETER GpObject
		Group Policy objects whose machine and user registry settings are read.

	.PARAMETER AsEntry
		Returns each result as a generic GpoEdit entry instead of a registry-specific object.

	.EXAMPLE
		PS C:\> Get-GpeGroupPolicy -Name 'Workstations' | Get-GpeRegistrySetting

		Gets machine and user registry policy values from the Workstations Group Policy object.
	#>
	[CmdletBinding()]
	param (
		[Parameter(ValueFromPipeline = $true)]
		$GpObject,

		[switch]
		$AsEntry
	)

	begin {
		function Get-GPRegistryChild {
			[CmdletBinding()]
			param (
				[string]
				$Path,
        
				[string]
				$Hive,
        
				$Gpo
			)
        
			try { $findings = $Gpo.GetRegistrySettings($Hive, $Path) }
			catch { return }
        
			foreach ($finding in $findings) {
				if ($null -eq $finding) { continue }
				if ($finding.GetType().FullName -ne 'Microsoft.GroupPolicy.RegistryItem') {
					$finding
					continue
				}
        
				Get-GPRegistryChild -Hive $Hive -Gpo $Gpo -Path $finding.KeyPath
			}
		}

		$allHives = @{
			<#
			ClassesRoot = @(

			)
			#>
			CurrentUser = @(
				'AppEvents'
				'Console'
				'Control Panel'
				'Environment'
				'EUDC'
				'Keyboard Layout'
				'Network'
				'Printers'
				'Remote'
				'SOFTWARE'
				'System'
				'Volatile Environment'
			)
			LocalMachine = @(
				'COMPONENTS'
				'HARDWARE'
				'SAM'
				'SECURITY'
				'SOFTWARE'
				'SYSTEM'
			)
			Users = @(
				'.DEFAULT'
				'S-1-5-18'
				'S-1-5-19'
				'S-1-5-20'
			)
		}

		$valueCode = {
			$this.Data.Value
		}

		$dc = [System.DirectoryServices.ActiveDirectory.Domain]::GetCurrentDomain().PdcRoleOwner
		if (-not $dc) {
			$ctx = [System.DirectoryServices.ActiveDirectory.DirectoryContext]::new([System.DirectoryServices.ActiveDirectory.DirectoryContextType]::DirectoryServer, $env:COMPUTERNAME)
			$dc = [System.DirectoryServices.ActiveDirectory.DomainController]::GetDomainController($ctx)
		}
	}
	process {
		foreach ($object in $GpObject) {
			$gpo = [Microsoft.GroupPolicy.GroupPolicyObject]::new()
			$gpo.OpenDSGpo($dc, $object.ID, $false, $true)

			$results = foreach ($hive in $allHives.Keys) {
				foreach ($node in $allHives[$hive]) {
					Get-GPRegistryChild -Hive $hive -Path $node -Gpo $gpo
				}
			}
			$gpo.Dispose()

			foreach ($result in $results) {
				$data = @{ }
				foreach ($property in $result.PSObject.Properties) { $data[$property.Name] = $property.Value }
				if ($AsEntry) {
					New-GpeEntry -GpObject $object -Provider Registry -Type Value -Identity ('{0}:{1}>{2}' -f $result.Hive, $result.FullKeyPath, $result.ValueName) -Value $valueCode -Data $data
				}
				else {
					[PSCustomObject]@{
						PSTypeName = 'GpoEdit.Registry.Entry'
						GPO        = $object
						Hive       = $data.Hive
						KeyPath    = $data.KeyPath
						Name       = $data.ValueName
						Value      = $data.Value
						Data       = $data
					}
				}
			}
		}
	}
}