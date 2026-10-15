<#
.SYNOPSIS
    Offboarding seguro de usuário no Active Directory.

.DESCRIPTION
    1. Gera relatório CSV com os grupos do usuário ANTES de qualquer mudança
    2. Desativa a conta
    3. Remove todos os grupos (exceto o grupo primário Domain Users)
    4. Registra a data do offboarding na descrição
    5. Move a conta para a OU de quarentena
    Suporta -WhatIf: o relatório é gerado mesmo na simulação.

.EXAMPLE
    .\Remove-ADUserOffboarding.ps1 -Identity maria.silva -WhatIf

.NOTES
    Versão de referência, com domínio fictício (contoso.com).
    Ajuste ao seu ambiente e teste em laboratório antes de usar em produção.
#>
#Requires -Modules ActiveDirectory
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)][string]$Identity,
    [string]$QuarantineOU = 'OU=Offboarding,DC=contoso,DC=com',
    [string]$ReportPath = '.'
)

$user = Get-ADUser -Identity $Identity -Properties LastLogonDate, Manager, Description, Enabled
$groups = @(Get-ADPrincipalGroupMembership -Identity $user | Where-Object Name -ne 'Domain Users')

$report = Join-Path $ReportPath ("offboarding_{0}_{1}.csv" -f $user.SamAccountName, (Get-Date -Format 'yyyyMMdd_HHmm'))
$groups | Select-Object @{ n = 'Usuario'; e = { $user.SamAccountName } },
                        @{ n = 'UltimoLogon'; e = { $user.LastLogonDate } },
                        Name, GroupCategory, DistinguishedName |
    Export-Csv -Path $report -NoTypeInformation -Encoding UTF8 -WhatIf:$false
Write-Host "Relatório de acessos salvo em: $report"

if ($PSCmdlet.ShouldProcess($user.SamAccountName, 'Offboarding: desativar, remover grupos e mover para quarentena')) {
    Disable-ADAccount -Identity $user

    foreach ($group in $groups) {
        Remove-ADGroupMember -Identity $group -Members $user -Confirm:$false
    }

    $note = "Offboarding em $(Get-Date -Format 'dd/MM/yyyy') | $($user.Description)"
    Set-ADUser -Identity $user -Description $note

    Move-ADObject -Identity $user.DistinguishedName -TargetPath $QuarantineOU
    Write-Host "Conta $($user.SamAccountName) desativada, sem grupos e movida para a quarentena."
}
