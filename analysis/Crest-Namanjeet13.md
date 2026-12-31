# Análise — Crest (`Namanjeet13/Crest`)

- **Commit:** `6faccd2` (2026-11-24) · **Release:** `v1.0.4` · **Licença:** MIT
- **Stack:** C# / WPF / .NET 8 (runtime incluído) · **Instalador:** `CrestSetup-1.0.4.exe`, 82.491.904 bytes, por usuário (sem admin)
- **SHA-256:** `3CAE270E4AC12F66C94B532EDA014279FBBF4D8BCB3FC0E7BE8C9F6E2C18607E` (igual ao publicado no GitHub)
- **Assinatura Authenticode:** não assinado.
- **Adoção:** projeto novo, 1 estrela e 6 commits na data da análise.

**Alcance desta análise:** leitura do instalador, do atualizador e buscas pontuais no código. O binário não foi executado nem comparado com o código-fonte.

| Ponto | O que foi visto |
| --- | --- |
| Privilégio | `asInvoker` |
| Telemetria | Nenhuma encontrada nas buscas |
| Rede | Atualização no GitHub **e busca de capas no iTunes** (`FindMissingArt`, ligado por padrão; envia título e artista). O README cita só a atualização |
| Atualização | Automática por padrão; confere o SHA-256 antes de executar |
| Registro | `HKCU` (inicialização e entrada de desinstalação) |
| Outros apps | Controles do Discord por UI Automation |
| Conflito | Usa a mesma pasta e o mesmo `%AppData%\Crest` do Crest do perfil Leve; o setup desinstala um antes de instalar o outro |
