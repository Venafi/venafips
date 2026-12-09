BeforeAll {
    . $PSScriptRoot/ModuleCommonCm.ps1

    $script:certPath = '\VED\Policy\Pilot\app.example.com'
    $script:pqcCa = '\VED\Policy\Administration\CAs\PQC CA'
    $script:oldCa = '\VED\Policy\Administration\CAs\MSCA'

    # algorithmselector/getglobalalgorithms response, a subset of what v25.1 returns
    $script:selectors = [pscustomobject]@{
        Selectors = @(
            [pscustomobject]@{ Algorithm = 'RSA 2048'; PkixParameterSetOid = '1.3.6.1.4.1.28783.10.1.1.2048'; Description = 'RSA 2048 bits'; StrengthCategory = 112 }
            [pscustomobject]@{ Algorithm = 'ML-DSA87'; PkixParameterSetOid = '1.3.6.1.4.1.28783.10.4.87'; Description = 'ML-DSA87'; StrengthCategory = 262144 }
        )
    }

    function script:New-CaAttribute {
        param([string] $Value, [bool] $Locked = $false, [string] $PolicyPath = '')
        [pscustomobject]@{
            Path                    = $certPath
            'Certificate Authority' = $Value
            Attribute               = @([pscustomobject]@{ Name = 'Certificate Authority'; Value = $Value; Locked = $Locked; PolicyPath = $PolicyPath; Overridden = $false })
        }
    }
}

Describe 'Invoke-CmCertificateAction -Renew' -Tags 'Unit' {

    BeforeEach {
        InModuleScope $ModuleName { $script:cmAlgorithm = $null }

        $client = & (Get-Module $ModuleName) ([scriptblock]::Create('[TrustClient]::new()'))
        $client.Platform = 'CM'
        $client.PlatformData.Version = [version]'25.1.6.4111'

        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { $selectors } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'algorithmselector/getglobalalgorithms' }
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { [pscustomobject]@{ Selector = [pscustomobject]@{ Algorithm = 'RSA 2048' }; Success = $true } } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'algorithmselector/get' }
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { [pscustomobject]@{ Success = $true } } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'algorithmselector/commit' }
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { [pscustomobject]@{ Success = $true } } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'Certificates/Renew' }
        Mock -CommandName 'Test-CmObject' -MockWith { $true } -ModuleName $ModuleName
        Mock -CommandName 'Get-CmAttribute' -MockWith { New-CaAttribute -Value $oldCa } -ModuleName $ModuleName
        Mock -CommandName 'Set-CmAttribute' -ModuleName $ModuleName
    }

    It 'Should set the algorithm and CA, then renew' {
        $result = Invoke-CmCertificateAction -Path $certPath -Renew -Algorithm ML-DSA87 -CertificateAuthorityPath $pqcCa -TrustClient $client -Confirm:$false

        $result.Success | Should -BeTrue
        $result.Error | Should -BeNullOrEmpty
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 1 -Exactly -ParameterFilter { $UriLeaf -eq 'algorithmselector/commit' -and $Body.ObjectDN -eq $certPath -and $Body.PKIXParameterSet -eq '1.3.6.1.4.1.28783.10.4.87' }
        Should -Invoke -CommandName 'Set-CmAttribute' -ModuleName $ModuleName -Times 1 -Exactly -ParameterFilter { $Path -eq $certPath -and $Attribute.'Certificate Authority' -eq $pqcCa }
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 1 -Exactly -ParameterFilter { $UriLeaf -eq 'Certificates/Renew' -and $Body.CertificateDN -eq $certPath }
    }

    It 'Should return the previous algorithm and CA' {
        $result = Invoke-CmCertificateAction -Path $certPath -Renew -Algorithm ML-DSA87 -CertificateAuthorityPath $pqcCa -TrustClient $client -Confirm:$false

        $result.PreviousAlgorithm | Should -Be 'RSA 2048'
        $result.PreviousCertificateAuthorityPath | Should -Be $oldCa
    }

    It 'Should change only the algorithm without -CertificateAuthorityPath' {
        $null = Invoke-CmCertificateAction -Path $certPath -Renew -Algorithm ML-DSA87 -TrustClient $client -Confirm:$false

        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 1 -Exactly -ParameterFilter { $UriLeaf -eq 'algorithmselector/commit' }
        Should -Invoke -CommandName 'Set-CmAttribute' -ModuleName $ModuleName -Times 0
    }

    It 'Should change only the CA without -Algorithm' {
        $null = Invoke-CmCertificateAction -Path $certPath -Renew -CertificateAuthorityPath $pqcCa -TrustClient $client -Confirm:$false

        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 0 -ParameterFilter { $UriLeaf -eq 'algorithmselector/commit' }
        Should -Invoke -CommandName 'Set-CmAttribute' -ModuleName $ModuleName -Times 1 -Exactly
    }

    It 'Should not set the CA when the certificate already uses it' {
        Mock -CommandName 'Get-CmAttribute' -MockWith { New-CaAttribute -Value $pqcCa } -ModuleName $ModuleName

        $result = Invoke-CmCertificateAction -Path $certPath -Renew -CertificateAuthorityPath $pqcCa -TrustClient $client -Confirm:$false

        $result.Success | Should -BeTrue
        Should -Invoke -CommandName 'Set-CmAttribute' -ModuleName $ModuleName -Times 0
    }

    It 'Should change nothing when policy locks the CA to another template' {
        Mock -CommandName 'Get-CmAttribute' -MockWith { New-CaAttribute -Value $oldCa -Locked $true -PolicyPath '\VED\Policy\Pilot' } -ModuleName $ModuleName

        $result = Invoke-CmCertificateAction -Path $certPath -Renew -Algorithm ML-DSA87 -CertificateAuthorityPath $pqcCa -TrustClient $client -Confirm:$false

        $result.Success | Should -BeFalse
        $result.Error | Should -BeLike "*locked by policy at \VED\Policy\Pilot to $oldCa*"
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 0 -ParameterFilter { $UriLeaf -in 'algorithmselector/commit', 'Certificates/Renew' }
        Should -Invoke -CommandName 'Set-CmAttribute' -ModuleName $ModuleName -Times 0
    }

    It "Should return the server's reason and not renew when the algorithm is refused" {
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { [pscustomobject]@{ Error = 'ML-DSA87 is restricted by policy' } } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'algorithmselector/commit' }

        $result = Invoke-CmCertificateAction -Path $certPath -Renew -Algorithm ML-DSA87 -CertificateAuthorityPath $pqcCa -TrustClient $client -Confirm:$false

        $result.Success | Should -BeFalse
        $result.Error | Should -Be 'ML-DSA87 is restricted by policy'
        Should -Invoke -CommandName 'Set-CmAttribute' -ModuleName $ModuleName -Times 0
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 0 -ParameterFilter { $UriLeaf -eq 'Certificates/Renew' }
    }

    It 'Should make no changes with -WhatIf' {
        $result = Invoke-CmCertificateAction -Path $certPath -Renew -Algorithm ML-DSA87 -CertificateAuthorityPath $pqcCa -TrustClient $client -WhatIf

        $result | Should -BeNullOrEmpty
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 0 -ParameterFilter { $UriLeaf -in 'algorithmselector/commit', 'Certificates/Renew' }
        Should -Invoke -CommandName 'Set-CmAttribute' -ModuleName $ModuleName -Times 0
    }

    It 'Should fail before any changes when the CA template does not exist' {
        Mock -CommandName 'Test-CmObject' -MockWith { $false } -ModuleName $ModuleName

        { Invoke-CmCertificateAction -Path $certPath -Renew -CertificateAuthorityPath $pqcCa -TrustClient $client -Confirm:$false } | Should -Throw -ExpectedMessage "*CA template '$pqcCa' doesn't exist*"
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 0 -ParameterFilter { $UriLeaf -eq 'Certificates/Renew' }
    }

    It 'Should require v25.1 for -Algorithm' {
        $client.PlatformData.Version = [version]'24.3.1.1989'

        { Invoke-CmCertificateAction -Path $certPath -Renew -Algorithm ML-DSA87 -TrustClient $client -Confirm:$false } | Should -Throw -ExpectedMessage '*requires v25.1 or later*'
    }

    It 'Should renew as before without -Algorithm or -CertificateAuthorityPath' {
        $result = Invoke-CmCertificateAction -Path $certPath -Renew -TrustClient $client

        $result.Success | Should -BeTrue
        $result.PSObject.Properties.Name | Should -Not -Contain 'PreviousAlgorithm'
        Should -Invoke -CommandName 'Get-CmAttribute' -ModuleName $ModuleName -Times 0
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 1 -Exactly -ParameterFilter { $UriLeaf -eq 'Certificates/Renew' }
    }
}

Describe 'Invoke-CmCertificateAction -Renew -Wait' -Tags 'Unit' {

    BeforeEach {
        $client = & (Get-Module $ModuleName) ([scriptblock]::Create('[TrustClient]::new()'))
        $client.Platform = 'CM'
        $client.PlatformData.Version = [version]'25.1.6.4111'

        $script:certCalls = 0
        Mock -CommandName 'Start-Sleep' -ModuleName $ModuleName
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { [pscustomobject]@{ Result = 1; Guid = '{11111111-1111-1111-1111-111111111111}'; ClassName = 'X509 Server Certificate' } } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'config/DnToGuid' }
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { [pscustomobject]@{ Success = $true } } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'Certificates/Renew' }
    }

    It 'Should succeed once the renewed certificate is in place' {
        # before renewal, still processing, then renewed
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith {
            $script:certCalls++
            switch ($script:certCalls) {
                1 { [pscustomobject]@{ CertificateDetails = @{ Thumbprint = 'OLD' }; ProcessingDetails = @{} } }
                2 { [pscustomobject]@{ CertificateDetails = @{ Thumbprint = 'OLD' }; ProcessingDetails = @{ Stage = 400; Status = 'Requesting' } } }
                default { [pscustomobject]@{ CertificateDetails = @{ Thumbprint = 'NEW' }; ProcessingDetails = @{} } }
            }
        } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -like 'certificates/%7B*' }

        $result = Invoke-CmCertificateAction -Path $certPath -Renew -Wait -TrustClient $client

        $result.Success | Should -BeTrue
        $result.Error | Should -BeNullOrEmpty
        $script:certCalls | Should -Be 3
    }

    It "Should return the CA's error when the renewal fails" {
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith {
            $script:certCalls++
            if ( $script:certCalls -eq 1 ) {
                [pscustomobject]@{ CertificateDetails = @{ Thumbprint = 'OLD' }; ProcessingDetails = @{} }
            }
            else {
                [pscustomobject]@{ CertificateDetails = @{ Thumbprint = 'OLD' }; ProcessingDetails = @{ InError = $true; Stage = 500; Status = 'Certificate Authority returned: ERROR_NOT_SUPPORTED' } }
            }
        } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -like 'certificates/%7B*' }

        $result = Invoke-CmCertificateAction -Path $certPath -Renew -Wait -TrustClient $client

        $result.Success | Should -BeFalse
        $result.Error | Should -Be 'Certificate Authority returned: ERROR_NOT_SUPPORTED'
    }

    It 'Should return the error and not renew when the certificate does not exist' {
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { [pscustomobject]@{ Result = 400; Error = 'Failed to load entry' } } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'config/DnToGuid' }

        $result = Invoke-CmCertificateAction -Path $certPath -Renew -Wait -TrustClient $client

        $result.Success | Should -BeFalse
        $result.Error | Should -Be 'Failed to load entry'
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 0 -ParameterFilter { $UriLeaf -eq 'Certificates/Renew' }
    }

    It 'Should report the stage and status when the renewal does not finish in time' {
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith {
            [pscustomobject]@{ CertificateDetails = @{ Thumbprint = 'OLD' }; ProcessingDetails = @{ Stage = 100; Status = 'Pending workflow approval' } }
        } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -like 'certificates/%7B*' }

        $result = Invoke-CmCertificateAction -Path $certPath -Renew -Wait -TimeoutSec 1 -TrustClient $client

        $result.Success | Should -BeFalse
        $result.Error | Should -BeLike '*did not finish within 1 seconds*Stage: 100*Pending workflow approval*'
    }
}
