<#
.SYNOPSIS
    Rotinas de administração do Exchange Online em um único script.

.DESCRIPTION
    -Action CreateShared   Cria shared mailbox e dá acesso total aos -Members
    -Action CreateDL       Cria lista de distribuição com os -Members
    -Action RemoveMailbox  Remove o mailbox informado em -Identity
    -Action SetForwarding  Configura encaminhamento (use -KeepCopy para manter cópia)
    -Action Report         Relatório de mailboxes por tamanho e último acesso (CSV)

.EXAMPLE
    .\Manage-ExchangeOnline.ps1 -Action CreateShared -Name 'SAC' -Alias sac -Members maria@contoso.com -WhatIf

.EXAMPLE
    .\Manage-ExchangeOnline.ps1 -Action Report

.NOTES
    Versão de referência, com domínio fictício (contoso.com).
    Ajuste ao seu ambiente e teste em laboratório antes de usar em produção.
#>
#Requires -Modules ExchangeOnlineManagement
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidateSet('CreateShared', 'CreateDL', 'RemoveMailbox', 'SetForwarding', 'Report')]
    [string]$Action,
    [string]$Name,
    [string]$Alias,
    [string]$Identity,
    [string[]]$Members,
    [string]$ForwardTo,
    [switch]$KeepCopy,
    [string]$OutputCsv = ".\mailbox_report_$(Get-Date -Format 'yyyyMMdd').csv"
)

if (-not (Get-ConnectionInformation -ErrorAction SilentlyContinue)) {
    Connect-ExchangeOnline -ShowBanner:$false
}

switch ($Action) {
    'CreateShared' {
        if ($PSCmdlet.ShouldProcess($Name, 'Criar shared mailbox')) {
            New-Mailbox -Shared -Name $Name -Alias $Alias | Out-Null
            foreach ($member in $Members) {
                Add-MailboxPermission -Identity $Alias -User $member `
                    -AccessRights FullAccess -AutoMapping $true | Out-Null
            }
        }
    }
    'CreateDL' {
        if ($PSCmdlet.ShouldProcess($Name, 'Criar lista de distribuição')) {
            New-DistributionGroup -Name $Name -Alias $Alias -Members $Members | Out-Null
        }
    }
    'RemoveMailbox' {
        if ($PSCmdlet.ShouldProcess($Identity, 'Remover mailbox')) {
            Remove-Mailbox -Identity $Identity -Confirm:$false
        }
    }
    'SetForwarding' {
        if ($PSCmdlet.ShouldProcess($Identity, "Encaminhar para $ForwardTo")) {
            Set-Mailbox -Identity $Identity -ForwardingSmtpAddress $ForwardTo `
                -DeliverToMailboxAndForward $KeepCopy.IsPresent
        }
    }
    'Report' {
        $rows = Get-EXOMailbox -ResultSize Unlimited | ForEach-Object {
            $stats = Get-EXOMailboxStatistics -Identity $_.UserPrincipalName -ErrorAction SilentlyContinue
            [PSCustomObject]@{
                Email        = $_.PrimarySmtpAddress
                Tipo         = $_.RecipientTypeDetails
                TamanhoMB    = if ($stats) { [math]::Round($stats.TotalItemSize.Value.ToMB(), 1) } else { $null }
                UltimoAcesso = if ($stats) { $stats.LastLogonTime } else { $null }
            }
        }
        $rows | Sort-Object TamanhoMB -Descending | Export-Csv -Path $OutputCsv -NoTypeInformation -Encoding UTF8
        Write-Host "Mailboxes analisados: $($rows.Count). Relatório: $OutputCsv"
    }
}
