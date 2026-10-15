<#
.SYNOPSIS
    Cria um usuário no Active Directory com senha aleatória, grupos padrão e mailbox.

.DESCRIPTION
    Gera o login (nome.sobrenome), cria a conta na OU informada, adiciona aos grupos
    padrão e registra a operação em um CSV de auditoria. A senha NÃO é gravada no log.
    O mailbox é habilitado no Exchange on-premises quando -ExchangeUri é informado.

.EXAMPLE
    .\New-ADUserProvisioning.ps1 -GivenName Maria -Surname Silva -Department TI -WhatIf

.NOTES
    Versão de referência, com domínio fictício (contoso.com).
    Ajuste ao seu ambiente e teste em laboratório antes de usar em produção.
#>
#Requires -Modules ActiveDirectory
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$GivenName,
    [Parameter(Mandatory)][string]$Surname,
    [Parameter(Mandatory)][string]$Department,
    [string]$OU = 'OU=Users,DC=contoso,DC=com',
    [string]$UpnSuffix = 'contoso.com',
    [string[]]$DefaultGroups = @('GG-Usuarios-Corporativos'),
    [string]$ExchangeUri,
    [string]$LogPath = '.\provisioning_log.csv'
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

$sam = (('{0}.{1}' -f $GivenName, $Surname).ToLower()) -replace '\s', ''
if ($sam.Length -gt 20) { $sam = $sam.Substring(0, 20) }   # limite do sAMAccountName

if (Get-ADUser -Filter "SamAccountName -eq '$sam'" -ErrorAction SilentlyContinue) {
    throw "O usuário $sam já existe."
}

$password = New-RandomPassword -Length 16
$secure   = ConvertTo-SecureString $password -AsPlainText -Force

if ($PSCmdlet.ShouldProcess($sam, 'Criar usuário no Active Directory')) {
    New-ADUser -Name "$GivenName $Surname" -GivenName $GivenName -Surname $Surname `
        -SamAccountName $sam -UserPrincipalName "$sam@$UpnSuffix" -Department $Department `
        -Path $OU -AccountPassword $secure -ChangePasswordAtLogon $true -Enabled $true

    foreach ($group in $DefaultGroups) {
        Add-ADGroupMember -Identity $group -Members $sam
    }

    if ($ExchangeUri) {
        $session = New-PSSession -ConfigurationName Microsoft.Exchange `
            -ConnectionUri $ExchangeUri -Authentication Kerberos
        try {
            Invoke-Command -Session $session -ArgumentList $sam -ScriptBlock {
                param($user) Enable-Mailbox -Identity $user | Out-Null
            }
        }
        finally { Remove-PSSession $session }
    }

    [PSCustomObject]@{
        Data         = Get-Date -Format 'dd/MM/yyyy HH:mm'
        Usuario      = $sam
        Departamento = $Department
        Grupos       = $DefaultGroups -join ';'
        CriadoPor    = $env:USERNAME
    } | Export-Csv -Path $LogPath -Append -NoTypeInformation -Encoding UTF8

    Write-Host "Usuário $sam criado. Senha temporária (entregar por canal seguro): $password"
}
