BeforeAll {
    . $PSScriptRoot/ModuleCommonTrust.ps1

    # the keystore api returns a zip of pem files
    function New-KeystoreZip {
        param ([string] $Name)
        $certPem = @'
-----BEGIN CERTIFICATE-----
MIIC+DCCAeCgAwIBAgIUQBnPSJWeuI+ESm2iQB92XI/BC7IwDQYJKoZIhvcNAQEL
BQAwGzEZMBcGA1UEAwwQdGVzdC5jb21wYW55LmNvbTAgFw0yNjExMTkxODMzMzha
GA8yMTI2MTAyNjE4MzMzOFowGzEZMBcGA1UEAwwQdGVzdC5jb21wYW55LmNvbTCC
ASIwDQYJKoZIhvcNAQEBBQADggEPADCCAQoCggEBALJyBIEC0T0WgICln6k4ZjkK
Jog8i/ScV7srTikKEhOmJ9o3Gb51Nq6o9LJebPBhWdTmctLReUH9rm6yVH5qT43o
sY2THTMzx0H0OqZErdZm6yVpAIKqRVAm1LPOBYUG6jEteh2oLhtpNOEsQEvfiTwJ
OEYIeG4V44sWb4UaJJ66MDZxDACB2x0OIwWYS7BtPvtAUFg8xK5ur5Qei6PvApSF
/lqKnZOtWA1fGJuN79FDU6BpmQYYlOcqU9gyss3iIEc2llMliqN3B0KWbuBjjH+F
qLzVSmQp/UOsycbYFl8sF+QcsKGHU69v6RSNlKXvMPVFiWWni9dPkpAx+cuhhmEC
AwEAAaMyMDAwHQYDVR0OBBYEFMOfGASa/64lcOyY16S0tZMOxjrnMA8GA1UdEwEB
/wQFMAMBAf8wDQYJKoZIhvcNAQELBQADggEBAFnqQazFPdowj+c/j9N6K70xLhFK
9LASicJW+D4rFzJwvOmXxzC11r6arzsQ2rwpe8kpVB/xRoQ+kqnwRpWGjTNGDZSQ
XfN2ZPLjGqD+lBYnFkC1tXpDRTU7L42XRypr3MZBWP8UeWoUCIP4V3rJ0tJr3++J
4acFRa1gI74IhSxHG3P28gZ6cGqaUraL20f7x6Z/cUBSHsgriTMw88BXV/gHZiCM
7UIftunJEF66PgvSpCTDND1n+cj9x4yjLO7AWugpE2zP/Cjhc6Scifd1CdM5Za41
p/+wiJKSuy9lA/Ve4P64Ky0yRh1aOIkF9lmmq16CEqHp8lPNuk9JCXDohUc=
-----END CERTIFICATE-----
'@ + "`n"
        $files = @{
            "$Name.crt"           = $certPem
            "$Name.key"           = "-----BEGIN ENCRYPTED PRIVATE KEY-----`nMIIdummy`n-----END ENCRYPTED PRIVATE KEY-----`n"
            "${Name}_root-last.pem" = $certPem
        }
        $ms = [IO.MemoryStream]::new()
        $zip = [IO.Compression.ZipArchive]::new($ms, [IO.Compression.ZipArchiveMode]::Create, $true)
        foreach ($f in $files.GetEnumerator()) {
            $writer = [IO.StreamWriter]::new($zip.CreateEntry($f.Key).Open())
            $writer.Write($f.Value)
            $writer.Dispose()
        }
        $zip.Dispose()
        , $ms.ToArray()
    }
}

Describe 'Export-TrustCertificate' -Tags 'Unit' {

    BeforeEach {
        $certId = '22222222-2222-2222-2222-222222222222'
        $zipBytes = New-KeystoreZip -Name 'test.company.com'

        Mock -CommandName 'ConvertTo-DekEncryptedString' -ModuleName $ModuleName -MockWith { 'encrypted' }
        Mock -CommandName 'Get-TrustCertificate' -ModuleName $ModuleName -MockWith {
            [pscustomobject]@{ certificateId = $certId; certificateName = 'test.company.com'; dekHash = 'abc' }
        }
        Mock -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -ParameterFilter { $UriLeaf -like 'edgeencryptionkeys/*' } -MockWith {
            [pscustomobject]@{ key = 'publickey'; keyAlgorithm = 'VSAT_HPKE'; companyId = 'e2d60b61-9a8c-4a3a-985c-92498bd1fc77' }
        }
        Mock -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -ParameterFilter { $UriLeaf -like 'certificates/*/keystore' } -MockWith {
            [pscustomobject]@{ StatusCode = 200; Content = $zipBytes }
        }.GetNewClosure()
    }

    Context 'DEK encryption' {

        It 'Should encrypt the password with the key, algorithm, and company of the certificate DEK' {
            $result = Export-TrustCertificate -ID $certId -PrivateKeyPassword 'myPassw0rd!' -ThrottleLimit 1

            $result.error | Should -BeNullOrEmpty
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 1 -Exactly -ParameterFilter { $UriLeaf -eq 'edgeencryptionkeys/abc' }
            Should -Invoke -CommandName 'ConvertTo-DekEncryptedString' -ModuleName $ModuleName -Times 1 -Exactly -ParameterFilter {
                $Text -eq 'myPassw0rd!' -and
                $PublicKey -eq 'publickey' -and
                $KeyAlgorithm -eq 'VSAT_HPKE' -and
                $CompanyId -eq 'e2d60b61-9a8c-4a3a-985c-92498bd1fc77'
            }
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 1 -Exactly -ParameterFilter {
                $UriLeaf -like 'certificates/*/keystore' -and $Body.encryptedPrivateKeyPassphrase -eq 'encrypted'
            }
        }
    }

    Context 'JKS' {

        BeforeEach {
            $jksBytes = [byte[]](0xFE, 0xED, 0xFE, 0xED, 0, 0, 0, 2)
            Mock -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -ParameterFilter { $UriLeaf -like 'certificates/*/keystore' } -MockWith {
                [pscustomobject]@{ StatusCode = 200; Content = $jksBytes }
            }.GetNewClosure()
        }

        It 'Should request JKS with the keystore password and label' {
            $result = Export-TrustCertificate -ID $certId -PrivateKeyPassword 'myPassw0rd!' -JKS -KeystorePassword 'ksPassw0rd!' -CertificateLabel 'myapp' -ThrottleLimit 1

            $result.error | Should -BeNullOrEmpty
            Should -Invoke -CommandName 'ConvertTo-DekEncryptedString' -ModuleName $ModuleName -Times 1 -Exactly -ParameterFilter { $Text -eq 'ksPassw0rd!' }
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 1 -Exactly -ParameterFilter {
                $UriLeaf -like 'certificates/*/keystore' -and
                $Body.exportFormat -eq 'JKS' -and
                $Body.encryptedKeystorePassphrase -eq 'encrypted' -and
                $Body.certificateLabel -eq 'myapp'
            }
        }

        It 'Should default the keystore password to the private key password and the label to the certificate name' {
            $null = Export-TrustCertificate -ID $certId -PrivateKeyPassword 'myPassw0rd!' -JKS -ThrottleLimit 1

            Should -Invoke -CommandName 'ConvertTo-DekEncryptedString' -ModuleName $ModuleName -Times 2 -Exactly -ParameterFilter { $Text -eq 'myPassw0rd!' }
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 1 -Exactly -ParameterFilter {
                $UriLeaf -like 'certificates/*/keystore' -and $Body.certificateLabel -eq 'test.company.com'
            }
        }

        It 'Should save a jks file to OutPath' {
            $result = Export-TrustCertificate -ID $certId -PrivateKeyPassword 'myPassw0rd!' -JKS -OutPath $TestDrive -ThrottleLimit 1

            $result.error | Should -BeNullOrEmpty
            $result.outPath | Should -Be (Join-Path $TestDrive 'test.company.com.jks')
            [IO.File]::ReadAllBytes($result.outPath) | Should -Be $jksBytes
        }

        It 'Should return the keystore data and password when no OutPath is provided' {
            $result = Export-TrustCertificate -ID $certId -PrivateKeyPassword 'myPassw0rd!' -JKS -KeystorePassword 'ksPassw0rd!' -ThrottleLimit 1

            $result.format | Should -Be 'JKS'
            [Convert]::FromBase64String($result.certificateData) | Should -Be $jksBytes
            $result.keystorePassword.GetNetworkCredential().Password | Should -Be 'ksPassw0rd!'
        }
    }

    Context 'Errors' {

        It 'Should return the reason from the api when the keystore request is rejected' {
            Mock -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -ParameterFilter { $UriLeaf -like 'certificates/*/keystore' } -MockWith {
                $json = '{"errors":[{"code":12301,"message":"Keystore password does not meet the password requirements: be at least 12 characters long","args":[]}]}'
                $ex = [System.Net.WebException]::new('Response status code does not indicate success: 400 (Bad Request).')
                $er = [System.Management.Automation.ErrorRecord]::new($ex, 'WebCmdletWebResponseException', 'InvalidOperation', $null)
                $er.ErrorDetails = [System.Management.Automation.ErrorDetails]::new($json)
                throw $er
            }

            $result = Export-TrustCertificate -ID $certId -PrivateKeyPassword 'short' -ThrottleLimit 1

            $result.error | Should -BeLike '*at least 12 characters*'
            $result.certificateId | Should -Be $certId
        }

        It 'Should request json first so a rejection includes the reason' {
            $null = Export-TrustCertificate -ID $certId -PrivateKeyPassword 'myPassw0rd!!!!' -ThrottleLimit 1

            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 1 -Exactly -ParameterFilter {
                $UriLeaf -like 'certificates/*/keystore' -and $Header.accept -like 'application/json*'
            }
        }
    }

    Context 'WhatIf' {

        It 'Should export the certificate and key when the caller has WhatIf on and no OutPath is provided' {
            try {
                $global:WhatIfPreference = $true
                $result = Export-TrustCertificate -ID $certId -PrivateKeyPassword 'myPassw0rd!'
            }
            finally {
                $global:WhatIfPreference = $false
            }

            $result.error | Should -BeNullOrEmpty
            $result.KeyPem | Should -Match 'BEGIN ENCRYPTED PRIVATE KEY'
            $result.CertPem | Should -Not -BeNullOrEmpty
        }

        It 'Should not export to OutPath with -WhatIf' {
            Export-TrustCertificate -ID $certId -PrivateKeyPassword 'myPassw0rd!' -OutPath $TestDrive -WhatIf

            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 0 -Exactly
            @(Get-ChildItem -Path $TestDrive -Recurse -File) | Should -HaveCount 0
        }

        It 'Should export to OutPath with -WhatIf:$false when the caller has WhatIf on' {
            try {
                $global:WhatIfPreference = $true
                $result = Export-TrustCertificate -ID $certId -PrivateKeyPassword 'myPassw0rd!' -OutPath $TestDrive -WhatIf:$false
            }
            finally {
                $global:WhatIfPreference = $false
            }

            $result.error | Should -BeNullOrEmpty
            (Get-ChildItem -Path (Join-Path $TestDrive 'test.company.com') -File).Name | Should -Contain 'test.company.com.key'
        }
    }
}

