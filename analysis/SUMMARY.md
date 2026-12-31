# Análise Consolidada — Perfis de Setup (Estilo Setupy)

Análise estática realizada sobre os clones locais (`--depth 1`) dos repositórios para o Dell G15 (Ryzen 5 5600H, RTX 3050 4 GB, 16 GB RAM).

> **Ambiente detectado:** Windows 11 Build `26300.10251` (`26H2`, x64) · `git 2.45.1` · `Python 3.12.10` · `Node v24.16.0` · sem `.NET SDK` instalado.

## 1. Visão Geral

| Repositório | Papel | Stars / Release mais recente | Stack | Licença | Tamanho (sem `.git` / asset) | Assinatura (Release oficial) |
| --- | --- | --- | --- | --- | --- | --- |
| [`crest`](crest.md) | Notch + música + utilitários | 50 ★ · `v1.8.2` (`da1d1d8`) | C# / WPF / .NET 8 | MIT | 9,83 MB / small (28,16 MB) · full (70,55 MB) | Não assinado (SmartScreen avisa) |
| [`Islet`](Islet.md) | Notch completo (+ mixer por app + OBS) | 20 ★ · `v2.6.21` (`96de0d9`) | Electron `45.8.2` | MIT | 62,3 MB / `Islet-Setup-2.6.21.exe` (113,38 MB) | Não assinado (UAC + firewall) |
| [`EveryThing-UI`](EveryThing-UI.md) | Suite de skins Nothing OS | 93 ★ · `1.5` (`6b671d3`) | Rainmeter `.ini` + PS1/VBS + DLL | MIT | 317,76 MB / `.rmskin` (**331,79 MB**) | `MediaPlayer.dll` não assinada |
| [`TranslucentTB`](TranslucentTB.md) | Barra de tarefas transparente | 21.335 ★ · `2026.4` (`62276f0`) | C++ / WinRT / XAML | GPLv3 | 3,74 MB / portátil x64 (1,73 MB) | Assinado na Microsoft Store |
| [`rainmeter`](rainmeter.md) | Motor dos widgets na área de trabalho | 6.296 ★ · `v5.0.3.5430` (`2e812e1`) | C++ / Win32 | GPLv2 | 15,62 MB / `Rainmeter-5.0.3.exe` (1,52 MB) | Assinado (SignPath Foundation) |

## 2. Matriz de Segurança e Privacidade

| Repositório | Privilégio | Rede / Telemetria por padrão | Binários / Scripts embutidos | Hook / Injeção no Windows | Risco geral |
| --- | --- | --- | --- | --- | --- |
| **Crest** | `asInvoker` (sem admin) | Só checagem de atualização em `api.github.com` (desligável). Clima (Open-Meteo HTTPS), letras (LRCLIB), IA e LAN Drop são opt-in/sob demanda. | Nenhum no repo (só `packaging/build-msix.ps1`). | Nenhum. Usa APIs Win32 padrão (`RegisterHotKey`, `AddClipboardFormatListener`, `SetWindowDisplayAffinity`, pipe local `CurrentUserOnly`). | **Baixo** — código limpo e transparente. |
| **Islet** | **Admin / UAC** (`perMachine`) | **Telemetria PostHog ligada por padrão** (3 eventos mínimos: start/update/quit para `eu.i.posthog.com`). | Nenhum binário no repo; scripts `.ps1` internos em runtime (`mixer.ps1`, `media.ps1`, etc.). | Adiciona regra de firewall (`Islet Phone drop`, rede privada) e oculta `ShowBanner` no registro enquanto roda (restaura ao sair). | **Baixo-médio** — mais invasivo/pesado que o Crest, mas open source MIT transparente. |
| **EveryThing-UI** | Usuário (roda via Rainmeter) | Skin `Weather` chama `http://ip-api.com/json` (**HTTP puro**) + `https://api.open-meteo.com` a cada 30 min. Demais skins são offline. | **2 DLLs não assinadas** (`MediaPlayer.dll` 32/64-bit), 4× `ChoosePhoto.ps1`, `LaunchSmart.ps1`, `WinKey.ps1`, `RunSilent.vbs`. | `Weather` usa PowerShell `-EncodedCommand` oculto (benigno, decodificado); `RunSilent.vbs` usa `-ExecutionPolicy Bypass -WindowStyle Hidden`. | **Baixo-médio** — nenhum código malicioso encontrado, mas há má higiene (`-EncodedCommand`, HTTP puro e DLL de origem não documentada). |
| **TranslucentTB** | Usuário (MSIX / portátil) | **Nenhuma** rede em background (zero chamadas HTTP no código). | Nenhum binário no repo (apenas scripts de CI em `.azp/`). | **Sim**: injeta `ExplorerHooks` / `ExplorerTAP` no `explorer.exe` via `SetWindowsHookEx(WH_CALLWNDPROC)` e detour em `SetWindowCompositionAttribute`. | **Baixo** — projeto amplamente auditado e popular; exige apenas atenção após grandes updates do Windows (você está no `26H2` build `26300`). |
| **Rainmeter** | Instalador normal (admin p/ `Program Files`) | **Nenhuma** por padrão (só skins que o usuário carregar). | 3 DLLs auxiliares NSIS em `RainLexer/Installer` (não assinadas no repo). | Nenhum. | **Baixo** — maduro, assinado pela SignPath Foundation. |

## 3. Conflitos, Sobreposições e Otimização (Uso Conjunto)

Como os 4 componentes vão rodar juntos no Dell G15, estes pontos evitam conflito e gasto desnecessário de CPU/RAM/disco:

1. **Não carregue a `Taskbar` do EveryThing-UI:** ela foi feita para substituir visualmente a barra do Windows (e pede auto-hide ou Windhawk), conflitando diretamente com o **TranslucentTB**.
2. **Não carregue `Player` do EveryThing-UI:** o **Crest** já entrega controle de mídia SMTC + capa + equalizador. Pular o `Player` evita redundância **e** evita carregar a `MediaPlayer.dll` não assinada.
3. **Não carregue `Weather` do EveryThing-UI:** o **Crest** já tem clima via **HTTPS** com cidade manual. Pular o `Weather` evita o PowerShell com `-EncodedCommand` e a consulta `http://ip-api.com/json` em texto plano.
4. **Cuidado com `Utilities\Airplane` e `Utilities\Bluetooth`:** ambos disparam `powershell.exe` a cada **5 segundos** (`Update=1000`, `UpdateDivider=5`). Em jogos ou bateria, isso gera overhead bobo — o `System Status` também dispara 2 `powershell.exe` a cada **60 segundos**.
5. **Economize ~287 MB de disco no EveryThing-UI:** das 317,76 MB do repo, **289,48 MB** são quadros PNG dos pets (`hamster`, `robo`, `dog`, `cat`) e **27,52 MB** são wallpapers (`4.png` tem 21,42 MB). Na etapa de empacotamento, dá para gerar uma instalação enxuta sem as pastas de pets/wallpapers não usados.

## 4. Perfil Recomendado para o Teste Inicial

- **Crest** (`Crest-win-x64.exe` standalone, já que não há `.NET SDK` — ou conferir se há .NET 8 Desktop Runtime para usar a versão `-small.exe`): notch no topo com música, volume/brilho, timer e clima (HTTPS).
- **TranslucentTB** (Microsoft Store ou `TranslucentTB.zip` portátil — compatível com seu Windows 11 Build `26300`): barra de tarefas transparente (`Clear` ou `Acrylic`).
- **Rainmeter** (instalador oficial assinado) + **apenas 3–4 widgets leves do EveryThing-UI**:
  - `Clock` / `Clock Analog` / `Clock Digital`
  - `Date` ou `Calendar`
  - `Battery` (sem PowerShell, usa `PowerPlugin` nativo)
  - `Utilities\Volume` ou `Utilities\WiFi` (usam plugins nativos do Rainmeter, sem PowerShell)
  - *(opcional)* `Audio Visualizer` (usa `AudioLevel` nativo; desligue se notar uso extra de CPU em jogos)

## 5. Próxima Etapa (quando quiser empacotar)

Na hora de montar o pacote de instalação em `integrated/` + `dist/`:
- Definir se o **TranslucentTB** e o **Rainmeter** serão instalados via **Microsoft Store / winget** ou baixados das releases oficiais.
- Decidir se o **EveryThing-UI** será empacotado enxuto (sem `Pet/`, `Weather/`, `Player/`, `Taskbar/` e sem `MediaPlayer.dll`) ou completo via `.rmskin`.
- Gerar um script PowerShell único de instalação, verificação de hash SHA-256, atalhos de inicialização e desinstalação limpa.
