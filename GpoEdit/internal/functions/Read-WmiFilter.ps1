function Read-WmiFilter {
	<#
	.SYNOPSIS
		Parses the conditions stored in a Group Policy WMI filter.

	.DESCRIPTION
		Reads the semicolon-delimited msWMI-Parm2 value of a Group Policy WMI filter.
		Returns one object per condition with its query syntax, WMI namespace, and query text.
		Each object's string representation shows the namespace and query.

	.PARAMETER FilterString
		The serialized WMI filter conditions from the msWMI-Parm2 directory attribute.

	.EXAMPLE
		PS C:\> Read-WmiFilter -FilterString '1;3;10;35;WQL;root\CIMv2;SELECT * FROM Win32_OperatingSystem;'

		Returns one condition with WQL syntax, the root\CIMv2 namespace, and a query for operating system instances.
	#>
	[CmdletBinding()]
	param (
		[string]
		$FilterString
	)
	process {
		$parts = $FilterString -split ';'
		$total = $parts[0] -as [int]

		$conditions = foreach ($index in 1..$total) {
			$base = ($index - 1) * 6 + 1
			[PSCustomObject]@{
				Syntax    = $parts[$base + 3]
				Namespace = $parts[$base + 4]
				Query     = $parts[$base + 5]
			}
		}
		$conditions | Add-Member -MemberType ScriptMethod -Name ToString -Value {
			'{0} | {1}' -f $this.Namespace, $this.Query
		} -Force -PassThru
	}
}