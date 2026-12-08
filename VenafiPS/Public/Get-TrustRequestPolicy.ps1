function Get-TrustRequestPolicy {
    <#
    .SYNOPSIS
    Get request policy info

    .DESCRIPTION
    Get 1 or more request policy details

    .PARAMETER RequestPolicy
    Request policy ID or name

    .PARAMETER All
    Get all request policies

    .PARAMETER CertificateAuthority
    Limit templates to those using a specific certificate authority.  Specify by name or ID.

    .PARAMETER TrustClient
    Authentication for the function.
    The value defaults to the script session object $TrustClient created by New-TrustClient.

    .INPUTS
    ID

    .EXAMPLE
    Get-TrustRequestPolicy -RequestPolicy 'ca7ff555-88d2-4bfc-9efa-2630ac44c1f2'

    issuingTemplateId                   : 0a19eaf2-b22b-11ea-a1eb-a37c69eabd4e
    companyId                           : 09b24f81-b22b-11ea-91f3-ebd6dea5452f
    certificateAuthority                : BUILTIN
    name                                : Default
    certificateAuthorityAccountId       : 0a19eaf0-b22b-11ea-a1eb-a37c69eabd4e
    certificateAuthorityProductOptionId : 0a19eaf1-b22b-11ea-a1eb-a37c69eabd4e
    product                             : @{certificateAuthority=BUILTIN; productName=Default Product; productTypes=System.Object[]; validityPeriod=P90D}
    priority                            : 0
    systemGenerated                     : True
    creationDate                        : 6/19/2020 8:47:30 AM
    modificationDate                    : 6/19/2020 8:47:30 AM
    status                              : AVAILABLE
    reason                              :
    referencingApplicationIds           : {995d1fb0-67e9-11eb-a8a7-794fe75a8e6f}
    subjectCNRegexes                    : {.*}
    subjectORegexes                     : {.*}
    subjectOURegexes                    : {.*}
    subjectSTRegexes                    : {.*}
    subjectLRegexes                     : {.*}
    subjectCValues                      : {.*}
    sanRegexes                          : {.*}
    sanDnsNameRegexes                   : {.*}
    keyTypes                            : {@{keyType=RSA; keyLengths=System.Object[]}}
    keyReuse                            : False
    extendedKeyUsageValues              : {}
    csrUploadAllowed                    : True
    keyGeneratedByVenafiAllowed         : False
    resourceConsumerUserIds             : {}
    resourceConsumerTeamIds             : {}
    everyoneIsConsumer                  : True

    Get a single object by ID

    .EXAMPLE
    Get-TrustRequestPolicy -RequestPolicy 'MyPolicy'

    Get a single object by name.  The name is case sensitive.

    .EXAMPLE
    Get-TrustRequestPolicy -All

    Get all request policies

    .EXAMPLE
    Get-TrustRequestPolicy -All -CA 'MyCA'

    Get all request policies with a specific certificate authority

    #>

    [CmdletBinding(DefaultParameterSetName = 'ID')]
    [Alias('Get-TrustIssuingTemplate', 'Get-VcIssuingTemplate')]

    param (

        [Parameter(Mandatory, ParameterSetName = 'ID', ValueFromPipelineByPropertyName, Position = 0)]
        [Alias('IssuingTemplate', 'issuingTemplateId')]
        [string] $RequestPolicy,

        [Parameter(Mandatory, ParameterSetName = 'All')]
        [switch] $All,

        [Parameter(ParameterSetName = 'All')]
        [Alias('CA')]
        [string] $CertificateAuthority,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [TrustClient] $TrustClient = (Get-TrustClient)
    )

    begin {
        if ( $CertificateAuthority ) {
            $caId = Get-TrustData -InputObject $CertificateAuthority -Type 'CertificateAuthority' -FailOnNotFound
        }
    }

    process {

        $params = @{
            UriLeaf = 'certificateissuingtemplates'
        }

        if ( $PSBoundParameters.ContainsKey('RequestPolicy') ) {
            if ( Test-IsGuid($RequestPolicy) ) {
                $params.UriLeaf += "/{0}" -f $RequestPolicy
            }
            else {
                # search by name
                return Get-TrustRequestPolicy -All | Where-Object { $_.name -eq $RequestPolicy }
            }
        }

        try {
            $response = Invoke-TrustRestMethod @params
        }
        catch {
            if ( $_.Exception.Response.StatusCode.value__ -eq 404 ) {
                # not found, return nothing
                return
            }
            else {
                throw $_
            }
        }

        if ( $response.PSObject.Properties.Name -contains 'certificateissuingtemplates' ) {
            $templates = $response | Select-Object -ExpandProperty certificateissuingtemplates
        }
        else {
            $templates = $response
        }

        if ( $templates ) {

            if ( $caId ) {
                $templates | Where-Object certificateAuthorityAccountId -eq $caId | Select-Object -Property @{'n' = 'issuingTemplateId'; 'e' = { $_.id } }, * -ExcludeProperty id
            }
            else {
                $templates | Select-Object -Property @{'n' = 'issuingTemplateId'; 'e' = { $_.id } }, * -ExcludeProperty id
            }
        }
    }
}

