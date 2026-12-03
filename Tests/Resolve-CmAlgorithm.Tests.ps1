BeforeAll {
    . $PSScriptRoot/ModuleCommonCm.ps1

    # algorithmselector/getglobalalgorithms response, a subset of what v25.1 returns
    $script:selectors = [pscustomobject]@{
        Selectors = @(
            [pscustomobject]@{ Algorithm = 'RSA 2048'; PkixParameterSetOid = '1.3.6.1.4.1.28783.10.1.1.2048'; Description = 'RSA 2048 bits'; StrengthCategory = 112 }
            [pscustomobject]@{ Algorithm = 'ECDSA P-256'; PkixParameterSetOid = '1.3.6.1.4.1.28783.10.2.1.256'; Description = 'NIST P-256'; StrengthCategory = 128 }
            [pscustomobject]@{ Algorithm = 'ML-DSA44'; PkixParameterSetOid = '1.3.6.1.4.1.28783.10.4.44'; Description = 'ML-DSA44'; StrengthCategory = 131200 }
            [pscustomobject]@{ Algorithm = 'ML-DSA65'; PkixParameterSetOid = '1.3.6.1.4.1.28783.10.4.65'; Description = 'ML-DSA65'; StrengthCategory = 196800 }
            [pscustomobject]@{ Algorithm = 'Composite ML-DSA65 / ECP256'; PkixParameterSetOid = '1.3.6.1.4.1.28783.10.7.9'; Description = 'ML-DSA65 / ECP256'; StrengthCategory = 196800 }
        )
    }
}

Describe 'Resolve-CmAlgorithm' -Tags 'Unit' {

    BeforeEach {
        InModuleScope $ModuleName { $script:cmAlgorithm = $null }
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { $selectors } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'algorithmselector/getglobalalgorithms' }
    }

    It 'Should return the id for a name' {
        InModuleScope $ModuleName { Resolve-CmAlgorithm -Algorithm 'ML-DSA65' } | Should -Be '1.3.6.1.4.1.28783.10.4.65'
    }

    It 'Should match a name regardless of case, spaces, and punctuation' -TestCases @(
        @{ Value = 'ml-dsa-65'; Expected = '1.3.6.1.4.1.28783.10.4.65' }
        @{ Value = 'MLDSA65'; Expected = '1.3.6.1.4.1.28783.10.4.65' }
        @{ Value = 'rsa2048'; Expected = '1.3.6.1.4.1.28783.10.1.1.2048' }
        @{ Value = 'composite ml-dsa-65/ecp256'; Expected = '1.3.6.1.4.1.28783.10.7.9' }
    ) {
        InModuleScope $ModuleName -Parameters @{ Value = $Value } { param($Value) Resolve-CmAlgorithm -Algorithm $Value } | Should -Be $Expected
    }

    It 'Should return an id as is without calling the server' {
        InModuleScope $ModuleName { Resolve-CmAlgorithm -Algorithm '1.3.6.1.4.1.28783.10.4.87' } | Should -Be '1.3.6.1.4.1.28783.10.4.87'
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 0
    }

    It 'Should return the name for an id with -Name' {
        InModuleScope $ModuleName { Resolve-CmAlgorithm -Algorithm '1.3.6.1.4.1.28783.10.4.44' -Name } | Should -Be 'ML-DSA44'
    }

    It 'Should resolve pipeline input' {
        InModuleScope $ModuleName { 'ML-DSA44', 'ECDSA P-256' | Resolve-CmAlgorithm } | Should -Be @('1.3.6.1.4.1.28783.10.4.44', '1.3.6.1.4.1.28783.10.2.1.256')
    }

    It 'Should suggest similar names for an unknown name' {
        { InModuleScope $ModuleName { Resolve-CmAlgorithm -Algorithm 'ML-DSA' } } | Should -Throw -ExpectedMessage "*not supported by the server*Did you mean 'ML-DSA44', 'ML-DSA65', 'Composite ML-DSA65 / ECP256'?*"
    }

    It 'Should point to tab completion when nothing is similar' {
        { InModuleScope $ModuleName { Resolve-CmAlgorithm -Algorithm 'Kyber' } } | Should -Throw -ExpectedMessage '*Use tab completion*'
    }
}

Describe 'New-CmCertificate -Algorithm' -Tags 'Unit' {

    BeforeEach {
        InModuleScope $ModuleName { $script:cmAlgorithm = $null }
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { $selectors } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'algorithmselector/getglobalalgorithms' }
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { [pscustomobject]@{ CertificateDN = '\VED\Policy\certs\pqc.example.com'; Guid = '{11111111-1111-1111-1111-111111111111}' } } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'certificates/request' }
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { $selectors } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'algorithmselector/getallowedalgorithms' }

        $client = & (Get-Module $ModuleName) ([scriptblock]::Create('[TrustClient]::new()'))
        $client.Platform = 'CM'
        $client.PlatformData.Version = [version]'25.1.6.4111'
    }

    It 'Should request the key algorithm by id' {
        New-CmCertificate -Path '\VED\Policy\certs' -Name 'pqc.example.com' -Algorithm 'ML-DSA-65' -TrustClient $client

        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 1 -ParameterFilter {
            $UriLeaf -eq 'certificates/request' -and $Body.PkixParameterSet -eq '1.3.6.1.4.1.28783.10.4.65'
        }
    }

    It 'Should not send a key algorithm when -Algorithm is not provided' {
        New-CmCertificate -Path '\VED\Policy\certs' -Name 'pqc.example.com' -TrustClient $client

        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 1 -ParameterFilter {
            $UriLeaf -eq 'certificates/request' -and -not $Body.ContainsKey('PkixParameterSet')
        }
    }

    It 'Should check the policy for the certificate class' {
        New-CmCertificate -Path '\VED\Policy\certs' -Name 'pqc.example.com' -Algorithm 'ML-DSA65' -CertificateType 'User' -TrustClient $client

        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 1 -ParameterFilter {
            $UriLeaf -eq 'algorithmselector/getallowedalgorithms' -and $Body.ObjectDN -eq '\VED\Policy\certs' -and $Body.SchemaClass -eq 'X509 User Certificate'
        }
    }

    It 'Should throw when the policy does not allow the algorithm' {
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { [pscustomobject]@{ Selectors = @($selectors.Selectors[0], $selectors.Selectors[1]); Success = $true } } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'algorithmselector/getallowedalgorithms' }

        { New-CmCertificate -Path '\VED\Policy\certs' -Name 'pqc.example.com' -Algorithm 'ML-DSA65' -TrustClient $client } |
            Should -Throw -ExpectedMessage "*'ML-DSA65' is not allowed by policy for X509 Server Certificate at \VED\Policy\certs.  Allowed algorithms are 'RSA 2048', 'ECDSA P-256'.*"
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 0 -ParameterFilter { $UriLeaf -eq 'certificates/request' }
    }

    It 'Should throw with -Csr' {
        { New-CmCertificate -Path '\VED\Policy\certs' -Name 'pqc.example.com' -Algorithm 'ML-DSA65' -Csr 'csr' -TrustClient $client } | Should -Throw -ExpectedMessage '*cannot be used with -Csr*'
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 0 -ParameterFilter { $UriLeaf -eq 'certificates/request' }
    }

    It 'Should throw before v25.1' {
        $client.PlatformData.Version = [version]'24.3.0.0'
        { New-CmCertificate -Path '\VED\Policy\certs' -Name 'pqc.example.com' -Algorithm 'ML-DSA65' -TrustClient $client } | Should -Throw -ExpectedMessage '*requires v25.1 or later*v24.3.0.0*'
    }
}

Describe 'Find-CmCertificate -Algorithm' -Tags 'Unit' {

    BeforeEach {
        InModuleScope $ModuleName { $script:cmAlgorithm = $null }
        Mock -CommandName 'ConvertTo-CmFullPath' -MockWith { '\VED\Policy' } -ModuleName $ModuleName
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { $selectors } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'algorithmselector/getglobalalgorithms' }
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith {
            $content = @{
                Certificates = @(
                    @{ DN = '\VED\Policy\a'; Guid = '{11111111-1111-1111-1111-111111111111}'; SchemaClass = 'X509 Server Certificate'; X509 = @{ CN = 'a'; KeyAlgorithm = 'RSA'; KeySize = 2048; PkixParameterSet = '1.3.6.1.4.1.28783.10.1.1.2048' } }
                    @{ DN = '\VED\Policy\b'; Guid = '{22222222-2222-2222-2222-222222222222}'; SchemaClass = 'X509 Server Certificate'; X509 = @{ CN = 'b'; KeyAlgorithm = $null; KeySize = 0; PkixParameterSet = '1.3.6.1.4.1.28783.10.4.65' } }
                )
            } | ConvertTo-Json -Depth 5
            [pscustomobject]@{
                content = $content
                Headers = if ($PSVersionTable.PSVersion.Major -lt 6) { @{ 'X-Record-Count' = '2' } } else { @{ 'X-Record-Count' = @('2') } }
            }
        } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'certificates/' }
    }

    It 'Should search by the ids of the named algorithms' {
        $null = Find-CmCertificate -Algorithm 'ML-DSA44', 'ml-dsa-65'

        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 1 -ParameterFilter {
            $UriLeaf -eq 'certificates/' -and $Body.PkixParameterSet -eq '1.3.6.1.4.1.28783.10.4.44,1.3.6.1.4.1.28783.10.4.65'
        }
    }

    It 'Should add the algorithm name to the X509 details' {
        $certs = Find-CmCertificate -OptionalField KeyAlgorithm

        $certs.X509.Algorithm | Should -Be @('RSA 2048', 'ML-DSA65')
    }
}

Describe 'Algorithm tab completion' -Tags 'Unit' {

    BeforeAll {
        function Get-Completion ($line) {
            (TabExpansion2 -inputScript $line -cursorColumn $line.Length).CompletionMatches
        }
    }

    BeforeEach {
        InModuleScope $ModuleName { $script:cmAlgorithm = $null }
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { $selectors } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'algorithmselector/getglobalalgorithms' }
        # the folder allows RSA 2048 and ML-DSA44 only
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { [pscustomobject]@{ Selectors = @($selectors.Selectors[0], $selectors.Selectors[2]); Success = $true } } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'algorithmselector/getallowedalgorithms' }
    }

    It 'Should match anywhere in the name, shortest first' {
        $matches = Get-Completion 'Find-CmCertificate -Algorithm dsa65'
        $matches.CompletionText | Should -Be @('ML-DSA65', "'Composite ML-DSA65 / ECP256'")
    }

    It 'Should keep the server order when nothing is typed' {
        (Get-Completion 'Find-CmCertificate -Algorithm ').ListItemText | Should -Be $selectors.Selectors.Algorithm
    }

    It 'Should quote only names that need it' {
        (Get-Completion 'Find-CmCertificate -Algorithm rsa').CompletionText | Should -Be "'RSA 2048'"
        (Get-Completion 'Find-CmCertificate -Algorithm ml-dsa-44').CompletionText | Should -Be 'ML-DSA44'
    }

    It 'Should show the description as the tooltip' {
        (Get-Completion 'Find-CmCertificate -Algorithm ecdsa').ToolTip | Should -Be 'NIST P-256'
    }

    It 'Should offer only what the folder allows when creating a certificate' {
        (Get-Completion 'New-CmCertificate -Path \VED\Policy\certs -Algorithm ').ListItemText | Should -Be @('RSA 2048', 'ML-DSA44')
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'algorithmselector/getallowedalgorithms' -and $Body.ObjectDN -eq '\VED\Policy\certs' }
    }

    It 'Should offer everything the server supports without -Path' {
        (Get-Completion 'New-CmCertificate -Algorithm ').ListItemText | Should -HaveCount $selectors.Selectors.Count
    }
}

Describe 'Algorithm cache' -Tags 'Unit' {

    It 'Should reload the algorithms when connected to a different server' {
        InModuleScope $ModuleName { $script:cmAlgorithm = $null }
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { $selectors } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'algorithmselector/getglobalalgorithms' }

        $null = InModuleScope $ModuleName { Get-CmData -Type Algorithm }
        $null = InModuleScope $ModuleName { Get-CmData -Type Algorithm }
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 1 -Exactly -ParameterFilter { $UriLeaf -eq 'algorithmselector/getglobalalgorithms' }

        InModuleScope $ModuleName { $script:cmAlgorithmServer = 'https://other.company.com' }
        $null = InModuleScope $ModuleName { Get-CmData -Type Algorithm }
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 2 -Exactly -ParameterFilter { $UriLeaf -eq 'algorithmselector/getglobalalgorithms' }
    }
}
