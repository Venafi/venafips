BeforeAll {
    . $PSScriptRoot/ModuleCommonCm.ps1

    $script:objectGuid = [guid]'11111111-1111-1111-1111-111111111111'
}

Describe 'Get-CmObject' -Tags 'Unit' {

    It 'Should look up an object by path' {
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { [pscustomobject]@{ Result = 1; Guid = '{11111111-1111-1111-1111-111111111111}'; ClassName = 'Policy' } } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'config/DnToGuid' }

        $result = Get-CmObject -Path '\VED\Policy\Folder\App'

        $result.Path | Should -Be '\VED\Policy\Folder\App'
        $result.Guid | Should -Be $objectGuid
        $result.TypeName | Should -Be 'Policy'
        $result.Name | Should -Be 'App'
        $result.ParentPath | Should -Be '\VED\Policy\Folder'
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 1 -ParameterFilter { $Body.ObjectDN -eq '\VED\Policy\Folder\App' }
    }

    It 'Should add \VED\Policy to a relative path' {
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { [pscustomobject]@{ Result = 1; Guid = '{11111111-1111-1111-1111-111111111111}'; ClassName = 'Policy' } } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'config/DnToGuid' }

        $result = Get-CmObject -Path 'Folder'

        $result.Path | Should -Be '\VED\Policy\Folder'
        $result.ParentPath | Should -Be '\VED\Policy'
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 1 -ParameterFilter { $Body.ObjectDN -eq '\VED\Policy\Folder' }
    }

    It 'Should look up an object by guid' {
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { [pscustomobject]@{ Result = 1; ObjectDN = '\VED\Policy\Folder\App'; ClassName = 'X509 Certificate' } } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'config/GuidToDN' }

        $result = Get-CmObject -Guid $objectGuid

        $result.Path | Should -Be '\VED\Policy\Folder\App'
        $result.Guid | Should -Be $objectGuid
        $result.TypeName | Should -Be 'X509 Certificate'
        Should -Invoke -CommandName 'Invoke-TrustRestMethod' -ModuleName $ModuleName -Times 1 -ParameterFilter { $Body.ObjectGUID -eq "{$objectGuid}" }
    }

    It 'Should return one object for each path' {
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { [pscustomobject]@{ Result = 1; Guid = [guid]::NewGuid().ToString(); ClassName = 'Policy' } } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'config/DnToGuid' }

        $result = '\VED\Policy\A', '\VED\Policy\B' | Get-CmObject

        $result.Path | Should -Be '\VED\Policy\A', '\VED\Policy\B'
    }

    It 'Should throw ItemNotFoundException when the object does not exist' {
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { [pscustomobject]@{ Result = 400; Error = 'Failed to load entry' } } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'config/DnToGuid' }

        { Get-CmObject -Path '\VED\Policy\Missing' } | Should -Throw -ExceptionType ([System.Management.Automation.ItemNotFoundException]) -ExpectedMessage 'Failed to load entry'
    }

    It 'Should throw UnauthorizedAccessException when access is denied' {
        Mock -CommandName 'Invoke-TrustRestMethod' -MockWith { [pscustomobject]@{ Result = 7; Error = 'Access denied' } } -ModuleName $ModuleName -ParameterFilter { $UriLeaf -eq 'config/GuidToDN' }

        { Get-CmObject -Guid $objectGuid } | Should -Throw -ExceptionType ([System.UnauthorizedAccessException]) -ExpectedMessage 'Access denied'
    }
}
