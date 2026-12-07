function Read-WmiFilter {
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