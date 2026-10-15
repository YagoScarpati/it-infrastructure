<#
.SYNOPSIS
    Auditoria de membros de grupos do Active Directory, com foco em grupos sensíveis.

.DESCRIPTION
    Lista os membros (inclusive de grupos aninhados) com status da conta, último logon e
    expiração, e marca como "Inativa" a conta desativada, que nunca logou ou que está
    sem logon há mais dias do que o limite. Exporta um CSV.

.EXAMPLE
    .\Get-ADGroupAudit.ps1 -InactiveDays 60

.EXAMPLE
    .\Get-ADGroupAudit.ps1 -GroupName 'GG-Financeiro', 'GG-RH'

.NOTES
    Versão de referência, com nomes fictícios.
    O LastLogonDate do AD é replicado e pode ter até ~14 dias de atraso.
#>
#Requires -Modules ActiveDirectory
[CmdletBinding()]
param(
    [string[]]$GroupName = @('Domain Admins', 'Enterprise Admins', 'Schema Admins', 'Administrators'),
    [int]$InactiveDays = 90,
    [string]$OutputCsv = ".\ad_group_audit_$(Get-Date -Format 'yyyyMMdd').csv"
)

$limit = (Get-Date).AddDays(-$InactiveDays)

$rows = foreach ($group in $GroupName) {
    $members = Get-ADGroupMember -Identity $group -Recursive | Where-Object objectClass -eq 'user'

    foreach ($member in $members) {
        $user = Get-ADUser -Identity $member.SamAccountName `
            -Properties Enabled, LastLogonDate, AccountExpirationDate, PasswordLastSet

        [PSCustomObject]@{
            Grupo        = $group
            Usuario      = $user.SamAccountName
            Nome         = $user.Name
            Ativa        = $user.Enabled
            UltimoLogon  = $user.LastLogonDate
            SenhaAlterada = $user.PasswordLastSet
            Expira       = $user.AccountExpirationDate
            Inativa      = (-not $user.Enabled) -or ($null -eq $user.LastLogonDate) -or ($user.LastLogonDate -lt $limit)
        }
    }
}

$rows | Export-Csv -Path $OutputCsv -NoTypeInformation -Encoding UTF8

$inactive = @($rows | Where-Object Inativa)
Write-Host "Membros analisados: $($rows.Count) | Contas inativas: $($inactive.Count)"
$inactive | Select-Object Grupo, Usuario, Ativa, UltimoLogon | Format-Table -AutoSize
Write-Host "Exportado para: $OutputCsv"
