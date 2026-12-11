# script-setup-inicial

Instala os meus programas depois de formatar o PC, usando o `winget`, e deixa o Windows ajustado
(tema, barra de tarefas, energia, monitores, remoção de bloatware).

## Uso

Abra o PowerShell e rode:

```powershell
Set-ExecutionPolicy Bypass -Scope Process -Force; irm https://raw.githubusercontent.com/BrenoRosa9/script-setup-inicial/main/install.ps1 | iex
```

Se o PowerShell não estiver como Administrador, o script abre outra janela já como Administrador
(é só aceitar o aviso do Windows). Ele também troca o PowerShell 7 pelo Windows PowerShell, porque
algumas partes (remover apps, ponto de restauração) só funcionam nele.

Pra simular sem instalar nem alterar nada, baixe o arquivo e rode `.\install.ps1 -DryRun`.

O script é idempotente: o que já estiver instalado ou aplicado é pulado, então dá pra rodar quantas
vezes quiser.

## Escolhendo o que fazer

Ao rodar, aparece um menu com uma **aba por categoria**:

- Programas: Desenvolvimento, Navegadores, Utilitários, Comunicação, Mídia, Jogos, Hardware
- Ajustes do Windows: Interface, Sistema, Extras
- **Revisar e confirmar**: lista tudo que foi marcado

**Tudo vem desmarcado.**

| Tecla | Ação |
|---|---|
| ← / → (ou Tab / Shift+Tab) | trocar de aba |
| ↑ / ↓ (Home, End, PgUp, PgDn) | mover dentro da aba |
| Enter ou Espaço | marcar/desmarcar (ou acionar o botão selecionado) |
| Botões **Marcar/Desmarcar todos desta aba** | marcam/desmarcam só a aba atual |
| `A` / `D` | marcam/desmarcam **tudo**, em todas as abas |
| `C` ou botão **Confirmar e começar** (na aba Revisar) | começa |
| Esc | sai sem fazer nada |

As abas mostram quantos itens estão marcados nelas, ex.: `Jogos (2)`. Os ajustes que já estão
valendo no PC aparecem com `(ja aplicado)`, e alguns mostram informação extra, como a taxa
atual dos monitores ou quantos apps indesejados foram encontrados.

Depois de confirmar, faz primeiro os ajustes e depois instala os programas, um por um. No fim mostra o
resumo e avisa com bipe + pop-up.

O menu precisa de um console de verdade (PowerShell ou Windows Terminal), não funciona no PowerShell ISE.

### Navegador padrão

Se algum navegador for marcado, aparece a opção **Navegador padrão** (na aba Navegadores e na aba
Revisar). Enter alterna entre os navegadores marcados e "não mudar".

O Windows não deixa nenhum programa trocar o navegador padrão sozinho (proteção desde o Windows 10).
Por isso, no fim o script abre **Configurações > Aplicativos padrão** direto na página do navegador
escolhido, e aí é só clicar em **Definir padrão**.

### Verificação de hardware

Os programas de hardware (NVIDIA App, Logitech G HUB, Onboard Memory Manager, Razer Synapse, Corsair iCUE) conferem se tem
algum dispositivo do fabricante no PC. Se não tiver, aparecem como `(nao detectado neste PC)` e o
"marcar todos" pula eles. Dá pra marcar na mão mesmo assim (ex.: pra instalar antes de ligar o periférico).

## Ajustes do Windows

### Interface

| Ajuste | O que faz |
|---|---|
| Ativar tema escuro | Tema escuro no Windows e nos apps |
| Desativar widgets | Desliga os Widgets (e "Notícias e interesses" no Win10) pela política do Windows |
| Desativar sugestões e anúncios | Sugestões no Iniciar e em Configurações, dicas, apps "sugeridos" que se instalam sozinhos, ID de anúncio, propaganda do OneDrive no Explorador |
| Remover itens desnecessários da barra de tarefas | Esconde a caixa de pesquisa (a tecla Windows + digitar continua pesquisando), Visão de Tarefas, Copilot e Chat do Teams |
| Desativar notificações promocionais | Tela de "boas-vindas" depois de atualizar, "termine de configurar seu PC", notificações de sugestões e avisos da conta Microsoft no Iniciar |

### Sistema

| Ajuste | O que faz |
|---|---|
| Plano de energia: Desempenho Máximo | Ativa o plano "Desempenho Máximo" (que vem escondido no Windows). Se o PC não tiver esse plano (alguns notebooks), usa "Alto desempenho" ou o modo "Melhor desempenho". Mantém os tempos de suspensão e de tela que já estavam configurados |
| Nunca suspender nem desligar a tela | Suspensão, hibernação e desligamento da tela em "Nunca" (na tomada e na bateria) |
| Taxa de atualização máxima | Coloca cada monitor na maior taxa (Hz) disponível na resolução atual. Se só aparecer 60 Hz, instale o driver de vídeo e rode de novo |
| Remover aplicativos pré-instalados indesejados | Remove a lista `$bloatware` (Notícias, Clima, Dicas, Solitaire, Copilot, Teams pessoal, Clipchamp, Candy Crush, TikTok, etc.) pra todas as contas e impede o Windows de reinstalar apps sugeridos |
| Ativar histórico da área de transferência | Liga o Win+V |

Ficam de fora da remoção de propósito: Loja, Fotos, Calculadora, Bloco de Notas, Paint, Terminal,
Ferramenta de Captura, Media Player, apps do Xbox (precisa pros jogos), novo Outlook, Edge e OneDrive.

### Extras

| Ajuste | O que faz |
|---|---|
| Criar ponto de restauração | Liga a Restauração do Sistema no disco C: e cria um ponto antes dos outros ajustes |
| Jogos | Modo de Jogo ligado e gravação em segundo plano (Game DVR) desligada |
| Agendamento de GPU acelerado por hardware | Liga o HAGS (precisa reiniciar; o Windows ignora se a placa não suportar) |
| Desativar aceleração do mouse | Mesmo que desmarcar "Aumentar precisão do ponteiro" |
| Tirar resultados da web da pesquisa | O Iniciar pesquisa só no PC, sem Bing |
| Impedir o Edge de rodar em segundo plano | Desliga o "aumento de inicialização" e o modo em segundo plano do Edge |
| Telemetria | Envia só os dados de diagnóstico obrigatórios |

### O que o script não faz, de propósito

Não desativa Windows Defender, firewall, UAC, Secure Boot nem Windows Update, e não mexe em serviços do
Windows. Esses "otimizadores" agressivos costumam quebrar coisas (atualizações, Store, notificações)
sem ganho real de desempenho.

## Logs e reinício

- Cada execução gera um log em `%LOCALAPPDATA%\script-setup-inicial\logs` (o caminho aparece no fim).
- Se um programa falhar, o script segue com os outros e mostra o motivo no resumo (ex.: "sem internet",
  "o app está aberto"). Se outro instalador estiver rodando, espera 30 s e tenta de novo uma vez.
- O script nunca reinicia no meio. Se algum programa ou ajuste pedir reinício, o pop-up do fim pergunta
  se quer reiniciar agora.

## Lista de apps

| Aba | Apps |
|---|---|
| Desenvolvimento | Git, VS Code, Cursor, Claude Code, .NET SDK 10, .NET Desktop Runtime 10, Node.js, Python 3.14, Temurin JDK 26, Oracle JDK 26, Navicat Premium Lite |
| Navegadores | Google Chrome, Opera GX |
| Utilitários | Notepad++, Listary, WinDirStat, 7-Zip, Lightshot, CPU-Z |
| Comunicação | Discord, WhatsApp (Store), Telegram Desktop, Outlook, Go Live (GitHub) |
| Mídia | Spotify |
| Jogos | Steam, Epic Games, EA app, Rockstar Launcher, Ubisoft Connect, Java 8, Content Manager (Assetto Corsa) |
| Hardware | MCHOSE HUB, NVIDIA App (Store), Logitech G HUB, Logitech Onboard Memory Manager, Razer Synapse 4, Corsair iCUE 5 |

## Editando a lista

Os programas ficam em `$apps` no `install.ps1`. Cada chave é uma aba, na mesma ordem. Pra desativar um
app, comente a linha com `#`.

- Pacote do winget: `'Fabricante.App'`. Pra achar o ID: `winget search nome`.
- Pacote do winget com opções: `@{ Id = '...'; Name = '...'; Source = 'msstore'; Locale = 'en-US'; Browser = '^Nome'; Usb = '046D' }`
  - `Name`: nome no menu. Também serve pra detectar app já instalado por fora do winget
    (confere em "Aplicativos instalados").
  - `Source`: `msstore` pra Microsoft Store (padrão: `winget`).
  - `Locale`: força o idioma do instalador. Usado no Navicat: sem ele o winget não acha instalador
    em pt-BR e acaba pegando o espanhol.
  - `Browser`: marca como navegador. O valor é uma regex do nome dele em "Aplicativos padrão" do Windows.
  - `Pci` / `Usb`: código do fabricante (VEN/VID) pra verificação de hardware, ex.: `Pci = '10DE'` (NVIDIA).
  - `Portable = $true`: pra pacotes "portable" do winget (só um `.exe`, como o Onboard Memory Manager).
    O winget não cria atalho pra eles, então o script cria um no Menu Iniciar com o `Name`.
- Instalador do GitHub Releases: `@{ Name = '...'; GitHub = 'dono/repo'; Asset = 'regex do arquivo'; Args = '/S' }`
- App portátil em zip: `@{ Name = '...'; Zip = 'https://...zip' }`. Extrai em
  `%LOCALAPPDATA%\Programs\<Name>` e cria atalho no Menu Iniciar (usado no Content Manager, baixado
  do site oficial do autor, acstuff.club).
- O que não tem instalador automático fica em `$manual` (o script abre a página no final).

Os ajustes ficam em `$tweaks` (mesmo esquema de abas) e os apps a remover em `$bloatware`. O formato de
cada ajuste está explicado no comentário acima de `$tweaks`; a maioria é só uma lista de valores do
registro, que o script confere antes de gravar.

As mensagens que aparecem na tela ficam sem acento de propósito: o arquivo é UTF-8 sem BOM, e o
PowerShell 5.1 quebraria os acentos ao rodar o `.ps1` local.
