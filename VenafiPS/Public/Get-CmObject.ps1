function Get-CmObject {
    <#
    .SYNOPSIS
    Get object information

    .DESCRIPTION
    Return object information by either path or guid.  This will return a standard object which can be used with many other functions.

    .PARAMETER Path
    The full path to the object.
    \ved\policy will be automatically applied if a full path isn't provided.

    .PARAMETER Guid
    Guid of the object

    .PARAMETER TrustClient
    Authentication for the function.
    The value defaults to the script session object $TrustClient created by New-TrustClient.

    .INPUTS
    Path, Guid

    .OUTPUTS
    PSCustomObject

    .EXAMPLE
    Get-CmObject -Path '\VED\Policy\My object'

    Get an object by path

    .EXAMPLE
    [guid]'dab22152-0a81-4fb8-a8da-8c5e3d07c3f1' | Get-CmObject

    Get an object by guid

    .LINK
    https://venafi.github.io/VenafiPS/functions/Get-CmObject/

    .LINK
    https://github.com/Venafi/VenafiPS/blob/main/VenafiPS/Public/Get-CmObject.ps1

    #>

    [Alias('Get-VdcObject')]
    [CmdletBinding()]

    param (
        [Parameter(Mandatory, ParameterSetName = 'ByPath', ValueFromPipeline, ValueFromPipelineByPropertyName, Position = 0)]
        [ValidateNotNullOrEmpty()]
        [Alias('DN')]
        [String[]] $Path,

        [Parameter(Mandatory, ParameterSetName = 'ByGuid', ValueFromPipeline)]
        [ValidateNotNullOrEmpty()]
        [Alias('ObjectGuid')]
        [guid[]] $Guid,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [TrustClient] $TrustClient
    )

    begin {
    }

    process {

        # api calls are made here, not in the CmObject class.  see the note in the class.
        $items = if ( $PSCmdLet.ParameterSetName -eq 'ByPath' ) { $Path } else { $Guid }

        foreach ($item in $items) {

            $response = if ( $PSCmdLet.ParameterSetName -eq 'ByPath' ) {
                $item = $item | ConvertTo-CmFullPath
                Invoke-TrustRestMethod -Method Post -UriLeaf 'config/DnToGuid' -Body @{ ObjectDN = $item }
            }
            else {
                Invoke-TrustRestMethod -Method Post -UriLeaf 'config/GuidToDN' -Body @{ ObjectGUID = "{$item}" }
            }

            switch ($response.Result) {
                1 {
                    if ( $PSCmdLet.ParameterSetName -eq 'ByPath' ) {
                        [CmObject]::new($item, $response.Guid, $response.ClassName)
                    }
                    else {
                        [CmObject]::new($response.ObjectDN, $item, $response.ClassName)
                    }
                }
                7 { throw [System.UnauthorizedAccessException]::new($response.Error) }
                400 { throw [System.Management.Automation.ItemNotFoundException]::new($response.Error) }
                default { throw $response.Error }
            }
        }
    }
}

