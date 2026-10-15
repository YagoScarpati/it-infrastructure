<#
.SYNOPSIS
    Levanta o último logon dos usuários ativos do AD para revisão de acessos.

.DESCRIPTION
    Filtra por OU (-SearchBase) e por dias de inatividade, classifica cada conta como
    Ativa, Inativa ou Nunca logou e exporta um CSV ordenado das mais antigas para as mais novas.

.EXAMPLE
    .\Get-LastLogonReport.ps1 -SearchBase 'OU=Users,DC=contoso,DC=com' -DaysInactive 60

.NOTES
    Versão de referência, com domínio fictício (contoso.com).
    O LastLogonDate do AD é replicado e pode ter até ~14 dias de atraso.
#>
#Requires -Modules ActiveDirectory
[CmdletBinding()]
param(
    [string]$SearchBase = 'DC=contoso,DC=com',
    [int]$DaysInactive = 90,
    [string]$OutputCsv = ".\last_logon_report_$(Get-Date -Format 'yyyyMMdd').csv"
)

$limit = (Get-Date).AddDays(-$DaysInactive)

$rows = Get-ADUser -Filter 'Enabled -eq $true' -SearchBase $SearchBase `
        -Properties LastLogonDate, WhenCreated, Department |
    ForEach-Object {
        $days = if ($_.LastLogonDate) { [int]((Get-Date) - $_.LastLogonDate).TotalDays } else { $null }
        $status = if     ($null -eq $_.LastLogonDate)  { 'Nunca logou' }
                  elseif ($_.LastLogonDate -lt $limit) { 'Inativa' }
                  else                                 { 'Ativa' }

        [PSCustomObject]@{
            Usuario      = $_.SamAccountName
            Nome         = $_.Name
            Departamento = $_.Department
            UltimoLogon  = $_.LastLogonDate
            DiasSemLogon = $days
            CriadaEm     = $_.WhenCreated
            Situacao     = $status
        }
    }

$rows | Sort-Object DiasSemLogon -Descending | Export-Csv -Path $OutputCsv -NoTypeInformation -Encoding UTF8

$rows | Group-Object Situacao | Select-Object Count, Name | Format-Table -AutoSize
Write-Host "Relatório exportado para: $OutputCsv"
