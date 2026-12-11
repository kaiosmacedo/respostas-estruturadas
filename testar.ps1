# Confere o fluxo sem usar a API: o exemplo sai com uma pagina por slide, e um slide com conteudo demais e recusado.
# Uso: pwsh -NoProfile -File testar.ps1
$ErrorActionPreference = 'Stop'
$aqui = $PSScriptRoot
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('kit-teste-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $tmp | Out-Null

& pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $aqui 'exemplo.roteiro.json') -Saida (Join-Path $tmp 'ok') -SemAudio | Out-Null
if ($LASTEXITCODE -ne 0) { throw "O exemplo deveria passar. Veja $tmp\ok\resultado.txt" }
foreach ($ext in 'pdf', 'md') { if (-not (Test-Path (Join-Path $tmp "ok\Exemplo de resumo para decidir.$ext"))) { throw "Faltou o .$ext do exemplo." } }

$r = Get-Content -LiteralPath (Join-Path $aqui 'exemplo.roteiro.json') -Raw -Encoding utf8 | ConvertFrom-Json
$r.segmentos[1].pontos = @(1..40 | ForEach-Object { "Ponto de numero $_" })
$r | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $tmp 'estouro.json') -Encoding utf8
& pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $tmp 'estouro.json') -Saida (Join-Path $tmp 'estouro') -SemAudio | Out-Null
if ($LASTEXITCODE -eq 0) { throw 'Um slide com 40 pontos deveria ser recusado.' }

# Acima de 8 slides o PDF conta as paginas em dois niveis: 9 slides tem de passar.
$r = Get-Content -LiteralPath (Join-Path $aqui 'exemplo.roteiro.json') -Raw -Encoding utf8 | ConvertFrom-Json
$r.segmentos = @(1..9 | ForEach-Object { [pscustomobject]@{ titulo = "Slide $_"; pontos = @('Um ponto') } })
$r | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $tmp 'nove.json') -Encoding utf8
& pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $tmp 'nove.json') -Saida (Join-Path $tmp 'nove') -SemAudio | Out-Null
if ($LASTEXITCODE -ne 0) { throw "Um roteiro de 9 slides deveria passar. Veja $tmp\nove\resultado.txt" }

# Nivel alto: o exemplo passa, e a nota traz ficha, fala, expansao e "Se perguntarem", com o link da ficha escapado na tabela.
& pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $aqui 'exemplo-alto.roteiro.json') -Saida (Join-Path $tmp 'alto') -SemAudio | Out-Null
if ($LASTEXITCODE -ne 0) { throw "O exemplo do nivel alto deveria passar. Veja $tmp\alto\resultado.txt" }
$nota = Get-Content -LiteralPath (Join-Path $tmp 'alto\Exemplo de resumo no nivel alto.md') -Raw -Encoding utf8
foreach ($t in '^ficha', '> [!summary] Em uma frase', '**Fala:**', '> [!tip]- Expansão', '> [!question]- Se perguntarem', '## Em andamento', '.pdf\|PDF]]') {
    if (-not $nota.Contains($t)) { throw "A nota do nivel alto deveria ter: $t" }
}
# Nivel alto com conteudo demais tambem e recusado.
$r = Get-Content -LiteralPath (Join-Path $aqui 'exemplo-alto.roteiro.json') -Raw -Encoding utf8 | ConvertFrom-Json
$r.segmentos[1] | Add-Member -NotePropertyName pontos -NotePropertyValue @(1..30 | ForEach-Object { "Ponto de numero $_" }) -Force
$r | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $tmp 'alto-estouro.json') -Encoding utf8
& pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $tmp 'alto-estouro.json') -Saida (Join-Path $tmp 'alto-estouro') -SemAudio | Out-Null
if ($LASTEXITCODE -eq 0) { throw 'Um slide do nivel alto com 30 pontos deveria ser recusado.' }

# Modo continuacao: o exemplo passa; a tela de decisao sem o caso (caixa) ou sem a resposta pronta e a de duvida sem a pergunta sao recusadas.
& pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $aqui 'exemplo-continuacao.roteiro.json') -Saida (Join-Path $tmp 'cont') -SemAudio | Out-Null
if ($LASTEXITCODE -ne 0) { throw "O exemplo do modo continuacao deveria passar. Veja $tmp\cont\resultado.txt" }
$casosCont = @(
    @{ n = 'sem-caso'; f = { param($x) $x.segmentos[6].PSObject.Properties.Remove('caixa') }; m = 'Do que se trata' },
    @{ n = 'sem-responda'; f = { param($x) $x.segmentos[6].destaque = 'Recomendo A.' }; m = 'Responda' },
    @{ n = 'duvida-sem-pergunta'; f = { param($x) $x.segmentos[4].PSObject.Properties.Remove('caixa') }; m = 'Sua pergunta' },
    @{ n = 'padrao-sem-alto'; f = { param($x) $x.nivel = 'padrao' }; m = 'no segmento' }   # no padrao, a caixa so aparece com "nivel": "alto" no slide
)
foreach ($caso in $casosCont) {
    $r = Get-Content -LiteralPath (Join-Path $aqui 'exemplo-continuacao.roteiro.json') -Raw -Encoding utf8 | ConvertFrom-Json
    & $caso.f $r
    $r | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $tmp "$($caso.n).json") -Encoding utf8
    & pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $tmp "$($caso.n).json") -Saida (Join-Path $tmp $caso.n) -SemAudio | Out-Null
    $cod = $LASTEXITCODE
    $res = Get-Content -LiteralPath (Join-Path $tmp "$($caso.n)\resultado.txt") -Raw -Encoding utf8
    if ($cod -eq 0 -or -not $res.Contains($caso.m)) { throw "No modo continuacao, o roteiro '$($caso.n)' deveria ser recusado citando '$($caso.m)'." }
}

# Modo retomada (so no kit: depende do Central): o exemplo passa, com a tela de decisao no formato da continuacao.
$exRet = Join-Path $aqui 'exemplo-retomada.roteiro.json'
if (Test-Path -LiteralPath $exRet) {
    & pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro $exRet -Saida (Join-Path $tmp 'retomada') -SemAudio | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "O exemplo do modo retomada deveria passar. Veja $tmp\retomada\resultado.txt" }
}

# Nivel estudo: o exemplo passa no visual do alto; a nota traz os nomes antes do video, o Teste-se junto no fim (sem as
# perguntas ao lado dos slides) e a revisao em tres datas. Sem glossario, ou com o titulo fora da trilha, e recusado.
& pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $aqui 'exemplo-estudo.roteiro.json') -Saida (Join-Path $tmp 'estudo') -SemAudio | Out-Null
if ($LASTEXITCODE -ne 0) { throw "O exemplo do nivel estudo deveria passar. Veja $tmp\estudo\resultado.txt" }
$nota = Get-Content -LiteralPath (Join-Path $tmp 'estudo\Exemplo de estudo - 1 de 2 - O que e uma nota fiscal eletronica.md') -Raw -Encoding utf8
foreach ($t in 'nivel: estudo', 'trilha: "Exemplo de estudo"', '## Antes do vídeo: os nomes', '| **Esquema (XSD)** |', '> [!tip]- Para aprofundar', '## Teste-se', '> [!question]- O que o esquema (XSD) define?', '## Revisão', '- [ ] ') {
    if (-not $nota.Contains($t)) { throw "A nota do nivel estudo deveria ter: $t" }
}
if ($nota.Contains('Se perguntarem') -or $nota.IndexOf('## Antes do vídeo') -gt $nota.IndexOf('## 1 ·')) { throw 'No estudo, os nomes vem antes dos slides e as perguntas so no Teste-se.' }
if (@([regex]::Matches($nota, '(?m)^- \[ \] ')).Count -ne 3) { throw 'A revisao do estudo deveria ter tres datas.' }
foreach ($caso in 'sem-glossario', 'fora-da-trilha') {
    $r = Get-Content -LiteralPath (Join-Path $aqui 'exemplo-estudo.roteiro.json') -Raw -Encoding utf8 | ConvertFrom-Json
    if ($caso -eq 'sem-glossario') { $r.PSObject.Properties.Remove('glossario') } else { $r.titulo = 'Outro nome de modulo' }
    $r | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $tmp "estudo-$caso.json") -Encoding utf8
    & pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $tmp "estudo-$caso.json") -Saida (Join-Path $tmp "estudo-$caso") -SemAudio | Out-Null
    if ($LASTEXITCODE -eq 0) { throw "O roteiro do estudo $caso deveria ser recusado." }
}

# Foco e video sem API. Os marcadores {alvo} saem da fala e viram "focos"; o PDF de quadros tem uma pagina por slide e por
# foco; um alvo que nao existe e recusado; e o publicar_video.ps1 monta a linha do tempo e o MP4 com um WAV mudo.
$usado = Join-Path $tmp 'ok\roteiro.usado.json'
$u = Get-Content -LiteralPath $usado -Raw -Encoding utf8 | ConvertFrom-Json
$nSl = @($u.segmentos).Count
$nFocos = @($u.segmentos | ForEach-Object { @($_.focos) } | Where-Object { $_ }).Count
if ($nFocos -lt 2 -or ($u.segmentos | Where-Object { $_.texto -match '[{}]' })) { throw 'Os marcadores de foco do exemplo deveriam sair da fala e virar "focos".' }
$pdfQ = & pwsh -NoProfile -File (Join-Path $aqui 'gerar_pdf.ps1') -Roteiro $usado -Saida (Join-Path $tmp 'ok\video') -Quadros | Select-Object -Last 1
if ($LASTEXITCODE -ne 0) { throw 'O PDF de quadros do exemplo deveria sair.' }
& pwsh -NoProfile -File (Join-Path $aqui 'gerar_pdf.ps1') -Roteiro (Join-Path $tmp 'alto\roteiro.usado.json') -Saida (Join-Path $tmp 'alto\video') -Quadros | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Os focos do exemplo do nivel alto deveriam existir nos slides.' }
$e = Get-Content -LiteralPath $usado -Raw -Encoding utf8 | ConvertFrom-Json
$e.segmentos[1] | Add-Member -NotePropertyName focos -NotePropertyValue @([pscustomobject]@{ alvo = 'grafico.9'; frac = 0.5 }) -Force
$e | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $tmp 'foco-errado.json') -Encoding utf8
& pwsh -NoProfile -File (Join-Path $aqui 'gerar_pdf.ps1') -Roteiro (Join-Path $tmp 'foco-errado.json') -Saida (Join-Path $tmp 'foco-errado') -Quadros 2>&1 | Out-Null
if ($LASTEXITCODE -eq 0) { throw 'Um foco com alvo que nao existe no slide deveria ser recusado.' }
# O que esta na tela e a fala nunca acende e recusado antes do audio, pelo nome; o marcador do bloco inteiro acende os itens.
$ap = [ordered]@{ titulo = 'Teste do apagado'; segmentos = @([ordered]@{ titulo = 'Tres pontos'; pontos = @('Um', 'Dois', 'Tres'); destaque = 'Fecho'; texto = '{pontos.1}Um. {pontos.2}Dois.' }) }
foreach ($caso in 'apagado', 'aceso') {
    if ($caso -eq 'aceso') { $ap.segmentos[0].texto = '{pontos}Um, dois e tres. {destaque}E o fecho.' }
    $ap | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $tmp "$caso.json") -Encoding utf8
    & pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $tmp "$caso.json") -Saida (Join-Path $tmp $caso) -SemAudio | Out-Null
    $msg = & pwsh -NoProfile -File (Join-Path $aqui 'gerar_pdf.ps1') -Roteiro (Join-Path $tmp "$caso\roteiro.usado.json") -Saida (Join-Path $tmp "$caso\video") -Quadros 2>&1 | Out-String
    if ($caso -eq 'apagado' -and ($LASTEXITCODE -eq 0 -or $msg -notmatch '\{pontos\.3\}' -or $msg -notmatch '\{destaque\}')) { throw 'Um ponto e um destaque que a fala nunca acende deveriam ser recusados, pelo nome.' }
    if ($caso -eq 'aceso' -and $LASTEXITCODE -ne 0) { throw "O marcador {pontos} deveria acender os tres pontos: $msg" }
}

$porSlide = 4; $taxa = 8000; $dados = $taxa * 2 * $porSlide * $nSl; $ascii = [Text.Encoding]::ASCII
$b = [IO.BinaryWriter]::new([IO.File]::Create((Join-Path $tmp 'mudo.wav')))
$b.Write($ascii.GetBytes('RIFF')); $b.Write([int](36 + $dados)); $b.Write($ascii.GetBytes('WAVEfmt ')); $b.Write([int]16); $b.Write([int16]1); $b.Write([int16]1)
$b.Write([int]$taxa); $b.Write([int]($taxa * 2)); $b.Write([int16]2); $b.Write([int16]16); $b.Write($ascii.GetBytes('data')); $b.Write([int]$dados); $b.Write([byte[]]::new($dados)); $b.Close()
@{ arquivo = 'mudo.wav'; duracao_s = $porSlide * $nSl; slides = @(1..$nSl | ForEach-Object { @{ slide = $_; inicio_s = ($_ - 1) * $porSlide } }) } |
    ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $tmp 'manifesto.json') -Encoding utf8
& pwsh -NoProfile -File (Join-Path $aqui 'video\publicar_video.ps1') -Roteiro $usado -Quadros $pdfQ -Audio (Join-Path $tmp 'mudo.wav') -Manifesto (Join-Path $tmp 'manifesto.json') -Saida (Join-Path $tmp 'ok\exemplo.mp4') | Out-Null
if ($LASTEXITCODE -ne 0 -or -not (Test-Path (Join-Path $tmp 'ok\exemplo.mp4')) -or (Get-Item (Join-Path $tmp 'ok\exemplo.mp4')).Length -lt 10000) { throw 'O video do exemplo deveria sair (video\publicar_video.ps1).' }
$qs = @((Get-Content -LiteralPath (Join-Path $tmp 'ok\video\linha-do-tempo.json') -Raw -Encoding utf8 | ConvertFrom-Json).quadros); $nQ = $qs.Count
if ($nQ -le $nSl -or $nQ -gt $nSl + $nFocos) { throw "A linha do tempo do exemplo deveria ter os slides e os focos; saiu com $nQ quadros." }
if ($qs | Where-Object { [math]::Abs($_.inicio_s * 10 - [math]::Round($_.inicio_s * 10)) -gt 1e-6 }) { throw 'Todo corte da linha do tempo deveria cair na grade de 0,1 s.' }
if ((Get-Content -LiteralPath (Join-Path $tmp 'ok\video\Exemplo de resumo para decidir.html') -Raw) -notmatch "class='avanco'") { throw 'Os quadros do video deveriam ter a barra de avanco.' }

# Sincronia do foco no caso real de 05/12/2026 (Agentes sempre ligados, 3min36, 12 slides, 52 focos): o roteiro, as palavras
# com tempo da conferencia (Gemini) e o inicio real de cada frase (alinhamento forcado local, WhisperX). Todo slide e todo foco
# tem de trocar ate 0,3 s do inicio da frase dele. Com a estimativa de antes, 17 focos passavam de 0,5 s, e um chegava a 4,7 s.
# O caso real so existe no kit: o pacote que vai para outras pessoas nao o leva (e a fala de uma pesquisa pessoal).
$feitos = @()
$arqCaso = Join-Path $aqui 'video\sincronia-caso-real.json'
if (Test-Path -LiteralPath $arqCaso) {
    $caso = Get-Content -LiteralPath $arqCaso -Raw -Encoding utf8 | ConvertFrom-Json
    $dc = Join-Path $tmp 'sincronia'; New-Item -ItemType Directory -Force -Path (Join-Path $dc 'video') | Out-Null
    [ordered]@{ segmentos = $caso.segmentos } | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $dc 'roteiro.json') -Encoding utf8
    $caso.manifesto | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $dc 'manifesto-audio.json') -Encoding utf8
    [ordered]@{ palavras = $caso.palavras } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $dc 'conferencia-audio.json') -Encoding utf8
    $saiu = & pwsh -NoProfile -File (Join-Path $aqui 'video\publicar_video.ps1') -Roteiro (Join-Path $dc 'roteiro.json') -Quadros (Join-Path $dc 'video\quadros.pdf') -Audio (Join-Path $dc 'sem.wav') -Manifesto (Join-Path $dc 'manifesto-audio.json') -Saida (Join-Path $dc 'x.mp4') -SoLinha
    if ($LASTEXITCODE -ne 0 -or "$saiu" -notmatch 'tempo das palavras') { throw "A linha do tempo do caso real deveria sair pelo tempo das palavras. Saiu: $saiu" }
    $qs = @((Get-Content -LiteralPath (Join-Path $dc 'video\linha-do-tempo.json') -Raw -Encoding utf8 | ConvertFrom-Json).quadros)
    $fora = @(foreach ($v in $caso.verdade) {
            $q = @($qs | Where-Object { $_.slide -eq $v.slide -and ($_.foco -eq $v.foco -or -not $v.foco) }) | Select-Object -First 1
            if (-not $q) { "slide $($v.slide) $($v.foco): sumiu" } elseif ([math]::Abs($q.inicio_s - $v.s) -gt 0.3) { "slide $($v.slide) $($v.foco): {0:+0.00;-0.00} s" -f ($q.inicio_s - $v.s) } })
    if ($fora) { throw "O foco saiu de sincronia com a fala (mais de 0,3 s do inicio da frase): $($fora -join '; ')" }
    $feitos += 'sincronia do foco no caso real (ate 0,3 s da fala)'
}

# Apresentacao pronta (-Apresentacao): o PDF do exemplo serve de apresentacao; um segmento por pagina passa, copia o PDF
# e faz a nota; segmento a mais e marcador de foco sao recusados; o video sai com um quadro por pagina, sem foco.
$pronta = Join-Path $tmp "ok\Exemplo de resumo para decidir.pdf"
$r = [pscustomobject]@{ titulo = 'Apresentacao pronta'; segmentos = @(1..$nSl | ForEach-Object { [pscustomobject]@{ titulo = "Pagina $_"; texto = "Fala da pagina $_." } }) }
$r | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $tmp 'pronta.json') -Encoding utf8
& pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $tmp 'pronta.json') -Saida (Join-Path $tmp 'pronta') -Apresentacao $pronta -SemAudio | Out-Null
if ($LASTEXITCODE -ne 0) { throw "A apresentacao pronta com um segmento por pagina deveria passar. Veja $tmp\pronta\resultado.txt" }
foreach ($ext in 'pdf', 'md') { if (-not (Test-Path (Join-Path $tmp "pronta\Apresentacao pronta.$ext"))) { throw "Faltou o .$ext da apresentacao pronta." } }
$r.segmentos += [pscustomobject]@{ titulo = 'A mais'; texto = 'Sobra.' }
$r | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $tmp 'pronta-amais.json') -Encoding utf8
& pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $tmp 'pronta-amais.json') -Saida (Join-Path $tmp 'pronta-amais') -Apresentacao $pronta -SemAudio | Out-Null
if ($LASTEXITCODE -eq 0) { throw 'Um segmento a mais que as paginas da apresentacao deveria ser recusado.' }
$r.segmentos = @($r.segmentos | Select-Object -First $nSl); $r.segmentos[1].texto = '{pontos.1}Fala com foco.'
$r | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $tmp 'pronta-foco.json') -Encoding utf8
& pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $tmp 'pronta-foco.json') -Saida (Join-Path $tmp 'pronta-foco') -Apresentacao $pronta -SemAudio | Out-Null
if ($LASTEXITCODE -eq 0) { throw 'Marcador de foco numa apresentacao pronta deveria ser recusado.' }
& pwsh -NoProfile -File (Join-Path $aqui 'video\publicar_video.ps1') -Roteiro (Join-Path $tmp 'pronta\roteiro.usado.json') -Quadros (Join-Path $tmp 'pronta\Apresentacao pronta.pdf') -Audio (Join-Path $tmp 'mudo.wav') -Manifesto (Join-Path $tmp 'manifesto.json') -Saida (Join-Path $tmp 'pronta\pronta.mp4') | Out-Null
if ($LASTEXITCODE -ne 0 -or -not (Test-Path (Join-Path $tmp 'pronta\pronta.mp4'))) { throw 'O video da apresentacao pronta deveria sair.' }
$qs = @((Get-Content -LiteralPath (Join-Path $tmp 'pronta\linha-do-tempo.json') -Raw -Encoding utf8 | ConvertFrom-Json).quadros)
if ($qs.Count -ne $nSl -or (($qs | ForEach-Object { $_.pagina }) -join ',') -ne ((1..$nSl) -join ',')) { throw "O video da apresentacao pronta deveria ter uma pagina por segmento, na ordem; saiu com $($qs.Count) quadros." }

# Tema: "tema": "<nome>" acha a pasta em temas\ desta skill ou numa pasta temas\ do kit e poe o CSS e as cores da marca no
# HTML (so onde ha um tema: o pacote publico nao leva nenhum); um tema que nao existe e recusado sempre.
$r = Get-Content -LiteralPath (Join-Path $tmp 'alto\roteiro.usado.json') -Raw -Encoding utf8 | ConvertFrom-Json
$candidatos = @(Get-ChildItem -LiteralPath (Join-Path $aqui 'temas') -Directory -ErrorAction SilentlyContinue)
if (Test-Path -LiteralPath (Join-Path $aqui '..\..\.claude-plugin')) {
    $candidatos += @(Get-ChildItem -LiteralPath (Join-Path $aqui '..\..') -Directory | ForEach-Object { Get-ChildItem -LiteralPath (Join-Path $_.FullName 'temas') -Directory -ErrorAction SilentlyContinue })
}
$umTema = $candidatos | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'tema.css') } | Select-Object -First 1
if ($umTema) {
    $r | Add-Member -NotePropertyName tema -NotePropertyValue $umTema.Name -Force
    $r | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath (Join-Path $tmp 'tema.json') -Encoding utf8
    & pwsh -NoProfile -File (Join-Path $aqui 'gerar_pdf.ps1') -Roteiro (Join-Path $tmp 'tema.json') -Saida (Join-Path $tmp 'tema') | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "O exemplo do nivel alto com o tema $($umTema.Name) deveria sair." }
    $h = Get-Content -LiteralPath (Get-ChildItem (Join-Path $tmp 'tema') -Filter *.html | Select-Object -First 1).FullName -Raw
    $cor = $null; $tj = Join-Path $umTema.FullName 'tema.json'
    if (Test-Path -LiteralPath $tj) { $c = (Get-Content -LiteralPath $tj -Raw -Encoding utf8 | ConvertFrom-Json).cores; if ($c) { $cor = @($c.PSObject.Properties.Value)[0] } }
    if ($h -notmatch "tema-$($umTema.Name)" -or $h -match '\{\{(TEMA|PASTA)\}\}' -or ($cor -and $h -notmatch [regex]::Escape($cor))) { throw "O HTML com o tema $($umTema.Name) deveria ter a classe e as cores da marca, sem marcador sobrando." }
    $feitos += "tema $($umTema.Name)"
}
else { $r | Add-Member -NotePropertyName tema -NotePropertyValue 'x' -Force }
$r.tema = 'nao-existe'
$r | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath (Join-Path $tmp 'tema-errado.json') -Encoding utf8
& pwsh -NoProfile -File (Join-Path $aqui 'gerar_pdf.ps1') -Roteiro (Join-Path $tmp 'tema-errado.json') -Saida (Join-Path $tmp 'tema-errado') 2>&1 | Out-Null
if ($LASTEXITCODE -eq 0) { throw 'Um tema que nao existe deveria ser recusado.' }
# Imagem: o bloco "imagem" poe um desenho pronto pelo caminho, com a legenda; arquivo que nao existe e recusado.
# Um PNG de 1 x 1 feito aqui: o teste nao depende de tema nenhum.
$img = Join-Path $tmp 'desenho.png'
[IO.File]::WriteAllBytes($img, [Convert]::FromBase64String('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='))
$ri = [ordered]@{ titulo = 'Teste da imagem'; nivel = 'alto'; segmentos = @([ordered]@{ secao = 'Visao'; titulo = 'Um desenho'; imagem = [ordered]@{ arquivo = $img; legenda = 'A legenda do desenho' }; fala = 'teste'; texto = 'teste' }) }
$ri | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath (Join-Path $tmp 'imagem.json') -Encoding utf8
& pwsh -NoProfile -File (Join-Path $aqui 'gerar_pdf.ps1') -Roteiro (Join-Path $tmp 'imagem.json') -Saida (Join-Path $tmp 'imagem') | Out-Null
$h = [string]$(if ($LASTEXITCODE -eq 0) { Get-Content -LiteralPath (Get-ChildItem (Join-Path $tmp 'imagem') -Filter *.html | Select-Object -First 1).FullName -Raw })
if ($h -notmatch "class='imagem'" -or $h -notmatch 'file:///.*desenho\.png' -or $h -notmatch 'A legenda do desenho') { throw 'O bloco imagem deveria sair com o desenho (file URI) e a legenda.' }
$ri.segmentos[0].imagem.arquivo = Join-Path $tmp 'nao-existe.png'
$ri | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath (Join-Path $tmp 'imagem-errada.json') -Encoding utf8
& pwsh -NoProfile -File (Join-Path $aqui 'gerar_pdf.ps1') -Roteiro (Join-Path $tmp 'imagem-errada.json') -Saida (Join-Path $tmp 'imagem-errada') 2>&1 | Out-Null
if ($LASTEXITCODE -eq 0) { throw 'Uma imagem que nao existe deveria ser recusada.' }

# Um slide no visual do alto dentro de um roteiro padrao ("nivel": "alto" no segmento): so ele ganha a classe e os blocos
# do alto, com os focos; um "nivel" de segmento que nao e padrao nem alto e recusado.
$ra = [ordered]@{ titulo = 'Teste do slide alto'; segmentos = @(
        [ordered]@{ titulo = 'Slide padrao'; pontos = @('Um ponto', 'Outro ponto'); texto = 'Um slide do padrao.' },
        [ordered]@{ nivel = 'alto'; secao = 'Exemplo'; titulo = 'Um slide no visual do alto'
            numeros = @([ordered]@{ valor = '10'; texto = 'pedidos'; cor = 'verde' }, [ordered]@{ valor = '4'; texto = 'modelos'; cor = 'azul' })
            direita = [ordered]@{ chamada = [ordered]@{ rotulo = 'Resumo'; titulo = 'Uma chamada'; texto = 'O texto da chamada.' } }
            fonte = 'teste'; texto = '{numeros.1}Dez pedidos. {numeros.2}Quatro modelos. {direita.chamada}E a chamada.' }) }
$ra | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath (Join-Path $tmp 'um-alto.json') -Encoding utf8
& pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $tmp 'um-alto.json') -Saida (Join-Path $tmp 'um-alto') -SemAudio | Out-Null
if ($LASTEXITCODE -ne 0) { throw "O roteiro padrao com um slide alto deveria passar. Veja $tmp\um-alto\resultado.txt" }
& pwsh -NoProfile -File (Join-Path $aqui 'gerar_pdf.ps1') -Roteiro (Join-Path $tmp 'um-alto\roteiro.usado.json') -Saida (Join-Path $tmp 'um-alto\video') -Quadros | Out-Null
$h = [string]$(if ($LASTEXITCODE -eq 0) { Get-Content -LiteralPath (Get-ChildItem (Join-Path $tmp 'um-alto\video') -Filter *.html | Select-Object -First 1).FullName -Raw })
if ($h -notmatch '<body class="padrao video">' -or $h -notmatch "<section class='slide'><h2>Slide padrao" -or $h -notmatch "<section class='slide alto'><p class='secao'>Exemplo" -or
    $h -notmatch "class='numeros'" -or $h -notmatch "data-foco class='slide alto'") { throw 'O slide com "nivel": "alto" num roteiro padrao deveria sair no visual do alto, com os focos, e o outro no padrao.' }
$ra.segmentos[1].nivel = 'enorme'
$ra | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath (Join-Path $tmp 'um-alto-errado.json') -Encoding utf8
& pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $tmp 'um-alto-errado.json') -Saida (Join-Path $tmp 'um-alto-errado') -SemAudio | Out-Null
if ($LASTEXITCODE -eq 0) { throw 'Um "nivel" de segmento que nao e padrao nem alto deveria ser recusado.' }

# Capa: fala com mais de 30 palavras e recusada (a capa nao tem foco, e o video fica parado nela).
$r = Get-Content -LiteralPath (Join-Path $aqui 'exemplo.roteiro.json') -Raw -Encoding utf8 | ConvertFrom-Json
$r.segmentos[0].texto = (1..31 | ForEach-Object { 'palavra' }) -join ' '
$r | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $tmp 'capa-longa.json') -Encoding utf8
& pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $tmp 'capa-longa.json') -Saida (Join-Path $tmp 'capa-longa') -SemAudio | Out-Null
if ($LASTEXITCODE -eq 0) { throw 'Uma capa com 31 palavras de fala deveria ser recusada.' }

# Video curto: a fala do padrao acima de 380 palavras (uns 2 min) e recusada.
$r = Get-Content -LiteralPath (Join-Path $aqui 'exemplo.roteiro.json') -Raw -Encoding utf8 | ConvertFrom-Json
$r.segmentos[1].texto = (1..400 | ForEach-Object { 'palavra' }) -join ' '
$r | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $tmp 'longo.json') -Encoding utf8
& pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $tmp 'longo.json') -Saida (Join-Path $tmp 'longo') -SemAudio | Out-Null
if ($LASTEXITCODE -eq 0) { throw 'Um padrao com mais de 380 palavras de fala deveria ser recusado.' }

# Saidas (10/12/2026): so o que foi escolhido vai para a pasta de saida. -Saidas pdf faz so o PDF; "saidas" no roteiro vale
# quando o parametro falta; a nota sem o PDF nao embute paginas; saida que nao existe, -SemAudio com video e video sem a voz
# do roteiro sao recusados antes de gerar. Sem video e audio, nao precisa de "modelo" nem "voz" (nada vai para o Gemini).
$titEx = 'Exemplo de resumo para decidir'
& pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $aqui 'exemplo.roteiro.json') -Saida (Join-Path $tmp 'so-pdf') -Saidas pdf | Out-Null
if ($LASTEXITCODE -ne 0) { throw "So o PDF deveria passar. Veja $tmp\so-pdf\resultado.txt" }
if (-not (Test-Path (Join-Path $tmp "so-pdf\$titEx.pdf")) -or (Test-Path (Join-Path $tmp "so-pdf\$titEx.md"))) { throw '-Saidas pdf deveria fazer o PDF e nao a nota.' }
if (-not (Select-String -LiteralPath (Join-Path $tmp 'so-pdf\resultado.txt') -Pattern '^Saidas: pdf$' -Quiet)) { throw 'O resultado deveria dizer as saidas escolhidas.' }
$r = Get-Content -LiteralPath (Join-Path $aqui 'exemplo.roteiro.json') -Raw -Encoding utf8 | ConvertFrom-Json
$r | Add-Member -NotePropertyName saidas -NotePropertyValue @('nota') -Force
$r.PSObject.Properties.Remove('voz'); $r.PSObject.Properties.Remove('modelo')
$r | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $tmp 'so-nota.json') -Encoding utf8
& pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $tmp 'so-nota.json') -Saida (Join-Path $tmp 'so-nota') | Out-Null
if ($LASTEXITCODE -ne 0) { throw "So a nota, pelo roteiro e sem voz, deveria passar. Veja $tmp\so-nota\resultado.txt" }
$notaSo = Join-Path $tmp "so-nota\$titEx.md"
if (-not (Test-Path $notaSo) -or (Test-Path (Join-Path $tmp "so-nota\$titEx.pdf")) -or (Select-String -LiteralPath $notaSo -Pattern '\.pdf#page=' -Quiet)) { throw '"saidas": ["nota"] deveria fazer so a nota, sem embutir paginas de um PDF que nao existe.' }
foreach ($caso in @(@{ n = 'saida-errada'; a = @('-Saidas', 'fita') }, @{ n = 'semaudio-video'; a = @('-SemAudio', '-Saidas', 'video') })) {
    $a = $caso.a
    & pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $aqui 'exemplo.roteiro.json') -Saida (Join-Path $tmp $caso.n) @a | Out-Null
    if ($LASTEXITCODE -eq 0) { throw "O caso $($caso.n) deveria ser recusado." }
}
& pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') -Roteiro (Join-Path $tmp 'so-nota.json') -Saida (Join-Path $tmp 'video-sem-voz') -Saidas video | Out-Null
if ($LASTEXITCODE -eq 0 -or -not (Select-String -LiteralPath (Join-Path $tmp 'video-sem-voz\resultado.txt') -Pattern 'falta "modelo"' -Quiet)) { throw 'O video sem "modelo" e "voz" no roteiro deveria ser recusado antes do audio.' }

# O instalador de quem nao usa terminal: o INSTALAR.cmd vai em ASCII com CRLF, e os scripts que ele chama abrem no Windows
# PowerShell 5.1 (o que vem no Windows: o 7 pode faltar). Sem teclado (num agente), o -Completo e o -Aqui recusam com 4.
$pac = if (Test-Path -LiteralPath (Join-Path $aqui 'pacote\instalar.ps1')) { Join-Path $aqui 'pacote' } else { $aqui }
$cmd = [IO.File]::ReadAllBytes((Join-Path $pac 'INSTALAR.cmd'))
$lf = @($cmd | Where-Object { $_ -eq 10 }).Count
if (@($cmd | Where-Object { $_ -gt 127 }).Count -or $lf -eq 0 -or $lf -ne ([regex]::Matches([Text.Encoding]::ASCII.GetString($cmd), "`r`n")).Count) { throw 'O INSTALAR.cmd deveria ser ASCII com CRLF .' }
if (@([Text.Encoding]::ASCII.GetString($cmd) -split "`r?`n" | Where-Object { $_ -notmatch '^\s*rem\b' -and $_ -match '^\s*:|\bgoto\b|\bcall\s+:' }).Count) { throw 'O INSTALAR.cmd nao deveria ter rotulo nem goto: copiado com so LF (um agente que copia arquivo a arquivo), o cmd se perde neles.' }
foreach ($s in 'instalar.ps1', 'conferir.ps1', 'guardar-chave.ps1') {
    $p = Join-Path $pac $s
    if (@([IO.File]::ReadAllBytes($p) | Where-Object { $_ -gt 127 }).Count) { throw "$s deveria ser ASCII: o Windows PowerShell 5.1 le arquivo sem BOM como ANSI." }
    $e = & powershell.exe -NoProfile -Command "`$e = `$null; [void][System.Management.Automation.Language.Parser]::ParseFile('$($p.Replace("'", "''"))', [ref]`$null, [ref]`$e); `$e.Count"
    if ("$e".Trim() -ne '0') { throw "$s nao abre no Windows PowerShell 5.1 ($e erros)." }
}
'' | & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $pac 'instalar.ps1') -Completo -Destino (Join-Path $tmp 'nao-instala') -SemCodex | Out-Null
if ($LASTEXITCODE -ne 4 -or (Test-Path -LiteralPath (Join-Path $tmp 'nao-instala'))) { throw 'Sem teclado, o instalar.ps1 -Completo deveria recusar (saida 4) antes de instalar.' }
'' | & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $pac 'guardar-chave.ps1') -Aqui | Out-Null
if ($LASTEXITCODE -ne 4) { throw 'Sem teclado, o guardar-chave.ps1 -Aqui deveria recusar (saida 4), e nao ficar esperando uma chave.' }
# A mensagem de quem nao roda comandos no Windows da pessoa e a mesma no README (o que o Claude le no GitHub) e no guia.
$blocoChat = { param($arq) ([regex]::Match(([IO.File]::ReadAllText((Join-Path $pac $arq))).Replace("`r`n", "`n"), '(?s)```markdown\n\*\*Para instalar.*?```')).Value }
$chatReadme = & $blocoChat 'README.md'
if (-not $chatReadme -or $chatReadme -ne (& $blocoChat 'PRIMEIRO-USO.md')) { throw 'A mensagem "Para instalar, eu preciso estar na aba Code" deveria ser igual no README e no PRIMEIRO-USO.' }
# A mensagem da chave sai do proprio guardar-chave (o -AbrirPagina imprime a mesma do -Mensagem), no 5.1, com os acentos:
# assim nenhum agente abre a pagina e a janela sem explicar a pessoa o que fazer.
$encAntes = [Console]::OutputEncoding; [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
try { $msgChave = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $pac 'guardar-chave.ps1') -Mensagem) -join "`n" } finally { [Console]::OutputEncoding = $encAntes }
if ($msgChave -notmatch '^MENSAGEM PARA A PESSOA' -or $msgChave -notmatch 'Create API key' -or $msgChave -notmatch 'FIM DA MENSAGEM$' -or -not $msgChave.Contains('Não precisa me avisar')) { throw 'O guardar-chave.ps1 -Mensagem deveria imprimir a mensagem do passo 3 do PRIMEIRO-USO, com os acentos.' }

# Voz muda no video: 2 s zerados numa copia de um tom sao achados; a copia igual passa. (O video e recusado por isto.)
Import-Module (Join-Path $aqui 'audio\GeminiAudio.psm1') -Force
$tom = [byte[]]::new(8000 * 2 * 6); for ($j = 1; $j -lt $tom.Length; $j += 2) { $tom[$j] = if (($j -shr 5) % 2) { 0x20 } else { 0xE0 } }
$furo = [byte[]]$tom.Clone(); [Array]::Clear($furo, 8000 * 2 * 2, 8000 * 2 * 2)
$m = @(Get-TrechosMudos $tom $furo 8000)
if ($m.Count -ne 1 -or [math]::Abs($m[0].Inicio - 2) -gt 0.1 -or [math]::Abs($m[0].Fim - 4) -gt 0.1 -or @(Get-TrechosMudos $tom $tom 8000).Count) { throw 'O trecho mudo de 2 a 4 s deveria ser achado, e so ele.' }

if (-not ([IO.Path]::GetFullPath($tmp)).StartsWith([IO.Path]::GetTempPath(), [StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($tmp) -notlike 'kit-teste-*') { throw 'Caminho temporário inválido para limpeza.' }
Remove-Item -LiteralPath $tmp -Recurse -Force
& pwsh -NoProfile -File (Join-Path $aqui 'testar_origem_audio.ps1')
if ($LASTEXITCODE -ne 0) { throw 'A validação da origem Gemini falhou.' }
$extra = if ($feitos) { ', ' + ($feitos -join ', ') } else { '' }
'OK: exemplo gerado (PDF e nota), 9 slides aceitos, slide com conteudo demais recusado, nivel alto (PDF, nota completa e estouro recusado), modo continuacao (exemplo aceito; decisao sem o caso ou sem a resposta pronta, duvida sem a pergunta e, no padrao, tela sem o visual do alto recusadas), nivel estudo (nomes antes do video, Teste-se no fim, revisao; sem glossario e fora da trilha recusados), focos (marcadores, quadros, alvo errado e bloco nunca aceso recusados), video do exemplo (cortes na grade, barra de avanco), apresentacao pronta (pagina por segmento, contagem e foco recusados, video), tema inexistente recusado, bloco imagem (e arquivo inexistente recusado), um slide alto num roteiro padrao (e nivel errado recusado), capa longa e fala longa recusadas, saidas escolhidas (so o PDF, so a nota pelo roteiro e sem voz, saida errada, -SemAudio com video e video sem voz recusados), instalador de dois cliques (ASCII e CRLF, sem rotulo, abre no 5.1, recusa sem teclado), mensagem do Chat igual no README e no guia, mensagem da chave impressa pelo script, trecho mudo achado' + $extra + '.'
