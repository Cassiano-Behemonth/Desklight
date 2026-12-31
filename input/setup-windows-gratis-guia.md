# Setup estilo Setupy, só com coisa grátis

Montado para o Dell G15 do Cass (Ryzen 5 5600H, RTX 3050 4 GB, 16 GB RAM).
Ordem de instalação pensada para ir vendo resultado a cada passo e parar quando ficar bom. Não precisa instalar tudo.

## 1. Notch com música no topo (o destaque do vídeo)

Escolha UM dos dois:

### Opção A: Crest (recomendado, mais leve)
- O que faz: notch preto no topo, música com capa, equalizador e cor do álbum, widgets de relógio, clima e bateria. Nativo, sem Electron, sem telemetria, licença MIT.
- Download: https://github.com/rishii-hub/crest/releases/latest
- Instalação: baixe o `Crest-win-x64.exe`, é um arquivo só, sem instalador e sem precisar instalar .NET. Como é projeto pequeno sem assinatura digital, o Windows pode mostrar aviso de segurança; confira a origem na release oficial e decida com calma antes de executar.
- Depois: passe o mouse no notch para abrir; ícone na bandeja do sistema para ajustes.

### Opção B: Islet (mais completo)
- O que faz: música com capa e cor do álbum, notificações, bateria, área de transferência, timer e busca. Open source, mas usa Electron (mais pesado que o Crest).
- Download: https://github.com/goprocker/Islet/releases/latest
- Instalação: baixe o `Islet-Setup-*.exe` e instale, com o mesmo cuidado de origem da opção A.

## 2. Widgets na área de trabalho (relógio, clima, tarefas, CPU/RAM)

### Rainmeter
- Download oficial: https://www.rainmeter.net/
- Instalação: instalador normal, assinado. Marque para iniciar com o Windows se quiser os widgets sempre.
- Suite pronta estilo Nothing OS (player, visualizador, calendário, sistema): https://github.com/Prince-1652/EveryThing-UI/releases/latest
  - Baixe o arquivo `.rmskin` da release, dê dois cliques para instalar no Rainmeter.
  - No gerenciador do Rainmeter, carregue só os widgets que quiser e arraste para onde quiser.
  - Cuidado: redimensionar os widgets dessa suite pode quebrar o layout deles.
- Skins avulsas: prefira GitHub de autores ativos ou o fórum oficial do Rainmeter. Skin com plugin DLL é código rodando no seu PC, trate como programa.

## 3. Barra de tarefas (transparente, flutuante, centralizada)

### Windhawk
- Download oficial: https://windhawk.net/
- Instalação: instalador normal. Dentro do app, procure os mods de barra de tarefas (taskbar styler, transparência, ícones centralizados) e instale um de cada vez, testando.
- Atenção: os mods do Windhawk injetam código nos programas que modificam, é assim que ele funciona. Instale só mods populares e bem avaliados, um por vez. Depois de atualização grande do Windows, um mod pode quebrar até o autor corrigir; se a barra ficar estranha, desative o mod no Windhawk.

### Alternativa simples: TranslucentTB
- Só deixa a barra transparente, sem mod nenhum.
- Download: Microsoft Store (procure "TranslucentTB") ou https://github.com/TranslucentTB/TranslucentTB/releases/latest

## 4. Wallpaper animado (opcional)

### Lively Wallpaper
- Grátis e open source. Instale pela Microsoft Store (procure "Lively Wallpaper"), é o caminho mais simples e sem aviso do SmartScreen.
- Aceita vídeo, GIF e página web como papel de parede. No seu G15 roda tranquilo; se notar consumo em jogo, ative a pausa automática quando um app está em tela cheia, nas configurações do Lively.

## Ordem sugerida no seu caso

1. Crest (notch + música) — 2 minutos, já dá a cara do vídeo.
2. Rainmeter + EveryThing-UI (widgets) — escolha 3 ou 4 widgets, não todos.
3. TranslucentTB ou Windhawk (barra) — comece pelo TranslucentTB, Windhawk só se quiser ir além.
4. Lively Wallpaper — se quiser o fundo animado.

## Para desfazer tudo

- Crest: feche o app e apague o exe.
- Islet, Rainmeter, Windhawk, TranslucentTB, Lively: desinstale em Configurações > Aplicativos. Os mods do Windhawk somem junto com ele; os widgets do Rainmeter também.
- Nada aqui altera arquivos do sistema de forma permanente.

## Segurança, resumo honesto

- Baixe só dos links oficiais acima. Site de download de terceiros é onde mora o problema.
- Projetos pequenos open source podem não ter assinatura digital. Confira que o arquivo veio da release oficial do GitHub e leia qualquer aviso do Windows antes de decidir executar.
- Windhawk é o item que pede mais critério: cada mod é código de um autor diferente rodando dentro do Explorer. Um de cada vez, só os populares.
