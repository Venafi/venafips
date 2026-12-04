function Resolve-CmAlgorithm {
    <#
    .SYNOPSIS
    Get the Certificate Manager, Self-Hosted algorithm for a name or id

    .DESCRIPTION
    Algorithms, eg. RSA 2048 or ML-DSA65, are identified in requests and searches by an id, the PKIX parameter set OID.
    Resolve a name to its id, or an id to its name, using the algorithms the server supports.
    Names match regardless of case, spaces, and punctuation, so ml-dsa-65 matches ML-DSA65.
    An id is returned as is, so a new algorithm can be used before the server list is refreshed.
    Requires v25.1 or later.

    .PARAMETER Algorithm
    Algorithm name or id

    .PARAMETER Name
    Return the algorithm name instead of the id.
    $null is returned when the id isn't found.

    .OUTPUTS
    String
    #>

    [CmdletBinding()]
    [OutputType([string])]

    param (
        [Parameter(Mandatory, ValueFromPipeline)]
        [ValidateNotNullOrEmpty()]
        [string] $Algorithm,

        [Parameter()]
        [switch] $Name
    )

    begin {
        $all = $null
        $normalize = { param($s) ($s -replace '[^a-zA-Z0-9]').ToLowerInvariant() }
    }

    process {

        $isId = $Algorithm -match '^\d+(\.\d+)+$'

        if ( $isId -and -not $Name ) {
            return $Algorithm
        }

        if ( -not $all ) {
            $all = @(Get-CmData -Type Algorithm)
        }

        if ( $isId ) {
            return ($all | Where-Object AlgorithmId -eq $Algorithm | Select-Object -First 1).Name
        }

        $thisAlg = $all | Where-Object Name -eq $Algorithm | Select-Object -First 1
        if ( -not $thisAlg ) {
            $key = & $normalize $Algorithm
            $thisAlg = $all | Where-Object { (& $normalize $_.Name) -eq $key } | Select-Object -First 1
        }

        if ( -not $thisAlg ) {
            $key = & $normalize $Algorithm
            # names starting with what was entered first, then the shortest, so ML-DSA suggests ML-DSA44 before the composites
            $similar = $all | Where-Object { (& $normalize $_.Name) -like "*$key*" } |
                Sort-Object -Property @{ e = { (& $normalize $_.Name) -like "$key*" }; Descending = $true }, @{ e = { $_.Name.Length } }, Name |
                Select-Object -ExpandProperty Name -First 10
            $message = "Algorithm '$Algorithm' is not supported by the server."
            if ( $similar ) {
                $message += '  Did you mean {0}?' -f (($similar | ForEach-Object { "'$_'" }) -join ', ')
            }
            else {
                $message += '  Use tab completion to see the supported algorithms.'
            }
            throw [System.ArgumentException]::new($message, 'Algorithm')
        }

        if ( $Name ) {
            $thisAlg.Name
        }
        else {
            $thisAlg.AlgorithmId
        }
    }
}
