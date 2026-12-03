BeforeAll {
    . $PSScriptRoot/ModuleCommon.ps1

    function New-TestErrorRecord {
        param ([string] $Message, [string] $Details)
        $er = [System.Management.Automation.ErrorRecord]::new([System.Exception]::new($Message), 'Test', 'InvalidOperation', $null)
        if ( $Details ) { $er.ErrorDetails = [System.Management.Automation.ErrorDetails]::new($Details) }
        $er
    }
}

Describe 'Get-TrustApiErrorMessage' -Tags 'Unit' {

    It 'Should return the messages from the errors array' {
        $er = New-TestErrorRecord -Message 'Bad Request' -Details '{"errors":[{"code":1,"message":"first"},{"code":2,"message":"second"}]}'
        & (Get-Module $ModuleName) { param($e) Get-TrustApiErrorMessage -ErrorRecord $e } $er | Should -Be 'first  second'
    }

    It 'Should return the exception message when the details are not json' {
        $er = New-TestErrorRecord -Message 'Bad Request' -Details 'not json'
        & (Get-Module $ModuleName) { param($e) Get-TrustApiErrorMessage -ErrorRecord $e } $er | Should -Be 'Bad Request'
    }

    It 'Should return the exception message when there are no details' {
        $er = New-TestErrorRecord -Message 'Bad Request'
        & (Get-Module $ModuleName) { param($e) Get-TrustApiErrorMessage -ErrorRecord $e } $er | Should -Be 'Bad Request'
    }

    It 'Should return the exception message when the json has no errors' {
        $er = New-TestErrorRecord -Message 'Bad Request' -Details '{"status":400,"error":"Bad Request"}'
        & (Get-Module $ModuleName) { param($e) Get-TrustApiErrorMessage -ErrorRecord $e } $er | Should -Be 'Bad Request'
    }
}
