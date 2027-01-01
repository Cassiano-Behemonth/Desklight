# Desklight

Organização, auditoria de segurança e instaladores PowerShell para customização do Windows 11, com **3 perfis** (`leve`, `medio` e `completo`) que **já abrem os apps automaticamente ao terminar a instalação**.

<p align="center"><img src="docs/images/tema-neon.png" alt="Tema Neon City com widgets e dock" width="100%"></p>

| Japão Feudal | Janela do setup |
| --- | --- |
| <img src="docs/images/tema-feudal.png" alt="Tema Japão Feudal"> | <img src="docs/images/setup-ThemePanel.png" alt="Escolha do visual"> |

| O que instalar | Escolha do notch |
| --- | --- |
| <img src="docs/images/setup-StepMode.png" alt="Primeira etapa"> | <img src="docs/images/setup-ProfilePanel.png" alt="Perfis Leve, Médio e Completo"> |

<sub>Imagens geradas pela prévia do setup, com clima, sistema, música e tarefas de exemplo. O notch é um desenho simplificado (Neon City: perfil Médio; Japão Feudal: perfil Completo), não a aparência exata de cada app.</sub>

## Os 3 perfis disponíveis

| Perfil | Notch | Peso do notch | Extras / Requisitos | Abre ao finalizar? |
| --- | --- | --- | --- | --- |
| **`leve`** | **Crest small** (`v1.8.2`) | **28,16 MB** | Nativo WPF/.NET 8 — requer **.NET 8 Desktop Runtime** (instalado via `winget` se faltar). Zero telemetria. | ✅ Sim |
| **`medio`** | **V-Notch** (`v2.7.1`) | **35,6 MB** | Rust nativo: letras, mixer por app, arquivos, histórico de cópias e busca. Usa gancho global de teclado. | ✅ Sim |
| **`completo`** | **Crest do Namanjeet13** (`v1.0.4`) | **82,5 MB** | Sem .NET. Controles do Discord e widgets no notch. Atualiza sozinho e busca capas no iTunes. | ✅ Sim |

Os 3 perfis incluem:
- **Rainmeter** (`v5.0.3`, GPLv2, instalador oficial assinado)
- **EveryThing-UI (Slim)** (MIT, reduzido de **317,76 MB** → **400,4 KB**, sem DLLs externas, sem `-EncodedCommand`, sem polling PowerShell)
- **TranslucentTB** (`2026.4`, GPLv3, barra transparente)

> O instalador garante que **Crest** e **V-Notch** nunca rodam ao mesmo tempo (evita dois notches empilhados). Use `-NoLaunch` se quiser instalar sem abrir os apps automaticamente.

## Janela do setup

É o jeito mais fácil de instalar. Com a pasta do projeto já no seu PC (baixada em **Code > Download ZIP** e extraída, ou clonada):

1. Abra a pasta no **Explorador de Arquivos do Windows**.
2. Dê dois cliques no arquivo **`Setup.cmd`** (pode aparecer só como **Setup**, do tipo "Script de Comando do Windows").

> **Está no VS Code, Antigravity ou outro editor?** Ali, clicar no arquivo só mostra o código. Abra o terminal do editor na pasta do projeto e rode `.\Setup.cmd`, ou clique com o botão direito no arquivo e escolha a opção de mostrar no Explorador de Arquivos.

A janela guia em etapas, uma decisão por tela (o que instalar, visual, cidade, notch e revisão), pulando as que não se aplicam. Status e desinstalação ficam no rodapé (modo escuro ou claro). A opção **Apenas simular** mostra o que seria feito sem alterar o PC.

## Como usar

Clone o repositório e entre na pasta:

```powershell
git clone https://github.com/Cassiano-Behemonth/Desklight.git
cd Desklight
```

Se o Windows bloquear a execução de scripts, libere apenas para a janela atual do PowerShell:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned
```

Simule primeiro, sem alterar nada no PC:

```powershell
.\integrated\scripts\install.ps1 -Profile leve -DryRun
```

Depois instale:

```powershell
# Menu interativo
.\integrated\scripts\install.ps1

# Ou direto por perfil: leve, medio ou completo
.\integrated\scripts\install.ps1 -Profile leve
```

Para conferir o status ou desinstalar:

```powershell
.\integrated\scripts\status.ps1

# Básico: fecha os apps e remove o Crest, o atalho e as skins
.\integrated\scripts\uninstall.ps1

# Também remove os dados do Crest, o V-Notch, o Rainmeter e o TranslucentTB
.\integrated\scripts\uninstall.ps1 -RemoveCrestData -UninstallApps
```

## Temas

| Tema | Visual |
| --- | --- |
| `neon` | Cidade cyber com chuva e carros voadores |
| `feudal` | Japão feudal com pétalas, lanternas e pássaros |

O tema também cria um **dock** próprio (WPF, `winbar.ps1`) em cada monitor, com apps fixos, os apps abertos em tempo real, pesquisa de apps e arquivos (a do próprio Windows, sem gastar memória a mais), controles de voz do Discord durante chamadas (funcionam com o Discord em português ou inglês), controles de música, ícones ocultos (a setinha da barra do Windows), rede, volume, bateria e relógio. Com o botão direito em um app aparecem as funções dele (nova janela, janela privada, pastas e arquivos recentes: a mesma lista da barra do Windows), além de **fixar** ou **desafixar** do dock e fechar. Para fixar um app, abra-o e clique nele com o botão direito, ou arraste-o para o meio dos fixos. Para mudar a ordem, **arraste** os ícones: ela vale para todos os monitores. As escolhas continuam valendo ao trocar de tema. Com o botão direito em uma área vazia do dock dá para restaurar os apps originais. As cores dele saem do wallpaper em uso (inclusive um seu). A barra de tarefas fica invisível, inclusive ao apertar a tecla Windows (o `winbar.ps1` inicia com o Windows), e o dock fica sempre visível, ou só quando o mouse encosta na borda de baixo daquela tela, se você ligar **Ocultar automaticamente** (nesse mesmo menu da área vazia). A caixa de pesquisa da barra é desligada enquanto o dock está ativo, para a busca abrir com campo próprio, e volta ao removê-lo; `-NoDock` (ou o interruptor na janela) mantém a barra.

<p align="center"><img src="docs/images/dock-menus.png" alt="Dock com o menu do Edge (nova janela, desafixar, fechar) e o menu da área vazia (ocultar automaticamente, restaurar os apps fixos)" width="100%"></p>

<sub>Os dois menus do botão direito: em um app e em uma área vazia do dock. Na prática, abre um de cada vez.</sub>

Cada tema aplica: wallpaper (video no Lively Wallpaper, se instalado; senao imagem), widgets no Rainmeter (relógio com clima, sistema com GPU, tarefas marcáveis e botões de energia) e, sem o dock, a barra do Windows original pintada com a cor do tema via TranslucentTB. Com o dock a barra fica invisível, então o TranslucentTB é fechado e sai da inicialização do Windows para poupar memória; ele volta ao remover o tema ou usar `-NoDock`. Arte própria, sem assets de terceiros. O clima só funciona se você informar a cidade; ela é enviada ao Open-Meteo por HTTPS.

```powershell
& ".\integrated\scripts\theme.ps1" -Name feudal        # aplica
& ".\integrated\scripts\theme.ps1" -Name neon -City "Sua Cidade"
& ".\integrated\scripts\theme.ps1" -Revert             # volta ao wallpaper e à barra anteriores
& ".\integrated\scripts\uninstall.ps1" -Full           # desinstala os apps e apaga os arquivos
```

### Wallpaper próprio e edição nos widgets

- No instalador e na janela você escolhe o modelo do tema ou carrega seu arquivo (vídeo, gif ou imagem). Vídeo e gif precisam do Lively.
- Os modelos em vídeo são lidos de `integrated/theme/<tema>/video.mp4` (fora do Git, por serem de terceiros).
- Nos widgets: clique na cidade para trocar, no texto da tarefa para editar e na bolinha para marcar.

## Estrutura do repositório

- [`input/`](input/) — guia original de referência ([`setup-windows-gratis-guia.md`](input/setup-windows-gratis-guia.md)).
- [`analysis/`](analysis/) — auditoria estática de segurança, privacidade, binários e conflitos:
  - [`SUMMARY.md`](analysis/SUMMARY.md)
  - [`crest.md`](analysis/crest.md)
  - [`Crest-Namanjeet13.md`](analysis/Crest-Namanjeet13.md) (perfil Completo)
  - [`V-Notch.md`](analysis/V-Notch.md)
  - [`Islet.md`](analysis/Islet.md) (perfil antigo, substituído)
  - [`EveryThing-UI.md`](analysis/EveryThing-UI.md)
  - [`TranslucentTB.md`](analysis/TranslucentTB.md)
  - [`rainmeter.md`](analysis/rainmeter.md)
- [`integrated/`](integrated/) — manifesto (`manifest.json`), EveryThing-UI Slim (`skins/`) e scripts PowerShell (`scripts/`).
- `repos/` e `dist/` — ignorados no Git (clones locais de auditoria e pacotes `.zip` gerados).

## Segurança

- Nenhum binário de terceiros (`.exe`/`.dll`) é versionado neste repositório.
- Os downloads dos notches são validados por **tamanho exato e SHA-256**. O V-Notch e o Crest do Completo ficam fixos na versão analisada; o Crest small segue a última release, com fallback caso a API do GitHub esteja em rate limit (`403`).
- Todos os scripts `.ps1` são **100% ASCII** para compatibilidade total com Windows PowerShell 5.1 e PowerShell 7+.
- As skins em `integrated/skins/EveryThing-UI/` preservam a [licença MIT original](integrated/skins/EveryThing-UI/LICENSE) de Prince-1652. Cada projeto externo mantém sua própria licença (MIT, GPLv2, GPLv3).
