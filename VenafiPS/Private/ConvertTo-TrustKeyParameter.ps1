function ConvertTo-TrustKeyParameter {
    <#
    .SYNOPSIS
    Convert an algorithm name to the key settings of a CMSaaS/NGTS certificate request

    .DESCRIPTION
    RSA and EC use keyTypeParameters, which CMSaaS and NGTS both accept.
    ML-DSA is only available through keyAlgorithm.
    The API takes one or the other, not both.

    .PARAMETER Algorithm
    Algorithm name, matching the Self-Hosted names, eg. 'RSA 3072', 'ECDSA P-384', or ML-DSA65

    .OUTPUTS
    Hashtable with Name, the csrAttributes property to set, and Value
    #>

    [CmdletBinding()]
    [OutputType([hashtable])]
    param (
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string] $Algorithm
    )

    switch -Regex ($Algorithm) {
        '^RSA (\d+)$' {
            return @{ Name = 'keyTypeParameters'; Value = @{ keyType = 'RSA'; keyLength = [int]$Matches[1] } }
        }
        '^ECDSA P-(\d+)$' {
            return @{ Name = 'keyTypeParameters'; Value = @{ keyType = 'EC'; keyCurve = 'P{0}' -f $Matches[1] } }
        }
        '^ML-DSA(\d+)$' {
            return @{ Name = 'keyAlgorithm'; Value = @{ keyType = 'ML_DSA'; keyStrength = [int]$Matches[1] } }
        }
        default {
            throw [System.ArgumentException]::new("Algorithm '$Algorithm' is not supported", 'Algorithm')
        }
    }
}
