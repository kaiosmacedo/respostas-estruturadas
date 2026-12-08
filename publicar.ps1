# Um comando so: roteiro -> PDF + audio (M4A) + video (MP4: as paginas avancando com a fala) + nota para o cofre + resumo curto em resultado.txt.
# Quem conduz (Claude ou Codex) escreve o roteiro, roda isto em segundo plano e le so o resultado.
# Nivel "padrao" (o de sempre) ou "alto" ("nivel": "alto" no roteiro): no alto, a nota ganha ficha, tempos do audio,
# fala curta, expansoes e "Se perguntarem" por slide.
# Foco no video: marcadores {alvo} dentro de "texto" ({numeros}, {tabela.2}, {direita.cartoes.1}, {titulo}, {tudo}) dizem
# o que a fala trata dali em diante. Saem da fala antes do audio e viram "focos" (alvo + posicao no texto) no roteiro usado.
# Apresentacao pronta (-Apresentacao <pdf>): a fala vai por cima das paginas de um PDF que ja existe, uma pagina por
# segmento, sem gerar slides. Sem bloco para destacar, nao ha marcador de foco: cada pagina fica na tela durante a fala dela.
# Uso: pwsh -NoProfile -File publicar.ps1 -Roteiro <roteiro.json> -Saida <pasta> [-Apresentacao <pdf>] [-CopiarPara <pasta>] [-Conversa <pasta da conversa>] [-SemAudio]
param(
    [Parameter(Mandatory)] [string] $Roteiro,
    [Parameter(Mandatory)] [string] $Saida,
    [string] $Apresentacao,   # nao "-Pdf": no PowerShell o parametro e a variavel $pdf do script seriam a mesma
    [string] $CopiarPara,
    [string] $Conversa,   # o app so toca na conversa o video que esta dentro da pasta dela
    [switch] $SemAudio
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
    $alto = $rot.nivel -eq 'alto'
    $erros = @()
    if (-not $rot.titulo) { $erros += 'falta "titulo"' }
    elseif ($rot.titulo.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0) { $erros += '"titulo" vira nome de arquivo: tire os caracteres \ / : * ? " < > |' }
    if ($segs.Count -eq 0) { $erros += 'falta "segmentos"' }
    if ($rot.nivel -and $rot.nivel -notin 'padrao', 'alto') { $erros += '"nivel" e "padrao" ou "alto"' }
    if (-not $SemAudio) { foreach ($k in 'modelo', 'voz') { if (-not $rot.$k) { $erros += "falta `"$k`" (ou rode com -SemAudio)" } } }
    $n = 0
    $total = 0
    foreach ($s in $segs) {
        $n++
        if (-not $s.titulo) { $erros += "slide ${n}: falta `"titulo`"" }
        if ($s.nivel -and $s.nivel -notin 'padrao', 'alto') { $erros += "slide ${n}: `"nivel`" e `"padrao`" ou `"alto`"" }
        if (-not $SemAudio -and -not $s.texto) { $erros += "slide ${n}: falta `"texto`" (a fala)" }
        $s | Add-Member -NotePropertyName slide -NotePropertyValue $n -Force
        if ($s.texto) {
            $f = TirarFocos ([string]$s.texto)
            $s.texto = $f.Texto
            if ($f.Focos.Count) { $s | Add-Member -NotePropertyName focos -NotePropertyValue $f.Focos -Force }
            if ($s.texto -match '[{}]') { $erros += "slide ${n}: sobrou chave na fala. O marcador de foco e {alvo}, em minusculas: {numeros}, {tabela.2}, {direita.cartoes.1}" }
            # a capa nao tem o que destacar: fala longa nela e video parado (visto em 04/12/2026: 28 s na capa)
            $palavras = @($s.texto -split '\s+' | Where-Object { $_ }).Count
            if ($s.capa -and $palavras -gt 30) { $erros += "slide ${n}: a fala da capa tem $palavras palavras e o maximo e 30 (uns 10 s). Leve o resto para o slide seguinte, com focos" }
            $total += $palavras
        }
    }
    # video curto: quem recebe nao assiste apresentacao longa (pedido de 04/12/2026; o alto de 8 min foi demais)
    $teto = if ($alto) { 900 } else { 380 }
    if ($total -gt $teto) { $erros += "a fala soma $total palavras e o teto do nivel e $teto (uns $(if ($alto) { 5 } else { 2 }) min). Corte slides ou leve o detalhe para a nota" }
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

    # ---- PDF
    if ($Apresentacao) {
        # a apresentacao pronta e o proprio PDF e os quadros do video: uma pagina por segmento, sem foco
        $pdf = Join-Path $Saida "$($rot.titulo).pdf"
        if ($pdf -ne $Apresentacao) { Copy-Item -LiteralPath $Apresentacao -Destination $pdf -Force }
        $pdfQuadros = $pdf
        $linhas.Add("PDF: $pdf (apresentacao pronta, $($segs.Count) paginas)")
    } else {
        $pdf = & (Join-Path $aqui 'gerar_pdf.ps1') -Roteiro $usado -Saida $Saida | Select-Object -Last 1
        $linhas.Add("PDF: $pdf ($($segs.Count) slides$(if ($alto) { ', nivel alto' }))")
        # os quadros do video saem antes do audio: um foco com alvo errado para aqui, sem gastar pedido de voz
        $pdfQuadros = if (-not $SemAudio) { & (Join-Path $aqui 'gerar_pdf.ps1') -Roteiro $usado -Saida (Join-Path $Saida 'video') -Quadros | Select-Object -Last 1 }
    }

    # ---- audio (scripts da pasta audio; a chave vem so de GEMINI_API_KEY)
    $m4a = $null; $mp4 = $null; $man = $null; $estado = 'OK'; $codigo = 0
    if (-not $SemAudio) {
        $temChave = $env:GEMINI_API_KEY -or [Environment]::GetEnvironmentVariable('GEMINI_API_KEY', 'User')
        if (-not $temChave) {
            $linhas.Add('Audio: nao gerado. Falta a variavel de ambiente GEMINI_API_KEY do usuario.')
            $linhas.Add('ACAO_USUARIO: informar a falta da chave e perguntar ao usuario como disponibiliza-la. O audio exige Gemini e permanece pendente.')
            $estado = 'PARCIAL (PDF pronto, audio nao)'; $codigo = 2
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
                $m4a = Join-Path $Saida "$($rot.titulo).m4a"
                Copy-Item -LiteralPath $origem -Destination $m4a -Force
                $log | Where-Object { $_ -match '^(.udio|Confer.ncia):' } | ForEach-Object { $linhas.Add($_) }
                $linhas.Add("M4A: $m4a")
                # ---- video (pasta video): cada slide na tela durante a fala dele, com o foco no bloco que a fala trata.
                # Se falhar, o PDF e o audio continuam valendo.
                $mp4 = Join-Path $Saida "$($rot.titulo).mp4"
                # O video sai do WAV conferido, nao do M4A: com o M4A o montador do Windows ja deixou a voz muda durante um quadro.
                $logV = @(& $pwsh -NoProfile -ExecutionPolicy Bypass -File (Join-Path $aqui 'video\publicar_video.ps1') -Roteiro $usado -Quadros $pdfQuadros -Audio (Join-Path $saidaAudio $man.arquivo) -Manifesto $manPath -Saida $mp4 2>&1 | ForEach-Object { "$_" })
                if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $mp4)) { $linhas.Add("Video: $mp4 ($($logV | Select-Object -Last 1))") }
                else { $mp4 = $null; $linhas.Add('Video: nao gerado. ' + (($logV | Where-Object { $_.Trim() } | Select-Object -Last 2) -join ' | ')) }
            } else {
                $linhas.Add('Audio: FALHOU. ' + (($log | Where-Object { $_.Trim() } | Select-Object -Last 3) -join ' | '))
                $linhas.Add('ACAO_USUARIO: explicar a falha concreta do Gemini e perguntar ao usuario como resolve-la. O audio permanece pendente e o provedor Gemini e obrigatorio.')
                $estado = 'PARCIAL (PDF pronto, audio nao)'; $codigo = 2
            }
        }
    }

    # ---- nota para o cofre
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
            $nota += "## $($s.slide). $($s.titulo)", '', "![[$titulo.pdf#page=$($s.slide)&height=420]]", ''
            if ($s.texto) { $nota += [string]$s.texto, '' }
        }
    } else {
        # alto: a pagina de apresentacao, como as de decisao do cofre de trabalho
        if ($rot.publico) { $nota += "publico: `"$($rot.publico -replace '"', "'")`"" }
        $nota += "slides: $($segs.Count)", 'nivel: alto', '---', '', "# $titulo", ''
        if ($rot.resumo) { $nota += '> [!summary] Em uma frase'; $nota += Citar ([string]$rot.resumo); $nota += '', '^resumo', '' }
        # dentro de tabela, o "|" do link com apelido precisa ser "\|"
        $arquivos = "[[$titulo.pdf\|PDF]]" + $(if ($mp4) { " · [[$titulo.mp4\|Vídeo]]" }) + $(if ($m4a) { " · [[$titulo.m4a\|Áudio]]" })
        $nota += '| | |', '| --- | --- |'
        if ($rot.estado) { $nota += "| **Estado** | $($rot.estado) |" }
        $nota += "| **Arquivos** | $arquivos |"
        if ($rot.apoio) { $nota += "| **Material de apoio** | $((@($rot.apoio) | ForEach-Object { ([string]$_) -replace '(?<!\\)\|', '\|' }) -join ' · ') |" }
        $nota += '| **Como usar** | Modo de leitura (`Ctrl+E`). Clique no título de uma expansão para abrir. O vídeo mostra cada slide junto com a fala; só com o áudio, acompanhe pela tabela de tempos. |', '', '^ficha', ''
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
            $nota += "## $($s.slide) · $(NomeCurto $s)", '', "![[$titulo.pdf#page=$($s.slide)&height=420]]", ''
            $fala = if ($s.fala) { [string]$s.fala } elseif (-not $s.capa) { [string]$s.titulo } else { '' }
            if ($fala) { $nota += "**Fala:** $fala", '' }
            foreach ($e in @($s.expansoes)) { if (-not $e) { continue }; $nota += "> [!tip]- Expansão · $($e.titulo)"; $nota += Citar ([string]$e.texto); $nota += '' }
            foreach ($q in @($s.perguntas)) { if (-not $q) { continue }; $nota += "> [!question]- Se perguntarem: `"$($q.p)`""; $nota += Citar ([string]$q.r); $nota += '' }
        }
        $nota += '> [!note]- Histórico', "> - $(Get-Date -Format 'yyyy-MM-dd') · Primeira versão, no nível alto.", ''
        $nota += '## Em andamento', '<!-- Seu espaço: o retorno e as decisões. O agente lê antes de continuar e registra embaixo, num bloco "Aplicado em", o que fez. -->'
    }
    $notaPath = Join-Path $Saida "$titulo.md"
    $nota | Set-Content -LiteralPath $notaPath -Encoding utf8
    $linhas.Add("Nota: $notaPath")

    if ($CopiarPara) {
        New-Item -ItemType Directory -Force -Path $CopiarPara | Out-Null
        foreach ($f in @($pdf, $m4a, $mp4, $notaPath) | Where-Object { $_ }) { Copy-Item -LiteralPath $f -Destination $CopiarPara -Force }
        $linhas.Add("Copiado para: $CopiarPara")
    }
    # o video toca no corpo da conversa (04/12/2026): o card do app so toca o que esta dentro da pasta da
    # conversa (mandado do cofre, vira so um card). Copia para <conversa>\.claude\video, fora do git, e da o caminho a mandar
    if ($Conversa -and $mp4) {
        $dv = Join-Path $Conversa '.claude\video'
        New-Item -ItemType Directory -Force -Path $dv | Out-Null
        Set-Content -LiteralPath (Join-Path $dv '.gitignore') -Value '*' -Encoding utf8
        # copia so para tocar: a anterior sai a cada geracao, e o original fica no cofre (04/12/2026)
        Get-ChildItem -LiteralPath $dv -File | Where-Object Name -ne '.gitignore' | Remove-Item -Force
        foreach ($a in @($mp4, $pdf) | Where-Object { $_ }) { Copy-Item -LiteralPath $a -Destination $dv -Force }
        $linhas.Add("Para a conversa: $((@($mp4, $pdf) | Where-Object { $_ } | ForEach-Object { Join-Path $dv (Split-Path $_ -Leaf) }) -join ' | ')")
    }
    Fim $estado $codigo
} catch {
    $linhas.Add("Erro: $($_.Exception.Message)")
    Fim 'FALHOU' 1
}
