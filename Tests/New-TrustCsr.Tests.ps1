BeforeAll {
    . $PSScriptRoot/ModuleCommon.ps1

    # BouncyCastle is loaded by the function under test
    & (Get-Module VenafiPS) { Initialize-BouncyCastle }

    function ConvertFrom-TestPem {
        param ([string] $Pem)
        $base64 = ($Pem -split "`n" | Where-Object { $_ -and $_ -notlike '-----*' }) -join ''
        , [Convert]::FromBase64String($base64)
    }

    function Read-TestCsr {
        param ([string] $Pem)
        [Org.BouncyCastle.Pkcs.Pkcs10CertificationRequest]::new((ConvertFrom-TestPem $Pem))
    }

    function Get-TestSan {
        param ($Csr)
        $extensions = $Csr.GetRequestedExtensions()
        $names = [Org.BouncyCastle.Asn1.X509.GeneralNames]::GetInstance($extensions.GetExtension([Org.BouncyCastle.Asn1.X509.X509Extensions]::SubjectAlternativeName).GetParsedValue())
        $names.GetNames() | ForEach-Object { '{0}:{1}' -f $_.TagNo, $_.Name.ToString() }
    }
}

Describe 'New-TrustCsr' -Tags 'Unit' {

    Context 'RSA' {

        It 'Should create a valid 2048 bit CSR by default' {
            $result = New-TrustCsr -CommonName 'app.mycert.com'

            $result.CommonName | Should -Be 'app.mycert.com'
            $result.Csr | Should -Match '^-----BEGIN CERTIFICATE REQUEST-----'
            $result.PrivateKey | Should -Match '^-----BEGIN PRIVATE KEY-----'

            $csr = Read-TestCsr $result.Csr
            $csr.Verify() | Should -BeTrue
            $csr.GetPublicKey().Modulus.BitLength | Should -Be 2048
            $csr.GetCertificationRequestInfo().Subject.ToString() | Should -Be 'CN=app.mycert.com'
        }

        It 'Should use the requested key size' {
            $result = New-TrustCsr -CommonName 'app.mycert.com' -KeySize 3072
            (Read-TestCsr $result.Csr).GetPublicKey().Modulus.BitLength | Should -Be 3072
        }

        It 'Should create a private key which matches the CSR' {
            $result = New-TrustCsr -CommonName 'app.mycert.com'
            $key = [Org.BouncyCastle.Security.PrivateKeyFactory]::CreateKey((ConvertFrom-TestPem $result.PrivateKey))
            $key.Modulus | Should -Be (Read-TestCsr $result.Csr).GetPublicKey().Modulus
        }
    }

    Context 'EC' {

        It 'Should create a valid CSR for <Curve>' -TestCases @(
            @{ Curve = 'P256'; Bits = 256 }
            @{ Curve = 'P384'; Bits = 384 }
            @{ Curve = 'P521'; Bits = 521 }
        ) {
            $result = New-TrustCsr -CommonName 'app.mycert.com' -KeyCurve $Curve

            $csr = Read-TestCsr $result.Csr
            $csr.Verify() | Should -BeTrue
            $csr.GetPublicKey().Parameters.Curve.FieldSize | Should -Be $Bits
        }

        It 'Should create a valid ED25519 CSR' {
            $result = New-TrustCsr -CommonName 'app.mycert.com' -KeyCurve ED25519

            $csr = Read-TestCsr $result.Csr
            $csr.Verify() | Should -BeTrue
            $csr.GetPublicKey() | Should -BeOfType [Org.BouncyCastle.Crypto.Parameters.Ed25519PublicKeyParameters]
        }

        It 'Should not allow both KeySize and KeyCurve' {
            { New-TrustCsr -CommonName 'app.mycert.com' -KeySize 2048 -KeyCurve P256 } | Should -Throw
        }
    }

    Context 'Post-quantum' {

        It 'Should create a valid <Algorithm> CSR' -TestCases @(
            @{ Algorithm = 'ML-DSA44'; Oid = '2.16.840.1.101.3.4.3.17' }
            @{ Algorithm = 'ML-DSA65'; Oid = '2.16.840.1.101.3.4.3.18' }
            @{ Algorithm = 'ML-DSA87'; Oid = '2.16.840.1.101.3.4.3.19' }
            @{ Algorithm = 'SLH-DSA-SHA2-128s'; Oid = '2.16.840.1.101.3.4.3.20' }
            @{ Algorithm = 'SLH-DSA-SHA2-128f'; Oid = '2.16.840.1.101.3.4.3.21' }
            @{ Algorithm = 'SLH-DSA-SHA2-192s'; Oid = '2.16.840.1.101.3.4.3.22' }
            @{ Algorithm = 'SLH-DSA-SHA2-192f'; Oid = '2.16.840.1.101.3.4.3.23' }
            @{ Algorithm = 'SLH-DSA-SHA2-256s'; Oid = '2.16.840.1.101.3.4.3.24' }
            @{ Algorithm = 'SLH-DSA-SHA2-256f'; Oid = '2.16.840.1.101.3.4.3.25' }
            @{ Algorithm = 'SLH-DSA-SHAKE-128s'; Oid = '2.16.840.1.101.3.4.3.26' }
            @{ Algorithm = 'SLH-DSA-SHAKE-128f'; Oid = '2.16.840.1.101.3.4.3.27' }
            @{ Algorithm = 'SLH-DSA-SHAKE-192s'; Oid = '2.16.840.1.101.3.4.3.28' }
            @{ Algorithm = 'SLH-DSA-SHAKE-192f'; Oid = '2.16.840.1.101.3.4.3.29' }
            @{ Algorithm = 'SLH-DSA-SHAKE-256s'; Oid = '2.16.840.1.101.3.4.3.30' }
            @{ Algorithm = 'SLH-DSA-SHAKE-256f'; Oid = '2.16.840.1.101.3.4.3.31' }
        ) {
            $result = New-TrustCsr -CommonName 'app.mycert.com' -KeyAlgorithm $Algorithm

            $csr = Read-TestCsr $result.Csr
            $csr.Verify() | Should -BeTrue
            $csr.SignatureAlgorithm.Algorithm.Id | Should -Be $Oid
            $csr.GetCertificationRequestInfo().SubjectPublicKeyInfo.Algorithm.Algorithm.Id | Should -Be $Oid
        }

        It 'Should create a private key which matches the CSR' {
            $result = New-TrustCsr -CommonName 'app.mycert.com' -KeyAlgorithm ML-DSA65
            $key = [Org.BouncyCastle.Security.PrivateKeyFactory]::CreateKey((ConvertFrom-TestPem $result.PrivateKey))
            $key.GetPublicKey().GetEncoded() | Should -Be (Read-TestCsr $result.Csr).GetPublicKey().GetEncoded()
        }

        It 'Should encrypt the private key' {
            $result = New-TrustCsr -CommonName 'app.mycert.com' -KeyAlgorithm SLH-DSA-SHA2-128f -PrivateKeyPassword 'myPassw0rd!'
            $epki = [Org.BouncyCastle.Asn1.Pkcs.EncryptedPrivateKeyInfo]::GetInstance((ConvertFrom-TestPem $result.PrivateKey))
            $key = [Org.BouncyCastle.Security.PrivateKeyFactory]::DecryptKey('myPassw0rd!'.ToCharArray(), $epki)
            $key.GetPublicKey().GetEncoded() | Should -Be (Read-TestCsr $result.Csr).GetPublicKey().GetEncoded()
        }

        It 'Should accept the algorithm in any case' {
            $result = New-TrustCsr -CommonName 'app.mycert.com' -KeyAlgorithm 'ml-dsa44'
            (Read-TestCsr $result.Csr).SignatureAlgorithm.Algorithm.Id | Should -Be '2.16.840.1.101.3.4.3.17'
        }

        It 'Should not allow KeyAlgorithm with <Other>' -TestCases @(
            @{ Other = 'KeySize'; Value = 2048 }
            @{ Other = 'KeyCurve'; Value = 'P256' }
        ) {
            $params = @{ CommonName = 'app.mycert.com'; KeyAlgorithm = 'ML-DSA65'; $Other = $Value }
            { New-TrustCsr @params } | Should -Throw
        }
    }

    Context 'Alias' {

        It 'Should be available as New-CmCsr' {
            (Get-Alias -Name New-CmCsr).ResolvedCommandName | Should -Be 'New-TrustCsr'
            (Get-Module VenafiPS).ExportedAliases.Keys | Should -Contain 'New-CmCsr'
        }
    }

    Context 'Subject' {

        It 'Should include all subject fields and escape special characters' {
            $result = New-TrustCsr -CommonName 'app.mycert.com' -Organization 'My, Co' -OrganizationalUnit 'Ops', 'IT' -City 'Salt Lake City' -State 'Utah' -Country 'us'

            $subject = (Read-TestCsr $result.Csr).GetCertificationRequestInfo().Subject
            $values = @{}
            for ($i = 0; $i -lt $subject.GetOidList().Count; $i++) {
                $values[$subject.GetOidList()[$i].Id] = @($values[$subject.GetOidList()[$i].Id]) + $subject.GetValueList()[$i] | Where-Object { $_ }
            }

            $values['2.5.4.3'] | Should -Be 'app.mycert.com'
            $values['2.5.4.10'] | Should -Be 'My, Co'
            $values['2.5.4.11'] | Should -Be @('Ops', 'IT')
            $values['2.5.4.7'] | Should -Be 'Salt Lake City'
            $values['2.5.4.8'] | Should -Be 'Utah'
            $values['2.5.4.6'] | Should -Be 'US'
        }

        It 'Should reject an invalid country' {
            { New-TrustCsr -CommonName 'app.mycert.com' -Country 'USA' } | Should -Throw
        }
    }

    Context 'SANs' {

        It 'Should default the DNS SAN to the common name' {
            $result = New-TrustCsr -CommonName 'app.mycert.com'
            Get-TestSan (Read-TestCsr $result.Csr) | Should -Be '2:app.mycert.com'
        }

        It 'Should include all SAN types' {
            $result = New-TrustCsr -CommonName 'app.mycert.com' -SanDns 'a.mycert.com', 'b.mycert.com' -SanIP '1.2.3.4' -SanEmail 'me@mycert.com' -SanUri 'https://mycert.com/id'
            Get-TestSan (Read-TestCsr $result.Csr) | Should -Contain '2:a.mycert.com'
            Get-TestSan (Read-TestCsr $result.Csr) | Should -Contain '2:b.mycert.com'
            Get-TestSan (Read-TestCsr $result.Csr) | Should -Contain '1:me@mycert.com'
            Get-TestSan (Read-TestCsr $result.Csr) | Should -Contain '6:https://mycert.com/id'
            @(Get-TestSan (Read-TestCsr $result.Csr) | Where-Object { $_ -like '7:*' }) | Should -HaveCount 1
        }

        It 'Should create no SANs when SanDns is null' {
            $result = New-TrustCsr -CommonName 'app.mycert.com' -SanDns $null
            (Read-TestCsr $result.Csr).GetRequestedExtensions() | Should -BeNullOrEmpty
        }
    }

    Context 'Private key password' {

        It 'Should encrypt the private key with a string password' {
            $result = New-TrustCsr -CommonName 'app.mycert.com' -PrivateKeyPassword 'myPassw0rd!'

            $result.PrivateKey | Should -Match '^-----BEGIN ENCRYPTED PRIVATE KEY-----'
            $epki = [Org.BouncyCastle.Asn1.Pkcs.EncryptedPrivateKeyInfo]::GetInstance((ConvertFrom-TestPem $result.PrivateKey))
            $epki.EncryptionAlgorithm.Algorithm.Id | Should -Be '1.2.840.113549.1.5.13' # PBES2
            $key = [Org.BouncyCastle.Security.PrivateKeyFactory]::DecryptKey('myPassw0rd!'.ToCharArray(), $epki)
            $key.Modulus | Should -Be (Read-TestCsr $result.Csr).GetPublicKey().Modulus
        }

        It 'Should accept a SecureString and a PSCredential' {
            $secure = 'myPassw0rd!' | ConvertTo-SecureString -AsPlainText -Force
            $cred = [pscredential]::new('unused', $secure)

            foreach ($pw in $secure, $cred) {
                $result = New-TrustCsr -CommonName 'app.mycert.com' -KeyCurve P256 -PrivateKeyPassword $pw
                $epki = [Org.BouncyCastle.Asn1.Pkcs.EncryptedPrivateKeyInfo]::GetInstance((ConvertFrom-TestPem $result.PrivateKey))
                { [Org.BouncyCastle.Security.PrivateKeyFactory]::DecryptKey('myPassw0rd!'.ToCharArray(), $epki) } | Should -Not -Throw
            }
        }
    }

    Context 'OutPath' {

        It 'Should save the files and return nothing by default' {
            $result = New-TrustCsr -CommonName 'app.mycert.com' -OutPath $TestDrive

            $result | Should -BeNullOrEmpty
            Get-Content -Path (Join-Path $TestDrive 'app.mycert.com.csr') -Raw | Should -Match 'BEGIN CERTIFICATE REQUEST'
            Get-Content -Path (Join-Path $TestDrive 'app.mycert.com.key') -Raw | Should -Match 'BEGIN PRIVATE KEY'
        }

        It 'Should return the details with PassThru' {
            $result = New-TrustCsr -CommonName 'pass.mycert.com' -OutPath $TestDrive -PassThru

            $result.OutPath | Should -Be (Resolve-Path $TestDrive).ProviderPath
            $result.Csr | Should -Match 'BEGIN CERTIFICATE REQUEST'
        }

        It 'Should make a safe file name from a wildcard common name' {
            $null = New-TrustCsr -CommonName '*.mycert.com' -OutPath $TestDrive

            Test-Path (Join-Path $TestDrive '_.mycert.com.csr') | Should -BeTrue
        }

        It 'Should not write files with -WhatIf' {
            $null = New-TrustCsr -CommonName 'whatif.mycert.com' -OutPath $TestDrive -WhatIf

            Test-Path (Join-Path $TestDrive 'whatif.mycert.com.csr') | Should -BeFalse
        }

        It 'Should restrict the private key to the owner' -Skip:($PSVersionTable.PSVersion.Major -lt 7 -or $IsWindows) {
            $null = New-TrustCsr -CommonName 'perm.mycert.com' -OutPath $TestDrive

            # 0600
            [int](Get-Item (Join-Path $TestDrive 'perm.mycert.com.key')).UnixFileMode | Should -Be 384
        }

        It 'Should throw for a path that does not exist' {
            { New-TrustCsr -CommonName 'app.mycert.com' -OutPath (Join-Path $TestDrive 'nope') } | Should -Throw
        }
    }
}
