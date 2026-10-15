<#
.SYNOPSIS
    Cria uma conta de serviço padronizada (prefixo svc_) no Active Directory.

.DESCRIPTION
    - Nomenclatura padronizada: svc_<nome>
    - Senha aleatória de 32 caracteres, que não expira e não pode ser alterada pelo usuário
    - Registro do owner responsável no atributo "info" e em um CSV de auditoria
    A senha é exibida uma única vez. Guarde-a em um cofre (CyberArk, BeyondTrust etc.).

.EXAMPLE
    .\New-ServiceAccount.ps1 -Name backup -Owner 'maria.silva' -Description 'Backup do file server' -WhatIf

.NOTES
    Versão de referência, com domínio fictício (contoso.com).
    Ajuste ao seu ambiente e teste em laboratório antes de usar em produção.
#>
#Requires -Modules ActiveDirectory
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$Name,
    [Parameter(Mandatory)][string]$Owner,
    [Parameter(Mandatory)][string]$Description,
    [string]$OU = 'OU=ServiceAccounts,DC=contoso,DC=com',
    [string]$UpnSuffix = 'contoso.com',
    [string]$LogPath = '.\service_accounts_log.csv'
)

function New-RandomPassword {
    param([int]$Length = 16)
    $sets = 'ABCDEFGHJKLMNPQRSTUVWXYZ', 'abcdefghijkmnopqrstuvwxyz', '23456789', '!@#$%*?'
    $all  = $sets -join ''
    $rng  = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $buf  = New-Object byte[] 4
    $rand = { $rng.GetBytes($buf); [BitConverter]::ToUInt32($buf, 0) }
    $pick = { param($text) $text[[int]((& $rand) % $text.Length)] }

    $chars = @(foreach ($set in $sets) { & $pick $set }) +
             @(1..($Length - $sets.Count) | ForEach-Object { & $pick $all })
    -join ($chars | Sort-Object { & $rand })
}

$sam = if ($Name -like 'svc_*') { $Name.ToLower() } else { 'svc_' + $Name.ToLower() }
if ($sam.Length -gt 20) { throw "O sAMAccountName passa de 20 caracteres: $sam" }

if (Get-ADUser -Filter "SamAccountName -eq '$sam'" -ErrorAction SilentlyContinue) {
    throw "A conta $sam já existe."
}

$password = New-RandomPassword -Length 32
$secure   = ConvertTo-SecureString $password -AsPlainText -Force
$created  = Get-Date -Format 'dd/MM/yyyy'

if ($PSCmdlet.ShouldProcess($sam, 'Criar conta de serviço')) {
    New-ADUser -Name $sam -SamAccountName $sam -UserPrincipalName "$sam@$UpnSuffix" `
        -Path $OU -Description $Description -AccountPassword $secure -Enabled $true `
        -PasswordNeverExpires $true -CannotChangePassword $true `
        -OtherAttributes @{ info = "Owner: $Owner | Criada em $created" }

    [PSCustomObject]@{
        Data      = $created
        Conta     = $sam
        Owner     = $Owner
        Descricao = $Description
        CriadoPor = $env:USERNAME
    } | Export-Csv -Path $LogPath -Append -NoTypeInformation -Encoding UTF8

    Write-Host "Conta $sam criada. Senha (exibida uma única vez, guarde no cofre): $password"
}
