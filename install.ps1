# ============================================================
#  Setup inicial do PC (rodar depois de formatar) (winget)
#  Uso: abra o PowerShell e rode (se não for Administrador, ele pede permissão sozinho):
#     Set-ExecutionPolicy Bypass -Scope Process -Force; .\install.ps1
#  Simular sem instalar nem alterar nada:
#     .\install.ps1 -DryRun
#  Ao rodar, aparece um menu com abas pra escolher o que instalar (programas) e o
#  que ajustar no Windows (Interface, Sistema, Extras). Tudo vem desmarcado.
#  É idempotente: o que já estiver instalado/aplicado é pulado.
#  Log de cada execução: %LOCALAPPDATA%\script-setup-inicial\logs
#
#  Obs.: as mensagens na tela ficam sem acento de propósito, porque o
#  PowerShell 5.1 lê arquivo UTF-8 sem BOM como ANSI e quebraria os acentos.
# ============================================================
param([switch]$DryRun)

$scriptUrl = 'https://raw.githubusercontent.com/BrenoRosa9/script-setup-inicial/main/install.ps1'

# Cada chave vira uma aba do menu, na mesma ordem.
# Para desativar um app, basta comentar a linha com #
#
# Formatos aceitos em cada linha:
#   'ID'                                   -> pacote do winget
#   @{ Id = 'ID'; ... }                    -> pacote do winget com opções:
#        Source  = origem (padrão: winget; 'msstore' = Microsoft Store)
#        Name    = nome pra mostrar no menu
#        Locale  = idioma do instalador (ex.: 'en-US'), pra quando o winget escolhe errado
#        Browser = é navegador; valor = regex do nome dele em "Aplicativos padrão" do
#                  Windows (usado pra abrir a tela certa ao definir o navegador padrão)
#        Pci/Usb = fabricante do hardware (VEN/VID). Se não tiver nada dele no PC, o item
#                  aparece como "nao detectado" e não é marcado pelo "marcar todos"
#        Portable = $true: pacote "portable" do winget (só um .exe, sem instalador); o
#                  script cria o atalho no Menu Iniciar com o Name, que o winget não cria
#   @{ Name = 'X'; GitHub = 'dono/repo'; Asset = 'regex'; Args = '/S' }
#                                          -> instalador do GitHub Releases (sempre a última versão)
#                                             Name = nome em "Aplicativos instalados" (pra pular se já existir)
#   @{ Name = 'X'; Zip = 'https://...zip' }
#                                          -> app portátil: extrai em %LOCALAPPDATA%\Programs\X
#                                             e cria atalho no Menu Iniciar
$apps = [ordered]@{
    'Desenvolvimento' = @(
        'Git.Git'
        'Microsoft.VisualStudioCode'
        'Anysphere.Cursor'
        'Anthropic.ClaudeCode'
        'Microsoft.DotNet.SDK.10'
        'Microsoft.DotNet.DesktopRuntime.10'
        'OpenJS.NodeJS'                       # versão "Current"; troque por OpenJS.NodeJS.LTS se preferir a LTS
        'Python.Python.3.14'
        'EclipseAdoptium.Temurin.26.JDK'
        'Oracle.JDK.26'
        # Sem o Locale o winget não acha instalador em pt-BR e pega o espanhol
        @{ Id = 'PremiumSoft.NavicatPremiumLite'; Name = 'Navicat Premium Lite'; Locale = 'en-US' }
    )
    'Navegadores' = @(
        @{ Id = 'Google.Chrome'; Name = 'Google Chrome'; Browser = '^Google Chrome$' }
        @{ Id = 'Opera.OperaGX'; Name = 'Opera GX';      Browser = '^Opera GX' }
    )
    'Utilitarios' = @(
        'Notepad++.Notepad++'
        'Bopsoft.Listary'
        'WinDirStat.WinDirStat'
        '7zip.7zip'
        'Skillbrains.Lightshot'
        'CPUID.CPU-Z'
    )
    'Comunicacao' = @(
        'Discord.Discord'
        @{ Id = '9NKSQGP7F2NH'; Source = 'msstore'; Name = 'WhatsApp' }     # oficial, da Store
        @{ Id = 'Telegram.TelegramDesktop'; Name = 'Telegram Desktop' }
        'Microsoft.Outlook'                   # novo Outlook (grátis); no Win11 já vem instalado
        @{ Name = 'Go Live'; GitHub = 'Nem-Tudo/group-sharescreen'; Asset = '^Go-Live-Setup-.*\.exe$'; Args = '/S' }
    )
    'Midia' = @(
        'Spotify.Spotify'
    )
    'Jogos' = @(
        'Valve.Steam'
        'EpicGames.EpicGamesLauncher'
        'ElectronicArts.EADesktop'
        'RockstarGames.Launcher'
        'Ubisoft.Connect'
        'Oracle.JavaRuntimeEnvironment'       # Java 8 (java.com), usado pelo Minecraft
        # Assetto Corsa Content Manager: não tem no winget; zip oficial do autor (acstuff)
        @{ Name = 'Content Manager'; Zip = 'https://acstuff.club/app/latest.zip' }
    )
    'Hardware' = @(
        'MCHOSE.MCHOSEHUB'                    # mouse V9 Pro
        @{ Id = 'XP8CLZL93F5Z4P'; Source = 'msstore'; Name = 'NVIDIA App'; Pci = '10DE' }  # driver de vídeo
        @{ Id = 'Logitech.GHUB'; Name = 'Logitech G HUB'; Usb = '046D' }
        # Configura a memória interna do mouse sem precisar deixar o G HUB rodando
        @{ Id = 'Logitech.OnboardMemoryManager'; Name = 'Logitech Onboard Memory Manager'; Usb = '046D'; Portable = $true }
        @{ Id = 'RazerInc.RazerInstaller.Synapse4'; Name = 'Razer Synapse 4'; Usb = '1532' }
        @{ Id = 'Corsair.iCUE.5'; Name = 'Corsair iCUE 5'; Usb = '1B1C' }
    )
}

# Sem pacote nenhum: abre a página oficial pra baixar na mão
$manual = [ordered]@{
    # 'Nome' = 'https://site-oficial/download'
}

# ------------------------------------------------------------
#  Ajustes do Windows
# ------------------------------------------------------------
# Cada chave vira uma aba do menu, depois das abas de programas.
# Campos de cada ajuste:
#   Name    = texto no menu
#   Reg     = @{ 'caminho' = @{ valor = dado } }  (int vira DWORD, texto vira String)
#             Se só tiver Reg, o script confere se já está aplicado e grava o que faltar.
#   Test    = { $true se já estiver aplicado }     (substitui a conferência do Reg)
#   Apply   = { faz o ajuste }                     (substitui a gravação do Reg)
#   After   = { roda depois de gravar o Reg }
#   Info    = { texto extra pro menu, ex.: "60 Hz agora" }
#   Preview = { o que seria feito, mostrado no -DryRun (padrão: o Info) }
#   Restart = 'explorer' (reinicia a barra de tarefas no fim) ou 'reboot' (pede pra reiniciar o PC)
#   Order   = ordem de execução (padrão 50; menor roda antes)
# Os ajustes rodam antes dos programas.

$cdm = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
$adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'

$tweaks = [ordered]@{
    'Interface' = @(
        @{ Name = 'Ativar tema escuro'; Restart = 'explorer'
           Reg = @{ 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' = @{
                        AppsUseLightTheme = 0; SystemUsesLightTheme = 0 } } }

        # Pela política, porque o Windows 11 bloqueia a chave do botão (TaskbarDa) pra scripts
        @{ Name = 'Desativar widgets'; Restart = 'explorer'
           Reg = @{ 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh' = @{ AllowNewsAndInterests = 0 }
                    'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds' = @{ EnableFeeds = 0 } } }   # Win10

        @{ Name = 'Desativar sugestoes e anuncios'; Restart = 'explorer'
           Reg = @{
               $cdm = @{
                   SilentInstalledAppsEnabled        = 0   # apps "sugeridos" que se instalam sozinhos
                   SystemPaneSuggestionsEnabled      = 0   # sugestões no Iniciar
                   'SubscribedContent-338388Enabled' = 0
                   'SubscribedContent-338389Enabled' = 0   # dicas e truques
                   'SubscribedContent-338393Enabled' = 0   # sugestões dentro de Configurações
                   'SubscribedContent-353694Enabled' = 0
                   'SubscribedContent-353696Enabled' = 0
                   'SubscribedContent-338387Enabled' = 0   # curiosidades na tela de bloqueio
                   RotatingLockScreenOverlayEnabled  = 0
                   SoftLandingEnabled                = 0
               }
               'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' = @{ Enabled = 0 }   # ID de anúncio
               'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy' = @{ TailoredExperiencesWithDiagnosticDataEnabled = 0 }
               $adv = @{
                   Start_IrisRecommendations     = 0   # "recomendações de dicas, atalhos e novos apps" no Iniciar
                   ShowSyncProviderNotifications = 0   # propaganda do OneDrive/M365 no Explorador de Arquivos
               }
           } }

        @{ Name = 'Remover itens desnecessarios da barra de tarefas'; Restart = 'explorer'
           Reg = @{
               $adv = @{ ShowTaskViewButton = 0; ShowCopilotButton = 0 }
               # Caixa de pesquisa escondida; apertar a tecla Windows e digitar continua pesquisando
               'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' = @{ SearchboxTaskbarMode = 0 }
               'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Chat' = @{ ChatIcon = 3 }   # ícone do Teams (Chat)
           } }

        @{ Name = 'Desativar notificacoes promocionais'
           Reg = @{
               $cdm = @{ 'SubscribedContent-310093Enabled' = 0      # tela de "boas-vindas" depois de atualizar
                         'SubscribedContent-338389Enabled' = 0 }    # dicas e sugestões
               'HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement' = @{ ScoobeSystemSettingEnabled = 0 }   # "termine de configurar seu PC"
               'HKCU:\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.SystemToast.Suggested' = @{ Enabled = 0 }
               $adv = @{ Start_AccountNotifications = 0 }   # avisos da conta Microsoft no Iniciar
           } }
    )
    'Sistema' = @(
        @{ Name = 'Plano de energia: Desempenho Maximo'; Order = 20
           Test = { Test-PowerPlan }; Apply = { Set-PowerPlan }
           Info = { if (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue) { 'notebook: gasta mais bateria' } } }

        @{ Name = 'Nunca suspender nem desligar a tela'; Order = 21
           Test = { Test-NoSleep }; Apply = { Set-NoSleep } }

        @{ Name = 'Taxa de atualizacao maxima em todos os monitores'; Order = 90
           Test = { Test-MaxRefresh }; Apply = { Set-MaxRefresh }; Info = { Get-RefreshInfo } }

        @{ Name = 'Remover aplicativos pre-instalados indesejados'; Order = 10
           Test = { (Get-Bloatware).Count -eq 0 -and (Test-RegValues $bloatReg) }
           Apply = { Remove-Bloatware }
           Info = { $n = (Get-BloatwareNames).Count; if ($n) { "$n encontrados neste PC" } }
           Preview = { $n = Get-BloatwareNames; if ($n) { "seriam removidos: $($n -join ', ')" } } }

        @{ Name = 'Ativar historico da area de transferencia (Win+V)'
           Reg = @{ 'HKCU:\Software\Microsoft\Clipboard' = @{ EnableClipboardHistory = 1 } } }
    )
    'Extras' = @(
        @{ Name = 'Criar ponto de restauracao antes dos ajustes'; Order = 0
           Apply = { New-RestorePoint } }

        @{ Name = 'Jogos: Modo de Jogo ligado e gravacao em segundo plano desligada'
           Reg = @{ 'HKCU:\Software\Microsoft\GameBar' = @{ AutoGameModeEnabled = 1; AllowAutoGameMode = 1 }
                    'HKCU:\System\GameConfigStore' = @{ GameDVR_Enabled = 0 }
                    'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' = @{ AppCaptureEnabled = 0 } } }

        # O Windows ignora se a placa de vídeo não suportar
        @{ Name = 'Agendamento de GPU acelerado por hardware'; Restart = 'reboot'
           Reg = @{ 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' = @{ HwSchMode = 2 } } }

        @{ Name = 'Desativar aceleracao do mouse (mira mais precisa)'
           Reg = @{ 'HKCU:\Control Panel\Mouse' = @{ MouseSpeed = '0'; MouseThreshold1 = '0'; MouseThreshold2 = '0' } }
           After = { Initialize-Native; $null = [SetupInicial.Native]::DisableMouseAcceleration() } }

        @{ Name = 'Tirar resultados da web (Bing) da pesquisa do Iniciar'; Restart = 'explorer'
           Reg = @{ 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' = @{ DisableSearchBoxSuggestions = 1 }
                    'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' = @{ BingSearchEnabled = 0 } } }

        @{ Name = 'Impedir o Edge de ficar rodando em segundo plano'
           Reg = @{ 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' = @{ StartupBoostEnabled = 0; BackgroundModeEnabled = 0 } } }

        @{ Name = 'Enviar so os dados de diagnostico obrigatorios (telemetria)'
           Reg = @{ 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' = @{ AllowTelemetry = 1 } } }
    )
}

# Apps removidos por "Remover aplicativos pre-instalados indesejados" (nome do pacote; aceita *).
# Ficam de fora de propósito: Loja, Fotos, Calculadora, Bloco de Notas, Paint, Terminal, Ferramenta de
# Captura, Media Player, apps do Xbox (precisa pros jogos), novo Outlook, Edge e OneDrive.
$bloatware = @(
    'Microsoft.BingNews'                    # Notícias
    'Microsoft.BingWeather'                 # Clima
    'Microsoft.BingSports'
    'Microsoft.BingFinance'
    'Microsoft.GetHelp'                     # Obter Ajuda
    'Microsoft.Getstarted'                  # Dicas
    'Microsoft.MicrosoftOfficeHub'          # app "Microsoft 365"
    'Microsoft.Office.OneNote'              # OneNote antigo (UWP)
    'Microsoft.MicrosoftSolitaireCollection'
    'Microsoft.People'
    'Microsoft.PowerAutomateDesktop'
    'Microsoft.Todos'
    'Microsoft.WindowsFeedbackHub'
    'Microsoft.WindowsMaps'
    'Microsoft.ZuneVideo'                   # Filmes e TV
    'Microsoft.windowscommunicationsapps'   # Email e Calendário antigo (substituído pelo novo Outlook)
    'Microsoft.SkypeApp'
    'Microsoft.Messaging'
    'Microsoft.OneConnect'
    'Microsoft.Print3D'
    'Microsoft.3DBuilder'
    'Microsoft.Microsoft3DViewer'
    'Microsoft.MixedReality.Portal'
    'Microsoft.Wallet'
    'Microsoft.XboxApp'                     # Xbox Console Companion (antigo; o app Xbox novo fica)
    'Microsoft.549981C3F5F10'               # Cortana
    'Microsoft.Copilot'
    'Microsoft.Windows.DevHome'
    'MicrosoftTeams'                        # Teams pessoal
    'MSTeams'
    'MicrosoftCorporationII.MicrosoftFamily'
    'Clipchamp.Clipchamp'
    # Propaganda de terceiros que o Windows instala sozinho
    '*CandyCrush*'
    'king.com.*'
    '*Disney*'
    '*TikTok*'
    '*Instagram*'
    'Facebook.*'
    '*Netflix*'
    'AmazonVideo.PrimeVideo'
    '*LinkedIn*'
    '*Twitter*'
    '*ESPN*'
    '*Hulu*'
    '*Duolingo*'
    '*Flipboard*'
    '*PandoraMedia*'
    '*Shazam*'
    '*AdobePhotoshopExpress*'
    '*WildTangent*'
    '*McAfee*'                              # versões "teste grátis" que vêm de fábrica
    '*Norton*'
    '*ExpressVPN*'
    '*BookingCom*'
)

# Também impede o Windows de reinstalar apps "sugeridos" depois
$bloatReg = @{
    $cdm = @{ SilentInstalledAppsEnabled = 0; PreInstalledAppsEnabled = 0
              PreInstalledAppsEverEnabled = 0; OemPreInstalledAppsEnabled = 0 }
    'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' = @{ DisableWindowsConsumerFeatures = 1 }
}

# ------------------------------------------------------------
#  Lista de itens
# ------------------------------------------------------------

# Transforma $apps e $tweaks numa lista de itens com o tipo já resolvido
function Get-MenuItems {
    $items = [Collections.Generic.List[object]]::new()
    foreach ($cat in $apps.Keys) {
        foreach ($entry in @($apps[$cat])) {
            if (-not $entry) { continue }
            $e = if ($entry -is [hashtable]) { $entry } else { @{ Id = [string]$entry } }

            if ($e.GitHub) {
                $kind = 'github'; $id = $e.Name; $label = "$($e.Name)  (github.com/$($e.GitHub))"
            } elseif ($e.Zip) {
                $kind = 'zip'; $id = $e.Name; $label = "$($e.Name)  (portatil, $(([uri]$e.Zip).Host))"
            } else {
                $kind = 'winget'; $id = $e.Id
                $label = if ($e.Name) { "$($e.Name)  ($($e.Id))" } else { $e.Id }
            }
            $items.Add([pscustomobject]@{
                Kind     = $kind
                Category = $cat
                Id       = $id
                Label    = $label
                Source   = $(if ($e.Source) { $e.Source } else { 'winget' })
                Locale   = $e.Locale
                Browser  = $e.Browser
                Entry    = $e
                Order    = 100
                Index    = $items.Count
                Missing  = $false
                Selected = $false
                Result   = $null
            })
        }
    }
    foreach ($cat in $tweaks.Keys) {
        foreach ($t in @($tweaks[$cat])) {
            if (-not $t) { continue }
            $items.Add([pscustomobject]@{
                Kind     = 'tweak'
                Category = $cat
                Id       = $t.Name
                Label    = $t.Name
                Source   = $null
                Locale   = $null
                Browser  = $null
                Entry    = $t
                Order    = $(if ($null -ne $t.Order) { $t.Order } else { 50 })
                Index    = $items.Count
                Missing  = $false
                Selected = $false
                Result   = $null
            })
        }
    }
    return ,$items
}

# ------------------------------------------------------------
#  Menu com abas
# ------------------------------------------------------------

function Read-MenuKey { [Console]::ReadKey($true) }

# Esq/Dir trocam de aba, Cima/Baixo movem, Enter/Espaco marcam.
# Retorna $true se confirmou, $false se cancelou (Esc).
# Marca .Selected nos itens e guarda a escolha de navegador padrao em $State.
function Show-SelectionMenu {
    param([Parameter(Mandatory)] $Items, [Parameter(Mandatory)] [string[]]$Categories,
          [string]$Title, [Parameter(Mandatory)] [hashtable]$State)

    $reviewName = 'Revisar e confirmar'
    $tabs = @($Categories) + $reviewName
    $reviewTab = $tabs.Count - 1
    $tab = 0
    $posByTab = @{}
    $top = 0
    $status = ''
    $lastSize = ''
    $help = 'Esq/Dir: trocar aba | Cima/Baixo: mover | Enter/Espaco: marcar | A/D: marcar/desmarcar TUDO | C: confirmar | Esc: sair'
    $State.Browser = $null       # item do navegador escolhido como padrao
    $State.KeepBrowser = $false  # $true = usuario escolheu "nao mudar"

    # Mantem a escolha de navegador coerente com o que esta marcado
    $syncBrowser = {
        $sel = @($Items | Where-Object { $_.Browser -and $_.Selected })
        if (-not $sel) { $State.Browser = $null; $State.KeepBrowser = $false; return }
        if ($State.KeepBrowser) { return }
        if (-not $State.Browser -or -not $State.Browser.Selected) { $State.Browser = $sel[0] }
    }

    $browserRowText = {
        $nome = if ($State.KeepBrowser) { 'nao mudar' } else { $State.Browser.Entry.Name }
        "Navegador padrao:  < $nome >   (Enter troca)"
    }

    # Linhas da aba $t
    $buildRows = {
        param([int]$t)
        $r = [Collections.Generic.List[object]]::new()
        $anyBrowserSel = @($Items | Where-Object { $_.Browser -and $_.Selected }).Count -gt 0
        if ($t -lt $reviewTab) {
            $cat = $tabs[$t]
            $r.Add(@{ Type = 'action'; Action = 'tabAll';  Text = '[ Marcar todos desta aba ]' })
            $r.Add(@{ Type = 'action'; Action = 'tabNone'; Text = '[ Desmarcar todos desta aba ]' })
            $r.Add(@{ Type = 'header'; Text = '' })
            $catItems = @($Items | Where-Object { $_.Category -eq $cat })
            foreach ($it in $catItems) { $r.Add(@{ Type = 'item'; Item = $it }) }
            if ($anyBrowserSel -and @($catItems | Where-Object Browser).Count) {
                $r.Add(@{ Type = 'header'; Text = '' })
                $r.Add(@{ Type = 'browser' })
            }
        } else {
            $sel = @($Items | Where-Object Selected)
            if ($sel) {
                $r.Add(@{ Type = 'header'; Text = "Marcados: $($sel.Count)  (Enter desmarca)" })
                foreach ($cat in $Categories) {
                    $catSel = @($sel | Where-Object { $_.Category -eq $cat })
                    if (-not $catSel) { continue }
                    $r.Add(@{ Type = 'header'; Text = "--- $cat ---" })
                    foreach ($it in $catSel) { $r.Add(@{ Type = 'item'; Item = $it }) }
                }
            } else {
                $r.Add(@{ Type = 'header'; Text = 'Nada marcado ainda. Use Esq/Dir pra ir nas abas e marcar o que quiser.' })
            }
            if ($anyBrowserSel) {
                $r.Add(@{ Type = 'header'; Text = '' })
                $r.Add(@{ Type = 'browser' })
            }
            $r.Add(@{ Type = 'header'; Text = '' })
            $r.Add(@{ Type = 'action'; Action = 'confirm'; Text = '>> Confirmar e comecar' })
        }
        return ,$r
    }

    $oldCursor = $true
    try { $oldCursor = [Console]::CursorVisible } catch { }
    try {
        [Console]::CursorVisible = $false
        while ($true) {
            & $syncBrowser
            $width  = [Math]::Max(30, [Console]::WindowWidth - 1)
            $height = [Math]::Max(10, [Console]::WindowHeight)
            $size = "$width x $height"
            if ($size -ne $lastSize) { Clear-Host; $lastSize = $size }

            $rows = & $buildRows $tab
            $selectable = @(0..($rows.Count - 1) | Where-Object { $rows[$_].Type -ne 'header' })
            if (-not $posByTab.ContainsKey($tab)) { $posByTab[$tab] = 0 }
            $pos = [Math]::Max(0, [Math]::Min($posByTab[$tab], $selectable.Count - 1))
            $posByTab[$tab] = $pos
            $cursorRow = $selectable[$pos]

            # Rolagem
            $viewH = $height - 6      # titulo, abas, ajuda, vazia ... vazia, status
            $wantTop = $cursorRow
            if ($cursorRow -gt 0 -and $rows[$cursorRow - 1].Type -eq 'header') { $wantTop = $cursorRow - 1 }
            if ($wantTop -lt $top) { $top = $wantTop }
            if ($cursorRow -ge $top + $viewH) { $top = $cursorRow - $viewH + 1 }
            $top = [Math]::Max(0, [Math]::Min($top, $rows.Count - $viewH))

            $draw = {
                param([int]$y, [string]$text, [string]$fg, [bool]$highlight)
                if ($text.Length -gt $width) { $text = $text.Substring(0, $width) }
                [Console]::SetCursorPosition(0, $y)
                if ($highlight) {
                    Write-Host $text.PadRight($width) -ForegroundColor Black -BackgroundColor Cyan -NoNewline
                } else {
                    Write-Host $text.PadRight($width) -ForegroundColor $fg -NoNewline
                }
            }

            & $draw 0 $Title 'Green' $false

            # Barra de abas (rola pro lado se nao couber)
            $labels = for ($k = 0; $k -lt $tabs.Count; $k++) {
                $n = if ($k -lt $reviewTab) { @($Items | Where-Object { $_.Category -eq $tabs[$k] -and $_.Selected }).Count }
                     else { @($Items | Where-Object Selected).Count }
                if ($n) { " $($tabs[$k]) ($n) " } else { " $($tabs[$k]) " }
            }
            $first = 0
            while ($first -lt $tab -and (($labels[$first..$tab] | Measure-Object Length -Sum).Sum + ($tab - $first) + 2) -gt $width) { $first++ }
            [Console]::SetCursorPosition(0, 1)
            $used = 0
            if ($first -gt 0) { Write-Host '<' -ForegroundColor DarkGray -NoNewline; $used++ }
            for ($k = $first; $k -lt $tabs.Count; $k++) {
                $txt = $labels[$k]
                $sep = if ($k -gt $first) { '|' } else { '' }
                if ($used + $sep.Length + $txt.Length + 1 -gt $width) {
                    Write-Host '>' -ForegroundColor DarkGray -NoNewline; $used++; break
                }
                if ($sep) { Write-Host $sep -ForegroundColor DarkGray -NoNewline; $used++ }
                if ($k -eq $tab) {
                    Write-Host $txt -ForegroundColor Black -BackgroundColor Cyan -NoNewline
                } elseif ($txt -match '\(\d+\) $') {
                    Write-Host $txt -ForegroundColor Green -NoNewline
                } else {
                    Write-Host $txt -ForegroundColor Gray -NoNewline
                }
                $used += $txt.Length
            }
            if ($used -lt $width) { Write-Host (' ' * ($width - $used)) -NoNewline }

            & $draw 2 $help 'DarkGray' $false
            & $draw 3 '' 'Gray' $false
            for ($v = 0; $v -lt $viewH; $v++) {
                $r = $top + $v
                $y = 4 + $v
                if ($r -ge $rows.Count) { & $draw $y '' 'Gray' $false; continue }
                $row = $rows[$r]
                $isCursor = ($r -eq $cursorRow)
                $prefix = if ($isCursor) { ' > ' } else { '   ' }
                switch ($row.Type) {
                    'header'  { & $draw $y "  $($row.Text)" 'DarkCyan' $false }
                    'action'  { & $draw $y "$prefix$($row.Text)" 'Yellow' $isCursor }
                    'browser' { & $draw $y "$prefix$(& $browserRowText)" 'Magenta' $isCursor }
                    'item' {
                        $mark = if ($row.Item.Selected) { '[x]' } else { '[ ]' }
                        $fg   = if ($row.Item.Selected) { 'Green' } elseif ($row.Item.Missing) { 'DarkGray' } else { 'Gray' }
                        & $draw $y "$prefix  $mark $($row.Item.Label)" $fg $isCursor
                    }
                }
            }
            $count = @($Items | Where-Object Selected).Count
            $scroll = ''
            if ($top -gt 0) { $scroll += ' [mais acima]' }
            if ($top + $viewH -lt $rows.Count) { $scroll += ' [mais abaixo]' }
            & $draw ($height - 2) '' 'Gray' $false
            & $draw ($height - 1) "$count de $($Items.Count) selecionados.$scroll  $status" 'White' $false
            $status = ''

            $key = Read-MenuKey
            $action = $null
            $shift = ($key.Modifiers -band [ConsoleModifiers]::Shift) -ne 0
            switch ([string]$key.Key) {
                'UpArrow'    { $posByTab[$tab] = ($pos - 1 + $selectable.Count) % $selectable.Count }
                'DownArrow'  { $posByTab[$tab] = ($pos + 1) % $selectable.Count }
                'Home'       { $posByTab[$tab] = 0 }
                'End'        { $posByTab[$tab] = $selectable.Count - 1 }
                'PageUp'     { $posByTab[$tab] = [Math]::Max(0, $pos - $viewH) }
                'PageDown'   { $posByTab[$tab] = [Math]::Min($selectable.Count - 1, $pos + $viewH) }
                'LeftArrow'  { $action = 'prevTab' }
                'RightArrow' { $action = 'nextTab' }
                'Tab'        { $action = $(if ($shift) { 'prevTab' } else { 'nextTab' }) }
                'Escape'     { $action = 'cancel' }
                'A'          { $action = 'all' }
                'D'          { $action = 'none' }
                'C'          { $action = 'confirm' }
                { $_ -in 'Enter', 'Spacebar' } {
                    $row = $rows[$cursorRow]
                    switch ($row.Type) {
                        'item' {
                            $row.Item.Selected = -not $row.Item.Selected
                            if ($row.Item.Selected -and $row.Item.Missing) {
                                $status = 'Aviso: esse hardware nao foi detectado neste PC (vai instalar mesmo assim).'
                            }
                        }
                        'action'  { $action = $row.Action }
                        'browser' { $action = 'cycleBrowser' }
                    }
                }
            }
            # "Marcar todos" pula hardware que nao esta no PC (da pra marcar na mao)
            switch ($action) {
                'prevTab' { $tab = ($tab - 1 + $tabs.Count) % $tabs.Count; $top = 0 }
                'nextTab' { $tab = ($tab + 1) % $tabs.Count; $top = 0 }
                'all'     { foreach ($it in $Items) { if (-not $it.Missing) { $it.Selected = $true } } }
                'none'    { foreach ($it in $Items) { $it.Selected = $false } }
                'tabAll'  { foreach ($it in $Items) { if ($it.Category -eq $tabs[$tab] -and -not $it.Missing) { $it.Selected = $true } } }
                'tabNone' { foreach ($it in $Items) { if ($it.Category -eq $tabs[$tab]) { $it.Selected = $false } } }
                'cycleBrowser' {
                    # Opcoes: cada navegador marcado, depois "nao mudar"
                    $opts = @($Items | Where-Object { $_.Browser -and $_.Selected })
                    $idx = if ($State.KeepBrowser) { $opts.Count } else { [Array]::IndexOf($opts, $State.Browser) }
                    $idx = ($idx + 1) % ($opts.Count + 1)
                    if ($idx -eq $opts.Count) { $State.KeepBrowser = $true }
                    else { $State.KeepBrowser = $false; $State.Browser = $opts[$idx] }
                }
                'cancel'  { return $false }
                'confirm' {
                    if (@($Items | Where-Object Selected).Count -eq 0) {
                        $status = 'Nada marcado! Marque algo ou aperte Esc pra sair.'
                    } else {
                        & $syncBrowser
                        return $true
                    }
                }
            }
        }
    } finally {
        try { [Console]::CursorVisible = $oldCursor } catch { }
        Clear-Host
    }
}

# Abre "Configuracoes > Aplicativos padrao" direto na pagina do navegador.
# O Windows nao deixa programa nenhum trocar o navegador padrao sozinho (desde o Win10),
# entao o maximo que da pra fazer e abrir a tela certa pra pessoa clicar em "Definir padrao".
function Open-DefaultBrowserSettings {
    param([Parameter(Mandatory)] [string]$Pattern)
    $skip = 'PSPath', 'PSParentPath', 'PSChildName', 'PSDrive', 'PSProvider'
    $hives = @(
        @{ Path = 'HKLM:\SOFTWARE\RegisteredApplications'; Param = 'registeredAppMachine' }
        @{ Path = 'HKCU:\SOFTWARE\RegisteredApplications'; Param = 'registeredAppUser' }
    )
    foreach ($h in $hives) {
        $reg = Get-ItemProperty $h.Path -ErrorAction SilentlyContinue
        if (-not $reg) { continue }
        $name = $reg.PSObject.Properties |
            Where-Object { $_.Name -notin $skip -and $_.Name -match $Pattern } |
            Select-Object -First 1 -ExpandProperty Name
        if ($name) {
            Start-Process "ms-settings:defaultapps?$($h.Param)=$([uri]::EscapeDataString($name))"
            return $true
        }
    }
    Start-Process 'ms-settings:defaultapps'   # nao achou: abre a tela geral
    return $false
}

# ------------------------------------------------------------
#  Funcoes dos ajustes
# ------------------------------------------------------------

$cache = @{}

function Test-RegValues {
    param([hashtable]$Reg)
    foreach ($path in $Reg.Keys) {
        foreach ($name in $Reg[$path].Keys) {
            $v = (Get-ItemProperty -LiteralPath $path -Name $name -ErrorAction SilentlyContinue).$name
            if ($null -eq $v -or "$v" -ne "$($Reg[$path][$name])") { return $false }
        }
    }
    return $true
}

function Set-RegValues {
    param([hashtable]$Reg)
    foreach ($path in $Reg.Keys) {
        if (-not (Test-Path -LiteralPath $path)) { New-Item -Path $path -Force -ErrorAction Stop | Out-Null }
        foreach ($name in $Reg[$path].Keys) {
            $value = $Reg[$path][$name]
            $type = if ($value -is [string]) { 'String' } else { 'DWord' }
            New-ItemProperty -LiteralPath $path -Name $name -Value $value -PropertyType $type -Force -ErrorAction Stop | Out-Null
        }
    }
}

function Test-Tweak {
    param([hashtable]$Tweak)
    if ($Tweak.Test) { return [bool](& $Tweak.Test) }
    if ($Tweak.Reg)  { return Test-RegValues $Tweak.Reg }
    return $false
}

# --- Plano de energia ---
$ultimateTemplate = 'e9a42b02-d5df-448d-aa00-03f14749eb61'   # "Desempenho Maximo" que vem escondido no Windows
$planoMaximo      = '7c3f7a52-5e3b-4c7e-9a8e-2f1d4b6c8a10'   # copia criada por este script (GUID fixo pra nao duplicar)

function Get-ActiveScheme {
    if ("$(powercfg /getactivescheme)" -match '[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}') { return $Matches[0] }
}

function Test-PowerPlan { (Get-ActiveScheme) -in $planoMaximo, $ultimateTemplate }

# Tempos que trocar de plano nao pode mexer (cada plano tem os seus)
$temposEnergia = @(
    ,@('SUB_SLEEP', 'STANDBYIDLE')     # suspender
    ,@('SUB_SLEEP', 'HIBERNATEIDLE')   # hibernar
    ,@('SUB_VIDEO', 'VIDEOIDLE')       # desligar a tela
)

function Set-PowerPlan {
    $antes = foreach ($t in $temposEnergia) { ,@(Get-PowerValues $t[0] $t[1]) }
    if ("$(powercfg /list)" -notmatch $planoMaximo) {
        powercfg /duplicatescheme $ultimateTemplate $planoMaximo | Out-Null
    }
    powercfg /setactive $planoMaximo | Out-Null
    if ($LASTEXITCODE -eq 0) { $msg = 'ativado: Desempenho Maximo' }
    else {
        # Notebooks com "Modern Standby" nao tem os planos de alto desempenho
        powercfg /setactive SCHEME_MIN | Out-Null
        if ($LASTEXITCODE -eq 0) { $msg = 'este PC nao tem o Desempenho Maximo; ativado: Alto desempenho' }
        else {
            # O overlay nao troca de plano, entao os tempos ficam como estavam
            powercfg /overlaysetactive ded574b5-45a0-4f42-8737-46345c09c238 | Out-Null
            if ($LASTEXITCODE -eq 0) { return 'este PC so tem o plano Equilibrado; ativado o modo "Melhor desempenho"' }
            throw 'o Windows nao aceitou nenhum plano de alto desempenho'
        }
    }
    # O plano novo vem com os tempos padrao do Windows; repete os do plano anterior
    for ($k = 0; $k -lt $temposEnergia.Count; $k++) {
        $v = $antes[$k]
        if ($v.Count -ne 2) { continue }
        $sub, $setting = $temposEnergia[$k]
        powercfg /setacvalueindex SCHEME_CURRENT $sub $setting $v[0] | Out-Null
        powercfg /setdcvalueindex SCHEME_CURRENT $sub $setting $v[1] | Out-Null
    }
    powercfg /setactive SCHEME_CURRENT | Out-Null
    "$msg (tempos de suspensao e de tela mantidos)"
}

# --- Suspensao e tela ---
# Valores atuais (tomada e bateria) de uma configuracao do plano ativo.
# O texto do powercfg vem traduzido, entao pega pelo recuo: so as linhas dos valores
# atuais tem 4 espacos (as de minimo/maximo tem 6).
function Get-PowerValues {
    param([string]$Sub, [string]$Setting)
    $out = powercfg /q SCHEME_CURRENT $Sub $Setting | Out-String
    [regex]::Matches($out, '(?m)^ {4}\S.*:\s*0x([0-9a-fA-F]{8})\s*$') |
        ForEach-Object { [Convert]::ToUInt32($_.Groups[1].Value, 16) }
}

function Test-NoSleep {
    $standby = @(Get-PowerValues SUB_SLEEP STANDBYIDLE)
    if (-not $standby.Count) { return $false }
    $all = $standby + @(Get-PowerValues SUB_SLEEP HIBERNATEIDLE) + @(Get-PowerValues SUB_VIDEO VIDEOIDLE)
    return -not ($all | Where-Object { $_ -ne 0 })
}

function Set-NoSleep {
    foreach ($opt in 'standby-timeout', 'hibernate-timeout', 'monitor-timeout') {
        foreach ($fonte in 'ac', 'dc') {
            powercfg /change "$opt-$fonte" 0 | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "powercfg /change $opt-$fonte falhou (codigo $LASTEXITCODE)" }
        }
    }
}

# --- Monitores e mouse (API do Windows) ---
$nativeCode = @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

namespace SetupInicial {
    public class MonitorInfo {
        public string Device;
        public int Width, Height, Current, Max;
    }

    public static class Native {
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct DISPLAY_DEVICE {
            public int cb;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]  public string DeviceName;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceString;
            public int StateFlags;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceID;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceKey;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct DEVMODE {
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
            public short dmSpecVersion, dmDriverVersion, dmSize, dmDriverExtra;
            public int dmFields;
            public int dmPositionX, dmPositionY, dmDisplayOrientation, dmDisplayFixedOutput;
            public short dmColor, dmDuplex, dmYResolution, dmTTOption, dmCollate;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
            public short dmLogPixels;
            public int dmBitsPerPel, dmPelsWidth, dmPelsHeight, dmDisplayFlags, dmDisplayFrequency;
            public int dmICMMethod, dmICMIntent, dmMediaType, dmDitherType, dmReserved1, dmReserved2, dmPanningWidth, dmPanningHeight;
        }

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        static extern bool EnumDisplayDevices(string device, uint devNum, ref DISPLAY_DEVICE dd, uint flags);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        static extern bool EnumDisplaySettings(string device, int modeNum, ref DEVMODE dm);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        static extern int ChangeDisplaySettingsEx(string device, ref DEVMODE dm, IntPtr hwnd, uint flags, IntPtr lParam);
        [DllImport("user32.dll")]
        static extern bool SystemParametersInfo(uint action, uint param, int[] vparam, uint winIni);

        const int ENUM_CURRENT_SETTINGS = -1;
        const int ATTACHED_TO_DESKTOP = 1, DM_INTERLACED = 2;
        const int DM_PELSWIDTH = 0x80000, DM_PELSHEIGHT = 0x100000, DM_DISPLAYFREQUENCY = 0x400000;
        const uint CDS_UPDATEREGISTRY = 1, CDS_TEST = 2;

        static DEVMODE NewMode() {
            DEVMODE dm = new DEVMODE();
            dm.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
            return dm;
        }

        // Monitores ligados, com a taxa atual e a maior disponivel na resolucao atual
        public static List<MonitorInfo> GetMonitors() {
            List<MonitorInfo> list = new List<MonitorInfo>();
            DISPLAY_DEVICE dd = new DISPLAY_DEVICE();
            dd.cb = Marshal.SizeOf(typeof(DISPLAY_DEVICE));
            for (uint i = 0; EnumDisplayDevices(null, i, ref dd, 0); i++) {
                if ((dd.StateFlags & ATTACHED_TO_DESKTOP) != 0) {
                    DEVMODE cur = NewMode();
                    if (EnumDisplaySettings(dd.DeviceName, ENUM_CURRENT_SETTINGS, ref cur)) {
                        MonitorInfo m = new MonitorInfo();
                        m.Device = dd.DeviceName; m.Width = cur.dmPelsWidth; m.Height = cur.dmPelsHeight;
                        m.Current = cur.dmDisplayFrequency; m.Max = cur.dmDisplayFrequency;
                        DEVMODE mode = NewMode();
                        for (int n = 0; EnumDisplaySettings(dd.DeviceName, n, ref mode); n++) {
                            if (mode.dmPelsWidth == cur.dmPelsWidth && mode.dmPelsHeight == cur.dmPelsHeight &&
                                mode.dmBitsPerPel == cur.dmBitsPerPel && (mode.dmDisplayFlags & DM_INTERLACED) == 0 &&
                                mode.dmDisplayFrequency > m.Max) {
                                m.Max = mode.dmDisplayFrequency;
                            }
                        }
                        list.Add(m);
                    }
                }
                dd.cb = Marshal.SizeOf(typeof(DISPLAY_DEVICE));
            }
            return list;
        }

        // 0 = ok, 1 = precisa reiniciar, outro = erro do Windows (DISP_CHANGE_*)
        public static int SetRefresh(string device, int hz) {
            DEVMODE dm = NewMode();
            if (!EnumDisplaySettings(device, ENUM_CURRENT_SETTINGS, ref dm)) return -100;
            dm.dmDisplayFrequency = hz;
            dm.dmFields = DM_PELSWIDTH | DM_PELSHEIGHT | DM_DISPLAYFREQUENCY;
            int r = ChangeDisplaySettingsEx(device, ref dm, IntPtr.Zero, CDS_TEST, IntPtr.Zero);
            if (r != 0) return r;
            return ChangeDisplaySettingsEx(device, ref dm, IntPtr.Zero, CDS_UPDATEREGISTRY, IntPtr.Zero);
        }

        // Mesmo que desmarcar "Aumentar precisao do ponteiro", ja valendo sem reiniciar
        public static bool DisableMouseAcceleration() {
            return SystemParametersInfo(4 /* SPI_SETMOUSE */, 0, new int[] { 0, 0, 0 }, 3 /* salva e avisa */);
        }
    }
}
'@

function Initialize-Native {
    if (-not ('SetupInicial.Native' -as [type])) { Add-Type -TypeDefinition $nativeCode }
}

function Get-Monitors { Initialize-Native; @([SetupInicial.Native]::GetMonitors()) }

function Test-MaxRefresh { -not (Get-Monitors | Where-Object { $_.Current -lt $_.Max }) }

function Get-RefreshInfo {
    $mons = @(Get-Monitors)
    if (-not $mons) { return $null }
    ($mons | ForEach-Object { "$($_.Current) Hz agora, max $($_.Max) Hz" }) -join ' | '
}

function Set-MaxRefresh {
    $erros = @()
    foreach ($m in Get-Monitors) {
        if ($m.Current -ge $m.Max) { continue }
        $r = [SetupInicial.Native]::SetRefresh($m.Device, $m.Max)
        if ($r -eq 0 -or $r -eq 1) {
            Write-Host "   $($m.Device): $($m.Current) -> $($m.Max) Hz" -ForegroundColor DarkGray
            if ($r -eq 1) { $pendente.Reboot = $true }
        } else {
            $erros += "$($m.Device) (codigo $r)"
        }
    }
    if ($erros) { throw "o Windows recusou mudar: $($erros -join ', ')" }
}

# --- Bloatware ---
function Get-Bloatware {
    if ($cache.ContainsKey('bloat')) { return $cache.bloat }
    $instalados = @(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue)
    $provisionados = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue)
    # Chave inclui o tipo: o mesmo pacote pode estar instalado e provisionado ao mesmo tempo
    $achados = [ordered]@{}
    foreach ($pat in $bloatware) {
        foreach ($p in $instalados) {
            if ($p.Name -like $pat) { $achados["i|$($p.PackageFullName)"] = [pscustomobject]@{ Name = $p.Name; Full = $p.PackageFullName; Provisioned = $false } }
        }
        # Provisionado = vem na imagem do Windows e se instala pra cada conta nova
        foreach ($p in $provisionados) {
            if ($p.DisplayName -like $pat) { $achados["p|$($p.PackageName)"] = [pscustomobject]@{ Name = $p.DisplayName; Full = $p.PackageName; Provisioned = $true } }
        }
    }
    $cache.bloat = @($achados.Values)
    return $cache.bloat
}

function Get-BloatwareNames { @(Get-Bloatware | Select-Object -ExpandProperty Name -Unique | Sort-Object) }

function Remove-Bloatware {
    $lista = @(Get-Bloatware)
    $falhas = @()
    foreach ($b in $lista) {
        try {
            if ($b.Provisioned) { Remove-AppxProvisionedPackage -Online -PackageName $b.Full -ErrorAction Stop | Out-Null }
            else { Remove-AppxPackage -Package $b.Full -AllUsers -ErrorAction Stop }
        } catch {
            $falhas += $b.Name
        }
    }
    $cache.Remove('bloat')
    Set-RegValues $bloatReg
    $removidos = @($lista | Where-Object { $_.Name -notin $falhas } | Select-Object -ExpandProperty Name -Unique)
    if ($removidos) { Write-Host "   removidos: $($removidos -join ', ')" -ForegroundColor DarkGray }
    if ($falhas) { throw "nao deu pra remover: $(($falhas | Select-Object -Unique) -join ', ')" }
}

# --- Ponto de restauracao ---
function New-RestorePoint {
    Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop
    # Sem isso o Windows so cria um ponto a cada 24h e ignora o pedido em silencio
    $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
    $antes = (Get-ItemProperty $k -Name SystemRestorePointCreationFrequency -ErrorAction SilentlyContinue).SystemRestorePointCreationFrequency
    New-ItemProperty $k -Name SystemRestorePointCreationFrequency -Value 0 -PropertyType DWord -Force | Out-Null
    try {
        Checkpoint-Computer -Description 'Setup inicial (antes dos ajustes)' -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
    } finally {
        if ($null -eq $antes) { Remove-ItemProperty $k -Name SystemRestorePointCreationFrequency -ErrorAction SilentlyContinue }
        else { New-ItemProperty $k -Name SystemRestorePointCreationFrequency -Value $antes -PropertyType DWord -Force | Out-Null }
    }
    'ponto criado (Painel de Controle > Recuperacao pra voltar)'
}

function Restart-Explorer {
    $sessao = (Get-Process -Id $PID).SessionId
    Get-Process explorer -ErrorAction SilentlyContinue | Where-Object SessionId -eq $sessao | Stop-Process -Force
    # O Windows reabre a barra de tarefas sozinho; so abre na mao se ele nao fizer isso
    for ($n = 0; $n -lt 10 -and -not (Get-Process explorer -ErrorAction SilentlyContinue); $n++) { Start-Sleep -Milliseconds 500 }
    if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
}

# ------------------------------------------------------------
#  Hardware e winget
# ------------------------------------------------------------

function Test-HardwarePresent {
    param([hashtable]$Entry, [string]$DeviceIds)
    if ($Entry.Pci -and $DeviceIds -match "VEN_$($Entry.Pci)") { return $true }
    # USB: VID_046D; Bluetooth: VID&02046D ou VID&0002046D
    if ($Entry.Usb -and $DeviceIds -match "VID[_&]([0-9A-F]{2}|[0-9A-F]{4})?$($Entry.Usb)") { return $true }
    return -not ($Entry.Pci -or $Entry.Usb)
}

function New-StartMenuShortcut {
    param([string]$Name, [string]$Target)
    $lnk = Join-Path ([Environment]::GetFolderPath('Programs')) "$Name.lnk"
    $sc = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
    $sc.TargetPath = $Target
    $sc.WorkingDirectory = Split-Path $Target
    $sc.Save()
}

# O winget guarda pacotes "portable" numa pasta propria e nao cria atalho.
# O nome do .exe muda a cada versao, entao refaz o atalho se o alvo sumiu (ex.: depois de atualizar).
function Add-PortableShortcut {
    param([string]$Id, [string]$Name)
    $lnk = Join-Path ([Environment]::GetFolderPath('Programs')) "$Name.lnk"
    if (Test-Path $lnk) {
        $alvo = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk).TargetPath
        if ($alvo -and (Test-Path $alvo)) { return }
    }
    $pastas = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages", "$env:ProgramFiles\WinGet\Packages"
    $exe = Get-ChildItem ($pastas | ForEach-Object { Join-Path $_ "$($Id)_*" }) -Filter *.exe -File -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $exe) { Write-Host '   aviso: nao achei o .exe pra criar o atalho no Menu Iniciar' -ForegroundColor DarkYellow; return }
    New-StartMenuShortcut $Name $exe.FullName
    Write-Host '   atalho criado no Menu Iniciar' -ForegroundColor DarkGray
}

# Num Windows recem-formatado o winget as vezes ainda nao foi registrado pra conta
function Test-Winget {
    if (Get-Command winget -ErrorAction SilentlyContinue) { return $true }
    try { Add-AppxPackage -RegisterByFamilyName -MainPackage Microsoft.DesktopAppInstaller_8wekyb3d8bbwe -ErrorAction Stop } catch { }
    return [bool](Get-Command winget -ErrorAction SilentlyContinue)
}

$wingetJaTem = 0x8A15002B, 0x8A150061, 0x8A15010D        # sem atualizacao aplicavel / ja instalado
$codigosReiniciar = 0x8A150109, 0x8A15010B, 3010, 1641   # instalou, mas pede pra reiniciar
$codigosTentarDeNovo = 0x8A150102, 1618                  # outra instalacao em andamento
$wingetErros = @{
    0x8A150014 = 'nenhum instalador compativel com este PC'
    0x8A150101 = 'o app esta aberto; feche e rode de novo'
    0x8A150102 = 'outra instalacao em andamento'
    0x8A150105 = 'disco cheio'
    0x8A150107 = 'sem internet'
    0x8A15010A = 'precisa reiniciar o PC antes de instalar'
    0x8A15010C = 'cancelado'
    0x8A15010F = 'bloqueado por politica do Windows'
    0x8A150111 = 'o app esta aberto; feche e rode de novo'
}

function Format-ExitCode {
    param([int]$Code)
    $hex = '0x{0:X8}' -f $Code
    if ($wingetErros.ContainsKey($Code)) { "$($wingetErros[$Code]) ($hex)" } else { "codigo $Code ($hex)" }
}

# ------------------------------------------------------------
#  Administrador
# ------------------------------------------------------------

# Precisa de admin (ajustes em HKLM, remover apps, plano de energia) e do Windows PowerShell 5.1
# (o PowerShell 7 nao tem Checkpoint-Computer e o modulo Appx da erro nele).
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin -or $PSVersionTable.PSEdition -eq 'Core') {
    $arquivo = $PSCommandPath
    if (-not $arquivo) {
        # Rodando via "irm | iex": baixa o script pra conseguir abrir de novo como admin
        $arquivo = Join-Path $env:TEMP 'script-setup-inicial.ps1'
        Invoke-WebRequest $scriptUrl -OutFile $arquivo -UseBasicParsing
    }
    $argumentos = "-NoProfile -ExecutionPolicy Bypass -NoExit -File `"$arquivo`""
    if ($DryRun) { $argumentos += ' -DryRun' }
    Write-Host 'Abrindo de novo como Administrador (aceite o aviso do Windows)...' -ForegroundColor Yellow
    try {
        Start-Process powershell.exe -Verb RunAs -ArgumentList $argumentos -ErrorAction Stop
    } catch {
        Write-Host 'Sem permissao de Administrador, nada foi feito.' -ForegroundColor Red
    }
    return
}

# ------------------------------------------------------------
#  Escolha
# ------------------------------------------------------------

# O menu precisa de um console de verdade (nao funciona no ISE nem com entrada redirecionada)
if ($Host.Name -eq 'Windows PowerShell ISE Host' -or [Console]::IsInputRedirected) {
    Write-Host 'Este script precisa rodar num console do PowerShell (nao no ISE), pra mostrar o menu.' -ForegroundColor Red
    return
}

Write-Host 'Verificando este PC...' -ForegroundColor Cyan
$items = Get-MenuItems
$deviceIds = (Get-CimInstance Win32_PnPEntity -Property DeviceID -ErrorAction SilentlyContinue).DeviceID -join "`n"
foreach ($it in $items) {
    if ($it.Kind -eq 'tweak') {
        try {
            if (Test-Tweak $it.Entry) { $it.Label += '  (ja aplicado)' }
            elseif ($it.Entry.Info) {
                $info = & $it.Entry.Info
                if ($info) { $it.Label += "  ($info)" }
            }
        } catch { }
    } elseif (-not (Test-HardwarePresent $it.Entry $deviceIds)) {
        $it.Missing = $true
        $it.Label += '  (nao detectado neste PC)'
    }
}

$menuState = @{}
$titulo = 'Setup inicial - escolha o que instalar e ajustar'
if ($DryRun) { $titulo += '   [SIMULACAO: nada sera alterado]' }
$categorias = @($apps.Keys) + @($tweaks.Keys)
if (-not (Show-SelectionMenu -Items $items -Categories $categorias -Title $titulo -State $menuState)) {
    Write-Host 'Cancelado. Nada foi alterado.' -ForegroundColor Yellow
    return
}

# Ajustes primeiro (na ordem do campo Order), depois os programas na ordem do menu
$fila = @($items | Where-Object { $_.Selected } | Sort-Object Order, Index)

# ------------------------------------------------------------
#  Execução (só o que foi marcado)
# ------------------------------------------------------------

$logDir = Join-Path $env:LOCALAPPDATA 'script-setup-inicial\logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$logFile = Join-Path $logDir ('setup-{0:yyyyMMdd-HHmmss}.log' -f (Get-Date))
try { Start-Transcript -Path $logFile | Out-Null } catch { $logFile = $null }

$uninstallKeys = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
                 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
                 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'

$pendente = @{ Reboot = $false; Explorer = $false }
$ok = @(); $skip = @(); $fail = @()
$timer = [Diagnostics.Stopwatch]::StartNew()
$oldProgress = $ProgressPreference
$ProgressPreference = 'SilentlyContinue'   # barra de progresso deixa o Invoke-WebRequest muito lento no PS 5.1
$temWinget = $null
$i = 0
try {
foreach ($app in $fila) {
    $i++
    Write-Host "[$i/$($fila.Count)] $($app.Label)" -ForegroundColor Cyan
    $Host.UI.RawUI.WindowTitle = "Setup $i/$($fila.Count): $($app.Id)"
    $e = $app.Entry
    $res = $null   # 'ok' | 'skip' | 'dry' | mensagem de erro

    try {
        if ($app.Kind -eq 'tweak') {
            if (Test-Tweak $e) { $res = 'skip' }
            elseif ($DryRun) {
                $previa = if ($e.Preview) { & $e.Preview } elseif ($e.Info) { & $e.Info }
                if ($previa) { Write-Host "   $previa" -ForegroundColor DarkGray }
                $res = 'dry'
            } else {
                $detalhes = if ($e.Apply) { & $e.Apply } else { Set-RegValues $e.Reg }
                if ($e.After) { & $e.After }
                foreach ($d in @($detalhes)) { if ($d) { Write-Host "   $d" -ForegroundColor DarkGray } }
                if ($e.Restart -eq 'explorer') { $pendente.Explorer = $true }
                if ($e.Restart -eq 'reboot')   { $pendente.Reboot = $true }
                $res = 'ok'
            }
        }
        elseif ($app.Kind -eq 'winget') {
            if ($null -eq $temWinget) { $temWinget = Test-Winget }
            if (-not $temWinget) { throw "winget nao encontrado (atualize o 'Instalador de Aplicativo' na Microsoft Store)" }
            if ($app.Missing) { Write-Host '   aviso: hardware nao detectado, instalando porque foi marcado' -ForegroundColor DarkYellow }

            winget list --id $app.Id -e --accept-source-agreements --disable-interactivity *> $null
            $jaTem = ($LASTEXITCODE -eq 0)
            # App instalado por fora do winget (ex.: baixado do site) às vezes não é reconhecido
            # pelo ID; se o item tem Name, confere também em "Aplicativos instalados"
            if (-not $jaTem -and $e.Name -and $app.Source -eq 'winget') {
                $jaTem = [bool](Get-ItemProperty $uninstallKeys -ErrorAction SilentlyContinue |
                    Where-Object { $_.DisplayName -like "$($e.Name)*" })
            }
            if ($jaTem) { $res = 'skip' }
            elseif ($DryRun) { $res = 'dry' }
            else {
                $wingetArgs = @('install', '--id', $app.Id, '-e', '--source', $app.Source, '--silent',
                                '--accept-package-agreements', '--accept-source-agreements', '--disable-interactivity')
                if ($app.Locale) { $wingetArgs += @('--locale', $app.Locale) }
                for ($tentativa = 1; $tentativa -le 2; $tentativa++) {
                    winget @wingetArgs
                    $code = $LASTEXITCODE
                    if ($code -notin $codigosTentarDeNovo -or $tentativa -eq 2) { break }
                    Write-Host '   outra instalacao em andamento, tentando de novo em 30s...' -ForegroundColor DarkYellow
                    Start-Sleep -Seconds 30
                }
                if ($code -eq 0) { $res = 'ok' }
                elseif ($code -in $wingetJaTem) { $res = 'skip' }
                elseif ($code -in $codigosReiniciar) { $res = 'ok'; $pendente.Reboot = $true }
                else { $res = Format-ExitCode $code }
            }
            if ($e.Portable -and $res -in 'ok', 'skip') { Add-PortableShortcut $app.Id $e.Name }
        }
        elseif ($app.Kind -eq 'github') {
            $installed = Get-ItemProperty $uninstallKeys -ErrorAction SilentlyContinue |
                Where-Object { $_.DisplayName -like "$($e.Name)*" }
            if ($installed) { $res = 'skip' }
            else {
                $release = Invoke-RestMethod "https://api.github.com/repos/$($e.GitHub)/releases/latest"
                $asset = $release.assets | Where-Object { $_.name -match $e.Asset } | Select-Object -First 1
                if (-not $asset) { throw "nenhum arquivo bate com '$($e.Asset)' na release $($release.tag_name)" }
                if ($DryRun) { Write-Host "   arquivo: $($asset.name)" -ForegroundColor DarkGray; $res = 'dry' }
                else {
                    $file = Join-Path $env:TEMP $asset.name
                    try {
                        Invoke-WebRequest $asset.browser_download_url -OutFile $file -UseBasicParsing
                        $p = Start-Process $file -ArgumentList $e.Args -Wait -PassThru
                    } finally { Remove-Item $file -ErrorAction SilentlyContinue }
                    if ($p.ExitCode -eq 0) { $res = 'ok' }
                    elseif ($p.ExitCode -in $codigosReiniciar) { $res = 'ok'; $pendente.Reboot = $true }
                    else { $res = "codigo $($p.ExitCode)" }
                }
            }
        }
        elseif ($app.Kind -eq 'zip') {
            $dest = Join-Path $env:LOCALAPPDATA "Programs\$($e.Name)"
            $exe = Get-ChildItem $dest -Filter *.exe -File -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($exe) { $res = 'skip' }
            elseif ($DryRun) { Write-Host "   extrairia em: $dest" -ForegroundColor DarkGray; $res = 'dry' }
            else {
                $zip = Join-Path $env:TEMP ("setup-" + [guid]::NewGuid().ToString('N') + '.zip')
                try {
                    Invoke-WebRequest $e.Zip -OutFile $zip -UseBasicParsing
                    New-Item -ItemType Directory -Force -Path $dest | Out-Null
                    Expand-Archive -Path $zip -DestinationPath $dest -Force
                } finally { Remove-Item $zip -ErrorAction SilentlyContinue }

                $exes = @(Get-ChildItem $dest -Filter *.exe -File)
                $exe = @($exes | Where-Object { $_.BaseName -like "$($e.Name)*" }) + $exes | Select-Object -First 1
                if (-not $exe) { throw 'nenhum .exe dentro do zip' }
                New-StartMenuShortcut $e.Name $exe.FullName
                Write-Host "   extraido em $dest (atalho no Menu Iniciar)" -ForegroundColor DarkGray
                $res = 'ok'
            }
        }
    } catch {
        $res = "$_"
    }

    $app.Result = $res
    switch ($res) {
        'skip'  {
            $txt = if ($app.Kind -eq 'tweak') { 'ja aplicado, pulando' } else { 'ja instalado, pulando' }
            Write-Host "   $txt" -ForegroundColor DarkGray; $skip += $app.Id
        }
        'dry'   { Write-Host '   (simulacao) seria feito' -ForegroundColor Yellow; $ok += $app.Id }
        'ok'    { $ok += $app.Id }
        default { Write-Host "   falhou: $res" -ForegroundColor Red; $fail += "$($app.Id) ($res)" }
    }
}
$ProgressPreference = $oldProgress

if ($pendente.Explorer -and -not $DryRun) {
    Write-Host "`nReiniciando a barra de tarefas pra aplicar os ajustes..." -ForegroundColor Cyan
    Restart-Explorer
}

# Navegador padrao
$avisoNavegador = $null
$nav = $menuState.Browser
if ($nav -and -not $menuState.KeepBrowser) {
    $nomeNav = $nav.Entry.Name
    if ($DryRun) {
        $avisoNavegador = "Abriria Configuracoes pra definir o $nomeNav como navegador padrao (simulacao)."
    } elseif ($nav.Result -in 'ok', 'skip') {
        $null = Open-DefaultBrowserSettings -Pattern $nav.Browser
        $avisoNavegador = "Abri as Configuracoes: clique em 'Definir padrao' pra deixar o $nomeNav como navegador padrao."
    } else {
        $avisoNavegador = "O $nomeNav nao foi instalado, entao o navegador padrao nao foi alterado."
    }
}

# Reinicio: nunca no meio; so pergunta no fim
if (-not $DryRun) {
    $pendente.Reboot = $pendente.Reboot -or
        (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or
        (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
}

$tempo = '{0:hh\:mm\:ss}' -f $timer.Elapsed
$Host.UI.RawUI.WindowTitle = 'Setup inicial concluido'

Write-Host "`n===== Resumo =====" -ForegroundColor Green
$rotulo = if ($DryRun) { 'Seriam feitos (simulacao)' } else { 'Feitos' }
Write-Host "${rotulo}: $($ok.Count)   Ja estavam prontos: $($skip.Count)   Falhas: $($fail.Count)   Tempo: $tempo"
if ($fail) {
    Write-Host 'Falharam:' -ForegroundColor Red
    $fail | ForEach-Object { Write-Host "  - $_" }
}
if ($avisoNavegador) { Write-Host "`n$avisoNavegador" -ForegroundColor Magenta }

if ($manual.Count) {
    Write-Host "`nInstalar manualmente:" -ForegroundColor Yellow
    foreach ($name in $manual.Keys) {
        Write-Host "  - $name -> $($manual[$name])"
        if (-not $DryRun) { Start-Process $manual[$name] }
    }
}
if ($logFile) { Write-Host "`nLog: $logFile" -ForegroundColor DarkGray }

# Aviso de fim: bipe + janela pop-up por cima de tudo
$msg = "${rotulo}: $($ok.Count)`nJa estavam prontos: $($skip.Count)`nFalhas: $($fail.Count)`nTempo: $tempo"
if ($fail) { $msg += "`n`nFalharam:`n" + ($fail -join "`n") }
if ($avisoNavegador) { $msg += "`n`n$avisoNavegador" }
if ($manual.Count) { $msg += "`n`nInstalar manualmente: " + ($manual.Keys -join ', ') }
if ($logFile) { $msg += "`n`nLog: $logFile" }
$icone = if ($fail) { 48 } else { 64 }   # 48 = alerta, 64 = informacao
$botoes = 0
if ($pendente.Reboot) {
    $msg += "`n`nAlgumas mudancas so valem depois de reiniciar. Reiniciar agora?"
    $botoes = 4                          # Sim / Nao
}
1..3 | ForEach-Object { [Console]::Beep(880, 200) }
$resposta = (New-Object -ComObject WScript.Shell).Popup($msg, 0, 'Setup inicial terminou', $botoes + $icone + 0x40000)
if ($pendente.Reboot -and $resposta -eq 6) {   # 6 = Sim
    Write-Host 'Reiniciando em 15 segundos (pra cancelar: shutdown /a)...' -ForegroundColor Yellow
    shutdown /r /t 15 /c 'Setup inicial: reiniciando pra terminar os ajustes'
}
} finally {
    $ProgressPreference = $oldProgress
    if ($logFile) { try { Stop-Transcript | Out-Null } catch { } }
}
