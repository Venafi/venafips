BeforeAll {
    . $PSScriptRoot/ModuleCommonCm.ps1

    $fakeClient = & (Get-Module $ModuleName) ([scriptblock]::Create('[TrustClient]::new()'))
    $fakeClient.Platform = 'CM'
    $fakeClient.PlatformData.CustomField = @()
}

Describe 'Get-CmAttribute' -Tags 'Unit' {

    BeforeEach {
        # 'Bad Attribute' isn't valid for the object (601), 'Other Error' fails with any other error, the rest have a value
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith {
            switch ($Body.AttributeName) {
                'Bad Attribute' { [pscustomobject]@{ Error = 'Attribute not valid'; Result = 601 } }
                'Other Error' { [pscustomobject]@{ Error = 'Something else failed'; Result = 400 } }
                default { [pscustomobject]@{ Result = 1; Values = @('value of ' + $Body.AttributeName); PolicyDN = $null; Locked = $false } }
            }
        } -ModuleName $ModuleName
    }

    Context 'Read errors' {

        It 'Should not skip the rest of the caller loop when an attribute is not valid' {
            $after = foreach ($i in 1..3) {
                Get-CmAttribute -Path '\VED\Policy\cert' -Attribute 'Bad Attribute' -TrustClient $fakeClient -ErrorAction SilentlyContinue
                "after read $i"
            }

            $after | Should -Be @('after read 1', 'after read 2', 'after read 3')
        }

        It 'Should not skip the rest of the caller loop on other read errors' {
            $after = foreach ($i in 1..2) {
                Get-CmAttribute -Path '\VED\Policy\cert' -Attribute 'Other Error' -TrustClient $fakeClient -ErrorAction SilentlyContinue
                "after read $i"
            }

            $after | Should -Be @('after read 1', 'after read 2')
        }

        It 'Should write an error for the attribute that failed' {
            $null = Get-CmAttribute -Path '\VED\Policy\cert' -Attribute 'Bad Attribute' -TrustClient $fakeClient -ErrorAction SilentlyContinue -ErrorVariable readErrors

            $readErrors | Should -HaveCount 1
            $readErrors[0].Exception.Message | Should -BeLike "'Bad Attribute' is not a valid attribute*"
        }

        It 'Should still return the other attributes when one fails' {
            $result = Get-CmAttribute -Path '\VED\Policy\cert' -Attribute 'Bad Attribute', 'Description' -TrustClient $fakeClient -ErrorAction SilentlyContinue

            $result.Description | Should -Be 'value of Description'
        }
    }
}
