<#
.SYNOPSIS
    Gera senhas seguras, mostra a força e, se pedido, redefine a senha de um usuário no AD.

.DESCRIPTION
    Critérios configuráveis: tamanho, quantidade e uso de símbolos.
    Usa gerador criptográfico (RandomNumberGenerator) e garante ao menos um caractere
    de cada tipo. Com -ResetUser, aplica a senha no AD e exige troca no próximo logon.

.EXAMPLE
    .\New-SecurePassword.ps1 -Length 20 -Count 3

.EXAMPLE
    .\New-SecurePassword.ps1 -ResetUser maria.silva -WhatIf

.NOTES
    Versão de referência, com domínio fictício (contoso.com).
    Ajuste ao seu ambiente e teste em laboratório antes de usar em produção.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateRange(8, 128)][int]$Length = 16,
    [ValidateRange(1, 50)][int]$Count = 1,
    [switch]$NoSymbols,
    [string]$ResetUser
)

function New-RandomPassword {
    param([int]$Length, [switch]$NoSymbols)
    $sets = @('ABCDEFGHJKLMNPQRSTUVWXYZ', 'abcdefghijkmnopqrstuvwxyz', '23456789')
    if (-not $NoSymbols) { $sets += '!@#$%*?' }
    $all  = $sets -join ''
    $rng  = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $buf  = New-Object byte[] 4
    $rand = { $rng.GetBytes($buf); [BitConverter]::ToUInt32($buf, 0) }
    $pick = { param($text) $text[[int]((& $rand) % $text.Length)] }

    $chars = @(foreach ($set in $sets) { & $pick $set }) +
             @(1..($Length - $sets.Count) | ForEach-Object { & $pick $all })
    -join ($chars | Sort-Object { & $rand })
}

function Get-PasswordStrength {
    param([string]$Password)
    $classes = 0
    foreach ($pattern in '[a-z]', '[A-Z]', '\d', '[^\w]') {
        if ($Password -cmatch $pattern) { $classes++ }
    }
    $score = $classes + [math]::Floor($Password.Length / 8)
    if     ($score -ge 6) { 'Muito forte' }
    elseif ($score -ge 5) { 'Forte' }
    elseif ($score -ge 4) { 'Média' }
    else                  { 'Fraca' }
}

$passwords = @(1..$Count | ForEach-Object { New-RandomPassword -Length $Length -NoSymbols:$NoSymbols })

$passwords | ForEach-Object {
    [PSCustomObject]@{ Senha = $_; Tamanho = $_.Length; Forca = Get-PasswordStrength $_ }
} | Format-Table -AutoSize

if ($ResetUser) {
    if ($PSCmdlet.ShouldProcess($ResetUser, 'Redefinir senha e exigir troca no próximo logon')) {
        Import-Module ActiveDirectory
        $secure = ConvertTo-SecureString $passwords[0] -AsPlainText -Force
        Set-ADAccountPassword -Identity $ResetUser -Reset -NewPassword $secure
        Set-ADUser -Identity $ResetUser -ChangePasswordAtLogon $true
        Write-Host "Senha de $ResetUser redefinida com a primeira senha gerada. Troca obrigatória no próximo logon."
    }
}
