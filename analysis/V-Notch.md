# Análise — V-Notch (`w0otdev/V-Notch`)

- **Commit:** `0e06018b` (2026-12-29) · **Release:** `v2.7.1` · **Licença:** Apache 2.0
- **Stack:** Rust nativo · **Instalador:** `V-Notch-Setup.exe`, 35.615.966 bytes, NSIS por usuário (sem admin)
- **SHA-256:** `82C63C68DC961CFCF0DFB75669CC1070765E6E72019289E5F9475027977BE491` (igual ao publicado no GitHub)
- **Assinatura Authenticode:** não assinado.

**Alcance desta análise:** leitura da documentação e buscas pontuais no código. O binário não foi executado nem comparado com o código-fonte, e o código não foi revisado por inteiro.

| Ponto | O que foi visto |
| --- | --- |
| Privilégio | `asInvoker`; instala em `%LOCALAPPDATA%\Programs\V-Notch` |
| Telemetria | A política de privacidade declara nenhuma (não verificado em tráfego) |
| Rede | Atualização e checagem de integridade no GitHub (ligadas por padrão), capas e letras; clima, IA e modelos de tradução são opcionais; o Canvas do Spotify vem ligado (ver abaixo) |
| Gancho global | `WH_KEYBOARD_LL` (busca em `Alt+Space`) |
| Atualização | Manifesto assinado (ECDSA P-256) segundo a política; instalar é ação do usuário |
| Atenção | A ponte opcional de limites do Claude Code grava um comando `powershell -ExecutionPolicy Bypass -EncodedCommand` na configuração; deixar desligada |
| Atenção | Traz funções que alteram rede (DNS, adaptadores) pelo Control Center |

## Padrões agressivos de fábrica (lidos no código)

- Spotify Canvas vem **ligado e marcado como aceito** (`model.rs:773-775`), embora a política diga desligado; envia o link da faixa a `canvasdownloader.com` (`spotify_canvas.rs:587`).
- Lê notificações de outros apps, grava histórico de cópias (30 dias) e log de diagnóstico.
- Inicia com o Windows (desmarcável no instalador). `/S` não instala em silêncio; `uninstall.exe /S` apaga também os dados.

## O que o setup faz

Antes do instalador, se ainda não houver `%LOCALAPPDATA%\V-Notch\NativePreview\settings.json`, grava um com Canvas, notificações, histórico de cópias e log desligados. **Ainda não testado com o app:** confira nas configurações depois de instalar.
