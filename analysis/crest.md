# Análise — Crest (`rishii-hub/crest`)

- **Repositório:** `https://github.com/rishii-hub/crest`
- **Commit analisado:** `da1d1d8` (2026-12-20) — *Merge pull request #1 from cahthuranag/fallback-rates*
- **Versão no `.csproj`:** `1.8.2`
- **Licença:** MIT (`Copyright (c) 2026 Vivek Sheel Rishi and Crest contributors`)
- **Tamanho do clone (sem `.git`):** 9,83 MB (157 arquivos)

## Arquitetura e Dependências

- App nativo **WPF / Windows Forms** em **.NET 8** (`net8.0-windows10.0.19041.0`), sem Electron/WebView.
- Apenas 4 pacotes NuGet (`src/Crest/Crest.csproj`):
  - `NAudio.Wasapi` `2.2.1` (espectro/nível de áudio real)
  - `System.Management` `8.0.0` (brilho do painel do notebook e saúde da bateria via WMI)
  - `System.Security.Cryptography.ProtectedData` `8.0.0` (criptografia DPAPI para chave de IA opcional)
  - `QRCoder` `1.6.0` (QR code para o LAN Drop opcional)
- Fonte embutida: `Inter` (SIL OFL 1.1).
- Manifesto (`app.manifest`): `requestedExecutionLevel level="asInvoker"`, `uiAccess="false"`, `PerMonitorV2` DPI aware, `longPathAware`.
- Binários/scripts no repositório: apenas `packaging/build-msix.ps1` (2,9 KB, opcional para build MSIX).

## Segurança e Privacidade (Auditado no Código)

| Recurso | Padrão | Detalhe verificado |
| --- | --- | --- |
| Auto-update (`UpdateService.cs`) | **Ligado** (`AutoUpdateCheck = true`) | Consulta `https://api.github.com/repos/rishii-hub/crest/releases/latest` a cada 12h. Ao instalar, baixa para `%TEMP%\Crest-update` e troca o exe via `apply-update.cmd` oculto. **Ponto de atenção:** valida apenas o tamanho (`AssetSize`), **não** valida hash SHA-256 nem assinatura. |
| Clima (`WeatherService.cs`) | Sob demanda | Só consulta `api.open-meteo.com` / `geocoding-api.open-meteo.com` (HTTPS) depois que o usuário define uma cidade. |
| Câmbio (`InsightServices.cs`) | Sob demanda | Consulta `api.frankfurter.app` e fallback `allratestoday.com` (HTTPS). |
| Letras (`LyricsService.cs`) | **Desligado** (`Lyrics = false`) | Se ligado, envia título + artista para `https://lrclib.net`. |
| Assistente IA (`HubServices.cs`) | **Desligado** (`AiProvider = "Off"`) | Suporta Ollama local, OpenAI ou Anthropic com chave criptografada via **DPAPI** (`DataProtectionScope.CurrentUser`). |
| LAN Drop (`EcosystemServices.cs`) | **Desligado** (`LanDrop = false`) | Quando ligado, abre `TcpListener(IPAddress.Any)` nas portas `52070–52079` em **HTTP puro**. Protegido por PIN de 6 dígitos (CSPRNG + `FixedTimeEquals`), bloqueio por IP após 5 erros (1 min), limite de 8 GB, aceite manual no notch (timeout 60s) e sanitização de nome (`SafeName`). |
| Live Activity API (`ActivityServices.cs`) | Local | Named pipe `\\.\pipe\CrestLiveActivity` criado com **`PipeOptions.CurrentUserOnly`** e limite de 16 KB por linha. |
| Clipboard (`ClipboardService.cs`) | Ligado (`ClipboardHistory = true`) | Respeita `ExcludeClipboardContentFromMonitorProcessing`, `Clipboard Viewer Ignore` e `CanIncludeInClipboardHistory = 0` (gerenciadores de senha). Máx. 80 itens não fixados; imagens só em memória se não fixadas. |
| Registro | Somente `HKCU` | Escrita apenas em `HKCU` para iniciar com o Windows (`Run`); leitura para status de privacidade. |
| `Process.Start` | Seguro | Abertura de URLs/arquivos via shell, `explorer.exe /select`, `netsh wlan show interfaces` (leitura de Wi-Fi em `SystemView.cs`), restart próprio e script do auto-update. |

## Build e Instalação

- CI (`.github/workflows/build.yml`) gera dois executáveis na release:
  - `Crest-win-x64.exe` (self-contained, não precisa de .NET 8 instalado)
  - `Crest-win-x64-small.exe` (precisa de .NET 8 Desktop Runtime)
- Como o exe não possui assinatura digital, o Windows SmartScreen pode exibir aviso na primeira execução.
- Para desinstalar: fechar pela bandeja, apagar o `.exe` e apagar `%AppData%\Crest`.
- **Recomendação no teste:** manter `AutoUpdateCheck` opcional (ou atualizar manualmente após conferir a release), deixar `LanDrop`, `Lyrics` e `AiProvider` desligados (já vêm desligados).
