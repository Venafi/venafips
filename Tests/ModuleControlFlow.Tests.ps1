Describe 'VenafiPS control flow' -Tags 'Module' {

    It 'Should not use break or continue outside a loop or switch' {
        # A break or continue that isn't inside a loop or switch of its own script block doesn't stay in the function.
        # In a process block or a ForEach-Object/Where-Object script block, it jumps to the nearest loop in the caller,
        # skipping the rest of the caller's loop body, or stops the whole script when there's no loop.  Use return instead.
        $escaping = foreach ($file in Get-ChildItem -Path "$PSScriptRoot/../VenafiPS" -Recurse -Filter '*.ps1') {
            $ast = [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$null)
            $statements = $ast.FindAll({
                    param($node)
                    ($node -is [System.Management.Automation.Language.ContinueStatementAst] -or $node -is [System.Management.Automation.Language.BreakStatementAst]) -and -not $node.Label
                }, $true)

            foreach ($statement in $statements) {
                $parent = $statement.Parent
                while ( $parent -and
                    $parent -isnot [System.Management.Automation.Language.LoopStatementAst] -and
                    $parent -isnot [System.Management.Automation.Language.SwitchStatementAst] -and
                    $parent -isnot [System.Management.Automation.Language.ScriptBlockAst] ) {
                    $parent = $parent.Parent
                }

                if ( $parent -is [System.Management.Automation.Language.ScriptBlockAst] ) {
                    @{ Location = '{0}:{1} {2}' -f $file.Name, $statement.Extent.StartLineNumber, $statement.Extent.Text }
                }
            }
        }

        $escaping.Location | Should -BeNullOrEmpty
    }

    It 'Should not use the script session in class methods' {
        # In Windows PowerShell, after the module is removed and imported again, class methods still run in the
        # first module instance, where $script:TrustClient is not set.  A class method calling Invoke-TrustRestMethod
        # or Get-TrustClient then fails with 'Please run New-TrustClient'.  Pass the session explicitly or make the call
        # from a function.
        $calls = foreach ($file in Get-ChildItem -Path "$PSScriptRoot/../VenafiPS/Classes" -Recurse -Filter '*.ps1') {
            $ast = [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$null)
            $members = $ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionMemberAst] }, $true)

            foreach ($member in $members) {
                $commands = $member.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true)
                foreach ($command in $commands) {
                    $name = $command.GetCommandName()
                    if ( $name -eq 'Get-TrustClient' -or
                        ($name -eq 'Invoke-TrustRestMethod' -and -not ($command.CommandElements | Where-Object { $_ -is [System.Management.Automation.Language.CommandParameterAst] -and $_.ParameterName -eq 'TrustClient' })) ) {
                        '{0}:{1} {2}' -f $file.Name, $command.Extent.StartLineNumber, $command.Extent.Text
                    }
                }
            }
        }

        $calls | Should -BeNullOrEmpty
    }
}
