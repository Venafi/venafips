BeforeAll {
    . $PSScriptRoot/ModuleCommonTrust.ps1

    $mockLogResponse = [pscustomobject]@{
        activityLogEntries = @(
            [pscustomobject]@{ id = '11111111-1111-1111-1111-111111111111'; activityDate = '2026-12-09T14:43:16.000Z'; criticality = 0 }
        )
    }
}

Describe 'Find-TrustLog' -Tags 'Unit' {

    BeforeEach {
        Mock -CommandName 'Invoke-TrustRestMethod' -ParameterFilter { $UriLeaf -like 'activitylogsearch*' } -MockWith { $mockLogResponse } -ModuleName $ModuleName
    }

    Context 'Default ordering' {

        It 'Should order by activityDate descending when -Order is not provided' {
            Find-TrustLog -First 5
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $UriLeaf -like 'activitylogsearch*' -and
                @($Body.ordering.orders).Count -eq 1 -and
                $Body.ordering.orders[0].field -eq 'activityDate' -and
                $Body.ordering.orders[0].direction -eq 'DESC'
            }
        }

        It 'Should order by activityDate descending with -Critical' {
            Find-TrustLog -Critical -First 5
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.expression.operands[0].field -eq 'criticality' -and
                $Body.ordering.orders[0].field -eq 'activityDate' -and
                $Body.ordering.orders[0].direction -eq 'DESC'
            }
        }

        It 'Should order by activityDate descending with -Filter' {
            Find-TrustLog -Filter @('activityType', 'eq', 'Authentication') -First 5
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Body.ordering.orders[0].field -eq 'activityDate' -and
                $Body.ordering.orders[0].direction -eq 'DESC'
            }
        }
    }

    Context 'Simple filters' {

        It 'Should filter on <Field> with -<Parameter>' -TestCases @(
            @{ Parameter = 'EventType'; Field = 'activityType'; Value = 'Authentication' }
            @{ Parameter = 'Type'; Field = 'activityType'; Value = 'Authentication' }
            @{ Parameter = 'EventName'; Field = 'activityName'; Value = 'User Login' }
            @{ Parameter = 'Name'; Field = 'activityName'; Value = 'User Login' }
        ) {
            $params = @{ $Parameter = $Value; First = 5 }
            Find-TrustLog @params
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                @($Body.expression.operands).Count -eq 1 -and
                $Body.expression.operands[0].field -eq $Field -and
                ($Body.expression.operands[0] | ConvertTo-Json -Depth 5) -match [regex]::Escape($Value)
            }
        }
    }

    Context 'Explicit ordering' {

        It 'Should use the provided field name order' {
            Find-TrustLog -First 5 -Order 'criticality'
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                @($Body.ordering.orders).Count -eq 1 -and
                $Body.ordering.orders[0].field -eq 'criticality' -and
                $Body.ordering.orders[0].direction -eq 'ASC'
            }
        }

        It 'Should use the provided hashtable order' {
            Find-TrustLog -First 5 -Order @{'activityDate' = 'asc' }
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                @($Body.ordering.orders).Count -eq 1 -and
                $Body.ordering.orders[0].field -eq 'activityDate' -and
                $Body.ordering.orders[0].direction -eq 'ASC'
            }
        }
    }

    Context 'Request' {

        It 'Should pass the page size from -First' {
            Find-TrustLog -First 5
            Should -Invoke -CommandName 'Invoke-TrustRestMethod' -Times 1 -ModuleName $ModuleName -ParameterFilter {
                $Method -eq 'Post' -and $Body.paging.pageSize -eq 5
            }
        }

        It 'Should return activityLogId' {
            $result = Find-TrustLog -First 5
            $result.activityLogId | Should -Be '11111111-1111-1111-1111-111111111111'
        }
    }
}
