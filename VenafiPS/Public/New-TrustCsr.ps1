function New-TrustCsr {
    <#
    .SYNOPSIS
    Generate a private key and certificate signing request (CSR) locally

    .DESCRIPTION
    Generate a key pair and PKCS#10 CSR on this machine so the private key never leaves it.
    RSA, EC, ED25519, and the post-quantum ML-DSA and SLH-DSA keys are supported.
    The CSR can be provided to New-TrustCertificate with -Csr.
    For Certificate Manager, Self-Hosted, use the New-CmCsr alias and provide the CSR to New-CmCertificate with -Csr.
    A connection to a platform is not required.
    Works on PowerShell v5.1 and later.

    .PARAMETER CommonName
    Common name (CN) for the subject

    .PARAMETER Organization
    The Organization field for the certificate Subject DN

    .PARAMETER OrganizationalUnit
    One or more departments or divisions within the organization that is responsible for maintaining the certificate

    .PARAMETER City
    The City/Locality field for the certificate Subject DN

    .PARAMETER State
    The State field for the certificate Subject DN

    .PARAMETER Country
    The Country field for the certificate Subject DN, a 2 letter country code

    .PARAMETER SanDns
    One or more subject alternative name dns entries.
    Defaults to the common name if not provided.
    The default can be overridden by providing $null or an empty array to use no dns SANs, or by providing specific values.

    .PARAMETER SanIP
    One or more subject alternative name ip address entries

    .PARAMETER SanUri
    One or more subject alternative name uri entries

    .PARAMETER SanEmail
    One or more subject alternative name email entries

    .PARAMETER KeySize
    Specify a key size for RSA keys.
    Valid values are: 2048, 3072, 4096
    The default is 2048.
    Cannot be used with -KeyCurve or -Algorithm.

    .PARAMETER KeyCurve
    Specify the elliptic curve for key generation.
    Valid values are: P256, P384, P521, ED25519
    Cannot be used with -KeySize or -Algorithm.

    .PARAMETER Algorithm
    Specify a post-quantum key algorithm.
    Valid values are:
        ML-DSA44, ML-DSA65, ML-DSA87 (FIPS 204)
        SLH-DSA-SHA2-128s, SLH-DSA-SHA2-128f, SLH-DSA-SHA2-192s, SLH-DSA-SHA2-192f, SLH-DSA-SHA2-256s, SLH-DSA-SHA2-256f,
        SLH-DSA-SHAKE-128s, SLH-DSA-SHAKE-128f, SLH-DSA-SHAKE-192s, SLH-DSA-SHAKE-192f, SLH-DSA-SHAKE-256s, SLH-DSA-SHAKE-256f (FIPS 205)
    The CSR is signed with the pure, not pre-hash, form of the algorithm.
    Composite keys, eg. ML-DSA65 with ECDSA P-256, are not supported.
    The request policy, or the Certificate Manager, Self-Hosted policy folder, and the CA must allow the algorithm.
    Cannot be used with -KeySize or -KeyCurve.

    .PARAMETER PrivateKeyPassword
    Password to encrypt the private key with.
    You can either provide a String, SecureString, or PSCredential.
    The key is encrypted as PKCS#8 using PBES2 with PBKDF2-HMAC-SHA256 and AES-256.
    If not provided, the private key is returned unencrypted.

    .PARAMETER OutPath
    Folder path to save the CSR and private key to.  The files are named after the common name, with .csr and .key extensions.
    With -WhatIf, the files are not written.

    .PARAMETER PassThru
    Return the CSR and private key when saving to -OutPath.  By default nothing is returned in that case.

    .INPUTS
    None

    .OUTPUTS
    pscustomobject with the following properties:
        CommonName - Common name of the CSR
        Csr - CSR in PEM format
        PrivateKey - Private key in PKCS#8 PEM format, encrypted if -PrivateKeyPassword was provided
        OutPath - Folder the files were saved to, if -OutPath was provided

    .EXAMPLE
    New-TrustCsr -CommonName 'app.mycert.com'

    Create a 2048 bit RSA key and CSR

    .EXAMPLE
    $csr = New-TrustCsr -CommonName 'app.mycert.com' -KeyCurve P256 -PrivateKeyPassword 'myPassw0rd!'
    New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -Csr $csr.Csr

    Create an EC key encrypted with a password and request a certificate with the CSR

    .EXAMPLE
    New-TrustCsr -CommonName 'app.mycert.com' -SanDns 'app.mycert.com', 'www.mycert.com' -SanIP '1.2.3.4' -Organization 'My Company' -Country US

    Create a CSR with a subject and multiple SANs

    .EXAMPLE
    New-TrustCsr -CommonName 'app.mycert.com' -KeySize 4096 -OutPath '~/temp'

    Create a 4096 bit RSA key and CSR and save them to ~/temp/app.mycert.com.key and ~/temp/app.mycert.com.csr

    .EXAMPLE
    New-TrustCsr -CommonName 'app.mycert.com' -Algorithm ML-DSA65

    Create a post-quantum ML-DSA key and CSR

    .EXAMPLE
    New-TrustCsr -CommonName 'app.mycert.com' -Algorithm SLH-DSA-SHA2-128s -PrivateKeyPassword 'myPassw0rd!' -OutPath '~/temp'

    Create a post-quantum SLH-DSA key, encrypted with a password, and CSR and save them to ~/temp

    .EXAMPLE
    $csr = New-CmCsr -CommonName 'app.mycert.com' -Algorithm ML-DSA65
    New-CmCertificate -Path '\ved\policy\folder' -Name 'app.mycert.com' -Csr $csr.Csr

    Create a post-quantum key and CSR locally and request a certificate from Certificate Manager, Self-Hosted with it, using the New-CmCsr alias

    .LINK
    https://venafi.github.io/VenafiPS/functions/New-TrustCsr/

    .LINK
    https://github.com/Venafi/VenafiPS/blob/main/VenafiPS/Public/New-TrustCsr.ps1

    #>

    [CmdletBinding(DefaultParameterSetName = 'RSA', SupportsShouldProcess)]
    [Alias('New-CmCsr')]
    [OutputType([pscustomobject])]

    param (

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [String] $CommonName,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [String] $Organization,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [String[]] $OrganizationalUnit,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [String] $City,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [String] $State,

        [Parameter()]
        [ValidatePattern('^[A-Za-z]{2}$')]
        [String] $Country,

        [Parameter()]
        [AllowNull()]
        [String[]] $SanDns,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [String[]] $SanIP,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [String[]] $SanUri,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [String[]] $SanEmail,

        [Parameter(ParameterSetName = 'RSA')]
        [ValidateSet(2048, 3072, 4096)]
        [Int32] $KeySize = 2048,

        [Parameter(ParameterSetName = 'EC', Mandatory)]
        [ValidateSet('P256', 'P384', 'P521', 'ED25519')]
        [string] $KeyCurve,

        [Parameter(ParameterSetName = 'PQC', Mandatory)]
        [ValidateSet('ML-DSA44', 'ML-DSA65', 'ML-DSA87',
            'SLH-DSA-SHA2-128s', 'SLH-DSA-SHA2-128f', 'SLH-DSA-SHA2-192s', 'SLH-DSA-SHA2-192f', 'SLH-DSA-SHA2-256s', 'SLH-DSA-SHA2-256f',
            'SLH-DSA-SHAKE-128s', 'SLH-DSA-SHAKE-128f', 'SLH-DSA-SHAKE-192s', 'SLH-DSA-SHAKE-192f', 'SLH-DSA-SHAKE-256s', 'SLH-DSA-SHAKE-256f')]
        [string] $Algorithm,

        [Parameter()]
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

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [ValidateScript(
            {
                if (Test-Path $_ -PathType Container) {
                    $true
                }
                else {
                    Throw "Output path '$_' does not exist"
                }
            }
        )]
        [String] $OutPath,

        [Parameter()]
        [switch] $PassThru
    )

    $bc = 'Org.BouncyCastle'
    Initialize-BouncyCastle

    $random = New-Object "$bc.Security.SecureRandom"

    # key pair and the matching signature algorithm
    $generator = $null
    switch ($PSCmdlet.ParameterSetName) {
        'RSA' {
            $generator = New-Object "$bc.Crypto.Generators.RsaKeyPairGenerator"
            $generator.Init((New-Object "$bc.Crypto.KeyGenerationParameters" -ArgumentList $random, $KeySize))
            $signatureAlgorithm = 'SHA256withRSA'
        }

        'EC' {
            if ( $KeyCurve -eq 'ED25519' ) {
                $generator = New-Object "$bc.Crypto.Generators.Ed25519KeyPairGenerator"
                $generator.Init((New-Object "$bc.Crypto.Parameters.Ed25519KeyGenerationParameters" -ArgumentList $random))
                $signatureAlgorithm = 'Ed25519'
            }
            else {
                $curve = @{
                    'P256' = @{ 'oid' = [Org.BouncyCastle.Asn1.Sec.SecObjectIdentifiers]::SecP256r1; 'signature' = 'SHA256withECDSA' }
                    'P384' = @{ 'oid' = [Org.BouncyCastle.Asn1.Sec.SecObjectIdentifiers]::SecP384r1; 'signature' = 'SHA384withECDSA' }
                    'P521' = @{ 'oid' = [Org.BouncyCastle.Asn1.Sec.SecObjectIdentifiers]::SecP521r1; 'signature' = 'SHA512withECDSA' }
                }[$KeyCurve]

                $generator = New-Object "$bc.Crypto.Generators.ECKeyPairGenerator"
                $generator.Init((New-Object "$bc.Crypto.Parameters.ECKeyGenerationParameters" -ArgumentList $curve.oid, $random))
                $signatureAlgorithm = $curve.signature
            }
        }

        'PQC' {
            $mlDsa = [Org.BouncyCastle.Crypto.Parameters.MLDsaParameters]
            $slhDsa = [Org.BouncyCastle.Crypto.Parameters.SlhDsaParameters]
            $parameterSet = @{
                'ML-DSA44'           = $mlDsa::ml_dsa_44
                'ML-DSA65'           = $mlDsa::ml_dsa_65
                'ML-DSA87'           = $mlDsa::ml_dsa_87
                'SLH-DSA-SHA2-128s'  = $slhDsa::slh_dsa_sha2_128s
                'SLH-DSA-SHA2-128f'  = $slhDsa::slh_dsa_sha2_128f
                'SLH-DSA-SHA2-192s'  = $slhDsa::slh_dsa_sha2_192s
                'SLH-DSA-SHA2-192f'  = $slhDsa::slh_dsa_sha2_192f
                'SLH-DSA-SHA2-256s'  = $slhDsa::slh_dsa_sha2_256s
                'SLH-DSA-SHA2-256f'  = $slhDsa::slh_dsa_sha2_256f
                'SLH-DSA-SHAKE-128s' = $slhDsa::slh_dsa_shake_128s
                'SLH-DSA-SHAKE-128f' = $slhDsa::slh_dsa_shake_128f
                'SLH-DSA-SHAKE-192s' = $slhDsa::slh_dsa_shake_192s
                'SLH-DSA-SHAKE-192f' = $slhDsa::slh_dsa_shake_192f
                'SLH-DSA-SHAKE-256s' = $slhDsa::slh_dsa_shake_256s
                'SLH-DSA-SHAKE-256f' = $slhDsa::slh_dsa_shake_256f
            }[$Algorithm]

            if ( $parameterSet -is $mlDsa ) {
                $generator = New-Object "$bc.Crypto.Generators.MLDsaKeyPairGenerator"
                $generator.Init((New-Object "$bc.Crypto.Parameters.MLDsaKeyGenerationParameters" -ArgumentList $random, $parameterSet))
            }
            else {
                $generator = New-Object "$bc.Crypto.Generators.SlhDsaKeyPairGenerator"
                $generator.Init((New-Object "$bc.Crypto.Parameters.SlhDsaKeyGenerationParameters" -ArgumentList $random, $parameterSet))
            }
            # pure, not pre-hash, signature, eg. ML-DSA-65
            $signatureAlgorithm = $parameterSet.Name
        }
    }

    $keyPair = $generator.GenerateKeyPair()

    # subject, most significant first.  values are escaped per RFC 4514
    $escape = { param($v) ([regex]::Replace($v, '([\\,+"<>;=])|^([# ])|( )$', '\$1$2$3')) }
    $subject = [System.Collections.Generic.List[string]]::new()
    if ( $Country ) { $subject.Add('C=' + (& $escape $Country.ToUpper())) }
    if ( $State ) { $subject.Add('ST=' + (& $escape $State)) }
    if ( $City ) { $subject.Add('L=' + (& $escape $City)) }
    if ( $Organization ) { $subject.Add('O=' + (& $escape $Organization)) }
    foreach ( $ou in $OrganizationalUnit ) { $subject.Add('OU=' + (& $escape $ou)) }
    $subject.Add('CN=' + (& $escape $CommonName))
    $subjectName = New-Object "$bc.Asn1.X509.X509Name" -ArgumentList ($subject -join ',')

    # subject alternative names
    $sanType = [Org.BouncyCastle.Asn1.X509.GeneralName]
    $sans = [System.Collections.Generic.List[Org.BouncyCastle.Asn1.X509.GeneralName]]::new()

    $dnsNames = if ( $PSBoundParameters.ContainsKey('SanDns') ) { @($SanDns | Where-Object { $_ }) } else { @($CommonName) }
    foreach ( $name in $dnsNames ) { $sans.Add((New-Object "$bc.Asn1.X509.GeneralName" -ArgumentList $sanType::DnsName, $name)) }
    foreach ( $name in $SanEmail ) { $sans.Add((New-Object "$bc.Asn1.X509.GeneralName" -ArgumentList $sanType::Rfc822Name, $name)) }
    foreach ( $name in $SanIP ) { $sans.Add((New-Object "$bc.Asn1.X509.GeneralName" -ArgumentList $sanType::IPAddress, $name)) }
    foreach ( $name in $SanUri ) { $sans.Add((New-Object "$bc.Asn1.X509.GeneralName" -ArgumentList $sanType::UniformResourceIdentifier, $name)) }

    $attributes = $null
    if ( $sans.Count -gt 0 ) {
        $generalNames = New-Object "$bc.Asn1.X509.GeneralNames" -ArgumentList (, $sans.ToArray())
        $extensionsGenerator = New-Object "$bc.Asn1.X509.X509ExtensionsGenerator"
        $extensionsGenerator.AddExtension([Org.BouncyCastle.Asn1.X509.X509Extensions]::SubjectAlternativeName, $false, $generalNames)
        $attribute = New-Object "$bc.Asn1.Pkcs.AttributePkcs" -ArgumentList ([Org.BouncyCastle.Asn1.Pkcs.PkcsObjectIdentifiers]::Pkcs9AtExtensionRequest), (New-Object "$bc.Asn1.DerSet" -ArgumentList $extensionsGenerator.Generate())
        $attributes = New-Object "$bc.Asn1.DerSet" -ArgumentList $attribute
    }

    $signatureFactory = New-Object "$bc.Crypto.Operators.Asn1SignatureFactory" -ArgumentList $signatureAlgorithm, $keyPair.Private, $random
    $request = New-Object "$bc.Pkcs.Pkcs10CertificationRequest" -ArgumentList $signatureFactory, $subjectName, $keyPair.Public, $attributes

    $toPem = {
        param($type, [byte[]] $der)
        $writer = New-Object System.IO.StringWriter
        $pemWriter = New-Object "$bc.OpenSsl.PemWriter" -ArgumentList $writer
        $pemWriter.WriteObject((New-Object "$bc.Utilities.IO.Pem.PemObject" -ArgumentList $type, $der))
        $writer.Flush()
        $writer.ToString()
    }

    $csrPem = & $toPem 'CERTIFICATE REQUEST' $request.GetEncoded()

    if ( $PrivateKeyPassword ) {
        $salt = New-Object byte[] 16
        $random.NextBytes($salt)
        $encrypted = [Org.BouncyCastle.Pkcs.EncryptedPrivateKeyInfoFactory]::CreateEncryptedPrivateKeyInfo(
            [Org.BouncyCastle.Asn1.Nist.NistObjectIdentifiers]::IdAes256Cbc,
            [Org.BouncyCastle.Asn1.Pkcs.PkcsObjectIdentifiers]::IdHmacWithSha256,
            ($PrivateKeyPassword | ConvertTo-PlaintextString).ToCharArray(),
            $salt,
            100000,
            $random,
            $keyPair.Private
        )
        $keyPem = & $toPem 'ENCRYPTED PRIVATE KEY' $encrypted.GetEncoded()
    }
    else {
        $keyPem = & $toPem 'PRIVATE KEY' ([Org.BouncyCastle.Pkcs.PrivateKeyInfoFactory]::CreatePrivateKeyInfo($keyPair.Private).GetEncoded())
    }

    $out = [pscustomobject] @{
        CommonName = $CommonName
        Csr        = $csrPem
        PrivateKey = $keyPem
    }

    if ( $OutPath ) {
        # wildcards and other characters in the common name are not valid in a file name
        $baseName = [regex]::Replace($CommonName, '[^\w.\-]', '_')
        $baseName = $baseName -replace '^\.+', '_'
        $folder = (Resolve-Path -Path $OutPath).ProviderPath
        $csrPath = Join-Path -Path $folder -ChildPath ('{0}.csr' -f $baseName)
        $keyPath = Join-Path -Path $folder -ChildPath ('{0}.key' -f $baseName)

        if ( $PSCmdlet.ShouldProcess($folder, "Save $baseName.csr and $baseName.key") ) {
            Set-Content -Path $csrPath -Value $csrPem -Encoding Ascii -NoNewline -WhatIf:$false -Confirm:$false
            Set-Content -Path $keyPath -Value $keyPem -Encoding Ascii -NoNewline -WhatIf:$false -Confirm:$false

            # keep the private key readable by the owner only.  Windows relies on the folder permissions.
            if ( $PSVersionTable.PSVersion.Major -ge 6 -and -not $IsWindows ) {
                & chmod 600 $keyPath
            }

            Write-Verbose "Saved $csrPath and $keyPath"
            $out | Add-Member @{ 'OutPath' = $folder }
        }

        if ( -not $PassThru ) {
            return
        }
    }

    $out
}
