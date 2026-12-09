BeforeAll {
    . $PSScriptRoot/ModuleCommonTrust.ps1

    $testCertId = '3699b03e-ff62-4772-960d-82e53c34bf60'
    $testCertId2 = '4699b03e-ff62-4772-960d-82e53c34bf61'
    $testAppId = '10f71a12-daf3-4737-b589-6a9dd1cc5a97'
    $testTemplateId = '2e4a0355-70bf-4ffc-919f-fcfcd4d15e84'
    $testCertRequestId = 'a1b2c3d4-e5f6-7890-abcd-ef1234567890'
    $newCertId = '99999999-2222-3333-4444-555555555555'

    $mockCert = [pscustomobject]@{
        certificateId                  = $testCertId
        certificateName                = 'test.example.com'
        fingerprint                    = 'AB:CD:EF:12:34:56:78:90'
        versionType                    = 'CURRENT'
        subjectCN                      = @('test.example.com')
        subjectO                       = 'TestOrg'
        subjectOU                      = @('TestOU')
        subjectL                       = 'TestCity'
        subjectST                      = 'TestState'
        subjectC                       = 'US'
        subjectAlternativeNamesByType  = @{
            dNSName                    = @('test.example.com', 'www.test.example.com')
            iPAddress                  = @()
            rfc822Name                 = @()
            uniformResourceIdentifier  = @()
        }
        certificateRequestId           = $testCertRequestId
        application                    = @(
            [pscustomobject]@{
                applicationId = $testAppId
                name          = 'TestApp'
            }
        )
    }

    $mockCertOldVersion = [pscustomobject]@{
        certificateId = $testCertId
        versionType   = 'OLD'
    }

    $mockCertMultipleCN = [pscustomobject]@{
        certificateId        = $testCertId
        versionType          = 'CURRENT'
        subjectCN            = @('cn1.example.com', 'cn2.example.com')
        certificateRequestId = $testCertRequestId
        application          = @([pscustomobject]@{ applicationId = $testAppId; name = 'TestApp' })
    }

    $mockApp = [pscustomobject]@{
        applicationId   = $testAppId
        name            = 'TestApp'
        issuingTemplate = @(
            [pscustomobject]@{
                name              = 'MSCA - 1 year'
                issuingTemplateId = $testTemplateId
            }
        )
    }

    $mockCertRequest = [pscustomobject]@{
        id                           = $testCertRequestId
        applicationId                = $testAppId
        certificateIssuingTemplateId = $testTemplateId
        status                       = 'ISSUED'
    }

    $mockRenewResponse = [pscustomobject]@{
        certificateRequests = @([pscustomobject]@{
                id             = $testCertRequestId
                status         = 'ISSUED'
                certificateIds = @($newCertId)
            })
    }

    $mockRetireResponse = [pscustomobject]@{
        certificates = @([pscustomobject]@{ id = $testCertId })
    }

    $mockRecoverResponse = [pscustomobject]@{
        certificates = @([pscustomobject]@{ id = $testCertId })
    }
}

Describe 'Invoke-TrustCertificateAction' -Tags 'Unit' {

    BeforeEach {
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith {} -ModuleName $ModuleName
        Mock -CommandName 'Get-TrustCertificate' -MockWith { $mockCert } -ModuleName $ModuleName
        Mock -CommandName 'Get-TrustData' -MockWith { $testAppId } -ModuleName $ModuleName
        Mock -CommandName 'Get-TrustData' -ParameterFilter { $Type -eq 'Application' -and $Object } -MockWith { $mockApp } -ModuleName $ModuleName
        Mock -CommandName 'Get-TrustData' -ParameterFilter { $Type -eq 'Certificate' } -MockWith { $testCertId } -ModuleName $ModuleName
        Mock -CommandName 'Get-TrustData' -ParameterFilter { $Type -eq 'RequestPolicy' } -MockWith { $testTemplateId } -ModuleName $ModuleName
        Mock -CommandName 'Get-TrustData' -ParameterFilter { $Type -eq 'CloudKeystore' } -MockWith { 'ks-id-123' } -ModuleName $ModuleName
        Mock -CommandName 'Select-TrustBatch' -MockWith { , $InputObject } -ModuleName $ModuleName
        Mock -CommandName 'Invoke-TrustGraphQL' -MockWith {} -ModuleName $ModuleName
    }

    Context 'Retire' {

        BeforeEach {
            Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { $mockRetireResponse } -ModuleName $ModuleName
        }

        It 'Should call the retirement API' {
            Invoke-TrustCertificateAction -ID $testCertId -Retire -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $UriLeaf -eq 'certificates/retirement' -and $Method -eq 'Post'
            }
        }

        It 'Should return success status' {
            $result = Invoke-TrustCertificateAction -ID $testCertId -Retire -Confirm:$false
            $result.CertificateID | Should -Be $testCertId
            $result.Success | Should -BeTrue
        }

        It 'Should support pipeline input' {
            $result = [guid]$testCertId | Invoke-TrustCertificateAction -Retire -Confirm:$false
            $result | Should -Not -BeNullOrEmpty
        }

        It 'Should batch multiple certificates' {
            $ids = @([guid]$testCertId, [guid]$testCertId2)
            $ids | Invoke-TrustCertificateAction -Retire -BatchSize 1 -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName
        }
    }

    Context 'Recover' {

        BeforeEach {
            Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { $mockRecoverResponse } -ModuleName $ModuleName
        }

        It 'Should call the recovery API' {
            Invoke-TrustCertificateAction -ID $testCertId -Recover -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $UriLeaf -eq 'certificates/recovery'
            }
        }
    }

    Context 'Renew' {

        BeforeEach {
            Mock -CommandName 'Invoke-TrustRestMethod' -ParameterFilter { $UriLeaf -eq 'certificaterequests' } -MockWith { $mockRenewResponse } -ModuleName $ModuleName
            Mock -CommandName 'Invoke-TrustRestMethod' -ParameterFilter { $UriLeaf -like 'certificaterequests/*' } -MockWith { $mockCertRequest } -ModuleName $ModuleName
        }

        It 'Should call the certificate request API' {
            Invoke-TrustCertificateAction -ID $testCertId -Renew -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $UriLeaf -eq 'certificaterequests' -and $Method -eq 'Post'
            }
        }

        It 'Should return renewal details on success' {
            $result = Invoke-TrustCertificateAction -ID $testCertId -Renew -Confirm:$false
            $result.oldCertificateId | Should -Be $testCertId
            $result.success | Should -BeTrue
            $result.certificateID | Should -Be $newCertId
        }

        It 'Should include CSR attributes in request body' {
            Invoke-TrustCertificateAction -ID $testCertId -Renew -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.csrAttributes.commonName -eq 'test.example.com' -and
                $Body.csrAttributes.organization -eq 'TestOrg' -and
                $Body.isVaaSGenerated -eq $true
            }
        }

        It 'Should send tags when Tag is provided' {
            Invoke-TrustCertificateAction -ID $testCertId -Renew -Tag 'tag1', 'tag2:value' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $UriLeaf -eq 'certificaterequests' -and $Body.tags.Count -eq 2 -and $Body.tags[1] -eq 'tag2:value'
            }
        }

        It 'Should not send tags when Tag is not provided and the original request has none' {
            Invoke-TrustCertificateAction -ID $testCertId -Renew -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $UriLeaf -eq 'certificaterequests' -and -not $Body.ContainsKey('tags')
            }
        }

        It 'Should keep the tags of the original request when Tag is not provided' {
            Mock -CommandName 'Invoke-TrustRestMethod' -ParameterFilter { $UriLeaf -like 'certificaterequests/*' } -MockWith {
                $mockCertRequest | Select-Object *, @{ n = 'tags'; e = { @('keep1', 'keep2:value') } }
            } -ModuleName $ModuleName
            Invoke-TrustCertificateAction -ID $testCertId -Renew -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $UriLeaf -eq 'certificaterequests' -and $Body.tags.Count -eq 2 -and $Body.tags[0] -eq 'keep1' -and $Body.tags[1] -eq 'keep2:value'
            }
        }

        It 'Should replace the tags of the original request when Tag is provided' {
            Mock -CommandName 'Invoke-TrustRestMethod' -ParameterFilter { $UriLeaf -like 'certificaterequests/*' } -MockWith {
                $mockCertRequest | Select-Object *, @{ n = 'tags'; e = { @('keep1') } }
            } -ModuleName $ModuleName
            Invoke-TrustCertificateAction -ID $testCertId -Renew -Tag 'new1' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $UriLeaf -eq 'certificaterequests' -and $Body.tags.Count -eq 1 -and $Body.tags[0] -eq 'new1'
            }
        }

        It 'Should renew without tags when AdditionalParameters sets empty tags' {
            Mock -CommandName 'Invoke-TrustRestMethod' -ParameterFilter { $UriLeaf -like 'certificaterequests/*' } -MockWith {
                $mockCertRequest | Select-Object *, @{ n = 'tags'; e = { @('keep1') } }
            } -ModuleName $ModuleName
            Invoke-TrustCertificateAction -ID $testCertId -Renew -AdditionalParameters @{ tags = @() } -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $UriLeaf -eq 'certificaterequests' -and @($Body.tags).Count -eq 0
            }
        }

        It 'Should fail for non-CURRENT certificates' {
            Mock -CommandName 'Get-TrustCertificate' -MockWith { $mockCertOldVersion } -ModuleName $ModuleName
            $result = Invoke-TrustCertificateAction -ID $testCertId -Renew -Confirm:$false
            $result.success | Should -BeFalse
            $result.error | Should -BeLike '*CURRENT*'
        }

        It 'Should fail with multiple CNs without Force' {
            Mock -CommandName 'Get-TrustCertificate' -MockWith { $mockCertMultipleCN } -ModuleName $ModuleName
            $result = Invoke-TrustCertificateAction -ID $testCertId -Renew -Confirm:$false
            $result.success | Should -BeFalse
            $result.error | Should -BeLike '*more than 1*'
        }

        It 'Should succeed with multiple CNs when Force is used' {
            Mock -CommandName 'Get-TrustCertificate' -MockWith { $mockCertMultipleCN } -ModuleName $ModuleName
            $result = Invoke-TrustCertificateAction -ID $testCertId -Renew -Force -Confirm:$false
            $result.success | Should -BeTrue
        }

        It 'Should use provided Application parameter' {
            Invoke-TrustCertificateAction -ID $testCertId -Renew -Application $testAppId -Confirm:$false
            Should -Invoke -CommandName 'Get-TrustData' -ModuleName $ModuleName -ParameterFilter {
                $Type -eq 'Application' -and $Object -eq $true
            }
        }

        It 'Should use provided RequestPolicy parameter' {
            Invoke-TrustCertificateAction -ID $testCertId -Renew -RequestPolicy $testTemplateId -Confirm:$false
            Should -Invoke -CommandName 'Get-TrustData' -ModuleName $ModuleName -ParameterFilter {
                $Type -eq 'RequestPolicy'
            }
        }

        It 'Should merge AdditionalParameters into renewal body' {
            Invoke-TrustCertificateAction -ID $testCertId -Renew -AdditionalParameters @{ validityPeriod = 'P365D' } -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.validityPeriod -eq 'P365D'
            }
        }

        It 'Should send keyAlgorithm when Algorithm is provided' {
            Invoke-TrustCertificateAction -ID $testCertId -Renew -Algorithm 'ML-DSA87' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $UriLeaf -eq 'certificaterequests' -and
                $Body.csrAttributes.keyAlgorithm.keyType -eq 'ML_DSA' -and
                $Body.csrAttributes.keyAlgorithm.keyStrength -eq 87 -and
                $Body.csrAttributes.commonName -eq 'test.example.com'
            }
        }

        It 'Should send keyTypeParameters for <Algorithm>' -TestCases @(
            @{ Algorithm = 'ECDSA P-384'; KeyType = 'EC'; Property = 'keyCurve'; Value = 'P384' }
            @{ Algorithm = 'RSA 3072'; KeyType = 'RSA'; Property = 'keyLength'; Value = 3072 }
        ) {
            Invoke-TrustCertificateAction -ID $testCertId -Renew -Algorithm $Algorithm -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $UriLeaf -eq 'certificaterequests' -and
                $Body.csrAttributes.keyTypeParameters.keyType -eq $KeyType -and
                $Body.csrAttributes.keyTypeParameters.$Property -eq $Value -and
                -not $Body.csrAttributes.ContainsKey('keyAlgorithm')
            }
        }

        It 'Should not send keyAlgorithm without Algorithm' {
            Invoke-TrustCertificateAction -ID $testCertId -Renew -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 0 -ModuleName $ModuleName -ParameterFilter {
                $UriLeaf -eq 'certificaterequests' -and $Body.csrAttributes.ContainsKey('keyAlgorithm')
            }
        }

        It 'Should not renew with -WhatIf when Algorithm is provided' {
            $result = Invoke-TrustCertificateAction -ID $testCertId -Renew -Algorithm 'ML-DSA65' -WhatIf
            $result | Should -BeNullOrEmpty
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 0 -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'certificaterequests' }
        }
    }

    Context 'Revoke' {

        It 'Should call GraphQL revoke mutation' {
            Invoke-TrustCertificateAction -ID $testCertId -Revoke -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustGraphQL' -Times 1 -ModuleName $ModuleName
        }

        It 'Should use default reason UNSPECIFIED' {
            Invoke-TrustCertificateAction -ID $testCertId -Revoke -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustGraphQL' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Variables.revocationReason -eq 'UNSPECIFIED'
            }
        }

        It 'Should accept a custom reason' {
            Invoke-TrustCertificateAction -ID $testCertId -Revoke -Reason KEY_COMPROMISE -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustGraphQL' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Variables.revocationReason -eq 'KEY_COMPROMISE'
            }
        }

        It 'Should accept a custom comment' {
            Invoke-TrustCertificateAction -ID $testCertId -Revoke -Comment 'test revoke' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustGraphQL' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Variables.revocationComment -eq 'test revoke'
            }
        }

        It 'Should return success on revoke' {
            $result = Invoke-TrustCertificateAction -ID $testCertId -Revoke -Confirm:$false
            $result.success | Should -BeTrue
            $result.CertificateId | Should -Be $testCertId
        }

        It 'Should return error on failure' {
            Mock -CommandName 'Invoke-TrustGraphQL' -MockWith { throw 'Revoke failed' } -ModuleName $ModuleName
            $result = Invoke-TrustCertificateAction -ID $testCertId -Revoke -Confirm:$false
            $result.success | Should -BeFalse
            $result.error | Should -Not -BeNullOrEmpty
        }
    }

    Context 'Validate' {

        It 'Should call the validation API' {
            Invoke-TrustCertificateAction -ID $testCertId -Validate -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $UriLeaf -eq 'certificates/validation'
            }
        }
    }

    Context 'Delete' {

        BeforeEach {
            Mock -CommandName 'Invoke-TrustCertificateAction' -MockWith {} -ModuleName $ModuleName
        }

        It 'Should call the deletion API' {
            Invoke-TrustCertificateAction -ID $testCertId -Delete -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -ParameterFilter {
                $UriLeaf -eq 'certificates/deletion'
            }
        }
    }

    Context 'Provision' {

        BeforeEach {
            Mock -CommandName 'Find-TrustMachineIdentity' -MockWith {
                [pscustomobject]@{ machineIdentityId = 'mi-123' }
            } -ModuleName $ModuleName
            Mock -CommandName 'Invoke-TrustWorkflow' -MockWith {} -ModuleName $ModuleName
        }

        It 'Should find machine identities and invoke workflow' {
            Invoke-TrustCertificateAction -ID $testCertId -Provision -Confirm:$false
            Should -Invoke -CommandName 'Find-TrustMachineIdentity' -Times 1 -ModuleName $ModuleName
            Should -Invoke -CommandName 'Invoke-TrustWorkflow' -Times 1 -ModuleName $ModuleName
        }

        It 'Should throw when no machine identities found' {
            Mock -CommandName 'Find-TrustMachineIdentity' -MockWith {} -ModuleName $ModuleName
            { Invoke-TrustCertificateAction -ID $testCertId -Provision -Confirm:$false } | Should -Throw '*No machine identities*'
        }
    }

    Context 'Provision to CloudKeystore' {

        It 'Should call GraphQL provision mutation' {
            Invoke-TrustCertificateAction -ID $testCertId -Provision -CloudKeystore 'my-keystore' -Confirm:$false
            Should -Invoke -CommandName 'Invoke-TrustGraphQL' -Times 1 -ModuleName $ModuleName
        }

        It 'Should return success' {
            $result = Invoke-TrustCertificateAction -ID $testCertId -Provision -CloudKeystore 'my-keystore' -Confirm:$false
            $result.success | Should -BeTrue
            $result.certificateId | Should -Be $testCertId
        }
    }
}

Describe 'Invoke-TrustCertificateAction -Renew on NGTS' -Tags 'Unit' {

    BeforeEach {
        $ngtsClient = & (Get-Module $ModuleName) ([scriptblock]::Create('[TrustClient]::new()'))
        $ngtsClient.Platform = 'NGTS'

        # NGTS has no applications, on the certificate or the request
        $ngtsCert = $mockCert.PSObject.Copy()
        $ngtsCert.application = $null
        $ngtsRequest = [pscustomobject]@{ id = $testCertRequestId; certificateIssuingTemplateId = $testTemplateId; status = 'ISSUED' }

        Mock -CommandName 'Get-TrustCertificate' -MockWith { $ngtsCert } -ModuleName $ModuleName
        Mock -CommandName 'Get-TrustData' -MockWith { $testTemplateId } -ModuleName $ModuleName -ParameterFilter { $Type -eq 'RequestPolicy' }
        Mock -CommandName 'Get-TrustData' -MockWith { throw 'applications should not be looked up on NGTS' } -ModuleName $ModuleName -ParameterFilter { $Type -eq 'Application' }
        Mock -CommandName 'Invoke-TrustRestMethod' -ParameterFilter { $UriLeaf -eq 'certificaterequests' } -MockWith { $mockRenewResponse } -ModuleName $ModuleName
        Mock -CommandName 'Invoke-TrustRestMethod' -ParameterFilter { $UriLeaf -like 'certificaterequests/*' } -MockWith { $ngtsRequest } -ModuleName $ModuleName
    }

    It 'Should renew with the template from the original request and no application' {
        $result = Invoke-TrustCertificateAction -ID $testCertId -Renew -Algorithm 'ECDSA P-384' -TrustClient $ngtsClient -Confirm:$false

        $result.success | Should -BeTrue
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -Exactly -ModuleName $ModuleName -ParameterFilter {
            $UriLeaf -eq 'certificaterequests' -and
            $Body.certificateIssuingTemplateId -eq $testTemplateId -and
            -not $Body.ContainsKey('applicationId') -and
            $Body.csrAttributes.keyTypeParameters.keyCurve -eq 'P384'
        }
    }

    It 'Should use -RequestPolicy when provided' {
        $otherTemplateId = '3e4a0355-70bf-4ffc-919f-fcfcd4d15e85'
        Mock -CommandName 'Get-TrustData' -MockWith { $otherTemplateId } -ModuleName $ModuleName -ParameterFilter { $Type -eq 'RequestPolicy' }

        $null = Invoke-TrustCertificateAction -ID $testCertId -Renew -RequestPolicy 'ngca' -TrustClient $ngtsClient -Confirm:$false

        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -Exactly -ModuleName $ModuleName -ParameterFilter {
            $UriLeaf -eq 'certificaterequests' -and $Body.certificateIssuingTemplateId -eq $otherTemplateId
        }
    }

    It 'Should ask for -RequestPolicy when there is no original request' {
        $ngtsCert.certificateRequestId = $null

        $result = Invoke-TrustCertificateAction -ID $testCertId -Renew -TrustClient $ngtsClient -Confirm:$false

        $result.success | Should -BeFalse
        $result.error | Should -BeLike '*add ''-RequestPolicy*'
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 0 -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'certificaterequests' }
    }
}

Describe 'Invoke-TrustCertificateAction -Renew -Wait' -Tags 'Unit' {

    BeforeEach {
        $pending = [pscustomobject]@{ certificateRequests = @([pscustomobject]@{ id = $testCertRequestId; status = 'REQUESTED'; certificateIds = @() }) }

        Mock -CommandName 'Start-Sleep' -ModuleName $ModuleName
        Mock -CommandName 'Get-TrustCertificate' -MockWith { $mockCert } -ModuleName $ModuleName
        Mock -CommandName 'Get-TrustData' -MockWith { $testAppId } -ModuleName $ModuleName
        Mock -CommandName 'Get-TrustData' -ParameterFilter { $Type -eq 'Application' -and $Object } -MockWith { $mockApp } -ModuleName $ModuleName
        Mock -CommandName 'Invoke-TrustRestMethod' -ParameterFilter { $UriLeaf -like 'certificaterequests/*' } -MockWith { $mockCertRequest } -ModuleName $ModuleName
        Mock -CommandName 'Invoke-TrustRestMethod' -ParameterFilter { $UriLeaf -eq 'certificaterequests' } -MockWith { $pending } -ModuleName $ModuleName
    }

    It 'Should succeed with the new certificate when the renewal is issued' {
        Mock -CommandName 'Get-TrustCertificateRequest' -MockWith { [pscustomobject]@{ id = $testCertRequestId; status = 'ISSUED'; certificateIds = @($newCertId) } } -ModuleName $ModuleName

        $result = Invoke-TrustCertificateAction -ID $testCertId -Renew -Wait -Confirm:$false

        $result.success | Should -BeTrue
        $result.certificateID | Should -Be $newCertId
    }

    It "Should fail with the reason when the renewal doesn't issue" {
        Mock -CommandName 'Get-TrustCertificateRequest' -MockWith { [pscustomobject]@{ id = $testCertRequestId; status = 'FAILED'; certificateIds = @(); errorInformation = @{ message = 'Microsoft ADCS denied the certificate request' } } } -ModuleName $ModuleName

        $result = Invoke-TrustCertificateAction -ID $testCertId -Renew -Wait -Confirm:$false

        $result.success | Should -BeFalse
        $result.error | Should -Be 'Renewal FAILED: Microsoft ADCS denied the certificate request'
        $result.renew.status | Should -Be 'FAILED'
    }

    It 'Should report the status when there is no error message' {
        Mock -CommandName 'Get-TrustCertificateRequest' -MockWith { [pscustomobject]@{ id = $testCertRequestId; status = 'REJECTED_APPROVAL'; certificateIds = @() } } -ModuleName $ModuleName

        $result = Invoke-TrustCertificateAction -ID $testCertId -Renew -Wait -Confirm:$false

        $result.success | Should -BeFalse
        $result.error | Should -Be 'Renewal REJECTED_APPROVAL'
    }

    It 'Should keep the result when the first response is already final' {
        Mock -CommandName 'Invoke-TrustRestMethod' -ParameterFilter { $UriLeaf -eq 'certificaterequests' } -MockWith { $mockRenewResponse } -ModuleName $ModuleName
        Mock -CommandName 'Get-TrustCertificateRequest' -ModuleName $ModuleName

        $result = Invoke-TrustCertificateAction -ID $testCertId -Renew -Wait -Confirm:$false

        $result.success | Should -BeTrue
        $result.certificateID | Should -Be $newCertId
        Should -Invoke -CommandName 'Get-TrustCertificateRequest' -ModuleName $ModuleName -Times 0
    }
}
