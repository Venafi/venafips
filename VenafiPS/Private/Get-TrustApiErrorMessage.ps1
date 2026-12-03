function Get-TrustApiErrorMessage {
    <#
    .SYNOPSIS
    Get the reason from a failed Certificate Manager, SaaS/NGTS api call

    .DESCRIPTION
    Failed calls return a json body with an errors array.  Return the messages from it, otherwise the exception message.

    .PARAMETER ErrorRecord
    Error record from a failed Invoke-TrustRestMethod call

    .EXAMPLE
    Get-TrustApiErrorMessage -ErrorRecord $_
    #>

    [CmdletBinding()]
    [OutputType([string])]
    param (
        [Parameter(Mandatory)]
        [System.Management.Automation.ErrorRecord] $ErrorRecord
    )

    $details = $ErrorRecord.ErrorDetails.Message
    if ( $details ) {
        try {
            $messages = @(($details | ConvertFrom-Json -ErrorAction Stop).errors | Where-Object { $_.message } | ForEach-Object { $_.message })
            if ( $messages ) {
                return ($messages -join '  ')
            }
        }
        catch {
            Write-Verbose 'The error response is not json'
        }
    }

    $ErrorRecord.Exception.Message
}
