# Override to allow successful testing on machines without the GPO module
if (-not $global:_GpoEdit_SkipAssemblies) {
	try { Add-Type -AssemblyName 'Microsoft.GroupPolicy.Management.Interop' -ErrorAction Stop }
	catch {
		$message = 'Failed to load the GPO assemblies! This generally means the GPO PowerShell Module has not been installed on the computer! Install the Group Policy Management Features to proceed!'
		$file = Get-Item -Path 'C:\Windows\Microsoft.Net\assembly\GAC_64\Microsoft.GroupPolicy.Management.Interop\*\Microsoft.GroupPolicy.Management.Interop.dll' -ErrorAction SilentlyContinue
		if (-not $file) {
			Write-Warning $message
			throw $message
		}
	
		try {
			Add-Type -LiteralPath $file.FullName -ErrorAction Stop
		}
		catch {
			Write-Warning $message
			throw $message
		}
	}
}

try { $null = Get-Acl . -ErrorAction Ignore } catch { }