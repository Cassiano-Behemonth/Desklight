# Análise — EveryThing-UI (`Prince-1652/EveryThing-UI`)

- **Repositório:** `https://github.com/Prince-1652/EveryThing-UI`
- **Commit analisado:** `6b671d3` (2026-11-29) — *docs: move EveryThing-UI title above hero image in README*
- **Licença:** MIT (`Copyright (c) 2026 Prince-1652`)
- **Tamanho do clone (sem `.git`):** **317,76 MB** (1.175 arquivos)

## Distribuição de Tamanho

Quase todo o peso vem de imagens estáticas em `@Resources`:

- `@Resources/Images/` — **289,48 MB** (1.029 arquivos)
  - `hamster/` — 79,42 MB (239 frames)
  - `robo/` — 75,83 MB (239 frames)
  - `dog/` — 73,84 MB (239 frames)
  - `cat/` — 58,08 MB (239 frames)
  - `Taskbar/` — 0,06 MB (60 ícones)
- `@Resources/Wallpaper/` — **27,52 MB** (6 arquivos; `4.png` sozinho tem **21,42 MB**)
- `@Resources/Fonts/` — **0,26 MB** (7 fontes)
- `@Resources/Plugins/` — **0,19 MB** (2 DLLs)
- Todos os arquivos `.ini`, `.ps1`, `.vbs` somados: **< 0,25 MB**.

## Auditoria de Binários e Scripts

### 1. DLLs de terceiros pré-compiladas (não assinadas)
- `@Resources/Plugins/64bit/MediaPlayer.dll` (103 KB)
  - Assinatura: `NotSigned`
  - Metadata: `Product=Rainmeter`, `FileDesc=MediaPlayer Rainmeter plugin`, `Version=1.4.0.0`, sem `CompanyName` nem link de código-fonte no repo.
  - SHA-256: `88D3A528A351570C98C5539B8A57765D432E4874ABE0D51EBF51507B9817CC8B`
- `@Resources/Plugins/32bit/MediaPlayer.dll` (89,5 KB)
  - Assinatura: `NotSigned`
  - SHA-256: `0FE4570255DC4BFF3D9503C6BFFB0610A679F68F30B861058F064579E980F722`
- **Atenção:** essas DLLs só são usadas pelas skins em `Player/`. Como o **Crest** já fornece controle de mídia SMTC, você pode **não carregar** (e no empacotamento até remover) `Player/` e `@Resources/Plugins/`.

### 2. Comando PowerShell codificado em Base64 (`Weather-Dark.ini` / `Weather-Light.ini`)
Ambos executam:
`powershell -NoProfile -WindowStyle Hidden -EncodedCommand ...`

Conteúdo decodificado (UTF-16LE):
```powershell
$ProgressPreference = 'SilentlyContinue';
$loc = Invoke-RestMethod 'http://ip-api.com/json';
$url = 'https://api.open-meteo.com/v1/forecast?latitude=' + $loc.lat + '&longitude=' + $loc.lon + '&current_weather=true';
$w = Invoke-RestMethod $url;
[Console]::Out.Write(('{0}|{1}' -f $w.current_weather.temperature, $w.current_weather.weathercode))
```
- **Avaliação:** benigno (não é malware), porém tem dois problemas práticos:
  1. Usa **`http://ip-api.com/json`** (HTTP sem criptografia) para descobrir localização via IP automaticamente.
  2. O padrão `powershell -WindowStyle Hidden -EncodedCommand` costuma gerar **falso positivo em antivírus/EDR**.
- **Recomendação:** não carregar `Weather` (use o widget de clima do **Crest**, que é HTTPS e sem geolocalização automática).

### 3. Scripts PowerShell e VBScript legíveis (todos benignos)
- `Photos/Photo 1..4/ChoosePhoto.ps1` (1,8 KB cada): abre `OpenFileDialog` para escolher uma imagem, apaga imagens antigas **na própria pasta da skin** e copia a nova como `Photo.<ext>`, depois envia `!Refresh` ao Rainmeter.
- `Taskbar/LaunchSmart.ps1` (1,0 KB): abre app do Menu Iniciar (`youtube`, `whatsapp`, `terminal`, `browser`) ou URL de fallback (`youtube.com`, `web.whatsapp.com`, `google.com`).
- `Taskbar/WinKey.ps1` (1,4 KB): usa `keybd_event` para simular `Ctrl+Esc`, `Win+S`, `Win+A`, `Win+Tab`, `Win+N`, `Win+B+Enter`.
- `Taskbar/RunSilent.vbs` (0,7 KB): encapsula a chamada dos scripts acima via `powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File ...` (pode incomodar AV heurístico).

### 4. Uso de `RunCommand` / polling em PowerShell
| Skin | Frequência | Comando | Impacto |
| --- | --- | --- | --- |
| `Utilities/Airplane/*.ini` | A cada **5s** (`Update=1000`, `UpdateDivider=5`) | `powershell.exe` lendo `HKLM\...\SystemRadioState` | Overhead desnecessário |
| `Utilities/Bluetooth/*.ini` | A cada **5s** (`Update=1000`, `UpdateDivider=5`) | `powershell.exe` checando `Get-Service bthserv` | Overhead desnecessário |
| `System Status/*.ini` | A cada **60s** | 2× `powershell.exe` (`Get-CimInstance Win32_LogicalDisk`) | Moderado / dispensável se Crest já mostra disco |
| `Weather/*.ini` | A cada **30 min** (`1800s`) | `powershell.exe -EncodedCommand` (HTTP + HTTPS) | Baixo, mas desaconselhado |

## Skins Seguras e Leves (Recomendadas p/ Teste com Crest + TranslucentTB)

- **Usar (sem PowerShell, sem DLL de terceiros):** `Clock`, `Clock Analog`, `Clock Digital`, `Date`, `Calendar`, `Battery`, `Utilities/WiFi` (`WiFiStatus` nativo), `Utilities/Volume` (`Win7AudioPlugin` nativo), `Utilities/RecycleBin` (`RecycleManager` nativo), `Audio Visualizer` (`AudioLevel` nativo — opcional, observar CPU).
- **Evitar / Pular no teste:** `Taskbar` (conflita com TranslucentTB), `Player` (redundante + DLL não assinada), `Weather` (HTTP + `-EncodedCommand`), `Pet` (287 MB), `Utilities/Airplane`, `Utilities/Bluetooth` (PowerShell a cada 5s).
