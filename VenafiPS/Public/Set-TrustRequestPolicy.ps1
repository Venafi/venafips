function Set-TrustRequestPolicy {
    <#
    .SYNOPSIS
    Update an existing request policy

    .DESCRIPTION
    Update details of existing request policies.
    Additional properties will be available in the future.

    .PARAMETER RequestPolicy
    The request policy to update.  Specify either ID or name.

    .PARAMETER Name
    Provide a new name for the request policy if you wish to change it.

    .PARAMETER Description
    Provide a new description for the request policy if you wish to change it.

    .PARAMETER CertificateAuthority
    Update the certificate authority associated with this template.  Specify by name or ID.

    .PARAMETER ProductOption
    When updating the certificate authority, specify the product option to use as well.  Specify by name or ID.

    .PARAMETER PassThru
    Return the newly updated object

    .PARAMETER TrustClient
    Authentication for the function.
    The value defaults to the script session object $TrustClient created by New-TrustClient.

    .INPUTS
    ID

    .OUTPUTS
    PSCustomObject

    .EXAMPLE
    Set-TrustRequestPolicy -RequestPolicy 'DigiCert' -Name 'ThisNameIsBetter'

    Rename an existing request policy

    .EXAMPLE
    Set-TrustRequestPolicy -RequestPolicy 'MyPolicy' -CertificateAuthority 'GreatCA' -ProductOption 'BestOption'

    Change the certificate authority and product option associated with this template.  This will update all certificate requests using this template to use the new CA and product option as well.

    .EXAMPLE
    Set-TrustRequestPolicy -RequestPolicy 'MyPolicy' -Description 'Updated description'

    Update the description for this template

    .EXAMPLE
    Get-TrustRequestPolicy -All -CA 'OldCA' | Set-TrustRequestPolicy -CertificateAuthority 'newCA' -ProductOption 'NewOption'

    Update all templates using a specific CA to use a new CA and product option
    #>

    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Base')]
    [Alias('Set-TrustIssuingTemplate', 'Set-VcIssuingTemplate')]

    param (

        [Parameter(Mandatory, ValueFromPipelineByPropertyName)]
        [Alias('IssuingTemplate', 'issuingTemplateId')]
        [string] $RequestPolicy,

        [Parameter()]
        [string] $Name,

        [Parameter()]
        [string] $Description,

        [Parameter(Mandatory, ParameterSetName = 'CA')]
        [string] $CertificateAuthority,

        [Parameter(Mandatory, ParameterSetName = 'CA')]
        [string] $ProductOption,

        [Parameter()]
        [switch] $PassThru,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [TrustClient] $TrustClient = (Get-TrustClient)
    )

    begin {

        switch ($PSBoundParameters.Keys ) {
            'CertificateAuthority' {
                $ca = $CertificateAuthority | Get-TrustData -Type 'CertificateAuthority' -Object -FailOnNotFound
                $thisProductOption = $ca.productOptions | Where-Object { $ProductOption -in $_.id, $_.productName }
            }

            Default {}
        }
    }

    process {

        $thisTemplate = $RequestPolicy | Get-TrustData -Type 'RequestPolicy' -Object

        if ( -not $thisTemplate ) {
            # process the next one in the pipeline if we don't have a valid ID this time
            Write-Error "Request policy $RequestPolicy does not exist"
            return
        }

        $params = @{
            Method  = 'Put'
            UriLeaf = 'certificateissuingtemplates/{0}' -f $thisTemplate.issuingTemplateId
            Body    = @{
                keyTypes                            = $thisTemplate.keyTypes
                keyReuse                            = $thisTemplate.keyReuse
                name                                = $thisTemplate.name
                resourceConsumerUserIds             = $thisTemplate.resourceConsumerUserIds
                extendedKeyUsageValues              = $thisTemplate.extendedKeyUsageValues
                product                             = $thisTemplate.product
                certificateAuthority                = $thisTemplate.certificateAuthority
                keyGeneratedByVenafiAllowed         = $thisTemplate.keyGeneratedByVenafiAllowed
                csrUploadAllowed                    = $thisTemplate.csrUploadAllowed
                everyoneIsConsumer                  = $thisTemplate.everyoneIsConsumer
                certificateAuthorityProductOptionId = $thisTemplate.certificateAuthorityProductOptionId
                driverGeneratedCsr                  = $thisTemplate.driverGeneratedCsr
                description                         = $thisTemplate.description
                driverId                            = $thisTemplate.driverId
            }
        }

        switch ( $PSBoundParameters.Keys ) {

            'Name' {
                $params.Body.name = $Name
            }

            'Description' {
                $params.Body.description = $Description
            }

            'CertificateAuthority' {

                if ( -not $thisProductOption ) {
                    Write-Error "No product option found for certificate authority $CertificateAuthority matching $ProductOption"
                    return
                }

                $params.Body.certificateAuthority = $ca.type
                $params.Body.certificateAuthorityProductOptionId = $thisProductOption.Id
                $params.Body.product.certificateAuthority = $thisProductOption.productDetails.certificateAuthority
                $params.Body.product.productName = $thisProductOption.productDetails.productName
                $params.Body.product.productTypes = $thisProductOption.productDetails.productTypes
            }
        }

        if ( $PSCmdlet.ShouldProcess($thisTemplate.name, "Update request policy") ) {
            $response = Invoke-TrustRestMethod @params

            if ( $PassThru ) {
                $response
            }
        }

    }
}

