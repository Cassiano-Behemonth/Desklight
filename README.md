# win-setup-leve

Organização, auditoria de segurança e empacotamento leve para customização do Windows 11 (estilo Setupy), montado inicialmente para um Dell G15 (Ryzen 5 5600H, RTX 3050 4 GB, 16 GB RAM).

## O que entra no perfil leve

| Componente | Função | Licença | Origem |
| --- | --- | --- | --- |
| **Crest** | Notch no topo com música (SMTC), volume/brilho, timers e clima (HTTPS) | MIT | [rishii-hub/crest](https://github.com/rishii-hub/crest) |
| **Rainmeter** | Motor dos widgets na área de trabalho (instalador oficial assinado) | GPLv2 | [rainmeter/rainmeter](https://github.com/rainmeter/rainmeter) |
| **EveryThing-UI (Slim)** | Skins estilo Nothing OS **enxutas** (de **317,76 MB** → **400 KB**, sem DLLs externas, sem `-EncodedCommand`, sem polling PowerShell) | MIT | [Prince-1652/EveryThing-UI](https://github.com/Prince-1652/EveryThing-UI) |
| **TranslucentTB** | Barra de tarefas transparente | GPLv3 | [TranslucentTB/TranslucentTB](https://github.com/TranslucentTB/TranslucentTB) |

> **Ficam de fora neste perfil:** `Islet` (Electron), `Windhawk` (injeção de mods de terceiros), `Lively Wallpaper` (opcional), e os módulos pesados/redundantes do `EveryThing-UI` (`Pet`, `Wallpaper`, `Player`/`MediaPlayer.dll`, `Weather`, `Taskbar`, `Airplane`, `Bluetooth`, `System Status`).

## Estrutura do repositório

- [`input/`](input/) — guia original de referência ([`setup-windows-gratis-guia.md`](input/setup-windows-gratis-guia.md)).
- [`analysis/`](analysis/) — auditoria estática de segurança, privacidade, binários e conflitos:
  - [`SUMMARY.md`](analysis/SUMMARY.md)
  - [`crest.md`](analysis/crest.md)
  - [`EveryThing-UI.md`](analysis/EveryThing-UI.md)
  - [`TranslucentTB.md`](analysis/TranslucentTB.md)
  - [`rainmeter.md`](analysis/rainmeter.md)
- [`integrated/`](integrated/) — pacote pronto para uso:
  - [`manifest.json`](integrated/manifest.json) — manifesto com versões/commits auditados, licenças e exclusões.
  - [`skins/EveryThing-UI/`](integrated/skins/EveryThing-UI/) — versão enxuta (74 arquivos, ~400 KB) mantendo a licença MIT original.
  - [`scripts/install.ps1`](integrated/scripts/install.ps1) — instalador interativo ou por flags (com `-DryRun`, verificação SHA-256 quando fornecida pela release e opção `-AccentColor`).
  - [`scripts/status.ps1`](integrated/scripts/status.ps1) — verifica o que está instalado e em execução.
  - [`scripts/uninstall.ps1`](integrated/scripts/uninstall.ps1) — remove tudo de forma limpa.
- `repos/` e `dist/` — ignorados no Git (clones locais de auditoria e pacotes `.zip` gerados).

## Como usar

```powershell
# Ver o que sera feito sem alterar o PC
.\integrated\scripts\install.ps1 -All -DryRun

# Instalar interativamente (ou passe -All, -Crest, -Rainmeter, -Skins, -TranslucentTB)
.\integrated\scripts\install.ps1

# Conferir status
.\integrated\scripts\status.ps1

# Desfazer tudo
.\integrated\scripts\uninstall.ps1
```

Dica para o **Rainmeter**: carregue apenas 3 ou 4 widgets (`Clock`, `Date` ou `Calendar`, `Battery`, `Utilities\WiFi` ou `Utilities\Volume`).

## Segurança

- Nenhum binário de terceiros (`.exe`/`.dll`) é versionado neste repositório.
- Os achados completos (como a decodificação do `-EncodedCommand` do `Weather` e o hash da `MediaPlayer.dll` excluída) estão documentados em [`analysis/EveryThing-UI.md`](analysis/EveryThing-UI.md).
- O **Crest** não possui assinatura digital; o Windows SmartScreen pode avisar na primeira execução.
- O **TranslucentTB** injeta `ExplorerHooks`/`ExplorerTAP` no `explorer.exe` (documentado em [`analysis/TranslucentTB.md`](analysis/TranslucentTB.md)).

## Créditos e Licenças

Os scripts, manifesto e relatórios deste repositório são para organização e auditoria pessoal. As skins em `integrated/skins/EveryThing-UI/` preservam a [licença MIT original](integrated/skins/EveryThing-UI/LICENSE) de Prince-1652. Cada projeto externo mantém sua própria licença (MIT, GPLv2, GPLv3).
