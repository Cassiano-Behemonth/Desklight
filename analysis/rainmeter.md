# Análise — Rainmeter (`rainmeter/rainmeter`)

- **Repositório:** `https://github.com/rainmeter/rainmeter`
- **Commit analisado:** `2e812e1` (2026-12-30) — *CI: Include the branch name in build cache keys*
- **Licença:** GPLv2
- **Tamanho do clone (sem `.git`):** 15,62 MB (1.245 arquivos)

## Arquitetura e Segurança

- Motor maduro em **C++ / Win32** para widgets na área de trabalho.
- **Assinatura digital:** o instalador oficial baixado em `rainmeter.net` é assinado via **SignPath Foundation & SignPath.io**.
- **Privacidade:** segundo o README e o código-fonte do motor, não transmite nenhum dado por padrão. Acesso à rede só ocorre se uma skin carregada pelo usuário fizer isso (como o caso da skin `Weather` do `EveryThing-UI`).
- **Build:** `Version.h` é zerado no repositório (preenchido pelo script `Build/Build.ps1` no CI com Visual Studio + .NET Framework 4.7.1 Developer Pack + NSIS 3).
- **DLLs presentes no repo:** apenas 3 DLLs auxiliares do instalador NSIS em `RainLexer/Installer/` (`MoreInfo.dll`, `UAC.dll`, `XML.dll` — não assinadas no repo, não fazem parte do runtime do Rainmeter).
- **Plugins integrados no motor** (sem risco de DLL externa): `PowerPlugin`, `AudioLevel`, `QuotePlugin`, `RunCommand`, `ActionTimer`, `RecycleManager`, `Win7AudioPlugin`, `WiFiStatus`, `NowPlaying`, `CoreTemp`, etc.

## Cuidados ao Usar com `EveryThing-UI`

- O Rainmeter executa skins `.ini` com `Plugin=RunCommand`, que podem rodar qualquer comando no contexto do seu usuário — por isso a auditoria das skins (feita em [`EveryThing-UI.md`](file:///c:/Users/cassi/Desktop/win/analysis/EveryThing-UI.md)) é essencial.
- Para o teste leve, recomendamos usar o **instalador oficial assinado** do Rainmeter e carregar apenas 3–4 skins nativas do `EveryThing-UI`.
- **Desinstalação:** Configurações > Aplicativos (remove o programa; para limpar skins/configs, remover `Documents\Rainmeter` e `%AppData%\Rainmeter` se desejar).
