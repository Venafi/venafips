function Export-TrustCertificate {
    <#
    .SYNOPSIS
    Export certificate data from Certificate Manager, SaaS

    .DESCRIPTION
    Export certificate data in PEM format.  You can retrieve the certificate, chain, and key.
    You can also save the certificate and private key in PEM, PKCS12, or JKS format.

    .PARAMETER ID
    Certificate ID, also known as uuid.  Use Find-TrustCertificate or Get-TrustCertificate to determine the ID.
    You can pipe from those functions as well.

    .PARAMETER PrivateKeyPassword
    Password required to include the private key.
    You can either provide a String, SecureString, or PSCredential.
    The password must meet the password requirements of Certificate Manager, SaaS; if it doesn't, the reason is returned in the error property of the result.

    .PARAMETER IncludeChain
    Include the certificate chain with the exported or saved PEM certificate data.

    .PARAMETER OutPath
    Folder path to save the certificate to.  The name of the file will be determined automatically.
    For each certificate a directory will be created in this folder with the format Name-ID.
    In the case of PKCS12, the file will be saved to the root of the folder.
    With -WhatIf, the files are not written.

    .PARAMETER PKCS12
    Export the certificate and private key in PKCS12 format.  The default is PEM.
    This is the preferred approach if directly importing into CM or another VC tenant.

    .PARAMETER JKS
    Export the certificate and private key in Java KeyStore (JKS) format.  The default is PEM.

    .PARAMETER KeystorePassword
    Password for the JKS keystore.
    You can either provide a String, SecureString, or PSCredential.
    If not provided, the value of -PrivateKeyPassword is used.

    .PARAMETER CertificateLabel
    Alias for the certificate entry in the JKS keystore.
    If not provided, the certificate name is used.

    .PARAMETER UseLegacy
    Use legacy encryption algorithm when exporting in PKCS12 format.
    Required for older systems that do not support modern algorithms.

    .PARAMETER ThrottleLimit
    Limit the number of threads when running in parallel; the default is 100.
    Setting the value to 1 will disable multithreading.
    On PS v5 the ThreadJob module is required.  If not found, multithreading will be disabled.

    .PARAMETER Force
    This parameter is no longer used and will be removed in a future release.

    .PARAMETER TrustClient
    Authentication for the function.
    The value defaults to the script session object $TrustClient created by New-TrustClient.

    .INPUTS
    ID

    .OUTPUTS
    PSCustomObject

    .EXAMPLE
    $certId | Export-TrustCertificate

    Export certificate data

    .EXAMPLE
    $certId | Export-TrustCertificate -PrivateKeyPassword 'myPassw0rd!'

    Export certificate and private key data

    .EXAMPLE
    $certId | Export-TrustCertificate -PrivateKeyPassword 'myPassw0rd!' -PKCS12 -OutPath '~/temp'

    Export certificate and private key in PKCS12 format

    .EXAMPLE
    $certId | Export-TrustCertificate -PrivateKeyPassword 'myPassw0rd!' -JKS -OutPath '~/temp'

    Export certificate and private key in JKS format, using the private key password for the keystore

    .EXAMPLE
    $certId | Export-TrustCertificate -PrivateKeyPassword 'myPassw0rd!' -JKS -KeystorePassword 'ksPassw0rd!' -CertificateLabel 'myapp'

    Export certificate and private key in JKS format with a separate keystore password and entry alias

    .EXAMPLE
    $cert | Export-TrustCertificate -OutPath '~/temp'

    Get certificate data and save to a file

    .EXAMPLE
    $cert | Export-TrustCertificate -IncludeChain

    Get certificate data with the certificate chain included.

    #>

    [CmdletBinding(DefaultParameterSetName = 'PEM', SupportsShouldProcess)]
    [Alias('Export-VcCertificate')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingConvertToSecureStringWithPlainText', '', Justification = 'Converting to a secure string, its already plaintext')]

    param (

        [Parameter(Mandatory, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [Alias('certificateId')]
        [string] $ID,

        [Parameter(ParameterSetName = 'PEM')]
        [Parameter(ParameterSetName = 'PKCS12', Mandatory)]
        [Parameter(ParameterSetName = 'JKS', Mandatory)]
        [ValidateScript(
            {
                if ( $_ -is [string] -or $_ -is [securestring] -or $_ -is [pscredential] ) {
                    $true
                }
                else {
                    throw 'Unsupported type.  Provide either a String, SecureString, or PSCredential.'
                }
            }
        )]
        [psobject] $PrivateKeyPassword,

        [Parameter(ParameterSetName = 'PEM')]
        [switch] $IncludeChain,

        [Parameter(ParameterSetName = 'PEM')]
        [Parameter(ParameterSetName = 'PKCS12')]
        [Parameter(ParameterSetName = 'JKS')]
        [ValidateNotNullOrEmpty()]
        [ValidateScript( {
                if (Test-Path $_ -PathType Container) {
                    $true
                }
                else {
                    Throw "Output path '$_' does not exist"
                }
            })]
        [String] $OutPath,

        [Parameter(ParameterSetName = 'PKCS12', Mandatory)]
        [switch] $PKCS12,

        [Parameter(ParameterSetName = 'JKS', Mandatory)]
        [switch] $JKS,

        [Parameter(ParameterSetName = 'JKS')]
        [ValidateScript(
            {
                if ( $_ -is [string] -or $_ -is [securestring] -or $_ -is [pscredential] ) {
                    $true
                }
                else {
                    throw 'Unsupported type.  Provide either a String, SecureString, or PSCredential.'
                }
            }
        )]
        [psobject] $KeystorePassword,

        [Parameter(ParameterSetName = 'JKS')]
        [ValidateNotNullOrEmpty()]
        [string] $CertificateLabel,

        [Parameter(ParameterSetName = 'PKCS12')]
        [switch] $UseLegacy,

        [Parameter()]
        [int32] $ThrottleLimit = 100,

        [Parameter()]
        [switch] $Force,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [TrustClient] $TrustClient = (Get-TrustClient)
    )

    begin {
        $allCerts = [System.Collections.Generic.List[string]]::new()
        $pset = $PSCmdlet.ParameterSetName
        $ksPassString = $null

        # set up the scriptblocks to be executed via invoke-venafiparallel
        if ( $PrivateKeyPassword ) {

            $pkPassString = $PrivateKeyPassword | ConvertTo-PlaintextString

            if ( $pset -eq 'JKS' ) {
                $ksPassString = if ( $KeystorePassword ) { $KeystorePassword | ConvertTo-PlaintextString } else { $pkPassString }
            }

            $sb = {

                $id = $PSItem
                $pkPassString = $using:pkPassString
                $ksPassString = $using:ksPassString

                $params = @{
                    Method       = 'Post'
                    # json first so a rejected request returns the reason, eg. the password requirements, instead of an empty 400
                    Header       = @{ 'accept' = 'application/json, application/octet-stream' }
                    UriRoot      = 'outagedetection/v1'
                    UriLeaf      = 'certificates/{0}/keystore' -f $id
                    Body         = @{
                        'exportFormat'                = $using:pset
                        'encryptedKeystorePassphrase' = ''
                        'certificateLabel'            = ''
                        'useLegacyFormat'             = $using:UseLegacy.IsPresent
                    }
                    FullResponse = $true
                }

                $out = [pscustomobject] @{
                    certificateId = $id
                    error         = ''
                    format        = $using:pset
                }

                $thisCert = Get-TrustCertificate -Certificate $id

                if ( -not $thisCert ) {
                    $out.error = 'Certificate not found'
                    return $out
                }

                if ( -not $thisCert.dekHash ) {
                    $out.error = 'Private key not found'
                    return $out
                }

                # build the encrypted private key password
                $dek = Invoke-TrustRestMethod -UriLeaf "edgeencryptionkeys/$($thisCert.dekHash)"
                $privateKeyPasswordEnc = ConvertTo-DekEncryptedString -Text $pkPassString -PublicKey $dek.key -KeyAlgorithm $dek.keyAlgorithm -CompanyId $dek.companyId
                $params.Body.encryptedPrivateKeyPassphrase = $privateKeyPasswordEnc

                if ( $using:pset -eq 'JKS' ) {
                    $params.Body.encryptedKeystorePassphrase = ConvertTo-DekEncryptedString -Text $ksPassString -PublicKey $dek.key -KeyAlgorithm $dek.keyAlgorithm -CompanyId $dek.companyId
                    $params.Body.certificateLabel = if ( $using:CertificateLabel ) { $using:CertificateLabel } else { $thisCert.certificateName }
                }

                try {
                    $innerResponse = Invoke-TrustRestMethod @params
                }
                catch {
                    $out.error = Get-TrustApiErrorMessage -ErrorRecord $_
                    return $out
                }

                if ($innerResponse.StatusCode -notin 200, 201, 202) {
                    $out.error = $innerResponse.StatusDescription
                    return $out
                }

                if ( -not $innerResponse.Content ) {
                    $out.error = 'No certificate data received'
                    return $out
                }

                # pkcs12 and jks are a byte array of the keystore file so its easy to handle
                if ( $using:pset -in 'PKCS12', 'JKS' ) {
                    $extension = if ( $using:pset -eq 'JKS' ) { 'jks' } else { 'pfx' }
                    if ( $using:OutPath ) {
                        $safeName = [IO.Path]::GetFileName($thisCert.certificateName)
                        if ([string]::IsNullOrEmpty($safeName) -or $safeName -ne $thisCert.certificateName) {
                            throw "Invalid certificate name: path traversal detected in '$($thisCert.certificateName)'"
                        }
                        $dest = Join-Path -Path (Resolve-Path -Path $using:OutPath) -ChildPath ('{0}.{1}' -f $safeName, $extension)
                        [IO.File]::WriteAllBytes($dest, $innerResponse.Content)
                        $out | Add-Member @{'outPath' = $dest }
                    }
                    else {
                        # return contents
                        $out | Add-Member @{ 'certificateData' = [System.Convert]::ToBase64String($innerResponse.Content) }
                        if ( $pkPassString ) {
                            $out | Add-Member @{ 'privateKeyPassword' = (New-Object System.Management.Automation.PSCredential('unused', ($pkPassString | ConvertTo-SecureString -AsPlainText -Force))) }
                        }
                        if ( $using:pset -eq 'JKS' ) {
                            $out | Add-Member @{ 'keystorePassword' = (New-Object System.Management.Automation.PSCredential('unused', ($ksPassString | ConvertTo-SecureString -AsPlainText -Force))) }
                        }
                    }
                    return $out
                }

                # pem format returns a byte array of a zip file so lots more processing to do

                # temporary files are needed for the export, regardless of -WhatIf
                $zipFile = '{0}.zip' -f (New-TemporaryFile -WhatIf:$false -Confirm:$false)
                $unzipPath = Join-Path -Path (Split-Path -Path $zipFile -Parent) -ChildPath $id

                try {
                    # not loaded by default in Windows PowerShell
                    Add-Type -AssemblyName System.IO.Compression.FileSystem

                    # always save the zip file then decide to copy to the final destination or return contents
                    [IO.File]::WriteAllBytes($zipFile, $innerResponse.Content)

                    Write-Verbose ('Expanding {0} to {1}' -f $zipFile, $unzipPath)

                    # Expand-Archive follows a caller's -WhatIf, which can't be turned off for it, so extract with .net
                    [IO.Compression.ZipFile]::ExtractToDirectory($zipFile, $unzipPath)
                    $unzipFiles = Get-ChildItem -Path $unzipPath

                    if ( $using:OutPath ) {

                        if ( $using:PKCS12 ) {
                            # create pkcs12 from crt and key
                            $keyFile = Get-ChildItem -Path $unzipPath -Filter '*.key'

                            if ( $keyFile.Count -ne 1 ) {
                                $out.error = 'Private key not found'
                                return $out
                            }

                            $keyPath = $keyFile.FullName
                            $crtPath = $keyPath.Replace('.key', '.crt')
                            $cert = [System.Security.Cryptography.X509Certificates.x509Certificate2]::CreateFromEncryptedPemFile($crtPath, $pkPassString, $keyPath)
                            # export content type of 3 is for pfx
                            $cert.Export(3, $pkPassString) | Set-Content -Path (Join-Path -Path $using:OutPath -ChildPath ('{0}.pfx' -f $keyFile.BaseName)) -AsByteStream -WhatIf:$false -Confirm:$false
                        }
                        else {
                            # copy files from zip to final desination since they are already in pem format
                            $safeName = [IO.Path]::GetFileName($thisCert.certificateName)
                            if ([string]::IsNullOrEmpty($safeName) -or $safeName -ne $thisCert.certificateName) {
                                throw "Invalid certificate name: path traversal detected in '$($thisCert.certificateName)'"
                            }
                            $dest = Join-Path -Path (Resolve-Path -Path $using:OutPath) -ChildPath $safeName
                            $null = New-Item -Path $dest -ItemType Directory -Force -WhatIf:$false -Confirm:$false
                            $unzipFiles | Copy-Item -Destination $dest -Force -WhatIf:$false -Confirm:$false
                            $out | Add-Member @{'outPath' = $dest }
                        }
                    }
                    else {
                        # pull in the contents so we can provide them
                        switch ($unzipFiles) {
                            { $_.Name.EndsWith('.key') } {
                                $out | Add-Member @{'KeyPem' = Get-Content -Path $_.FullName -Raw }
                            }
                            { $_.Name.EndsWith('root-last.pem') } {

                                $pem = Split-CertificateData -InputObject (Get-Content -Path $_.FullName -Raw)

                                $out | Add-Member @{'CertPem' = $pem.CertPem }
                                if ( $using:IncludeChain ) {
                                    $out | Add-Member @{'ChainPem' = $pem.ChainPem }
                                }
                            }
                        }
                    }
                    $out
                }
                finally {
                    Remove-Item -Path $unzipPath -Recurse -Force -ErrorAction SilentlyContinue -WhatIf:$false -Confirm:$false
                    Remove-Item -Path $zipFile -Force -ErrorAction SilentlyContinue -WhatIf:$false -Confirm:$false
                }
            }
        }
        else {
            # no need to get the entire keystore if just getting cert/chain

            # cert/chain only, no private key.  different api call, better performance.
            $sb = {
                $params = @{
                    UriRoot      = 'outagedetection/v1'
                    UriLeaf      = 'certificates/{0}/contents' -f $PSItem
                    Body         = @{
                        format = 'PEM'
                    }
                    FullResponse = $true
                }

                if ( $using:IncludeChain ) {
                    $params.Body.chainOrder = 'EE_FIRST'
                }
                else {
                    $params.Body.chainOrder = 'EE_ONLY'
                }

                $out = [pscustomobject] @{
                    certificateId = $PSItem
                    error         = if ($innerResponse.StatusCode -notin 200, 201, 202) { $innerResponse.StatusDescription }
                }

                $thisCert = Get-TrustCertificate -Certificate $PSItem

                if ( -not $thisCert ) {
                    $out.error = 'Certificate not found'
                    return $out
                }

                $innerResponse = Invoke-TrustRestMethod @params
                $certificateData = $innerResponse.Content

                if ( $certificateData ) {
                    if ( $using:OutPath ) {
                        $safeName = [IO.Path]::GetFileName($thisCert.certificateName)
                        if ([string]::IsNullOrEmpty($safeName) -or $safeName -ne $thisCert.certificateName) {
                            throw "Invalid certificate name: path traversal detected in '$($thisCert.certificateName)'"
                        }
                        $dest = Join-Path -Path (Resolve-Path -Path $using:OutPath) -ChildPath $safeName
                        $null = New-Item -Path $dest -ItemType Directory -Force -WhatIf:$false -Confirm:$false
                        $outFile = Join-Path -Path $dest -ChildPath ('{0}.{1}' -f $PSItem, $params.Body.format)
                        try {
                            $sw = [IO.StreamWriter]::new($outFile, $false, [Text.Encoding]::ASCII)
                            $sw.WriteLine($certificateData)
                            Write-Verbose "Saved $outFile"
                        }
                        finally {
                            if ($null -ne $sw) { $sw.Close() }
                        }

                        $out | Add-Member @{'outPath' = $dest }
                    }
                    else {
                        $out | Add-Member @{'certificateData' = $certificateData }
                    }
                }
                $out
            }
        }
    }

    process {
        $allCerts.Add($ID)
    }

    end {
        if ( $allCerts.Count -eq 0 ) {
            return
        }

        # the decision to write to OutPath is made once here, the parallel scriptblock cannot prompt
        if ( $OutPath -and -not $PSCmdlet.ShouldProcess($OutPath, ('Export {0} certificate(s)' -f $allCerts.Count)) ) {
            return
        }

        $invokeParams = @{
            InputObject   = $allCerts
            ScriptBlock   = $sb
            ThrottleLimit = $ThrottleLimit
            ProgressTitle = 'Exporting certificates'
            TrustClient = $TrustClient
        }
        Invoke-TrustParallel @invokeParams
    }
}


