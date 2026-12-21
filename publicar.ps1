# Um comando so: roteiro -> PDF + audio (M4A) + video (MP4: as paginas avancando com a fala) + nota para o cofre + resumo curto em resultado.txt.
# Quem conduz (Claude ou Codex) escreve o roteiro, roda isto em segundo plano e le so o resultado.
# Nivel "padrao" (o de sempre) ou "alto" ("nivel": "alto" no roteiro): no alto, a nota ganha ficha, tempos do audio,
# fala curta, expansoes e "Se perguntarem" por slide.
# Nivel "resposta" (a resposta falada): so a voz, ate 250 palavras, sem tela - sem capa, sem bloco visual e sem foco.
# Foco no video: marcadores {alvo} dentro de "texto" ({numeros}, {tabela.2}, {direita.cartoes.1}, {titulo}, {tudo}) dizem
# o que a fala trata dali em diante. Saem da fala antes do audio e viram "focos" (alvo + posicao no texto) no roteiro usado.
# Apresentacao pronta (-Apresentacao <pdf>): a fala vai por cima das paginas de um PDF que ja existe, uma pagina por
# segmento, sem gerar slides. Sem bloco para destacar, nao ha marcador de foco: cada pagina fica na tela durante a fala dela.
# Saidas (-Saidas video,pdf,audio,nota ou "saidas" no roteiro; o parametro vence; sem nada, as quatro): so o que foi escolhido
# vai para a pasta de saida, o cofre e a conversa. O video e o audio pedem a voz do Gemini; sem eles, nao se gasta pedido de voz.
# Uso: pwsh -NoProfile -File publicar.ps1 -Roteiro <roteiro.json> -Saida <pasta> [-Saidas video,pdf] [-Apresentacao <pdf>] [-CopiarPara <pasta>] [-Conversa <pasta da conversa>] [-SemAudio]
param(
    [Parameter(Mandatory)] [string] $Roteiro,
    [Parameter(Mandatory)] [string] $Saida,
    [string] $Apresentacao,   # nao "-Pdf": no PowerShell o parametro e a variavel $pdf do script seriam a mesma
    [string] $CopiarPara,
    [string] $Conversa,   # o app so toca na conversa o video que esta dentro da pasta dela
    [string[]] $Saidas,   # video, pdf, audio, nota (no -File, "video,pdf" chega como um texto so: e dividido aqui)
    [switch] $SemAudio    # o mesmo que -Saidas pdf,nota
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)   # as linhas dos scripts de audio chegam com acento
$aqui = $PSScriptRoot
# o PowerShell 7 que roda este script chama as outras pecas: logo depois de instalar o pwsh, o nome ainda nao esta no PATH
$pwsh = (Get-Process -Id $PID).Path
New-Item -ItemType Directory -Force -Path $Saida | Out-Null
$Saida = (Resolve-Path -LiteralPath $Saida).Path
$linhas = [Collections.Generic.List[string]]::new()

function Fim([string] $estado, [int] $codigo) {
    $out = @("RESULT: $estado") + $linhas
    $out | Set-Content -LiteralPath (Join-Path $Saida 'resultado.txt') -Encoding utf8
    $out | Write-Output
    exit $codigo
}
# nome curto do slide: a secao sem o numero ("2 · Em uma pagina" -> "Em uma pagina"), ou o titulo
function NomeCurto($s) { if ($s.secao) { ([string]$s.secao) -replace '^\s*\d+\s*[·.\-–]\s*', '' } else { [string]$s.titulo } }
# texto de varias linhas dentro de um bloco de citacao do Obsidian
function Citar([string] $t) { (($t -split "`r?`n") | ForEach-Object { "> $_" }) }
# tira os marcadores {alvo} da fala: devolve o texto limpo e, para cada marcador, o alvo e a fracao do texto em que ele estava
function TirarFocos([string] $t) {
    $limpo = [Text.StringBuilder]::new(); $marcas = @(); $pos = 0
    foreach ($m in [regex]::Matches($t, '\s*\{([a-z]+(?:\.[a-z]+)?(?:\.\d+)?)\}\s*')) {
        [void]$limpo.Append($t.Substring($pos, $m.Index - $pos))
        if ($limpo.Length) { [void]$limpo.Append(' ') }
        $marcas += [pscustomobject]@{ alvo = $m.Groups[1].Value; pos = $limpo.Length }
        $pos = $m.Index + $m.Length
    }
    $txt = ($limpo.ToString() + $t.Substring($pos)).TrimEnd()
    [pscustomobject]@{ Texto = $txt; Focos = @($marcas | ForEach-Object { [pscustomobject]@{ alvo = $_.alvo; frac = [math]::Round($_.pos / [math]::Max(1, $txt.Length), 4) } }) }
}

try {
    # ---- roteiro: confere o minimo e numera os slides (os scripts de audio exigem "slide")
    $rot = Get-Content -LiteralPath $Roteiro -Raw -Encoding utf8 | ConvertFrom-Json
    $segs = @($rot.segmentos)
    # estudo: o visual do alto, um modulo de ate 6 min de uma trilha, e a nota de estudar (glossario, Teste-se, revisao)
    $estudo = $rot.nivel -eq 'estudo'
    # resposta: a resposta falada, so a voz. Sem tela: sem capa, sem bloco visual e sem marcador de foco (14/12/2026)
    $resposta = $rot.nivel -eq 'resposta'
    $alto = $rot.nivel -in 'alto', 'estudo'
    $erros = @()
    # ---- saidas: gerar so o que quem recebe usa (pedido de 10/12/2026: o video e, as vezes, o PDF para apresentar;
    # a nota e o audio ficavam sem uso). Nao use $saidas como variavel: no PowerShell seria o mesmo que o parametro.
    $validas = 'video', 'pdf', 'audio', 'nota'
    # no modo resposta a saida e so o audio: nao ha slide para virar PDF, video ou nota
    $pedidas = if ($Saidas) { @($Saidas) } elseif ($rot.saidas) { @($rot.saidas) } elseif ($SemAudio) { @('pdf', 'nota') } elseif ($resposta) { @('audio') } else { $validas }
    $quer = @($pedidas | ForEach-Object { ([string]$_) -split '[,;\s]+' } | Where-Object { $_ } | ForEach-Object { $_.ToLowerInvariant() -replace '^v.deo$', 'video' -replace '^.udio$', 'audio' } | Select-Object -Unique)
    $fora = @($quer | Where-Object { $_ -notin $validas })
    if ($fora) { $erros += "saidas: $($fora -join ', ') nao existe. As saidas sao video, pdf, audio e nota" }
    if (-not $quer.Count) { $erros += 'saidas: escolha ao menos uma (video, pdf, audio, nota)' }
    if ($SemAudio -and ($quer -contains 'video' -or $quer -contains 'audio')) { $erros += '-SemAudio nao faz video nem audio: tire-os das saidas' }
    $precisaVoz = ($quer -contains 'video') -or ($quer -contains 'audio')
    if (-not $rot.titulo) { $erros += 'falta "titulo"' }
    elseif ($rot.titulo.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0) { $erros += '"titulo" vira nome de arquivo: tire os caracteres \ / : * ? " < > |' }
    if ($segs.Count -eq 0) { $erros += 'falta "segmentos"' }
    if ($rot.nivel -and $rot.nivel -notin 'padrao', 'alto', 'estudo', 'resposta') { $erros += '"nivel" e "padrao", "alto", "estudo" ou "resposta"' }
    if ($resposta -and @($quer | Where-Object { $_ -ne 'audio' })) { $erros += 'no nivel resposta a unica saida e o audio (a resposta falada nao tem tela): tire ' + (@($quer | Where-Object { $_ -ne 'audio' }) -join ', ') }
    if ($resposta -and $Apresentacao) { $erros += 'o nivel resposta nao narra apresentacao pronta: use o nivel padrao' }
    if ($estudo -and -not @($rot.glossario).Where({ $_ }).Count) { $erros += 'no nivel estudo, "glossario" traz os nomes do modulo ([{"termo": ..., "definicao": ...}]): quem estuda le os nomes antes do video' }
    if ($estudo -and $rot.trilha -and $rot.titulo -and -not ([string]$rot.titulo).StartsWith([string]$rot.trilha)) { $erros += 'no nivel estudo, o "titulo" de cada modulo comeca pela "trilha" (assim os modulos ficam juntos na conversa e no cofre)' }
    if ($estudo -and -not @($segs | ForEach-Object { @($_.perguntas) } | Where-Object { $_ }).Count) { $erros += 'no nivel estudo, ao menos um slide traz "perguntas" ([{"p": ..., "r": ...}]): elas viram o Teste-se da nota' }
    if ($precisaVoz) { foreach ($k in 'modelo', 'voz') { if (-not $rot.$k) { $erros += "falta `"$k`" (ou escolha saidas sem video e audio: -Saidas pdf,nota)" } } }
    $n = 0
    $total = 0
    foreach ($s in $segs) {
        $n++
        if (-not $s.titulo) { $erros += "slide ${n}: falta `"titulo`"" }
        if ($s.nivel -and $s.nivel -notin 'padrao', 'alto') { $erros += "slide ${n}: `"nivel`" e `"padrao`" ou `"alto`"" }
        if ($precisaVoz -and -not $s.texto) { $erros += "slide ${n}: falta `"texto`" (a fala)" }
        # modo continuacao: a tela de decisao abre com o caso e fecha com a resposta pronta; a de duvida abre com a pergunta
        if ([string]$s.secao -match '^\s*Decis.o\s+\d') {
            if (-not $s.caixa) { $erros += "slide ${n}: tela de decisao sem `"caixa`". Ela abre com `"Do que se trata.`": o caso que originou a decisao, antes das opcoes" }
            if (-not $s.tabela) { $erros += "slide ${n}: tela de decisao sem `"tabela`" (Opcao, O que voce ganha, O que custa)" }
            if ([string]$s.destaque -notmatch 'Responda') { $erros += "slide ${n}: o `"destaque`" da tela de decisao traz a recomendacao e a resposta pronta: `"Recomendo X. Responda: NA, NB ou NC.`"" }
        }
        if (-not $alto -and $s.nivel -ne 'alto' -and [string]$s.secao -match '^\s*(Decis.o\s+\d|Suas d.vidas)') { $erros += "slide ${n}: no nivel padrao, a tela de decisao e a de duvida levam `"nivel`": `"alto`" no segmento. Sem isso, a secao e a caixa nao aparecem no slide" }
        if ([string]$s.secao -match '^\s*Suas d.vidas' -and -not $s.caixa) { $erros += "slide ${n}: tela de duvida sem `"caixa`". Ela abre com `"Sua pergunta.`": a pergunta entre aspas, com as palavras de quem perguntou" }
        $s | Add-Member -NotePropertyName slide -NotePropertyValue $n -Force
        if ($s.texto) {
            $f = TirarFocos ([string]$s.texto)
            $s.texto = $f.Texto
            if ($f.Focos.Count) { $s | Add-Member -NotePropertyName focos -NotePropertyValue $f.Focos -Force }
            if ($s.texto -match '[{}]') { $erros += "slide ${n}: sobrou chave na fala. O marcador de foco e {alvo}, em minusculas: {numeros}, {tabela.2}, {direita.cartoes.1}" }
            # a capa nao tem o que destacar: fala longa nela e video parado (visto em 04/12/2026: 28 s na capa)
            $palavras = @($s.texto -split '\s+' | Where-Object { $_ }).Count
            if ($s.capa -and $palavras -gt 30 -and -not $resposta) { $erros += "slide ${n}: a fala da capa tem $palavras palavras e o maximo e 30 (uns 10 s). Leve o resto para o slide seguinte, com focos" }
            # sem tela, nao ha capa nem bloco para destacar: o teto de 30 palavras da capa nao faz sentido (14/12/2026)
            if ($resposta -and $s.capa) { $erros += "trecho ${n}: no nivel resposta nao ha tela, entao nao ha capa. Tire `"capa`": a primeira frase ja abre a resposta" }
            if ($resposta -and $s.focos) { $erros += "trecho ${n}: no nivel resposta nao ha bloco para destacar. Tire os marcadores {alvo} da fala" }
            $total += $palavras
        }
    }
    # video curto: quem recebe nao assiste apresentacao longa (pedido de 04/12/2026; o alto de 8 min foi demais)
    # no estudo, 6 min por modulo: o engajamento cai depois disso (Guo, Kim e Rubin, 2014); assunto maior vira outro modulo
    # resposta: a medida de 14/12/2026 (205 palavras em 1min11, uns 173 por minuto) com folga ate 1min30
    $teto = if ($estudo) { 1000 } elseif ($alto) { 900 } elseif ($resposta) { 250 } else { 380 }
    $minutos = if ($estudo) { 6 } elseif ($alto) { 5 } elseif ($resposta) { 1.5 } else { 2 }
    if ($total -gt $teto) { $erros += "a fala soma $total palavras e o teto do nivel e $teto (uns $minutos min). $(if ($resposta) { 'A resposta falada responde a pergunta e para: o resto vira conversa ou outro checkpoint' } else { "Corte slides ou leve o detalhe para a nota$(if ($estudo) { ', ou divida em mais um modulo' })" })" }
    # apresentacao pronta: uma pagina por segmento, conferido antes do audio para nao gastar pedido de voz
    if ($Apresentacao) {
        if (-not (Test-Path -LiteralPath $Apresentacao -PathType Leaf)) { $erros += "a apresentacao $Apresentacao nao existe" }
        else {
            $Apresentacao = (Resolve-Path -LiteralPath $Apresentacao).Path
            $nPag = [int](& $pwsh -NoProfile -ExecutionPolicy Bypass -File (Join-Path $aqui 'video\paginas_pdf.ps1') -Pdf $Apresentacao | Select-Object -Last 1)
            if ($nPag -ne $segs.Count) { $erros += "a apresentacao tem $nPag paginas e o roteiro tem $($segs.Count) segmentos: um segmento por pagina, na ordem" }
        }
        $comFoco = @($segs | Where-Object { $_.focos } | ForEach-Object { $_.slide })
        if ($comFoco) { $erros += "pagina(s) $($comFoco -join ', '): numa apresentacao pronta nao ha bloco para destacar. Tire os marcadores {alvo} da fala" }
    }
    if ($erros) { $linhas.Add('Roteiro: ' + ($erros -join '; ')); Fim 'FALHOU' 1 }
    $usado = Join-Path $Saida 'roteiro.usado.json'
    $rot | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $usado -Encoding utf8
    $linhas.Add("Saidas: $($quer -join ', ')")

    # ---- PDF (so se foi escolhido; os quadros do video sao outro PDF, dentro de video\)
    $pdf = $null; $pdfQuadros = $null; $notaPath = $null
    if ($Apresentacao) {
        # a apresentacao pronta e o proprio PDF e os quadros do video: uma pagina por segmento, sem foco
        $pdfQuadros = $Apresentacao
        if ($quer -contains 'pdf') {
            $pdf = Join-Path $Saida "$($rot.titulo).pdf"
            if ($pdf -ne $Apresentacao) { Copy-Item -LiteralPath $Apresentacao -Destination $pdf -Force }
            $linhas.Add("PDF: $pdf (apresentacao pronta, $($segs.Count) paginas)")
        }
    } else {
        if ($quer -contains 'pdf') {
            $pdf = & (Join-Path $aqui 'gerar_pdf.ps1') -Roteiro $usado -Saida $Saida | Select-Object -Last 1
            $linhas.Add("PDF: $pdf ($($segs.Count) slides$(if ($alto) { ", nivel $($rot.nivel)" }))")
        }
        # os quadros do video saem antes do audio: um foco com alvo errado para aqui, sem gastar pedido de voz
        if ($quer -contains 'video') { $pdfQuadros = & (Join-Path $aqui 'gerar_pdf.ps1') -Roteiro $usado -Saida (Join-Path $Saida 'video') -Quadros | Select-Object -Last 1 }
    }

    # ---- audio (scripts da pasta audio; a chave vem so de GEMINI_API_KEY)
    $m4a = $null; $mp4 = $null; $man = $null; $estado = 'OK'; $codigo = 0
    if ($precisaVoz) {
        $temChave = $env:GEMINI_API_KEY -or [Environment]::GetEnvironmentVariable('GEMINI_API_KEY', 'User')
        if (-not $temChave) {
            $linhas.Add('Audio: nao gerado. Falta a variavel de ambiente GEMINI_API_KEY do usuario.')
            $linhas.Add('ACAO_USUARIO: informar a falta da chave e perguntar ao usuario como disponibiliza-la. O audio exige Gemini e permanece pendente.')
            $estado = "PARCIAL ($(if ($pdf) { 'PDF pronto, ' })audio nao)"; $codigo = 2
        } else {
            $saidaAudio = Join-Path $Saida 'audio'
            $log = @(& $pwsh -NoProfile -ExecutionPolicy Bypass -File (Join-Path $aqui 'audio\publicar_audio.ps1') -Roteiro $usado -Saida $saidaAudio 2>&1 | ForEach-Object { "$_" })
            if ($LASTEXITCODE -eq 0) {
                Import-Module (Join-Path $aqui 'audio\GeminiAudio.psm1') -Force
                $manPath = Join-Path $saidaAudio 'manifesto-audio.json'
                $man = Get-Content -LiteralPath $manPath -Raw -Encoding utf8 | ConvertFrom-Json
                Assert-AudioGemini -Manifesto $man -Pasta $saidaAudio
                $origem = Join-Path $saidaAudio "$($rot.titulo).m4a"
                if ((Get-FileHash -LiteralPath $origem -Algorithm SHA256).Hash.ToLowerInvariant() -cne $man.m4a_sha256) { throw 'O M4A diverge do manifesto Gemini.' }
                if ($quer -contains 'audio') {
                    $m4a = Join-Path $Saida "$($rot.titulo).m4a"
                    Copy-Item -LiteralPath $origem -Destination $m4a -Force
                }
                $log | Where-Object { $_ -match '^(.udio|Confer.ncia):' } | ForEach-Object { $linhas.Add($_) }
                # wer alto com RESULT OK: em 08/12/2026 a voz voltou ao slide 1 no meio de um pedido (wer 0,496, 6 min contra 4:30)
                $wer = $log | Where-Object { $_ -match '^Confer.ncia:.*\bwer (\d+[,.]\d+)' } | ForEach-Object { [double]($Matches[1] -replace ',', '.') } | Select-Object -First 1
                if ($null -ne $wer -and $wer -gt 0.25) { $linhas.Add(("ALERTA: a transcricao diverge do roteiro (wer {0:0.000}; o bom fica perto de 0,08). A voz pode ter repetido ou pulado um trecho: ache o ponto nas palavras de audio\conferencia-audio.json, reescreva a frase dali e rode de novo." -f $wer)) }
                # fala pulada com o wer total baixo: em 12/12/2026 a voz deixou de fora as 69 palavras de um slide (wer 0,179, sem
                # alerta) e o video mostrou o slide por 1,3 s. Slide sem voz e refazer: o pedido de voz dele sai do cache, e o
                # video, o cofre e a conversa nao recebem nada.
                $conf = Get-Content -LiteralPath (Join-Path $saidaAudio 'conferencia-audio.json') -Raw -Encoding utf8 | ConvertFrom-Json
                $puladas = @(if ($conf.transcricao) { Get-FalasPuladas $segs ([string]$conf.transcricao.transcricao) })
                if ($puladas.Count) {
                    $linhas.Add('ALERTA: a voz pulou a fala do roteiro: ' + (($puladas | ForEach-Object { "slide $($_.Slide) ($($_.SemVoz) de $($_.Palavras) palavras sem voz, a partir de `"$($_.Trecho)`")" }) -join '; ') + '. O video mostraria o slide sem a fala.')
                    $ruins = @($man.slides | Where-Object { [int]$_.slide -in @($puladas | ForEach-Object Slide) } | ForEach-Object { $_.grupo } | Select-Object -Unique)
                    foreach ($g in $ruins) { Remove-Item -LiteralPath (Join-Path $saidaAudio "grupos\$g.json"), (Join-Path $saidaAudio "grupos\$g.wav") -ErrorAction SilentlyContinue }
                    $linhas.Add("REFAZER: o pedido de voz $($ruins -join ', ') saiu do cache. Reescreva a frase em que a voz parou (o fim do slide anterior ao pulado, ou o comeco dele) e rode o mesmo comando: so esse pedido volta ao Gemini. Nao mande nada antes de um resultado OK; o video, o cofre e a conversa nao receberam nada.")
                    $estado = "REFAZER (a voz pulou o slide $(($puladas | ForEach-Object Slide) -join ', '))"; $codigo = 3
                }
                if ($m4a) { $linhas.Add("M4A: $m4a") }
                # ---- video (pasta video): cada slide na tela durante a fala dele, com o foco no bloco que a fala trata.
                # Se falhar, o PDF e o audio continuam valendo.
                if ($quer -contains 'video' -and $codigo -ne 3) {
                    $mp4 = Join-Path $Saida "$($rot.titulo).mp4"
                    # O video sai do WAV conferido, nao do M4A: com o M4A o montador do Windows ja deixou a voz muda durante um quadro.
                    $logV = @(& $pwsh -NoProfile -ExecutionPolicy Bypass -File (Join-Path $aqui 'video\publicar_video.ps1') -Roteiro $usado -Quadros $pdfQuadros -Audio (Join-Path $saidaAudio $man.arquivo) -Manifesto $manPath -Saida $mp4 2>&1 | ForEach-Object { "$_" })
                    if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $mp4)) { $linhas.Add("Video: $mp4 ($($logV | Select-Object -Last 1))") }
                    else { $mp4 = $null; $linhas.Add('Video: nao gerado. ' + (($logV | Where-Object { $_.Trim() } | Select-Object -Last 2) -join ' | ')) }
                }
            } else {
                $linhas.Add('Audio: FALHOU. ' + (($log | Where-Object { $_.Trim() } | Select-Object -Last 3) -join ' | '))
                $linhas.Add('ACAO_USUARIO: explicar a falha concreta do Gemini e perguntar ao usuario como resolve-la. O audio permanece pendente e o provedor Gemini e obrigatorio.')
                $estado = "PARCIAL ($(if ($pdf) { 'PDF pronto, ' })audio nao)"; $codigo = 2
            }
        }
    }

    # ---- nota para o cofre (so se foi escolhida; sem o PDF, a nota nao embute as paginas)
    if ($quer -contains 'nota') {
    $desc = if ($rot.observacao) { [string]$rot.observacao } else { "Resumo para decidir em $($segs.Count) slides." }
    $titulo = [string]$rot.titulo
    $nota = @('---', 'type: apresentacao', "title: `"$titulo`"", "description: `"$($desc -replace '"', "'")`"", 'status: draft',
        "atualizado: $(Get-Date -Format 'yyyy-MM-dd')")
    if (-not $alto) {
        # padrao: um bloco por slide, com a pagina do PDF embutida e a fala
        $nota += '---', '', "# $titulo", ''
        if ($mp4) { $nota += "![[$titulo.mp4]]", '' }
        if ($m4a) { $nota += "![[$titulo.m4a]]", '' }
        foreach ($s in $segs) {
            $nota += "## $($s.slide). $($s.titulo)", ''
            if ($pdf) { $nota += "![[$titulo.pdf#page=$($s.slide)&height=420]]", '' }
            if ($s.texto) { $nota += [string]$s.texto, '' }
        }
    } else {
        # alto: a pagina de apresentacao, como as de decisao do cofre de trabalho
        if ($rot.publico) { $nota += "publico: `"$($rot.publico -replace '"', "'")`"" }
        if ($estudo -and $rot.trilha) { $nota += "trilha: `"$($rot.trilha -replace '"', "'")`"" }
        if ($estudo -and $rot.modulo) { $nota += "modulo: `"$($rot.modulo -replace '"', "'")`"" }
        $nota += "slides: $($segs.Count)", "nivel: $(if ($estudo) { 'estudo' } else { 'alto' })", '---', '', "# $titulo", ''
        if ($rot.resumo) { $nota += '> [!summary] Em uma frase'; $nota += Citar ([string]$rot.resumo); $nota += '', '^resumo', '' }
        # dentro de tabela, o "|" do link com apelido precisa ser "\|"
        $arquivos = @($(if ($pdf) { "[[$titulo.pdf\|PDF]]" }), $(if ($mp4) { "[[$titulo.mp4\|Vídeo]]" }), $(if ($m4a) { "[[$titulo.m4a\|Áudio]]" })) | Where-Object { $_ }
        $nota += '| | |', '| --- | --- |'
        if ($rot.estado) { $nota += "| **Estado** | $($rot.estado) |" }
        if ($arquivos) { $nota += "| **Arquivos** | $($arquivos -join ' · ') |" }
        if ($rot.apoio) { $nota += "| **Material de apoio** | $((@($rot.apoio) | ForEach-Object { ([string]$_) -replace '(?<!\\)\|', '\|' }) -join ' · ') |" }
        if ($estudo) {
            if ($rot.trilha) { $nota += "| **Trilha** | $($rot.trilha)$(if ($rot.modulo) { ", módulo $($rot.modulo)" }) |" }
            $nota += '| **Como estudar** | Leia os nomes antes do vídeo. Assista sem pausar, a não ser quando a fala pedir. Depois responda o Teste-se sem olhar e só então abra a resposta. Repita o Teste-se nos dias da revisão. |', '', '^ficha', ''
            # pre-treino (Mayer): os nomes e o que eles sao antes da explicacao
            $nota += '## Antes do vídeo: os nomes', '', '| Nome | O que é |', '| --- | --- |'
            foreach ($g in @($rot.glossario)) { if ($g) { $nota += "| **$(([string]$g.termo) -replace '\|', '\|')** | $(([string]$g.definicao) -replace '\|', '\|') |" } }
            $nota += ''
        } else {
            $nota += '| **Como usar** | Modo de leitura (`Ctrl+E`). Clique no título de uma expansão para abrir. O vídeo mostra cada slide junto com a fala; só com o áudio, acompanhe pela tabela de tempos. |', '', '^ficha', ''
        }
        if ($mp4) { $nota += '## Vídeo', '', "![[$titulo.mp4]]", '', 'Os slides avançam junto com a fala, e o bloco que ela trata fica em destaque.', '' }
        if ($m4a) {
            $nota += '## Resumo em áudio', '', "![[$titulo.m4a]]", ''
            $dur = if ($man.duracao) { "$($man.duracao), p" } else { 'P' }
            $nota += "${dur}ara ouvir com o PDF aberto. A tabela diz em que minuto começa cada slide.", ''
            if ($man.slides) {
                # com o video, o inicio de cada slide e o da linha do tempo dele (pela primeira palavra dita): a divisa do
                # manifesto, entre slides do mesmo pedido de voz, errou ate 4,5 s em 05/12/2026
                $inicio = @{}
                $arqLinha = if ($mp4) { Join-Path (Split-Path -Parent $pdfQuadros) 'linha-do-tempo.json' }
                if ($arqLinha -and (Test-Path -LiteralPath $arqLinha)) {
                    foreach ($q in @((Get-Content -LiteralPath $arqLinha -Raw -Encoding utf8 | ConvertFrom-Json).quadros)) { if (-not $inicio.ContainsKey([int]$q.slide)) { $inicio[[int]$q.slide] = [double]$q.inicio_s } }
                }
                $nota += '| Slide | Começa em |', '| --- | --- |'
                foreach ($t in @($man.slides)) {
                    $s = $segs | Where-Object { $_.slide -eq [int]$t.slide } | Select-Object -First 1
                    $quando = if ($inicio.ContainsKey([int]$t.slide)) { '{0:mm\:ss}' -f [timespan]::FromSeconds([math]::Floor($inicio[[int]$t.slide])) } else { $t.inicio }
                    $nota += "| $($t.slide) · $(NomeCurto $s) | $quando |"
                }
                $nota += ''
            }
            $nota += '> [!quote]- O texto do áudio'
            $primeiro = $true
            foreach ($s in $segs) { if (-not $primeiro) { $nota += '>' }; $primeiro = $false; $nota += "> **$($s.slide) · $(NomeCurto $s).** $($s.texto)" }
            $nota += ''
        }
        foreach ($s in $segs) {
            $nota += "## $($s.slide) · $(NomeCurto $s)", ''
            if ($pdf) { $nota += "![[$titulo.pdf#page=$($s.slide)&height=420]]", '' }
            $fala = if ($s.fala) { [string]$s.fala } elseif (-not $s.capa) { [string]$s.titulo } else { '' }
            if ($fala) { $nota += "**Fala:** $fala", '' }
            $rotuloExp = if ($estudo) { 'Para aprofundar' } else { 'Expansão' }
            foreach ($e in @($s.expansoes)) { if (-not $e) { continue }; $nota += "> [!tip]- $rotuloExp · $($e.titulo)"; $nota += Citar ([string]$e.texto); $nota += '' }
            # no estudo, as perguntas nao ficam ao lado do slide (a resposta estaria a vista): vao juntas para o Teste-se
            if (-not $estudo) { foreach ($q in @($s.perguntas)) { if (-not $q) { continue }; $nota += "> [!question]- Se perguntarem: `"$($q.p)`""; $nota += Citar ([string]$q.r); $nota += '' } }
        }
        if ($estudo) {
            # pratica de recuperacao e revisao espacada: as duas tecnicas de maior utilidade em Dunlosky et al. (2013)
            $nota += '## Teste-se', '', 'Responda em voz alta ou por escrito antes de abrir cada resposta. Tentar lembrar, mesmo errando, fixa mais que reler.', ''
            foreach ($s in $segs) { foreach ($q in @($s.perguntas)) { if (-not $q) { continue }; $nota += "> [!question]- $($q.p)"; $nota += Citar ("$([string]$q.r) *(Slide $($s.slide).)*"); $nota += '' } }
            $hojeEstudo = Get-Date
            $nota += '## Revisão', '', 'Espaçar a revisão fixa mais que estudar tudo de uma vez. Marque cada dia quando fizer o Teste-se sem olhar; o que errar, reveja no slide citado.', ''
            foreach ($d in 1, 3, 7) { $nota += "- [ ] $($hojeEstudo.AddDays($d).ToString('dd/MM/yyyy')) · Teste-se deste módulo, sem olhar" }
            $nota += ''
        }
        $nota += '> [!note]- Histórico', "> - $(Get-Date -Format 'yyyy-MM-dd') · Primeira versão, no nível $(if ($estudo) { 'estudo' } else { 'alto' }).", ''
        $nota += '## Em andamento', '<!-- Seu espaço: o retorno e as decisões. O agente lê antes de continuar e registra embaixo, num bloco "Aplicado em", o que fez. -->'
    }
    $notaPath = Join-Path $Saida "$titulo.md"
    $nota | Set-Content -LiteralPath $notaPath -Encoding utf8
    $linhas.Add("Nota: $notaPath")
    }
    # o video era a unica saida e nao saiu: nada foi entregue (com outras saidas, elas continuam valendo e o resultado e OK)
    if ($quer -contains 'video' -and -not $mp4 -and $codigo -eq 0 -and -not ($pdf -or $m4a -or $notaPath)) { $estado = 'PARCIAL (video nao gerado)'; $codigo = 2 }

    if ($CopiarPara -and $codigo -ne 3) {
        New-Item -ItemType Directory -Force -Path $CopiarPara | Out-Null
        foreach ($f in @($pdf, $m4a, $mp4, $notaPath) | Where-Object { $_ }) { Copy-Item -LiteralPath $f -Destination $CopiarPara -Force }
        $linhas.Add("Copiado para: $CopiarPara")
    }
    # o video toca no corpo da conversa (04/12/2026): o card do app so toca o que esta dentro da pasta da
    # conversa (mandado do cofre, vira so um card). Copia para <conversa>\.claude\video, fora do git, e da o caminho a mandar
    # o M4A vai junto (14/12/2026): na resposta falada ele e a entrega, e ia a mao para a pasta da conversa
    if ($Conversa -and ($mp4 -or $pdf -or $m4a) -and $codigo -ne 3) {
        $dv = Join-Path $Conversa '.claude\video'
        New-Item -ItemType Directory -Force -Path $dv | Out-Null
        Set-Content -LiteralPath (Join-Path $dv '.gitignore') -Value '*' -Encoding utf8
        # copia so para tocar: a anterior sai a cada geracao, e o original fica no cofre (04/12/2026)
        # numa trilha de estudo, os outros modulos ficam (o titulo de cada modulo comeca pela trilha), para tocar todos na conversa
        $trilha = if ($estudo -and $rot.trilha) { [string]$rot.trilha } else { '' }
        Get-ChildItem -LiteralPath $dv -File | Where-Object { $_.Name -ne '.gitignore' -and -not ($trilha -and $_.Name.StartsWith($trilha)) } | Remove-Item -Force
        foreach ($a in @($mp4, $pdf, $m4a) | Where-Object { $_ }) { Copy-Item -LiteralPath $a -Destination $dv -Force }
        $linhas.Add("Para a conversa: $((@($mp4, $pdf, $m4a) | Where-Object { $_ } | ForEach-Object { Join-Path $dv (Split-Path $_ -Leaf) }) -join ' | ')")
    }
    Fim $estado $codigo
} catch {
    $linhas.Add("Erro: $($_.Exception.Message)")
    Fim 'FALHOU' 1
}
