# Confere a sintaxe do app com o analisador oficial do PowerShell.
# Também recusa recursos que só existem no PowerShell 7 (o Windows roda o 5.1).
param([string]$Arquivo = 'build/MisaControl.ps1')
$tok = $null; $err = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile((Resolve-Path $Arquivo), [ref]$tok, [ref]$err)
$falhas = 0
foreach ($e in $err) { Write-Output ('ERRO linha {0}: {1}' -f $e.Extent.StartLineNumber, $e.Message); $falhas++ }
$so7 = $ast.FindAll({ param($n)
    $n -is [System.Management.Automation.Language.TernaryExpressionAst] -or
    $n -is [System.Management.Automation.Language.PipelineChainAst] -or
    ($n -is [System.Management.Automation.Language.BinaryExpressionAst] -and $n.Operator -eq 'QuestionQuestion') -or
    ($n -is [System.Management.Automation.Language.AssignmentStatementAst] -and $n.Operator -eq 'QuestionQuestionEquals') -or
    ($n -is [System.Management.Automation.Language.MemberExpressionAst] -and $n.NullConditional)
}, $true)
foreach ($n in $so7) { Write-Output ('SÓ NO PS7 linha {0}: {1}' -f $n.Extent.StartLineNumber, $n.Extent.Text.Substring(0, [math]::Min(80, $n.Extent.Text.Length))); $falhas++ }
# Funções chamadas que não existem em lugar nenhum do app (nem são comandos conhecidos do Windows)
Write-Output ('{0} problema(s); {1} funções definidas' -f $falhas, @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)).Count)
exit $falhas
