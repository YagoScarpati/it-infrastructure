<#
.SYNOPSIS
    Relatório de licenças Microsoft 365 com alertas de licenciamento.

.DESCRIPTION
    Usa o Microsoft Graph para listar todos os usuários e suas licenças e sinaliza:
    - contas bloqueadas que ainda consomem licença
    - usuários com mais de uma licença
    - usuários sem licença
    Exporta um CSV completo e um CSV separado só com os alertas.

.EXAMPLE
    .\Get-M365LicenseReport.ps1 -OutputDir .\relatorios

.NOTES
    Requer os módulos Microsoft.Graph.Users e Microsoft.Graph.Identity.DirectoryManagement
    e permissão de leitura (User.Read.All, Organization.Read.All).
    Contas de convidado e caixas compartilhadas costumam aparecer como "sem licença":
    filtre-as conforme a sua realidade.
#>
#Requires -Modules Microsoft.Graph.Users, Microsoft.Graph.Identity.DirectoryManagement
[CmdletBinding()]
param(
    [string]$OutputDir = '.'
)

Connect-MgGraph -Scopes 'User.Read.All', 'Organization.Read.All' -NoWelcome

# Mapa SkuId -> nome do plano (ex.: SPE_E3)
$skuNames = @{}
Get-MgSubscribedSku -All | ForEach-Object { $skuNames[$_.SkuId.ToString()] = $_.SkuPartNumber }

$users = Get-MgUser -All -Property Id, DisplayName, UserPrincipalName, AccountEnabled, AssignedLicenses

$report = foreach ($u in $users) {
    $licenses = @($u.AssignedLicenses | ForEach-Object { $skuNames[$_.SkuId.ToString()] })

    $alert = if (-not $u.AccountEnabled -and $licenses.Count -gt 0) { 'Conta bloqueada com licença' }
             elseif ($licenses.Count -gt 1)                          { 'Múltiplas licenças' }
             elseif ($licenses.Count -eq 0)                          { 'Sem licença' }
             else                                                    { '' }

    [PSCustomObject]@{
        Nome        = $u.DisplayName
        UPN         = $u.UserPrincipalName
        Ativa       = $u.AccountEnabled
        QtdLicencas = $licenses.Count
        Licencas    = $licenses -join ';'
        Alerta      = $alert
    }
}

New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd'
$full  = Join-Path $OutputDir "m365_licencas_$stamp.csv"
$warn  = Join-Path $OutputDir "m365_licencas_alertas_$stamp.csv"

$report | Export-Csv -Path $full -NoTypeInformation -Encoding UTF8
$report | Where-Object Alerta | Export-Csv -Path $warn -NoTypeInformation -Encoding UTF8

Write-Host "Usuários analisados: $($report.Count)"
$report | Where-Object Alerta | Group-Object Alerta | Select-Object Count, Name | Format-Table -AutoSize
Write-Host "Relatório completo: $full"
Write-Host "Somente alertas:    $warn"
