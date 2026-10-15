# Scripts PowerShell

Automações de infraestrutura e IAM usadas como referência no meu portfólio:
https://YagoScarpati.github.io/it-infrastructure/

> **Importante:** são versões de referência, sem dados de empresas e com domínio fictício (`contoso.com`).
> Ajuste ao seu ambiente e **teste em laboratório antes de usar em produção**. Todos os que alteram
> o ambiente suportam `-WhatIf` para simular a execução.

| Script | O que faz | Requisitos |
|---|---|---|
| `New-ADUserProvisioning.ps1` | Cria usuário no AD com senha aleatória, grupos padrão, mailbox e log | ActiveDirectory |
| `New-ServiceAccount.ps1` | Cria conta de serviço `svc_` com senha de 32 caracteres e owner registrado | ActiveDirectory |
| `New-SecurePassword.ps1` | Gera senhas, mostra a força e pode redefinir no AD com troca obrigatória | ActiveDirectory (só para `-ResetUser`) |
| `Remove-ADUserOffboarding.ps1` | Relatório de acessos, desativação, remoção de grupos e quarentena | ActiveDirectory |
| `Get-FileServerAudit.ps1` | Audita permissões NTFS de um caminho de rede e exporta CSV | Acesso de leitura às ACLs |
| `Get-M365LicenseReport.ps1` | Relatório de licenças M365 com alertas (bloqueada com licença, múltiplas, sem licença) | Microsoft.Graph |
| `Get-ADGroupAudit.ps1` | Membros de grupos sensíveis, status, último logon e contas inativas | ActiveDirectory |
| `Manage-ExchangeOnline.ps1` | Shared mailbox, DL, remoção, encaminhamento e relatório de mailboxes | ExchangeOnlineManagement |
| `Get-LastLogonReport.ps1` | Último logon por OU e dias de inatividade | ActiveDirectory |
| `Bulk-ADOperations.ps1` | Criação, desativação, movimentação e grupos em lote via CSV | ActiveDirectory |

## Exemplo de CSV para `Bulk-ADOperations.ps1`

```csv
Operation,SAMAccount,GivenName,Surname,TargetOU,Group,Reason
Create,maria.silva,Maria,Silva,"OU=Users,DC=contoso,DC=com",,Novo colaborador
Disable,joao.souza,,,,,Desligamento
Move,ana.lima,,,"OU=Financeiro,DC=contoso,DC=com",,Mudança de área
AddGroup,carlos.dias,,,,GG-Financeiro,Acesso solicitado
```

## Autor

Yago Viana Scarpati · [LinkedIn](https://www.linkedin.com/in/yago-scarpati-07296a181)
