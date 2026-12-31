# win-setup-leve

Organização, auditoria de segurança e instaladores PowerShell para customização do Windows 11, com **3 perfis** (`leve`, `medio` e `islet`) que **já abrem os apps automaticamente ao terminar a instalação**.

## Os 3 perfis disponíveis

| Perfil | Notch | Peso do notch | Extras / Requisitos | Abre ao finalizar? |
| --- | --- | --- | --- | --- |
| **`leve`** | **Crest small** (`v1.8.2`) | **28,16 MB** | Nativo WPF/.NET 8 — requer **.NET 8 Desktop Runtime** (instalado via `winget` se faltar). Zero telemetria. | ✅ Sim |
| **`medio`** | **Crest full** (`v1.8.2`) | **70,55 MB** | Self-contained (não precisa de .NET). Mesmos recursos do small. Zero telemetria. | ✅ Sim |
| **`islet`** | **Islet** (`v2.6.21`) | **113,38 MB** | Electron 45 — **mixer por app, controles OBS, notificações com ações**. Pede UAC/Admin, cria regra de firewall privada e envia 3 eventos mínimos PostHog. | ✅ Sim |

Todos os 3 perfis incluem:
- **Rainmeter** (`v5.0.3`, GPLv2, instalador oficial assinado)
- **EveryThing-UI (Slim)** (MIT, reduzido de **317,76 MB** → **400,4 KB**, sem DLLs externas, sem `-EncodedCommand`, sem polling PowerShell)
- **TranslucentTB** (`2026.4`, GPLv3, barra transparente)

> O instalador garante que **Crest** e **Islet** nunca rodam ao mesmo tempo (evita dois notches empilhados). Use `-NoLaunch` se quiser instalar sem abrir os apps automaticamente.

## Como usar

```powershell
# Menu interativo (escolhe leve, medio ou islet)
& "C:\Users\cassi\Desktop\win\integrated\scripts\install.ps1"

# Ou direto por perfil
& "C:\Users\cassi\Desktop\win\integrated\scripts\install.ps1" -Profile leve
& "C:\Users\cassi\Desktop\win\integrated\scripts\install.ps1" -Profile medio
& "C:\Users\cassi\Desktop\win\integrated\scripts\install.ps1" -Profile islet

# Simular sem alterar o PC
& "C:\Users\cassi\Desktop\win\integrated\scripts\install.ps1" -Profile leve -DryRun

# Conferir status e desinstalar
& "C:\Users\cassi\Desktop\win\integrated\scripts\status.ps1"
& "C:\Users\cassi\Desktop\win\integrated\scripts\uninstall.ps1"
```

## Estrutura do repositório

- [`input/`](input/) — guia original de referência ([`setup-windows-gratis-guia.md`](input/setup-windows-gratis-guia.md)).
- [`analysis/`](analysis/) — auditoria estática de segurança, privacidade, binários e conflitos:
  - [`SUMMARY.md`](analysis/SUMMARY.md)
  - [`crest.md`](analysis/crest.md)
  - [`Islet.md`](analysis/Islet.md)
  - [`EveryThing-UI.md`](analysis/EveryThing-UI.md)
  - [`TranslucentTB.md`](analysis/TranslucentTB.md)
  - [`rainmeter.md`](analysis/rainmeter.md)
- [`integrated/`](integrated/) — manifesto (`manifest.json`), EveryThing-UI Slim (`skins/`) e scripts PowerShell (`scripts/`).
- `repos/` e `dist/` — ignorados no Git (clones locais de auditoria e pacotes `.zip` gerados).

## Segurança

- Nenhum binário de terceiros (`.exe`/`.dll`) é versionado neste repositório.
- Os downloads de `Crest` (`small` e `full`) e `Islet` são validados por **tamanho exato e SHA-256**, com fallback direto caso a API pública do GitHub esteja em rate limit (`403`).
- Todos os scripts `.ps1` são **100% ASCII** para compatibilidade total com Windows PowerShell 5.1 e PowerShell 7+.
- As skins em `integrated/skins/EveryThing-UI/` preservam a [licença MIT original](integrated/skins/EveryThing-UI/LICENSE) de Prince-1652. Cada projeto externo mantém sua própria licença (MIT, GPLv2, GPLv3).
