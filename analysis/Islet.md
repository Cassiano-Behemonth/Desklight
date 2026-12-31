# Análise — Islet (`goprocker/Islet`)

- **Repositório:** `https://github.com/goprocker/Islet`
- **Commit analisado:** `96de0d9` (2026-12-28) — *chore(site): point downloads to Islet 2.6.21*
- **Release mais recente:** `v2.6.21` (20 ★)
- **Asset oficial:** `Islet-Setup-2.6.21.exe` (**113,38 MB** / `118890156` bytes)
  - SHA-256: `7188E158EBDAA53A5F19B4F0C046365F5610D5C0C3E04685246E59B80DAB3E7A`
- **Licença:** MIT
- **Tamanho do clone (sem `.git`):** 62,3 MB (304 arquivos)

## Arquitetura e Recursos

- App desktop em **Electron `45.8.2`** (mais pesado em RAM/disco que o Crest).
- Nenhum binário pré-compilado (`.exe`, `.dll`, `.node`) dentro do repositório.
- Recursos extras frente ao Crest (mais próximos do vídeo de referência):
  - **Mixer de volume por aplicativo** (`src/mixer.ps1` persistente)
  - **Controles de gravação do OBS** via WebSocket v5 (`src/recording.js`)
  - **Notificações com ações** (*Open, Snooze, Dismiss, Reply*)
  - **Animação de buraco negro** ao conectar o carregador
  - Integrações opcionais: Spotify Web API, Phone Drop na rede local, Claude Code / Codex hooks e GitHub Actions (`gh`).

## Auditoria de Segurança e Privacidade (Código Real)

| Ponto | Detalhe verificado no código | Impacto |
| --- | --- | --- |
| Assinatura digital | **Não assinado** (`SECURITY.md` aguarda SignPath Foundation). | SmartScreen / Smart App Control pode avisar ou bloquear. |
| Instalação / Privilégio | NSIS `perMachine: true` → instala em `C:\Program Files\Islet\Islet.exe`. | Pede **UAC / Admin** na instalação. |
| Firewall (`build/installer.nsh`) | Adiciona regra de entrada **`"Islet Phone drop"`** (`profile=private`) para `Islet.exe`. | Removida na desinstalação. |
| Telemetria (`src/posthog-logs.js`) | **Ligada por padrão** via OpenTelemetry → `https://eu.i.posthog.com/i/v1/logs`. | Envia **3 eventos mínimos** (`islet_started` com versão/SO/Electron, `update_downloaded` e `islet_quitting`), sem conteúdo do usuário nem tokens. |
| Registro (`src/notifications.js`) | Altera temporariamente `ShowBanner` via `reg import` para ocultar banners nativos do Windows enquanto o Islet roda. | Restaura ao fechar (salva backup/journal em disco antes). |
| Servidor local | Hooks em `127.0.0.1:47321` (se Claude Code / Codex estiver ativado). Phone Drop abre servidor HTTP local quando ativado. | Apenas rede local/loopback. |
| Processos PowerShell | Mantém `mixer.ps1` (`serve`) e dispara `media.ps1`, `system.ps1`, `radios.ps1`, `quickset.ps1`. | Maior consumo de RAM/processos que o Crest. |

## Recomendação

- Use o perfil **`islet`** se você realmente quiser **mixer por app + controles de OBS + notificações com ações** direto no notch.
- **Nunca** execute Crest e Islet juntos (evita dois notches empilhados no topo da tela).
- Se preferir **zero telemetria, zero admin e menor consumo**, fique nos perfis **`leve`** ou **`medio`** (Crest).
