# Análise — TranslucentTB (`TranslucentTB/TranslucentTB`)

- **Repositório:** `https://github.com/TranslucentTB/TranslucentTB`
- **Commit analisado:** `62276f0` (2026-11-24) — *Update store-listing.csv*
- **Licença:** GPLv3
- **Tamanho do clone (sem `.git`):** 3,74 MB (410 arquivos)

## Arquitetura e Funcionamento

- Utilitário nativo leve em **C++ / WinRT / XAML** (poucos MB de RAM, CPU quase zero).
- Módulos principais:
  - `TranslucentTB/` — app de bandeja, gerenciador de configuração e UI (`ColorPicker`).
  - `ExplorerHooks/` — DLL injetada via `SetWindowsHookEx(WH_CALLWNDPROC, ...)` que faz detour de `SetWindowCompositionAttribute` (carregada de `System32` com `LOAD_LIBRARY_SEARCH_SYSTEM32`).
  - `ExplorerTAP/` — DLL injetada via `SetWindowsHookEx(WH_CALLWNDPROC, ...)` para integração XAML na barra do Windows 11 (`Windows.UI.Xaml.dll`).
- **Correção importante sobre o guia:** o guia diz "sem mod nenhum" (o que é verdade no sentido de você não precisar instalar mods de terceiros como no Windhawk), mas tecnicamente o TranslucentTB **também injeta suas próprias DLLs no `explorer.exe`** para controlar a transparência/cor da barra de tarefas. A diferença é que o código é único, focado só nisso e amplamente revisado.

## Segurança e Privacidade (Auditado no Código)

- **Rede / Telemetria:** nenhuma chamada HTTP/WinHttp/socket encontrada no código. Os únicos links no código são documentação (`TranslucentTB.github.io`), Liberapay e Discord, abertos só ao clicar no menu.
- **Permissões (`AppPackage/Package.appxmanifest`):** `runFullTrust` + `windows.startupTask` (padrão para apps desktop empacotados via MSIX na Store).
- **Binários no repositório:** nenhum (apenas 5 scripts PowerShell de pipeline em `.azp/scripts/`).
- **Antivírus:** o próprio README alerta que alguns AVs dão falso positivo por causa do hook no Explorer.

## Compatibilidade com Este PC

- Seu ambiente reportou **Windows 11 Build `26300.10251` (`26H2`, x64)**.
- A versão **portátil** (`TranslucentTB.zip`) funciona no **Windows 11** (não no Windows 10), então ambas as opções (**Microsoft Store** ou **portátil**) servem aqui.
- **Recomendação:** para o teste e uso contínuo, a **Microsoft Store** é mais prática (assinada, atualiza em segundo plano e costuma reduzir falso positivo de AV). Se quiser empacotar tudo em uma pasta portátil depois, o `.zip` da release também funciona.
- **Compatibilidade com o resto do setup:** não conflita com **Crest** nem com os widgets de desktop do **Rainmeter** — apenas **não** ative a skin `Taskbar` do `EveryThing-UI`.
