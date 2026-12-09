BeforeAll {
    . $PSScriptRoot/ModuleCommonTrust.ps1

    $appId = 'ff23962b-661c-4a83-964b-d86855f1bb93'
    $templateId = '2e4a0355-70bf-4ffc-919f-fcfcd4d15e84'
    $certRequestId = 'a1b2c3d4-e5f6-7890-abcd-ef1234567890'
    $certId = '11111111-2222-3333-4444-555555555555'

    $mockApp = [pscustomobject]@{
        applicationId   = $appId
        name            = 'MyApp'
        issuingTemplate = @(
            [pscustomobject]@{
                name              = 'MSCA - 1 year'
                issuingTemplateId = $templateId
            }
        )
    }

    $mockTemplate = [pscustomobject]@{
        issuingTemplateId   = $templateId
        name                = 'MSCA - 1 year'
        product             = @{ validityPeriod = 'P365D' }
        recommendedSettings = @{
            subjectOValue  = 'DefaultOrg'
            subjectOUValue = 'DefaultOU'
            subjectLValue  = 'DefaultCity'
            subjectSTValue = 'DefaultState'
            subjectCValue  = 'US'
            key            = @{
                type   = 'RSA'
                length = 2048
            }
        }
    }

    $mockCertRequestResponse = [pscustomobject]@{
        certificateRequests = [pscustomobject]@{
            id             = $certRequestId
            status         = 'REQUESTED'
            certificateIds = @()
        }
    }

    $mockCertRequestIssuedResponse = [pscustomobject]@{
        certificateRequests = [pscustomobject]@{
            id             = $certRequestId
            status         = 'ISSUED'
            certificateIds = @($certId)
        }
    }

    $mockCertificate = [pscustomobject]@{
        certificateId = $certId
        commonName    = 'app.mycert.com'
        status        = 'ACTIVE'
    }
}

Describe "New-TrustCertificate" -Tags 'Unit' {

    BeforeEach {
        Mock -CommandName 'Get-TrustData' -ParameterFilter { $Type -eq 'RequestPolicy' } -MockWith { $mockTemplate } -ModuleName $ModuleName
        Mock -CommandName 'Get-TrustData' -ParameterFilter { $Type -eq 'Application' } -MockWith { $mockApp } -ModuleName $ModuleName
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { $mockCertRequestResponse } -ModuleName $ModuleName
    }

    Context "Basic certificate request with ASK" {

        It "Should call the certificate request API" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Method -eq 'Post' -and $UriLeaf -eq 'certificaterequests'
            }
        }

        It "Should accept the old -IssuingTemplate parameter name" {
            New-TrustCertificate -Application 'MyApp' -IssuingTemplate 'MSCA - 1 year' -CommonName 'app.mycert.com' -Confirm:$false
            Should -Invoke -CommandName 'Get-TrustData' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Type -eq 'RequestPolicy' -and $InputObject -eq 'MSCA - 1 year'
            }
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.certificateIssuingTemplateId -eq $mockTemplate.issuingTemplateId
            }
        }

        It "Should not return output without PassThru" {
            $result = New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Confirm:$false
            $result | Should -BeNullOrEmpty
        }

        It "Should set isVaaSGenerated to true for ASK" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.isVaaSGenerated -eq $true
            }
        }

        It "Should include common name in csrAttributes" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.csrAttributes.commonName -eq 'app.mycert.com'
            }
        }
    }

    Context "CSR parameter set" {

        It "Should set isVaaSGenerated to false for CSR" {
            $csr = "-----BEGIN CERTIFICATE REQUEST-----`nMIICYzCCAUsCAQAwHj`n-----END CERTIFICATE REQUEST-----"
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -Csr $csr -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.isVaaSGenerated -eq $false -and $Body.certificateSigningRequest -eq $csr
            }
        }
    }

    Context "Optional subject fields" {

        It "Should include Organization when provided" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Organization 'MyOrg' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.csrAttributes.organization -eq 'MyOrg'
            }
        }

        It "Should use template default for Organization when not provided" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.csrAttributes.organization -eq 'DefaultOrg'
            }
        }

        It "Should include OrganizationalUnit when provided" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -OrganizationalUnit 'IT', 'Dev' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.csrAttributes.organizationalUnits.Count -eq 2
            }
        }

        It "Should include City when provided" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -City 'Newton' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.csrAttributes.locality -eq 'Newton'
            }
        }

        It "Should include State when provided" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -State 'MA' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.csrAttributes.state -eq 'MA'
            }
        }

        It "Should include Country when provided" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Country 'US' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.csrAttributes.country -eq 'US'
            }
        }
    }

    Context "Key parameters" {

        It "Should set RSA key type when KeySize provided" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -KeySize 4096 -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.csrAttributes.keyTypeParameters.keyType -eq 'RSA' -and
                $Body.csrAttributes.keyTypeParameters.keyLength -eq 4096
            }
        }

        It "Should set EC key type when KeyCurve provided" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -KeyCurve 'P256' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.csrAttributes.keyTypeParameters.keyType -eq 'EC' -and
                $Body.csrAttributes.keyTypeParameters.keyCurve -eq 'P256'
            }
        }

        It "Should send keyAlgorithm and not the template's RSA default when Algorithm provided" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Algorithm 'ML-DSA65' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.csrAttributes.keyAlgorithm.keyType -eq 'ML_DSA' -and
                $Body.csrAttributes.keyAlgorithm.keyStrength -eq 65 -and
                -not $Body.csrAttributes.ContainsKey('keyTypeParameters')
            }
        }

        It "Should send keyTypeParameters for <Algorithm>" -TestCases @(
            @{ Algorithm = 'ECDSA P-384'; KeyType = 'EC'; Property = 'keyCurve'; Value = 'P384' }
            @{ Algorithm = 'ECDSA P-521'; KeyType = 'EC'; Property = 'keyCurve'; Value = 'P521' }
            @{ Algorithm = 'RSA 3072'; KeyType = 'RSA'; Property = 'keyLength'; Value = 3072 }
            @{ Algorithm = 'RSA 4096'; KeyType = 'RSA'; Property = 'keyLength'; Value = 4096 }
        ) {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Algorithm $Algorithm -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.csrAttributes.keyTypeParameters.keyType -eq $KeyType -and
                $Body.csrAttributes.keyTypeParameters.$Property -eq $Value -and
                $Body.csrAttributes.keyTypeParameters.Count -eq 2 -and
                -not $Body.csrAttributes.ContainsKey('keyAlgorithm')
            }
        }

        It "Should not allow Algorithm with KeySize or KeyCurve" -TestCases @(
            @{ Extra = @{ KeySize = 2048 } }
            @{ Extra = @{ KeyCurve = 'P256' } }
        ) {
            { New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Algorithm 'ML-DSA65' @Extra -Confirm:$false } | Should -Throw -ExpectedMessage '*-Algorithm with -KeySize or -KeyCurve*'
        }
    }

    Context "SAN entries" {

        It "Should include DNS SANs" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -SanDns 'www.mycert.com', 'api.mycert.com' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.csrAttributes.subjectAlternativeNamesByType.dnsNames.Count -eq 2
            }
        }

        It "Should include IP SANs" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -SanIP '1.2.3.4' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.csrAttributes.subjectAlternativeNamesByType.ipAddresses[0] -eq '1.2.3.4'
            }
        }

        It "Should include URI SANs" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -SanUri 'https://app.mycert.com' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.csrAttributes.subjectAlternativeNamesByType.uniformResourceIdentifiers[0] -eq 'https://app.mycert.com'
            }
        }

        It "Should include Email SANs" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -SanEmail 'admin@mycert.com' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.csrAttributes.subjectAlternativeNamesByType.rfc822Names[0] -eq 'admin@mycert.com'
            }
        }
    }

    Context "Tags" {

        It "Should include tags when provided" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Tag 'env:prod', 'team:infra' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.tags.Count -eq 2
            }
        }
    }

    Context "With Application" {

        BeforeEach {
            Mock -CommandName 'Get-TrustData' -ParameterFilter { $Type -eq 'Application' } -MockWith { $mockApp } -ModuleName $ModuleName
            $mockTrustClient = & (Get-Module VenafiPS) { Get-TrustClient }
        }

        It "Should include applicationId when Application is provided" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -TrustClient $mockTrustClient -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.applicationId -eq $appId
            }
        }

        It "Should resolve application by name" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -TrustClient $mockTrustClient -Confirm:$false
            Should -Invoke -CommandName 'Get-TrustData' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Type -eq 'Application' -and $InputObject -eq 'MyApp'
            }
        }
    }

    Context "CMSaaS without Application" {

        It "Should throw when Application is not provided" {
            { New-TrustCertificate -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Confirm:$false } |
                Should -Throw '-Application is required for Certificate Manager SaaS'
        }

        It "Should throw for a CSR request when Application is not provided" {
            { New-TrustCertificate -RequestPolicy 'MSCA - 1 year' -Csr 'csr' -Confirm:$false } |
                Should -Throw '-Application is required for Certificate Manager SaaS'
        }

        It "Should not look up the template or call the API when Application is not provided" {
            { New-TrustCertificate -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Confirm:$false } | Should -Throw
            Should -Invoke -CommandName 'Get-TrustData' -Times 0 -ModuleName $ModuleName
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 0 -ModuleName $ModuleName
        }
    }

    Context "NGTS" {

        BeforeEach {
            $ngtsClient = & (Get-Module VenafiPS) ([scriptblock]::Create('[TrustClient]::new()'))
            $ngtsClient.Platform = 'NGTS'
            $ngtsClient.Server = 'https://api.sase.paloaltonetworks.com'
        }

        It "Should create a certificate request without Application" {
            New-TrustCertificate -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -TrustClient $ngtsClient -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Method -eq 'Post' -and $UriLeaf -eq 'certificaterequests' -and $Body.certificateIssuingTemplateId -eq $templateId
            }
        }

        It "Should not include applicationId when Application is not provided" {
            New-TrustCertificate -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -TrustClient $ngtsClient -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                -not $Body.ContainsKey('applicationId')
            }
        }

        It "Should not resolve Application when not provided" {
            New-TrustCertificate -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -TrustClient $ngtsClient -Confirm:$false
            Should -Invoke -CommandName 'Get-TrustData' -Times 0 -ModuleName $ModuleName -ParameterFilter {
                $Type -eq 'Application'
            }
        }

        It "Should warn and ignore Application when provided" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -TrustClient $ngtsClient -Confirm:$false -WarningVariable warn -WarningAction SilentlyContinue
            $warn | Should -Match 'NGTS does not support Applications'
            Should -Invoke -CommandName 'Get-TrustData' -Times 0 -ModuleName $ModuleName -ParameterFilter {
                $Type -eq 'Application'
            }
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                -not $Body.ContainsKey('applicationId')
            }
        }
    }

    Context "PassThru" {

        It "Should return certificate request details with PassThru" {
            $result = New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -PassThru -Confirm:$false
            $result | Should -Not -BeNullOrEmpty
            $result.certificateRequestId | Should -Be $certRequestId
        }

        It "Should include certificate when certificateIds is present" {
            Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { $mockCertRequestIssuedResponse } -ModuleName $ModuleName
            Mock -CommandName 'Get-TrustCertificate' -MockWith { $mockCertificate } -ModuleName $ModuleName

            $result = New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -PassThru -Confirm:$false
            $result.certificate | Should -Not -BeNullOrEmpty
            $result.certificate.certificateId | Should -Be $certId
        }

        It "Should not include certificate when certificateIds is empty" {
            $result = New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -PassThru -Confirm:$false
            $result.certificate | Should -BeNullOrEmpty
        }
    }

    Context "Wait - terminal status immediately" {

        It "Should not poll when initial status is ISSUED" {
            Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { $mockCertRequestIssuedResponse } -ModuleName $ModuleName
            Mock -CommandName 'Get-TrustCertificateRequest' -ModuleName $ModuleName

            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Wait -Confirm:$false
            Should -Invoke -CommandName 'Get-TrustCertificateRequest' -Times 0 -ModuleName $ModuleName
        }

        It "Should not poll when initial status is FAILED" {
            Mock -CommandName 'Invoke-TrustRestMethod' -MockWith {
                [pscustomobject]@{
                    certificateRequests = [pscustomobject]@{
                        id     = $certRequestId
                        status = 'FAILED'
                    }
                }
            } -ModuleName $ModuleName
            Mock -CommandName 'Get-TrustCertificateRequest' -ModuleName $ModuleName

            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Wait -Confirm:$false
            Should -Invoke -CommandName 'Get-TrustCertificateRequest' -Times 0 -ModuleName $ModuleName
        }

        It "Should not poll when initial status is REJECTED" {
            Mock -CommandName 'Invoke-TrustRestMethod' -MockWith {
                [pscustomobject]@{
                    certificateRequests = [pscustomobject]@{
                        id     = $certRequestId
                        status = 'REJECTED'
                    }
                }
            } -ModuleName $ModuleName
            Mock -CommandName 'Get-TrustCertificateRequest' -ModuleName $ModuleName

            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Wait -Confirm:$false
            Should -Invoke -CommandName 'Get-TrustCertificateRequest' -Times 0 -ModuleName $ModuleName
        }

        It "Should not poll when initial status is CANCELLED" {
            Mock -CommandName 'Invoke-TrustRestMethod' -MockWith {
                [pscustomobject]@{
                    certificateRequests = [pscustomobject]@{
                        id     = $certRequestId
                        status = 'CANCELLED'
                    }
                }
            } -ModuleName $ModuleName
            Mock -CommandName 'Get-TrustCertificateRequest' -ModuleName $ModuleName

            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Wait -Confirm:$false
            Should -Invoke -CommandName 'Get-TrustCertificateRequest' -Times 0 -ModuleName $ModuleName
        }

        It "Should not poll when initial status is REVOKED" {
            Mock -CommandName 'Invoke-TrustRestMethod' -MockWith {
                [pscustomobject]@{
                    certificateRequests = [pscustomobject]@{
                        id     = $certRequestId
                        status = 'REVOKED'
                    }
                }
            } -ModuleName $ModuleName
            Mock -CommandName 'Get-TrustCertificateRequest' -ModuleName $ModuleName

            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Wait -Confirm:$false
            Should -Invoke -CommandName 'Get-TrustCertificateRequest' -Times 0 -ModuleName $ModuleName
        }

        It "Should not poll when initial status is DELETED" {
            Mock -CommandName 'Invoke-TrustRestMethod' -MockWith {
                [pscustomobject]@{
                    certificateRequests = [pscustomobject]@{
                        id     = $certRequestId
                        status = 'DELETED'
                    }
                }
            } -ModuleName $ModuleName
            Mock -CommandName 'Get-TrustCertificateRequest' -ModuleName $ModuleName

            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Wait -Confirm:$false
            Should -Invoke -CommandName 'Get-TrustCertificateRequest' -Times 0 -ModuleName $ModuleName
        }

        It "Should not poll when initial status is REJECTED_APPROVAL" {
            Mock -CommandName 'Invoke-TrustRestMethod' -MockWith {
                [pscustomobject]@{
                    certificateRequests = [pscustomobject]@{
                        id     = $certRequestId
                        status = 'REJECTED_APPROVAL'
                    }
                }
            } -ModuleName $ModuleName
            Mock -CommandName 'Get-TrustCertificateRequest' -ModuleName $ModuleName

            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Wait -Confirm:$false
            Should -Invoke -CommandName 'Get-TrustCertificateRequest' -Times 0 -ModuleName $ModuleName
        }
    }

    Context "Wait - polling non-terminal to terminal" {

        It "Should poll until status transitions from REQUESTED to ISSUED" {
            Mock -CommandName 'Get-TrustCertificateRequest' -MockWith {
                [pscustomobject]@{
                    id             = $certRequestId
                    status         = 'ISSUED'
                    certificateIds = @($certId)
                }
            } -ModuleName $ModuleName

            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Wait -Confirm:$false
            Should -Invoke -CommandName 'Get-TrustCertificateRequest' -Times 1 -ModuleName $ModuleName
        }

        It "Should poll until status transitions from NEW to ISSUED" {
            Mock -CommandName 'Invoke-TrustRestMethod' -MockWith {
                [pscustomobject]@{
                    certificateRequests = [pscustomobject]@{
                        id     = $certRequestId
                        status = 'NEW'
                    }
                }
            } -ModuleName $ModuleName

            Mock -CommandName 'Get-TrustCertificateRequest' -MockWith {
                [pscustomobject]@{
                    id             = $certRequestId
                    status         = 'ISSUED'
                    certificateIds = @($certId)
                }
            } -ModuleName $ModuleName

            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Wait -Confirm:$false
            Should -Invoke -CommandName 'Get-TrustCertificateRequest' -Times 1 -ModuleName $ModuleName
        }

        It "Should poll until status transitions from PENDING to FAILED" {
            Mock -CommandName 'Invoke-TrustRestMethod' -MockWith {
                [pscustomobject]@{
                    certificateRequests = [pscustomobject]@{
                        id     = $certRequestId
                        status = 'PENDING'
                    }
                }
            } -ModuleName $ModuleName

            Mock -CommandName 'Get-TrustCertificateRequest' -MockWith {
                [pscustomobject]@{
                    id     = $certRequestId
                    status = 'FAILED'
                }
            } -ModuleName $ModuleName

            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Wait -Confirm:$false
            Should -Invoke -CommandName 'Get-TrustCertificateRequest' -Times 1 -ModuleName $ModuleName
        }

        It "Should poll multiple times through PENDING_APPROVAL then PENDING_FINAL_APPROVAL before ISSUED" {
            $script:pollCount = 0
            Mock -CommandName 'Invoke-TrustRestMethod' -MockWith {
                [pscustomobject]@{
                    certificateRequests = [pscustomobject]@{
                        id     = $certRequestId
                        status = 'PENDING_APPROVAL'
                    }
                }
            } -ModuleName $ModuleName

            Mock -CommandName 'Get-TrustCertificateRequest' -MockWith {
                $script:pollCount++
                if ($script:pollCount -eq 1) {
                    [pscustomobject]@{ id = $certRequestId; status = 'PENDING_FINAL_APPROVAL' }
                }
                else {
                    [pscustomobject]@{ id = $certRequestId; status = 'ISSUED'; certificateIds = @($certId) }
                }
            } -ModuleName $ModuleName

            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Wait -Confirm:$false
            Should -Invoke -CommandName 'Get-TrustCertificateRequest' -Times 2 -ModuleName $ModuleName
        }
    }

    Context "Wait with PassThru" {

        It "Should return final polled state with certificate when Wait and PassThru are combined" {
            $script:pollCount = 0
            Mock -CommandName 'Invoke-TrustRestMethod' -MockWith {
                [pscustomobject]@{
                    certificateRequests = [pscustomobject]@{
                        id     = $certRequestId
                        status = 'REQUESTED'
                    }
                }
            } -ModuleName $ModuleName

            Mock -CommandName 'Get-TrustCertificateRequest' -MockWith {
                [pscustomobject]@{
                    id             = $certRequestId
                    status         = 'ISSUED'
                    certificateIds = @($certId)
                }
            } -ModuleName $ModuleName

            Mock -CommandName 'Get-TrustCertificate' -MockWith { $mockCertificate } -ModuleName $ModuleName

            $result = New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Wait -PassThru -Confirm:$false
            $result | Should -Not -BeNullOrEmpty
            $result.certificate | Should -Not -BeNullOrEmpty
            $result.certificate.certificateId | Should -Be $certId
        }

        It "Should return final polled state without certificate when Wait ends in FAILED" {
            Mock -CommandName 'Invoke-TrustRestMethod' -MockWith {
                [pscustomobject]@{
                    certificateRequests = [pscustomobject]@{
                        id     = $certRequestId
                        status = 'REQUESTED'
                    }
                }
            } -ModuleName $ModuleName

            Mock -CommandName 'Get-TrustCertificateRequest' -MockWith {
                [pscustomobject]@{
                    id     = $certRequestId
                    status = 'FAILED'
                }
            } -ModuleName $ModuleName

            $result = New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Wait -PassThru -Confirm:$false
            $result | Should -Not -BeNullOrEmpty
            $result.certificate | Should -BeNullOrEmpty
        }
    }

    Context "Without Wait" {

        It "Should not call Get-TrustCertificateRequest when Wait is not specified" {
            Mock -CommandName 'Get-TrustCertificateRequest' -ModuleName $ModuleName
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Confirm:$false
            Should -Invoke -CommandName 'Get-TrustCertificateRequest' -Times 0 -ModuleName $ModuleName
        }
    }

    Context "API errors" {

        It "Should write error when API call fails" {
            Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { throw 'API error' } -ModuleName $ModuleName
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -Confirm:$false -ErrorVariable err -ErrorAction SilentlyContinue
            $err | Should -Not -BeNullOrEmpty
        }
    }

    Context "ValidUntil" {

        It "Should set validity period from ValidUntil" {
            New-TrustCertificate -Application 'MyApp' -RequestPolicy 'MSCA - 1 year' -CommonName 'app.mycert.com' -ValidUntil (Get-Date).AddDays(90) -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.validityPeriod -match '^P\d+DT\d+H$'
            }
        }
    }
}
