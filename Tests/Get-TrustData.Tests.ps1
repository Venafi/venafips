BeforeAll {
    . $PSScriptRoot/ModuleCommonTrust.ps1

    $policyId = '8f88eb3f-f30f-11f1-a0fa-f9452ddba08e'
    $mockPolicies = @(
        [pscustomobject]@{ name = 'ngca-pq'; issuingTemplateId = $policyId }
        [pscustomobject]@{ name = 'Default'; issuingTemplateId = '2e4a0355-70bf-4ffc-919f-fcfcd4d15e84' }
    )
}

Describe 'Get-TrustData -Type RequestPolicy' -Tags 'Unit' {

    BeforeEach {
        InModuleScope $ModuleName { $script:vcRequestPolicy = $null }
        Mock -CommandName 'Get-TrustRequestPolicy' -MockWith { $mockPolicies } -ModuleName $ModuleName
    }

    It 'Should return the id for a name' {
        InModuleScope $ModuleName { Get-TrustData -Type RequestPolicy -InputObject 'ngca-pq' } | Should -Be $policyId
    }

    It 'Should return the id for an id' {
        InModuleScope $ModuleName -Parameters @{ Id = $policyId } { param($Id) Get-TrustData -Type RequestPolicy -InputObject $Id } | Should -Be $policyId
    }

    It 'Should return the object with -Object' {
        (InModuleScope $ModuleName { Get-TrustData -Type RequestPolicy -InputObject 'ngca-pq' -Object }).issuingTemplateId | Should -Be $policyId
    }
}
