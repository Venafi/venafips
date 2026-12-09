BeforeAll {
    . $PSScriptRoot/ModuleCommonCm.ps1

    # an error record like Invoke-RestMethod throws for a 403, on both PowerShell 5.1 and 7
    function New-ForbiddenError {
        param ([string] $Body)
        $ex = [System.Exception]::new('Response status code does not indicate success: 403 (Forbidden).')
        $ex | Add-Member -NotePropertyName 'Response' -NotePropertyValue ([pscustomobject]@{ StatusCode = 403 })
        $er = [System.Management.Automation.ErrorRecord]::new($ex, 'WebCmdletWebResponseException', 'InvalidOperation', $null)
        if ( $Body ) { $er.ErrorDetails = [System.Management.Automation.ErrorDetails]::new($Body) }
        $er
    }
}

Describe 'Invoke-TrustRestMethod' -Tags 'Unit' {

    Context 'NGTS workspace' {

        BeforeAll {
            function New-PlatformClient {
                param ([string] $Platform, [string] $Server, [string] $Workspace)
                $client = & (Get-Module $ModuleName) { [TrustClient]::new() }
                $client.Platform = $Platform
                $client.Server = $Server
                $client.AuthType = 'BearerToken'
                $client.AccessToken = New-Object System.Management.Automation.PSCredential('AccessToken', ('token' | ConvertTo-SecureString -AsPlainText -Force))
                $client.Expires = [DateTime]::UtcNow.AddMinutes(30)
                if ( $Workspace ) { $client.PlatformData.Workspace = $Workspace }
                $client
            }
        }

        BeforeEach {
            $script:sentUri = $null
            Mock -CommandName 'Invoke-RestMethod' -ModuleName $ModuleName -MockWith { $script:sentUri = $Uri; @{} }
        }

        It 'Should send the workspace on every NGTS request' {
            $client = New-PlatformClient -Platform 'NGTS' -Server 'https://api.strata.paloaltonetworks.com' -Workspace '1000'

            $null = Invoke-TrustRestMethod -TrustClient $client -UriLeaf 'certificateissuingtemplates'

            $sentUri | Should -Be 'https://api.strata.paloaltonetworks.com/ngts/v1/certificateissuingtemplates?workspace_id=1000'
        }

        It 'Should add the workspace to an existing query string' {
            $client = New-PlatformClient -Platform 'NGTS' -Server 'https://api.strata.paloaltonetworks.com' -Workspace '1000'

            $null = Invoke-TrustRestMethod -TrustClient $client -UriRoot 'outagedetection/v1' -UriLeaf 'certificates/abc?ownershipTree=true'

            $sentUri | Should -Be 'https://api.strata.paloaltonetworks.com/ngts/outagedetection/v1/certificates/abc?ownershipTree=true&workspace_id=1000'
        }

        It 'Should not change the request when there is no workspace' {
            $client = New-PlatformClient -Platform 'NGTS' -Server 'https://api.strata.paloaltonetworks.com'

            $null = Invoke-TrustRestMethod -TrustClient $client -UriLeaf 'certificateissuingtemplates'

            $sentUri | Should -Be 'https://api.strata.paloaltonetworks.com/ngts/v1/certificateissuingtemplates'
        }

        It 'Should not send a workspace to other platforms' {
            $client = New-PlatformClient -Platform 'CMS' -Server 'https://api.venafi.cloud' -Workspace '1000'

            $null = Invoke-TrustRestMethod -TrustClient $client -UriLeaf 'certificateissuingtemplates'

            $sentUri | Should -Be 'https://api.venafi.cloud/v1/certificateissuingtemplates'
        }
    }

    Context 'Self-Hosted authentication without a TrustClient' {

        BeforeEach {
            $script:sentParams = $null
            Mock -CommandName 'Invoke-RestMethod' -ModuleName $ModuleName -MockWith {
                $script:sentParams = @{ Uri = $Uri; UseDefaultCredentials = $UseDefaultCredentials.IsPresent; Certificate = $Certificate }
                @{}
            }
        }

        It 'Should send the current user credentials for integrated authentication' {
            $null = Invoke-TrustRestMethod -Server 'https://cmsh.example.com' -UriRoot 'vedauth' -UriLeaf 'authorize/integrated' -Method Post -Body @{ client_id = 'id' } -UseDefaultCredential

            $sentParams.UseDefaultCredentials | Should -BeTrue
            $sentParams.Uri | Should -Be 'https://cmsh.example.com/vedauth/authorize/integrated'
        }

        It 'Should send the client certificate for certificate authentication' {
            $cert = [System.Security.Cryptography.X509Certificates.X509Certificate]::new()

            $null = Invoke-TrustRestMethod -Server 'https://cmsh.example.com' -UriRoot 'vedauth' -UriLeaf 'authorize/certificate' -Method Post -Body @{ client_id = 'id' } -Certificate $cert

            $sentParams.Certificate | Should -Be $cert
        }

        It 'Should not send default credentials unless asked' {
            $null = Invoke-TrustRestMethod -Server 'https://cmsh.example.com' -UriRoot 'vedauth' -UriLeaf 'authorize/oauth' -Method Post -Body @{ client_id = 'id' }

            $sentParams.UseDefaultCredentials | Should -BeFalse
            $sentParams.Certificate | Should -BeNullOrEmpty
        }
    }

    Context 'Self-Hosted 403' {

        BeforeEach {
            Mock -CommandName 'Invoke-SessionRefresh' -ModuleName $ModuleName -MockWith {}
        }

        It 'Should report the token scope when the server rejected it' {
            $er = New-ForbiddenError '{"error":"insufficient_scope","error_description":"Grant rejected scope \u0027configuration\u0027. Call POST Authorize/OAuth with the correct scope and restriction."}'
            Mock -CommandName 'Invoke-RestMethod' -ModuleName $ModuleName -MockWith { throw $er }.GetNewClosure()

            { Read-CmLog -First 1 } | Should -Throw "Read-CmLog requires a token scope of 'any scope'.  The current scope of 'configuration' is insufficient.  Call New-TrustClient with the correct scope."
        }

        It 'Should report the reason from the server for a permission error' {
            $er = New-ForbiddenError '{"Error":"No permission to read default SQL channel (\\VED\\Logging\\Channels\\Default SQL Channel).","LogEvents":null}'
            Mock -CommandName 'Invoke-RestMethod' -ModuleName $ModuleName -MockWith { throw $er }.GetNewClosure()

            { Read-CmLog -First 1 } | Should -Throw 'Permission denied: No permission to read default SQL channel (\VED\Logging\Channels\Default SQL Channel).'
        }

        It 'Should report a permission error when the server did not give a reason' {
            $er = New-ForbiddenError
            Mock -CommandName 'Invoke-RestMethod' -ModuleName $ModuleName -MockWith { throw $er }.GetNewClosure()

            { Read-CmLog -First 1 } | Should -Throw 'Permission denied.  Check the account has permission to the object.'
        }

        It 'Should report a non-json reason from the server as is' {
            $er = New-ForbiddenError 'Access is denied'
            Mock -CommandName 'Invoke-RestMethod' -ModuleName $ModuleName -MockWith { throw $er }.GetNewClosure()

            { Read-CmLog -First 1 } | Should -Throw 'Permission denied: Access is denied'
        }
    }
}
