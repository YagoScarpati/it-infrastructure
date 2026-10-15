<#
.SYNOPSIS
    Operações em massa no Active Directory a partir de um CSV.

.DESCRIPTION
    Colunas do CSV: Operation, SAMAccount, GivenName, Surname, TargetOU, Group, Reason

    Operation:
      Create    Cria o usuário em TargetOU (exige -InitialPassword; troca obrigatória no logon)
      Disable   Desativa a conta e move para a OU de desativados
      Move      Move a conta para TargetOU
      AddGroup  Adiciona a conta ao grupo da coluna Group

    Cada linha é tratada separadamente: um erro não interrompe o lote.
    O resultado é gravado em CSV. Use -WhatIf para simular.

.EXAMPLE
    .\Bulk-ADOperations.ps1 -CsvPath .\lote.csv -WhatIf

.NOTES
    Versão de referência, com domínio fictício (contoso.com).
    Ajuste ao seu ambiente e teste em laboratório antes de usar em produção.
#>
#Requires -Modules ActiveDirectory
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$CsvPath,
    [string]$DisabledOU = 'OU=Disabled,DC=contoso,DC=com',
    [string]$UpnSuffix = 'contoso.com',
    [securestring]$InitialPassword
)

$ErrorActionPreference = 'Stop'

$rows    = Import-Csv -Path $CsvPath
$results = [System.Collections.Generic.List[PSObject]]::new()

foreach ($row in $rows) {
    $status = 'OK'

    try {
        switch ($row.Operation) {
            'Create' {
                if (-not $InitialPassword) { throw 'Informe -InitialPassword para operações Create.' }
                if ($PSCmdlet.ShouldProcess($row.SAMAccount, 'Criar usuário')) {
                    New-ADUser -Name "$($row.GivenName) $($row.Surname)" -GivenName $row.GivenName `
                        -Surname $row.Surname -SamAccountName $row.SAMAccount `
                        -UserPrincipalName "$($row.SAMAccount)@$UpnSuffix" -Path $row.TargetOU `
                        -AccountPassword $InitialPassword -ChangePasswordAtLogon $true -Enabled $true
                }
            }
            'Disable' {
                if ($PSCmdlet.ShouldProcess($row.SAMAccount, 'Desativar e mover')) {
                    $adUser = Get-ADUser -Identity $row.SAMAccount
                    Disable-ADAccount -Identity $adUser
                    Move-ADObject -Identity $adUser.DistinguishedName -TargetPath $DisabledOU
                }
            }
            'Move' {
                if ($PSCmdlet.ShouldProcess($row.SAMAccount, "Mover para $($row.TargetOU)")) {
                    $adUser = Get-ADUser -Identity $row.SAMAccount
                    Move-ADObject -Identity $adUser.DistinguishedName -TargetPath $row.TargetOU
                }
            }
            'AddGroup' {
                if ($PSCmdlet.ShouldProcess($row.SAMAccount, "Adicionar ao grupo $($row.Group)")) {
                    Add-ADGroupMember -Identity $row.Group -Members $row.SAMAccount
                }
            }
            default { throw "Operação inválida: '$($row.Operation)'" }
        }
    }
    catch {
        $status = "ERRO: $($_.Exception.Message)"
        Write-Warning "$($row.SAMAccount): $status"
    }

    $results.Add([PSCustomObject]@{
        SAM      = $row.SAMAccount
        Operacao = $row.Operation
        Status   = if ($WhatIfPreference -and $status -eq 'OK') { 'SIMULADO' } else { $status }
        Motivo   = $row.Reason
        Data     = Get-Date -Format 'dd/MM/yyyy HH:mm'
    })
}

$output = ".\bulk_result_$(Get-Date -Format 'yyyyMMdd_HHmm').csv"
$results | Export-Csv -Path $output -NoTypeInformation -Encoding UTF8 -WhatIf:$false

$errors = @($results | Where-Object { $_.Status -like 'ERRO*' }).Count
Write-Host "Linhas processadas: $($results.Count) | Erros: $errors | Resultado: $output"
