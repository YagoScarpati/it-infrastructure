<#
.SYNOPSIS
    Audita permissões NTFS de um caminho de rede.

.DESCRIPTION
    Percorre as pastas (até a profundidade informada), lê as ACLs e exporta um CSV com
    pasta, identidade, nível de acesso, tipo (Allow/Deny) e flag de herança.
    No console mostra as 10 identidades com mais entradas de permissão.

.EXAMPLE
    .\Get-FileServerAudit.ps1 -Path \\srv-arquivos\Compartilhado -Depth 2

.NOTES
    Versão de referência, com nomes fictícios.
    Em estruturas grandes, rode em horário de baixo uso e com Depth baixo primeiro.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Path,
    [int]$Depth = 3,
    [string]$OutputCsv = ".\file_server_audit_$(Get-Date -Format 'yyyyMMdd').csv"
)

$folders = @(Get-Item -LiteralPath $Path) +
           @(Get-ChildItem -LiteralPath $Path -Directory -Recurse -Depth $Depth -ErrorAction SilentlyContinue)

Write-Host "Pastas a auditar: $($folders.Count)"

$rows = foreach ($folder in $folders) {
    try {
        $acl = Get-Acl -LiteralPath $folder.FullName -ErrorAction Stop
    }
    catch {
        Write-Warning "Sem acesso a $($folder.FullName)"
        continue
    }

    foreach ($rule in $acl.Access) {
        [PSCustomObject]@{
            Pasta      = $folder.FullName
            Identidade = $rule.IdentityReference.Value
            Acesso     = $rule.FileSystemRights
            Tipo       = $rule.AccessControlType
            Herdado    = $rule.IsInherited
        }
    }
}

$rows | Export-Csv -Path $OutputCsv -NoTypeInformation -Encoding UTF8
Write-Host "Auditoria exportada para: $OutputCsv"

Write-Host "`nTop 10 identidades com mais permissões:"
$rows | Group-Object Identidade | Sort-Object Count -Descending |
    Select-Object -First 10 @{ n = 'Entradas'; e = { $_.Count } }, @{ n = 'Identidade'; e = { $_.Name } } |
    Format-Table -AutoSize
