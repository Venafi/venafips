BeforeAll {
    . $PSScriptRoot/ModuleCommonTrust.ps1

    $testId = 'ca7ff555-88d2-4bfc-9efa-2630ac44c1f2'
}

Describe 'Get-TrustRequestPolicy' -Tags 'Unit' {

    BeforeEach {
        Mock -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -MockWith {
            if ( $UriLeaf -eq 'certificateissuingtemplates' ) {
                [pscustomobject]@{
                    certificateissuingtemplates = @(
                        [pscustomobject]@{ id = 'ca7ff555-88d2-4bfc-9efa-2630ac44c1f2'; name = 'Default'; certificateAuthorityAccountId = 'ca1' }
                        [pscustomobject]@{ id = 'da8ff666-99e3-5cfd-a0fb-3741bd55d2e3'; name = 'Other'; certificateAuthorityAccountId = 'ca2' }
                    )
                }
            }
            else {
                [pscustomobject]@{ id = $UriLeaf.Split('/')[-1]; name = 'Default'; certificateAuthorityAccountId = 'ca1' }
            }
        }
    }

    It 'Should get a request policy by ID' {
        $result = Get-TrustRequestPolicy -RequestPolicy $testId
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 1 -ParameterFilter {
            $UriLeaf -eq "certificateissuingtemplates/$testId"
        }
        $result.issuingTemplateId | Should -Be $testId
    }

    It 'Should get a request policy by name' {
        $result = Get-TrustRequestPolicy -RequestPolicy 'Other'
        $result.name | Should -Be 'Other'
        $result.issuingTemplateId | Should -Be 'da8ff666-99e3-5cfd-a0fb-3741bd55d2e3'
    }

    It 'Should get all request policies' {
        $result = Get-TrustRequestPolicy -All
        $result.Count | Should -Be 2
    }

    It 'Should get request policies for one CA' {
        Mock -CommandName 'Get-TrustData' -ModuleName $ModuleName -ParameterFilter { $Type -eq 'CertificateAuthority' } -MockWith { 'ca2' }
        $result = Get-TrustRequestPolicy -All -CertificateAuthority 'MyCA'
        $result.name | Should -Be 'Other'
    }
}

Describe 'Request policy backward compatibility' -Tags 'Unit' {

    BeforeEach {
        Mock -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -MockWith {
            [pscustomobject]@{ id = $UriLeaf.Split('/')[-1]; name = 'Default' }
        }
    }

    It 'Should keep <Alias> as an alias of <Command>' -ForEach @(
        @{ Alias = 'Get-TrustIssuingTemplate'; Command = 'Get-TrustRequestPolicy' }
        @{ Alias = 'Get-VcIssuingTemplate'; Command = 'Get-TrustRequestPolicy' }
        @{ Alias = 'Set-TrustIssuingTemplate'; Command = 'Set-TrustRequestPolicy' }
        @{ Alias = 'Set-VcIssuingTemplate'; Command = 'Set-TrustRequestPolicy' }
        @{ Alias = 'Remove-TrustIssuingTemplate'; Command = 'Remove-TrustRequestPolicy' }
        @{ Alias = 'Remove-VcIssuingTemplate'; Command = 'Remove-TrustRequestPolicy' }
    ) {
        $cmd = Get-Command -Name $Alias -Module $ModuleName
        $cmd.CommandType | Should -Be 'Alias'
        $cmd.ResolvedCommandName | Should -Be $Command
    }

    It 'Should keep -IssuingTemplate as an alias of -RequestPolicy on <_>' -ForEach @(
        'Get-TrustRequestPolicy', 'Set-TrustRequestPolicy', 'New-TrustCertificate', 'Invoke-TrustCertificateAction',
        'Find-TrustCertificateRequest', 'New-CmsApplication', 'Set-CmsApplication'
    ) {
        (Get-Command -Name $_ -Module $ModuleName).Parameters['RequestPolicy'].Aliases | Should -Contain 'IssuingTemplate'
    }

    It 'Should call the old function name with the old parameter name' {
        $result = Get-TrustIssuingTemplate -IssuingTemplate $testId
        $result.issuingTemplateId | Should -Be $testId
    }

    It 'Should bind issuingTemplateId from the pipeline' {
        $result = [pscustomobject]@{ issuingTemplateId = $testId } | Get-TrustRequestPolicy
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 1 -ParameterFilter {
            $UriLeaf -eq "certificateissuingtemplates/$testId"
        }
        $result.issuingTemplateId | Should -Be $testId
    }
}
