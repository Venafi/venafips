function Invoke-CmCertificateAction {
    <#
    .SYNOPSIS
    Perform an action against a certificate

    .DESCRIPTION
    One stop shop for basic certificate actions.
    You can Retire, Reset, Renew, Push, Validate, Revoke, or Delete.
    If using PowerShell v7+, this will be run in parallel.

    .PARAMETER Path
    Full path to the certificate

    .PARAMETER Disable
    Disable a certificate

    .PARAMETER Reset
    Reset the state of a certificate and its associated applications

    .PARAMETER Renew
    Requests immediate renewal for an existing certificate

    .PARAMETER Algorithm
    Renew with a new key algorithm, eg. to move to a post-quantum algorithm.
    Provide the name, eg. ML-DSA65 or 'ECDSA P-256'; tab completion lists the algorithms the server supports.
    The algorithm is set on the certificate before renewal.  If policy doesn't allow it, the server's reason is returned in Error and nothing is changed.
    The CA must also support the algorithm; use -CertificateAuthorityPath to move to one that does.
    Renew only, requires v25.1 or later.

    .PARAMETER CertificateAuthorityPath
    Renew with a different CA template, eg. one that issues post-quantum certificates.
    The CA template is set on the certificate before renewal.
    If policy locks the certificate's CA to a different template, nothing is changed and Error says which folder sets it.
    Renew only.

    .PARAMETER Wait
    Wait for each renewal to finish and report the result, including errors from the CA.
    Without -Wait, Success means the renewal was requested, not that a certificate was issued.
    Renew only.

    .PARAMETER TimeoutSec
    The number of seconds to wait for each renewal with -Wait.  The default is 300.
    Renew only.

    .PARAMETER Push
    Provisions the same certificate and private key to one or more devices or servers.
    The certificate must be associated with one or more Application objects.
    By default, this will provision the certificate to all associated applications.
    To specify a subset of applications, use the AdditionalParameter parameter as shown in the examples.

    .PARAMETER Validate
    Initiates SSL/TLS network validation

    .PARAMETER Revoke
    Sends a revocation request to the certificate CA

    .PARAMETER Delete
    Delete a certificate.

    .PARAMETER AdditionalParameter
    Additional items specific to the action being taken, if needed.
    See the examples for suggestions.

    .PARAMETER ThrottleLimit
    Limit the number of threads when running in parallel; the default is 100.
    Setting the value to 1 will disable multithreading.
    On PS v5 the ThreadJob module is required.  If not found, multithreading will be disabled.

    .PARAMETER TrustClient
    Authentication for the function.
    The value defaults to the script session object $TrustClient created by New-TrustClient.

    .INPUTS
    Path

    .OUTPUTS
    PSCustomObject with the following properties:
        CertificateID - Certificate path
        Success - A value of true indicates that the action was successful
        Error - Indicates any errors that occurred. Not returned when Success is true
    When renewing with -Algorithm or -CertificateAuthorityPath, also:
        PreviousAlgorithm - The certificate's algorithm before the change
        PreviousCertificateAuthorityPath - The certificate's CA template before the change

    .EXAMPLE
    Invoke-CmCertificateAction -Path '\VED\Policy\My folder\app.mycompany.com' -Revoke

    Perform an action

    .EXAMPLE
    Invoke-CmCertificateAction -Path '\VED\Policy\My folder\app.mycompany.com' -Delete -Confirm:$false

    Perform an action bypassing the confirmation prompt.  Only applicable to revoke, disable, and delete.

    .EXAMPLE
    Invoke-CmCertificateAction -Path '\VED\Policy\My folder\app.mycompany.com' -Revoke -Confirm:$false | Invoke-CmCertificateAction -Delete -Confirm:$false

    Chain multiple actions together

    .EXAMPLE
    Invoke-CmCertificateAction -Path '\VED\Policy\My folder\app.mycompany.com' -Push -AdditionalParameter @{'PushToAll'=$false; 'ApplicationDN'=@('\VED\Policy\My folder\app.mycompany.com\app1','\VED\Policy\My folder\app.mycompany.com\app2')}

    Perform a push to a subset of associated applications overwriting the default of pushing to all.

    .EXAMPLE
    Invoke-CmCertificateAction -Path '\VED\Policy\My folder\app.mycompany.com' -Revoke -AdditionalParameter @{'Comments'='Key compromised'; 'Reason'='3'}

    Perform a revoke sending additional parameters.

    .EXAMPLE
    Find-CmCertificate -Algorithm 'ECDSA P-256', 'Ed25519' | Invoke-CmCertificateAction -Renew -Algorithm 'ECDSA P-384' -WhatIf

    Show which P-256 and Ed25519 certificates would move to P-384, eg. where ML-DSA isn't supported yet.  Run again without -WhatIf to renew them.

    .EXAMPLE
    Find-CmCertificate -Path '\VED\Policy\Pilot' -Algorithm 'RSA 2048' | Invoke-CmCertificateAction -Renew -Algorithm ML-DSA87 -CertificateAuthorityPath '\VED\Policy\Administration\CAs\PQC CA' -WhatIf

    Show which certificates would move from RSA 2048 to ML-DSA87 from a post-quantum CA.  Run again without -WhatIf to renew them.

    .EXAMPLE
    $results = Find-CmCertificate -Path '\VED\Policy\Pilot' -Algorithm 'RSA 2048' | Invoke-CmCertificateAction -Renew -Algorithm ML-DSA87 -CertificateAuthorityPath '\VED\Policy\Administration\CAs\PQC CA' -Wait -Confirm:$false
    $results | Where-Object Success -eq $false

    Move certificates to ML-DSA87 from a post-quantum CA, wait for each renewal, and list the ones that failed with the reason, eg. the CA rejecting the algorithm.

    .EXAMPLE
    $results | Where-Object Success | ForEach-Object { Invoke-CmCertificateAction -Path $_.Path -Renew -Algorithm $_.PreviousAlgorithm -CertificateAuthorityPath $_.PreviousCertificateAuthorityPath -Confirm:$false }

    Move the certificates from the previous example back to their previous algorithm and CA.

    Comments: The details about why the certificate is being revoked. Be sure the comment length does not exceed the limitation from the CA. When accepting a revocation request, they may handle data outside their limits differently. For Entrust CA or EntrustPKI CA, the maximum character limit is 250.

    Values for Reason can be:
        0: None
        1: User key compromised
        2: CA key compromised
        3: User changed affiliation
        4: Certificate superseded
        5: Original use no longer valid


    .LINK
    https://docs.venafi.com/Docs/current/TopNav/Content/SDK/WebSDK/r-SDK-POST-Certificates-Reset.php

    .LINK
    https://docs.venafi.com/Docs/current/TopNav/Content/SDK/WebSDK/r-SDK-POST-Certificates-renew.php

    .LINK
    https://docs.venafi.com/Docs/current/TopNav/Content/SDK/WebSDK/r-SDK-POST-Certificates-Push.php

    .LINK
    https://docs.venafi.com/Docs/current/TopNav/Content/SDK/WebSDK/r-SDK-POST-Certificates-Validate.php

    .LINK
    https://docs.venafi.com/Docs/current/TopNav/Content/SDK/WebSDK/r-SDK-POST-Certificates-revoke.php

    #>

    [Alias('Invoke-VdcCertificateAction')]
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', '', Justification = 'Params being used in paramset check, not by variable')]

    param (
        [Parameter(Mandatory, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [ValidateNotNullOrEmpty()]
        [Alias('CertificateID', 'id')]
        [string] $Path,

        [Parameter(Mandatory, ParameterSetName = 'Disable')]
        [Alias('Retire')]
        [switch] $Disable,

        [Parameter(Mandatory, ParameterSetName = 'Reset')]
        [switch] $Reset,

        [Parameter(Mandatory, ParameterSetName = 'Renew')]
        [switch] $Renew,

        [Parameter(ParameterSetName = 'Renew')]
        [ValidateNotNullOrEmpty()]
        [string] $Algorithm,

        [Parameter(ParameterSetName = 'Renew')]
        [ValidateNotNullOrEmpty()]
        [Alias('CertificateAuthorityDN', 'CADN')]
        [string] $CertificateAuthorityPath,

        [Parameter(ParameterSetName = 'Renew')]
        [switch] $Wait,

        [Parameter(ParameterSetName = 'Renew')]
        [ValidateRange(1, 86400)]
        [int32] $TimeoutSec = 300,

        [Parameter(Mandatory, ParameterSetName = 'Push')]
        [switch] $Push,

        [Parameter(Mandatory, ParameterSetName = 'Validate')]
        [switch] $Validate,

        [Parameter(Mandatory, ParameterSetName = 'Revoke')]
        [switch] $Revoke,

        [Parameter(Mandatory, ParameterSetName = 'Delete')]
        [switch] $Delete,

        [Parameter()]
        [hashtable] $AdditionalParameter,

        [Parameter()]
        [int32] $ThrottleLimit = 100,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [TrustClient] $TrustClient = (Get-TrustClient)
    )

    begin {

        $allCerts = [System.Collections.Generic.List[string]]::new()

        # resolve once here as private functions aren't available in the parallel scriptblock
        $algorithmId = $null
        $migrateText = @()

        if ( $Algorithm ) {
            if ( $TrustClient.PlatformData.Version -lt [version]'25.1' ) {
                throw [System.NotSupportedException]::new(('-Algorithm requires v25.1 or later; this server is v{0}' -f $TrustClient.PlatformData.Version))
            }
            $algorithmId = Resolve-CmAlgorithm -Algorithm $Algorithm
            $migrateText += "algorithm $Algorithm"
        }

        if ( $CertificateAuthorityPath ) {
            $CertificateAuthorityPath = ConvertTo-CmFullPath -Path $CertificateAuthorityPath
            if ( -not (Test-CmObject -Path $CertificateAuthorityPath -ExistOnly -TrustClient $TrustClient) ) {
                throw [System.ArgumentException]::new(("CA template '{0}' doesn't exist" -f $CertificateAuthorityPath), 'CertificateAuthorityPath')
            }
            $migrateText += "CA $CertificateAuthorityPath"
        }
    }

    process {

        $addThis = $true

        if ( $PsCmdlet.ParameterSetName -in 'Delete', 'Revoke', 'Disable' ) {
            $addThis = $PSCmdlet.ShouldProcess($Path, ('{0} certificate' -f $PsCmdlet.ParameterSetName))
        }

        if ( $migrateText ) {
            # changing the algorithm or CA changes the certificate, so confirm
            $addThis = $PSCmdlet.ShouldProcess($Path, ('Renew certificate with {0}' -f ($migrateText -join ' and ')))
        }

        if ( $addThis ) { $allCerts.Add($Path) }

    }

    end {

        if ( $allCerts.Count -eq 0 ) { return }
        $action = $PsCmdlet.ParameterSetName
        $doWait = $Wait.IsPresent

        $parallelParams = @{
            InputObject   = $allCerts
            ThrottleLimit = $ThrottleLimit
            ProgressTitle = "$action certificates"
            TrustClient = $TrustClient
            ScriptBlock   = {

                $action = $using:action
                $thisCert = $PSItem

                $params = @{
                    Method = 'Post'
                }

                $returnObject = [PSCustomObject]@{
                    Path    = $PSItem
                    Success = $true
                    Error   = $null
                }

                # at times, we don't want to call an api in the process block
                $performInvoke = $true

                switch ($action) {
                    'Disable' {
                        $performInvoke = $false

                        try {
                            Set-CmAttribute -Path $thisCert -Attribute @{ 'Disabled' = '1' }
                        }
                        catch {
                            $returnObject.Success = $false
                            $returnObject.Error = $_
                        }
                    }

                    'Reset' {
                        $params.UriLeaf = 'Certificates/Reset'
                        $params.Body = @{CertificateDN = $thisCert }
                    }

                    'Renew' {
                        $params.UriLeaf = 'Certificates/Renew'
                        $params.Body = @{CertificateDN = $thisCert }

                        $newAlgorithmId = $using:algorithmId
                        $newCa = $using:CertificateAuthorityPath

                        if ( $newAlgorithmId -or $newCa ) {
                            $returnObject | Add-Member -NotePropertyMembers @{
                                PreviousAlgorithm                = $null
                                PreviousCertificateAuthorityPath = $null
                            }

                            try {
                                $caAttribute = (Get-CmAttribute -Path $thisCert -Attribute 'Certificate Authority' -TrustClient $using:TrustClient -ErrorAction Stop).Attribute |
                                    Where-Object Name -eq 'Certificate Authority'
                                $returnObject.PreviousCertificateAuthorityPath = $caAttribute.Value
                                $returnObject.PreviousAlgorithm = (Invoke-TrustRestMethod -Method Post -UriLeaf 'algorithmselector/get' -Body @{ ObjectDN = $thisCert } -TrustClient $using:TrustClient).Selector.Algorithm

                                # a locked policy value wins over one set on the certificate, without an error, so check before changing anything
                                if ( $newCa -and $caAttribute.Locked -and $caAttribute.Value -ne $newCa ) {
                                    throw ("The certificate's CA is locked by policy at {0} to {1}; change it there" -f $caAttribute.PolicyPath, $caAttribute.Value)
                                }

                                if ( $newAlgorithmId ) {
                                    # the server refuses an algorithm policy doesn't allow, with the reason in Error
                                    $commit = Invoke-TrustRestMethod -Method Post -UriLeaf 'algorithmselector/commit' -Body @{ ObjectDN = $thisCert; PKIXParameterSet = $newAlgorithmId } -TrustClient $using:TrustClient
                                    if ( $commit.Error ) {
                                        throw $commit.Error
                                    }
                                }

                                if ( $newCa -and $caAttribute.Value -ne $newCa ) {
                                    Set-CmAttribute -Path $thisCert -Attribute @{ 'Certificate Authority' = $newCa } -TrustClient $using:TrustClient -Confirm:$false
                                }
                            }
                            catch {
                                $performInvoke = $false
                                $returnObject.Success = $false
                                $returnObject.Error = "$_"
                            }
                        }

                        if ( $performInvoke -and $using:doWait ) {
                            # note the current certificate so we can tell when the renewed one is in place
                            $dnToGuid = Invoke-TrustRestMethod -Method Post -UriLeaf 'config/DnToGuid' -Body @{ ObjectDN = $thisCert } -TrustClient $using:TrustClient
                            if ( $dnToGuid.Result -ne 1 ) {
                                $performInvoke = $false
                                $returnObject.Success = $false
                                $returnObject.Error = $dnToGuid.Error
                            }
                            else {
                                # EscapeDataString, not System.Web, which isn't loaded on Windows PowerShell 5.1
                                $certUriLeaf = 'certificates/{0}' -f [uri]::EscapeDataString(('{{{0}}}' -f $dnToGuid.Guid.Trim('{}')))
                                $thumbprintBefore = (Invoke-TrustRestMethod -UriLeaf $certUriLeaf -TrustClient $using:TrustClient).CertificateDetails.Thumbprint
                            }
                        }
                    }

                    'Push' {
                        $params.UriLeaf = 'Certificates/Push'
                        $params.Body = @{
                            CertificateDN = $thisCert
                            'PushToAll'   = $true
                        }
                    }

                    'Validate' {
                        $params.UriLeaf = 'Certificates/Validate'
                        $params.Body = @{CertificateDNs = @($thisCert) }
                    }

                    'Revoke' {
                        $params.UriLeaf = 'Certificates/Revoke'
                        $params.Body = @{CertificateDN = $thisCert }
                    }

                    'Delete' {
                        $performInvoke = $false
                        Remove-CmCertificate -Path $thisCert -Confirm:$false
                    }
                }

                # $using: so it's also sent when running in parallel
                if ( $using:AdditionalParameter ) {
                    $params.Body += $using:AdditionalParameter
                }

                if ( $performInvoke ) {
                    try {
                        $null = Invoke-TrustRestMethod @params -FullResponse
                    }
                    catch {
                        $errorMessage = $_
                        if ( $_.ErrorDetails.Message ) {
                            $errorMessage = $_.ErrorDetails.Message
                            try {
                                $errorDetails = $_.ErrorDetails.Message | ConvertFrom-Json
                                if ( $errorDetails.Error ) {
                                    $errorMessage = $errorDetails.Error
                                }
                            }
                            catch {
                                # Ignore any errors while trying to get the exception message
                            }
                        }
                        $returnObject.Success = $false
                        $returnObject.Error = $errorMessage
                    }
                }

                if ( $action -eq 'Renew' -and $using:doWait -and $returnObject.Success ) {
                    # renewal is asynchronous.  a CA error shows up in ProcessingDetails; WorkToDoTimeout would only report a timeout
                    $deadline = (Get-Date).AddSeconds($using:TimeoutSec)
                    $finished = $false
                    $processing = $null

                    while ( -not $finished -and (Get-Date) -lt $deadline ) {
                        Start-Sleep -Seconds 5
                        $current = Invoke-TrustRestMethod -UriLeaf $certUriLeaf -TrustClient $using:TrustClient
                        $processing = $current.ProcessingDetails

                        if ( $processing.InError ) {
                            $finished = $true
                            $returnObject.Success = $false
                            $returnObject.Error = $processing.Status
                        }
                        elseif ( $current.CertificateDetails.Thumbprint -ne $thumbprintBefore -and -not $processing.Stage ) {
                            $finished = $true
                        }
                    }

                    if ( -not $finished ) {
                        $returnObject.Success = $false
                        $returnObject.Error = 'The renewal did not finish within {0} seconds.  Stage: {1}, status: {2}' -f $using:TimeoutSec, $processing.Stage, $processing.Status
                    }
                }

                # return path so another function can be called
                $returnObject

            }
        }

        Invoke-TrustParallel @parallelParams

    }
}


