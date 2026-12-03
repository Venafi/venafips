function Get-CmAllowedAlgorithm {
    <#
    .SYNOPSIS
    Get the key algorithms policy allows for new certificates in a folder

    .DESCRIPTION
    Get the key algorithms policy allows for a new certificate created in a folder, eg. by New-CmCertificate.
    Policy can only narrow the system wide list, from the top of the tree down.
    Requires v25.1 or later.

    .PARAMETER Path
    Folder the certificate will be created in

    .PARAMETER CertificateType
    Certificate type, as provided to New-CmCertificate, eg. Server, User, Device, or Code Signing.
    The default is a server certificate.

    .PARAMETER TrustClient
    Authentication for the function.

    .OUTPUTS
    PSCustomObject with Name, AlgorithmId, Description, and StrengthCategory, in system wide order.
    Nothing when the server doesn't return a list.
    #>

    [CmdletBinding()]

    param (
        [Parameter(Mandatory)]
        [string] $Path,

        [Parameter()]
        [string] $CertificateType,

        [Parameter()]
        [TrustClient] $TrustClient
    )

    # same mapping the server uses for CertificateType in certificates/request
    $schemaClass = switch -Wildcard ($CertificateType) {
        { -not $_ } { 'X509 Server Certificate'; break }
        'X509 *' { $_; break }
        '*server*' { 'X509 Server Certificate'; break }
        '*user*' { 'X509 User Certificate'; break }
        '*device*' { 'X509 Device Certificate'; break }
        '*code*' { 'X509 Code Signing Certificate'; break }
        '*time*' { 'X509 Time Stamping Certificate'; break }
        '*auto*' { 'X509 Certificate'; break }
        default { 'X509 Server Certificate' }
    }

    $params = @{
        UriLeaf = 'algorithmselector/getallowedalgorithms'
        Method  = 'Post'
        Body    = @{ ObjectDN = $Path; SchemaClass = $schemaClass }
    }
    if ( $TrustClient ) { $params.TrustClient = $TrustClient }

    Invoke-TrustRestMethod @params | Select-Object -ExpandProperty Selectors |
        Select-Object -Property @{'n' = 'Name'; 'e' = { $_.Algorithm } }, @{'n' = 'AlgorithmId'; 'e' = { $_.PkixParameterSetOid } }, Description, StrengthCategory, @{'n' = 'SchemaClass'; 'e' = { $schemaClass } }
}
