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

# O instalador sem opcao leva do zero ate pronto e cada parada traz a mensagem para a pessoa e o comando seguinte (21/12/2026: o
# Claude de uma pessoa leiga rodou sem opcao, que so copiava, e ela ficou sem passo a passo). O instalar e o guardar-chave de verdade,
# no 5.1, com a conferencia e o publicar falsos, sem abrir navegador nem janela e com a pasta temporaria do teste.
$dirInst = Join-Path $tmp 'instalador'; $pacFalso = Join-Path $dirInst 'pacote'; $tempInst = Join-Path $dirInst 'temp'; $boasInst = Join-Path $dirInst 'boas'
New-Item -ItemType Directory -Force -Path (Join-Path $pacFalso 'audio'), (Join-Path $pacFalso 'video'), $tempInst | Out-Null
foreach ($f in 'instalar.ps1', 'guardar-chave.ps1', 'PRIMEIRO-USO.md') { Copy-Item -LiteralPath (Join-Path $pac $f) -Destination $pacFalso }
foreach ($f in 'SKILL.md', 'audio\GeminiAudio.psm1', 'video\gerar_video.ps1', 'primeiro-uso.roteiro.json') { Set-Content -LiteralPath (Join-Path $pacFalso $f) -Value '' }
Set-Content -LiteralPath (Join-Path $pacFalso 'conferir.ps1') -Value 'param([switch] $TestarChave)', '"[falta] algo"', '$env:TESTE_CONFERIR'
Set-Content -LiteralPath (Join-Path $pacFalso 'publicar.ps1') -Value 'param($Roteiro, $Saida, $Conversa)', 'New-Item -ItemType Directory -Force $Saida | Out-Null; $r = Join-Path $Saida "resultado.txt"',
    'if ($env:TESTE_CONFERIR -eq "cota") { "RESULT: PARCIAL", "Audio: sem cota" | Set-Content $r } elseif (Test-Path $r) { "RESULT: OK", "Video: C:\x\boas.mp4 (1 MB)" | Set-Content $r } else { "RESULT: REFAZER" | Set-Content $r }'
$rodarInst = {
    param([string] $conferencia, [string] $comando)
    $antes = $env:TEMP, $env:TMP, [Console]::OutputEncoding
    $env:TEMP = $env:TMP = $tempInst; $env:TESTE_CONFERIR = $conferencia; [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
    try { (& powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "function global:Start-Process([switch] `$PassThru) { if (`$PassThru) { [pscustomobject]@{ Id = 0 } } }; Set-Location '$pacFalso'; & $comando; exit `$LASTEXITCODE") -join "`n" }
    finally { $env:TEMP, $env:TMP = $antes[0, 1]; [Console]::OutputEncoding = $antes[2]; Remove-Item Env:TESTE_CONFERIR }
}
$skInst = Join-Path $dirInst 'skills'; $ondeInst = "-Destino '$skInst' -SemCodex -Conversa 'C:\minha conversa'"
foreach ($c in @(
        @{ n = 'falta a chave'; conf = 'FALTA: chave'; cmd = ".\instalar.ps1 $ondeInst"; sai = 0; quer = 'Create API key[\s\S]*FIM DA MENSAGEM\nPROXIMO: .*-Status -Esperar 540 -Conversa "C:\\minha conversa"[\s\S]*\nCHAVE: [^\n]*$' }
        @{ n = 'tudo pronto'; conf = 'PRONTO'; cmd = ".\instalar.ps1 $ondeInst"; sai = 0; quer = 'PROXIMO: .*-BoasVindas -Conversa "C:\\minha conversa"\nPRONTO$' }
        @{ n = 'opcao antiga'; conf = 'PRONTO'; cmd = ".\instalar.ps1 -Preparar $ondeInst"; sai = 0; quer = '\nPRONTO$' }
        @{ n = 'falta o PowerShell 7'; conf = 'FALTA: powershell7, chave'; cmd = ".\instalar.ps1 $ondeInst"; sai = 1; quer = '\*\*Obter\*\*[\s\S]*\nPROXIMO: [^\n]*instalar\.ps1"[^\n]*\nFALTA: powershell7' }
        @{ n = 'so copiar'; conf = 'FALTA: chave'; cmd = ".\instalar.ps1 -SoCopiar $ondeInst"; sai = 0; quer = 'A primeira parte está feita[\s\S]*\nPROXIMO: [^\n]*instalar\.ps1"[^\n]*\nFALTA: preparar' }
        @{ n = 'boas-vindas, com um REFAZER'; conf = ''; cmd = ".\instalar.ps1 -BoasVindas -Boas '$boasInst'"; sai = 0; quer = "RESULT: OK[\s\S]*PROXIMO: [\s\S]*Este é o seu primeiro vídeo[\s\S]*$([regex]::Escape($boasInst))" }
        @{ n = 'boas-vindas sem cota'; conf = 'cota'; cmd = ".\instalar.ps1 -BoasVindas -Boas '$boasInst'"; sai = 1; quer = 'RESULT: PARCIAL[\s\S]*mas a voz não saiu agora' })) {
    if (Test-Path -LiteralPath $skInst) { Remove-Item -LiteralPath $skInst -Recurse -Force }   # senao a copia anterior iria para o LOCALAPPDATA de verdade
    $saiu = & $rodarInst $c.conf $c.cmd
    if ($LASTEXITCODE -ne $c.sai -or $saiu -notmatch $c.quer) { throw "Instalador, caso '$($c.n)' (saida $LASTEXITCODE): $saiu" }
}
Set-Content -LiteralPath (Join-Path $tempInst 'respostas-estruturadas-chave.json') -Value '{ "resultado": "guardada", "modelos_tts": 4 }'
$saiu = & $rodarInst '' ".\guardar-chave.ps1 -Status -Conversa 'C:\minha conversa'"
if ($saiu -notmatch '^OK: [\s\S]*\nPROXIMO: .*instalar\.ps1" -BoasVindas -Conversa "C:\\minha conversa"$') { throw "Com a chave guardada, o -Status deveria trazer o comando do video de boas-vindas: $saiu" }

# Mais uma chave (-Outra): vai para a primeira vaga, recusa a repetida e nao mexe nas outras. Uma copia do script que le e grava as
# variaveis so do proprio processo (nunca as do usuario), com o teclado e o Google falsos.
$gcTexto = [IO.File]::ReadAllText((Join-Path $pac 'guardar-chave.ps1'))
[IO.File]::WriteAllText((Join-Path $pacFalso 'guardar-chave.ps1'), $gcTexto.Replace("'User'", "'Process'"))
if ([regex]::Matches($gcTexto, "EnvironmentVariable\(").Count -ne [regex]::Matches($gcTexto, "EnvironmentVariable\([^)]*'User'\)").Count) { throw 'O guardar-chave.ps1 deveria sempre dizer User ao ler ou gravar a chave: o teste depende disso.' }
$falsas = @'
{ }; 2..9 | ForEach-Object { [Environment]::SetEnvironmentVariable('GEMINI_API_KEY_' + $_, $null) }
$env:GEMINI_API_KEY = 'a' * 39; $env:GEMINI_API_KEY_3 = 'c' * 39; $global:fila = [Collections.Queue]@(('c' * 39), ('b' * 39))
function global:Read-Host([switch] $AsSecureString) { ConvertTo-SecureString $global:fila.Dequeue() -AsPlainText -Force }
function global:Start-Sleep { }
function global:Invoke-RestMethod { [pscustomobject]@{ models = @([pscustomobject]@{ name = 'x-tts' }) } }

'@
$saiu = & $rodarInst '' ($falsas + '.\guardar-chave.ps1 -Janela -Outra; ''vagas: '' + ($env:GEMINI_API_KEY -eq (''a'' * 39)) + ($env:GEMINI_API_KEY_2 -eq (''b'' * 39)) + ($env:GEMINI_API_KEY_3 -eq (''c'' * 39)); .\guardar-chave.ps1 -Status -Outra')
if ($saiu -notmatch 'ja esta guardada[\s\S]*\nvagas: TrueTrueTrue\nOK: [\s\S]*\nPROXIMO: [^\n]*3 chaves' -or $saiu -match 'BoasVindas') { throw "Mais uma chave deveria ir para a vaga 2, com a repetida recusada: $saiu" }
$saiu = & $rodarInst '' ($falsas + '.\guardar-chave.ps1 -AbrirPagina -Outra')
if ($saiu -notmatch 'Vamos guardar mais uma chave[\s\S]*outro projeto[\s\S]*\nPROXIMO: [^\n]*-Status -Esperar 540 -Outra') { throw "O -Outra deveria trazer a mensagem do passo 5 e a espera com -Outra: $saiu" }

# Voz muda no video: 2 s zerados numa copia de um tom sao achados; a copia igual passa. (O video e recusado por isto.)
Import-Module (Join-Path $aqui 'audio\GeminiAudio.psm1') -Force
$tom = [byte[]]::new(8000 * 2 * 6); for ($j = 1; $j -lt $tom.Length; $j += 2) { $tom[$j] = if (($j -shr 5) % 2) { 0x20 } else { 0xE0 } }
$furo = [byte[]]$tom.Clone(); [Array]::Clear($furo, 8000 * 2 * 2, 8000 * 2 * 2)
$m = @(Get-TrechosMudos $tom $furo 8000)
if ($m.Count -ne 1 -or [math]::Abs($m[0].Inicio - 2) -gt 0.1 -or [math]::Abs($m[0].Fim - 4) -gt 0.1 -or @(Get-TrechosMudos $tom $tom 8000).Count) { throw 'O trecho mudo de 2 a 4 s deveria ser achado, e so ele.' }
# a troca: cota e falha do modelo passam para o proximo modelo; chave recusada passa para a proxima chave; o resto para
$casosFalha = @(
    @{ e = [Exception]::new('Falha na API do Gemini (gemini-3.1-flash-tts-preview, HTTP 400): Request contains an invalid argument.'); esperado = 'modelo' },
    @{ e = [Exception]::new('Falha na API do Gemini (gemini-3.8-flash-tts, HTTP 503): The model is overloaded.'); esperado = 'modelo' },
    @{ e = [Exception]::new('A resposta não trouxe áudio.'); esperado = 'modelo' },
    @{ e = [Exception]::new('Falha na API do Gemini (gemini-3.8-flash-tts, HTTP 403): Permission denied.'); esperado = 'chave' },
    @{ e = [Exception]::new('Falha na API do Gemini (gemini-3.8-flash-tts, HTTP 400): API key not valid. Please pass a valid API key.'); esperado = 'chave' },
    @{ e = [Exception]::new('Limite por minuto do gemini-3.8-flash-tts: 6 tentativas sem sucesso.'); esperado = 'cota' },
    @{ e = [Exception]::new('Falha na API do Gemini (gemini-3.8-flash-tts, HTTP ): tempo esgotado'); esperado = $null }
)
foreach ($c in $casosFalha) { $tipo = Get-TipoFalhaVoz $c.e; if ($tipo -ne $c.esperado) { throw "Troca de modelo: '$($c.e.Message)' deu '$tipo', esperado '$($c.esperado)'." } }
$cotaFalsa = & (Get-Module GeminiAudio) { [CotaDiariaEsgotada]::new('m', 10, '13/12 05:00', 'cota') }
if ((Get-TipoFalhaVoz $cotaFalsa) -ne 'cota') { throw 'A cota do dia esgotada deveria passar para o proximo modelo.' }

# Rodizio de chaves (a cota e por chave): as extras entram depois da principal, em ordem, e so acaba na ultima.
# O teste confere rotulos, nunca o valor de uma chave; as fixtures sao falsas e nao saem daqui.
$envAntes = @{}; foreach ($nm in 'GEMINI_API_KEY_2', 'GEMINI_API_KEY_3') { $envAntes[$nm] = [Environment]::GetEnvironmentVariable($nm) }
try {
    $env:GEMINI_API_KEY_2 = 'fixture-chave-2'; $env:GEMINI_API_KEY_3 = 'fixture-chave-3'
    Reset-ChavesGemini
    # (a maquina pode ter chaves de verdade nessas variaveis, e a do usuario vence a do processo: o teste confere a
    #  ordem e o andar do rodizio, nunca de quem e cada chave)
    $chaves = @(Get-ChavesGemini)
    $rotulos = @($chaves.Rotulo)
    foreach ($par in @(@('GEMINI_API_KEY', 'GEMINI_API_KEY_2'), @('GEMINI_API_KEY_2', 'GEMINI_API_KEY_3'))) {
        $a = [array]::IndexOf($rotulos, $par[0]); $b = [array]::IndexOf($rotulos, $par[1])
        if ($a -lt 0 -or $b -lt 0 -or $a -gt $b) { throw "No rodizio, $($par[0]) deveria vir antes de $($par[1]). Saiu: $($rotulos -join ',')" }
    }
    if (@($rotulos | Select-Object -Unique).Count -ne $rotulos.Count -or @($chaves.Valor | Select-Object -Unique).Count -ne $chaves.Count) { throw 'Cada chave deveria entrar uma vez so no rodizio.' }
    $passos = 0
    while (Use-ProximaChaveGemini) { $passos++ }
    if ($passos -ne $chaves.Count - 1 -or (Get-RotuloChaveGemini) -ne $rotulos[-1] -or (Get-ChaveGemini) -ne $chaves[-1].Valor) { throw "O rodizio deveria andar ate a ultima chave e entregar a chave dela. Passos: $passos de $($chaves.Count - 1)." }
    if (Use-ProximaChaveGemini) { throw 'Sem chave nova, o rodizio devolve $false: ai vale a clausula petrea (parar e perguntar antes de trocar de provedor).' }
    # o uso do dia e por chave e por modelo (linha antiga, sem rotulo, conta como a principal)
    if (@(Get-UsoDoDia | Where-Object { -not $_.Chave }).Count) { throw 'O uso do dia deveria dizer de que chave e cada pedido.' }
    # a lista por arquivo (a outra forma de dar as chaves), so quando a maquina ainda nao tem o arquivo
    $arqChaves = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'respostas-estruturadas\chaves-gemini.txt'
    if (-not (Test-Path -LiteralPath $arqChaves)) {
        New-Item -ItemType Directory -Force -Path (Split-Path $arqChaves) | Out-Null
        try {
            Set-Content -LiteralPath $arqChaves -Value @('# a chave da outra conta', '', 'fixture-chave-do-arquivo') -Encoding utf8
            Reset-ChavesGemini
            $doArquivo = @(Get-ChavesGemini)[-1]
            if ($doArquivo.Rotulo -ne 'arquivo:1' -or $doArquivo.Valor -ne 'fixture-chave-do-arquivo') { throw "A chave do arquivo deveria entrar por ultimo, sem as linhas vazias e as de #. Saiu: $($doArquivo.Rotulo)" }
        } finally { Remove-Item -LiteralPath $arqChaves -Force -ErrorAction SilentlyContinue }
    }
} finally {
    foreach ($nm in $envAntes.Keys) { [Environment]::SetEnvironmentVariable($nm, $envAntes[$nm]) }
    Reset-ChavesGemini
}

# O rodizio de ponta a ponta, sem rede: o gerador numa copia (o registro de uso de verdade nao recebe pedido de mentira) e um
# Google falso que responde conforme a ordem da chave. O que parava o audio com chave boa sobrando, ou mudava a voz com cota
# do mesmo modelo em outra chave (20/12/2026), nao pode voltar.
$dirRod = Join-Path $tmp 'rodizio'; New-Item -ItemType Directory -Force -Path $dirRod | Out-Null
Copy-Item -Path (Join-Path $aqui 'audio\*') -Include '*.ps1', '*.psm1' -Destination $dirRod
@{ titulo = 'rodizio'; modelo = 'gemini-a-tts'; voz = 'Charon'; estilo = 'calmo'; segmentos = @(@{ slide = 1; titulo = 'um'; texto = 'Uma fala curta.' }) } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $dirRod 'r.json') -Encoding utf8
Set-Content -LiteralPath (Join-Path $dirRod 'caso.ps1') -Encoding utf8 -Value @'
param([string] $Caso)
$ErrorActionPreference = 'Stop'
foreach ($n in 'GEMINI_API_KEY', 'GEMINI_API_KEY_2', 'GEMINI_API_KEY_3') { if (-not [Environment]::GetEnvironmentVariable($n)) { [Environment]::SetEnvironmentVariable($n, "fixture-$n") } }
Import-Module "$PSScriptRoot\GeminiAudio.psm1" -Force
$global:Valores = @(Get-ChavesGemini | ForEach-Object Valor); $global:Caso = $Caso; $global:Pedidos = 0
# o que o registro ja diz antes do primeiro pedido: o modelo A cheio na chave 1, ou em todas
$cheias = switch ($Caso) { 'registro-chave-1' { 'GEMINI_API_KEY' } 'registro-todas' { Get-ChavesGemini | ForEach-Object Rotulo } 'registro-sem-numero' { 'GEMINI_API_KEY' } }
foreach ($r in $cheias) { Use-ChaveGemini $r; Add-RegistroUso 'gemini-a-tts' 'tts' '429-dia' 10 $(if ($Caso -eq 'registro-sem-numero') { 'teto=0' } else { 'teto=10' }) }
function global:Invoke-RestMethod {
    param($Method, $Uri, $Headers, $ContentType, $Body, $TimeoutSec)
    $global:Pedidos++; $n = [array]::IndexOf($global:Valores, $Headers['x-goog-api-key']); $mod = ([Text.Encoding]::UTF8.GetString($Body) | ConvertFrom-Json).model
    $cota = @(429, 'Quota exceeded, limit: 10 requests per day on Free Tier. Please retry in 5h0m0s'); $ruim = @(400, 'API key not valid. Please pass a valid API key.')
    $e = switch ($global:Caso) {
        'chave-ruim' { if ($n -eq 0) { $ruim } elseif ($n -eq 1) { $cota } }                                    # 1 invalida, 2 sem cota, 3 atende
        'cota-na-1' { if ($n -eq 0) { $cota } }                                                               # o mesmo modelo na chave 2
        'cota-do-modelo' { if ($mod -eq 'gemini-a-tts') { $cota } }                                           # A sem cota em nenhuma: so ai o B
        'erro-do-modelo' { if ($mod -eq 'gemini-a-tts') { @(404, 'not found') } }                             # B na mesma chave, sem rodar as outras
        'erro-no-fim' { if ($mod -ne 'gemini-a-tts') { $cota } elseif ($n -eq 0) { @(404, 'not found') } }    # A falha na 1, B sem cota: A na 2
        'erro-em-todos' { @(404, 'not found') }                                                               # sem cota no meio, nao roda as outras chaves
        'tudo-cheio' { $cota }
    }
    if ($e) {
        $er = [Management.Automation.ErrorRecord]::new([Microsoft.PowerShell.Commands.HttpResponseException]::new($e[1], [Net.Http.HttpResponseMessage]::new([Net.HttpStatusCode]$e[0])), 'falso', 'InvalidOperation', $null)
        $er.ErrorDetails = [Management.Automation.ErrorDetails]::new((@{ error = @{ message = $e[1] } } | ConvertTo-Json)); throw $er
    }
    [pscustomobject]@{ id = 'falso'; steps = @([pscustomobject]@{ type = 'model_output'; content = @([pscustomobject]@{ type = 'audio'; data = [Convert]::ToBase64String([byte[]]::new(48000)) }) }) }
}
try { & "$PSScriptRoot\gerar_audio_gemini.ps1" -Roteiro "$PSScriptRoot\r.json" -Saida "$PSScriptRoot\$Caso" -ModelosReserva 'gemini-b-tts' -IntervaloMinSeg 0 }
catch { "PAROU em $global:Pedidos pedido(s): $($_.Exception.Message)"; exit }
$man = Get-Content -LiteralPath "$PSScriptRoot\$Caso\manifesto-audio.json" -Raw -Encoding utf8 | ConvertFrom-Json
"ATENDEU $(Get-RotuloChaveGemini) $($man.modelos -join '+') em $global:Pedidos pedido(s)"
'@
foreach ($c in @(
        @{ n = 'cota-na-1'; quer = 'ATENDEU GEMINI_API_KEY_2 gemini-a-tts em 2 pedido' }
        @{ n = 'cota-do-modelo'; quer = 'ATENDEU GEMINI_API_KEY gemini-b-tts em ' }
        @{ n = 'chave-ruim'; quer = 'ATENDEU GEMINI_API_KEY_3 gemini-a-tts em 3 pedido' }
        @{ n = 'erro-do-modelo'; quer = 'ATENDEU GEMINI_API_KEY gemini-b-tts em 2 pedido' }
        @{ n = 'erro-no-fim'; quer = 'ATENDEU GEMINI_API_KEY_2 gemini-a-tts em ' }
        @{ n = 'erro-em-todos'; quer = 'PAROU em 2 pedido\(s\): Nenhum modelo da lista' }
        @{ n = 'registro-chave-1'; quer = 'ATENDEU GEMINI_API_KEY_2 gemini-a-tts em 1 pedido' }
        @{ n = 'registro-todas'; quer = 'ATENDEU GEMINI_API_KEY gemini-b-tts em 1 pedido' }
        @{ n = 'registro-sem-numero'; quer = 'ATENDEU GEMINI_API_KEY_2 gemini-a-tts em 1 pedido' }
        @{ n = 'tudo-cheio'; quer = 'PAROU em \d+ pedido\(s\): Sem cota hoje .* em nenhuma das \d+ chaves' })) {
    Remove-Item -LiteralPath (Join-Path $dirRod 'uso-gemini.jsonl') -Force -ErrorAction SilentlyContinue
    $saiu = (& pwsh -NoProfile -File (Join-Path $dirRod 'caso.ps1') -Caso $c.n 2>&1 | Out-String) -replace '\s+', ' '
    if ($saiu -notmatch $c.quer) { throw "Rodizio, caso $($c.n): deveria dar '$($c.quer)'. Saiu: $saiu" }
}

# Nivel resposta (a resposta falada): sem tela, so a voz. Capa, marcador de foco, outra saida e fala longa sao recusados.
$casosResp = @(
    @{ n = 'resp-com-pdf'; m = 'unica saida e o audio'; f = { param($x) } ; saidas = 'audio,pdf' },
    @{ n = 'resp-com-capa'; m = 'nao ha tela, entao nao ha capa'; f = { param($x) $x.segmentos[0] | Add-Member -NotePropertyName capa -NotePropertyValue $true -Force } },
    @{ n = 'resp-com-foco'; m = 'Tire os marcadores'; f = { param($x) $x.segmentos[1].texto = '{pontos.1}' + $x.segmentos[1].texto } },
    @{ n = 'resp-longa'; m = 'teto do nivel e 250'; f = { param($x) $x.segmentos[1].texto = (1..260 | ForEach-Object { 'palavra' }) -join ' ' } },
    @{ n = 'resp-apresentacao'; m = 'nao narra apresentacao pronta'; f = { param($x) }; apres = $true }
)
$respBase = [ordered]@{ titulo = 'Teste da resposta falada'; nivel = 'resposta'; modelo = 'gemini-3.8-flash-lite-tts'; voz = 'Kore'; estilo = 'Em tom de conversa, calmo.'
    segmentos = @(
        [pscustomobject]@{ titulo = 'A pergunta'; texto = 'Voce perguntou se o audio curto gasta a mesma cota do video no nivel alto.' },
        [pscustomobject]@{ titulo = 'A conta'; texto = 'Nao gasta: a unidade de cota e o pedido, e a resposta falada cabe num pedido so.' },
        [pscustomobject]@{ titulo = 'O que fazer'; texto = 'Entao pode pedir audio a vontade, que o custo e um decimo do dia de um modelo.' }
    ) }
foreach ($caso in $casosResp) {
    $r = $respBase | ConvertTo-Json -Depth 6 | ConvertFrom-Json
    & $caso.f $r
    $arq = Join-Path $tmp "$($caso.n).json"
    $r | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $arq -Encoding utf8
    $argumentos = @('-Roteiro', $arq, '-Saida', (Join-Path $tmp $caso.n))
    if ($caso.saidas) { $argumentos += @('-Saidas', $caso.saidas) }
    if ($caso.apres) { $argumentos += @('-Apresentacao', (Join-Path $tmp 'ok\Exemplo de resumo para decidir.pdf')) }
    & pwsh -NoProfile -File (Join-Path $aqui 'publicar.ps1') @argumentos | Out-Null
    $cod = $LASTEXITCODE
    $res = Get-Content -LiteralPath (Join-Path $tmp "$($caso.n)\resultado.txt") -Raw -Encoding utf8
    if ($cod -eq 0 -or -not $res.Contains($caso.m)) { throw "No nivel resposta, '$($caso.n)' deveria ser recusado citando '$($caso.m)'. Saiu: $res" }
}

# Fala pulada (12/12/2026: a voz deixou de fora as 69 palavras do slide 5 de 12, wer total 0,179, e o resultado saiu OK).
# Roteiro falso de 12 slides (25 palavras cada, o 5 com 69) e transcricoes falsas, com uma palavra em 7 trocada pela
# transcricao: sem o slide 5, so ele e apontado; 14 palavras seguidas sem voz entre o 3 e o 4 apontam os dois; a fala
# inteira, com trocas, uma palavra a menos e um trecho repetido, passa.
$comuns = 'o', 'que', 'a', 'de', 'para', 'com', 'na', 'voz', 'do', 'tela'
$segsF = @(1..12 | ForEach-Object { $sl = $_; [pscustomobject]@{ slide = $sl; titulo = "Slide $sl"; texto = (@(1..$(if ($sl -eq 5) { 69 } else { 25 }) | ForEach-Object { if ($_ % 3) { "t${sl}p$_" } else { $comuns[($_ + $sl) % 10] } }) -join ' ') } })
$falada = { param([int[]] $sem, [int] $de = 0, [int] $ate = -1)   # as palavras ditas: sem os slides $sem e sem as de indice $de a $ate
    $p = @($segsF | Where-Object { $_.slide -notin $sem } | ForEach-Object { $_.texto -split ' ' })
    $i = 0; @($p | ForEach-Object { $i++; if ($i - 1 -lt $de -or $i - 1 -gt $ate) { if ($i % 7) { $_ } else { 'ruido' } } }) -join ' ' }
$apontados = { param($tx) (@(Get-FalasPuladas $segsF $tx) | ForEach-Object { $_.Slide }) -join ',' }
$p5 = @(Get-FalasPuladas $segsF (& $falada @(5)))
if (($p5.Slide -join ',') -ne '5' -or $p5[0].SemVoz -lt 60) { throw "Sem a fala do slide 5, so ele deveria ser apontado, com quase todas as palavras sem voz. Saiu: $($p5 | Out-String)" }
$fim3 = 3 * 25 - 7
if ((& $apontados (& $falada @() $fim3 ($fim3 + 13))) -ne '3,4') { throw '14 palavras seguidas sem voz (7 no fim do slide 3 e 7 no comeco do 4) deveriam apontar os slides 3 e 4.' }
$boa = (& $falada @() 40 40) + ' ' + ((@((& $falada @()) -split ' ') | Select-Object -First 10) -join ' ')
if (& $apontados $boa) { throw "A fala inteira, com trocas da transcricao, uma palavra a menos e um trecho repetido, nao deveria apontar slide. Apontou: $(& $apontados $boa)" }
# No publicar.ps1, com o publicar_audio.ps1 trocado por um dublê (sem API): o slide pulado vira RESULT: REFAZER (saida 3),
# com o ALERTA do slide 5; o pedido de voz dele (G01) sai do cache e o -CopiarPara nao recebe nada. A fala boa sai OK.
$sk = Join-Path $tmp 'pulo'; New-Item -ItemType Directory -Force -Path (Join-Path $sk 'audio') | Out-Null
Copy-Item -LiteralPath (Join-Path $aqui 'publicar.ps1') -Destination $sk
Copy-Item -LiteralPath (Join-Path $aqui 'audio\GeminiAudio.psm1') -Destination (Join-Path $sk 'audio')
@'
param([string] $Roteiro, [string] $Saida)
Import-Module (Join-Path $PSScriptRoot 'GeminiAudio.psm1') -Force
$rot = Get-Content -LiteralPath $Roteiro -Raw -Encoding utf8 | ConvertFrom-Json
New-Item -ItemType Directory -Force -Path (Join-Path $Saida 'grupos') | Out-Null
foreach ($g in 'G01', 'G02') { $null = Write-Wav (Join-Path $Saida "grupos\$g.wav") 1 24000 16 ([byte[]]::new(48)); '{}' | Set-Content -LiteralPath (Join-Path $Saida "grupos\$g.json") }
$wav = "$($rot.titulo).wav"; $null = Write-Wav (Join-Path $Saida $wav) 1 24000 16 ([byte[]]::new(4800))
$m4a = Join-Path $Saida "$($rot.titulo).m4a"; [IO.File]::WriteAllBytes($m4a, [byte[]](1, 2, 3))
[ordered]@{ provedor = 'gemini'; api = 'https://generativelanguage.googleapis.com/v1beta/interactions'; interacoes = @('fixture-sem-chamada-externa'); modelos = @('gemini-3.8-flash-tts')
    arquivo = $wav; sha256 = (Get-FileHash -LiteralPath (Join-Path $Saida $wav) -Algorithm SHA256).Hash.ToLowerInvariant(); m4a_sha256 = (Get-FileHash -LiteralPath $m4a -Algorithm SHA256).Hash.ToLowerInvariant()
    slides = @($rot.segmentos | ForEach-Object { [ordered]@{ slide = $_.slide; grupo = $(if ($_.slide -le 8) { 'G01' } else { 'G02' }) } }) } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $Saida 'manifesto-audio.json') -Encoding utf8
[ordered]@{ transcricao = [ordered]@{ wer = 0.179; transcricao = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'fala.txt') -Raw -Encoding utf8) } } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $Saida 'conferencia-audio.json') -Encoding utf8
'Áudio: 04:30, 2 pedido(s), modelos gemini-3.8-flash-tts.'
'Conferência: Transcrição: wer 0,179, sem números 0,170; diferenças: (dublê do teste)'
exit 0
'@ | Set-Content -LiteralPath (Join-Path $sk 'audio\publicar_audio.ps1') -Encoding utf8
[ordered]@{ titulo = 'Teste da fala pulada'; nivel = 'alto'; modelo = 'gemini-3.8-flash-tts'; voz = 'Kore'; segmentos = $segsF } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $sk 'pulo.json') -Encoding utf8
$chaveAntes = $env:GEMINI_API_KEY; $env:GEMINI_API_KEY = 'fixture-sem-chamada-externa'; $codigos = @{}
try {
    foreach ($caso in @(@{ n = 'pulado'; fala = (& $falada @(5)) }, @{ n = 'inteiro'; fala = $boa })) {
        Set-Content -LiteralPath (Join-Path $sk 'audio\fala.txt') -Value $caso.fala -Encoding utf8
        & pwsh -NoProfile -File (Join-Path $sk 'publicar.ps1') -Roteiro (Join-Path $sk 'pulo.json') -Saida (Join-Path $sk $caso.n) -Saidas audio -CopiarPara (Join-Path $sk "$($caso.n)-cofre") | Out-Null
        $codigos[$caso.n] = $LASTEXITCODE
    }
} finally { $env:GEMINI_API_KEY = $chaveAntes }
$pul = @(Get-Content -LiteralPath (Join-Path $sk 'pulado\resultado.txt') -Encoding utf8); $int = @(Get-Content -LiteralPath (Join-Path $sk 'inteiro\resultado.txt') -Encoding utf8)
if ($codigos.pulado -ne 3 -or $codigos.inteiro -ne 0) { throw "O publicar.ps1 deveria sair com 3 no slide pulado e 0 na fala inteira; saiu com $($codigos.pulado) e $($codigos.inteiro)." }
if ($pul[0] -ne 'RESULT: REFAZER (a voz pulou o slide 5)' -or -not ($pul -match '^ALERTA: a voz pulou a fala do roteiro: slide 5 \(') -or ($pul -match 'slide (?!5 )\d+ \(') -or -not ($pul -match '^REFAZER: o pedido de voz G01 ')) { throw "Sem a fala do slide 5, o resultado deveria ser REFAZER com o ALERTA do slide 5 e o pedido G01. Saiu: $($pul -join ' | ')" }
if ((Test-Path (Join-Path $sk 'pulado\audio\grupos\G01.json')) -or -not (Test-Path (Join-Path $sk 'pulado\audio\grupos\G02.json'))) { throw 'O pedido de voz do slide pulado (G01) deveria sair do cache, e so ele.' }
if (Test-Path (Join-Path $sk 'pulado-cofre')) { throw 'Com REFAZER, o -CopiarPara nao deveria receber nada.' }
if ($int[0] -ne 'RESULT: OK' -or ($int -match '^(ALERTA|REFAZER)') -or -not (Test-Path (Join-Path $sk 'inteiro-cofre\Teste da fala pulada.m4a'))) { throw "A fala inteira deveria sair OK, sem ALERTA, e ir para o -CopiarPara. Saiu: $($int -join ' | ')" }

# A resposta falada no publicar.ps1, com o mesmo duble do audio: sai so o audio, e o M4A vai para a pasta da conversa.
# Ate 14/12/2026 o -Conversa copiava so o video e o PDF, e na resposta falada o M4A ia a mao.
$segsResp = @(1..3 | ForEach-Object { [pscustomobject]@{ titulo = "Trecho $_"; texto = "Este e o trecho numero $_ da resposta falada, em tom de conversa." } })
[ordered]@{ titulo = 'Resposta falada do teste'; nivel = 'resposta'; modelo = 'gemini-3.8-flash-tts'; voz = 'Kore'; estilo = 'Em tom de conversa.'; segmentos = $segsResp } |
    ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $sk 'resposta.json') -Encoding utf8
Set-Content -LiteralPath (Join-Path $sk 'audio\fala.txt') -Value (($segsResp | ForEach-Object texto) -join ' ') -Encoding utf8
$chaveAntes = $env:GEMINI_API_KEY; $env:GEMINI_API_KEY = 'fixture-sem-chamada-externa'
try { & pwsh -NoProfile -File (Join-Path $sk 'publicar.ps1') -Roteiro (Join-Path $sk 'resposta.json') -Saida (Join-Path $sk 'resposta') -CopiarPara (Join-Path $sk 'resposta-cofre') -Conversa (Join-Path $sk 'resposta-conversa') | Out-Null }
finally { $env:GEMINI_API_KEY = $chaveAntes }
$resp = @(Get-Content -LiteralPath (Join-Path $sk 'resposta\resultado.txt') -Encoding utf8)
if ($LASTEXITCODE -ne 0 -or $resp[0] -ne 'RESULT: OK' -or $resp[1] -ne 'Saidas: audio') { throw "A resposta falada deveria sair OK, so com o audio. Saiu: $($resp -join ' | ')" }
if (-not (Test-Path (Join-Path $sk 'resposta-conversa\.claude\video\Resposta falada do teste.m4a'))) { throw 'O -Conversa deveria levar o M4A para a pasta da conversa (senao a resposta falada nao toca no chat).' }
if (@(Get-ChildItem -LiteralPath (Join-Path $sk 'resposta-cofre') -File).Name -ne 'Resposta falada do teste.m4a') { throw 'Na resposta falada, so o M4A vai para o cofre.' }

if (-not ([IO.Path]::GetFullPath($tmp)).StartsWith([IO.Path]::GetTempPath(), [StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($tmp) -notlike 'kit-teste-*') { throw 'Caminho temporário inválido para limpeza.' }
Remove-Item -LiteralPath $tmp -Recurse -Force
& pwsh -NoProfile -File (Join-Path $aqui 'testar_origem_audio.ps1')
if ($LASTEXITCODE -ne 0) { throw 'A validação da origem Gemini falhou.' }
$extra = if ($feitos) { ', ' + ($feitos -join ', ') } else { '' }
'OK: exemplo gerado (PDF e nota), 9 slides aceitos, slide com conteudo demais recusado, nivel alto (PDF, nota completa e estouro recusado), modo continuacao (exemplo aceito; decisao sem o caso ou sem a resposta pronta, duvida sem a pergunta e, no padrao, tela sem o visual do alto recusadas), nivel estudo (nomes antes do video, Teste-se no fim, revisao; sem glossario e fora da trilha recusados), focos (marcadores, quadros, alvo errado e bloco nunca aceso recusados), video do exemplo (cortes na grade, barra de avanco), apresentacao pronta (pagina por segmento, contagem e foco recusados, video), tema inexistente recusado, bloco imagem (e arquivo inexistente recusado), um slide alto num roteiro padrao (e nivel errado recusado), capa longa e fala longa recusadas, saidas escolhidas (so o PDF, so a nota pelo roteiro e sem voz, saida errada, -SemAudio com video e video sem voz recusados), instalador de dois cliques (ASCII e CRLF, sem rotulo, abre no 5.1, recusa sem teclado), mensagem do Chat igual no README e no guia, mensagem da chave impressa pelo script, trecho mudo achado, troca de modelo na cota e na falha do modelo, e de chave na recusada, fala pulada (o slide sem voz e a sequencia longa apontados, a fala boa passa; no publicar, REFAZER sem video nem copia e o pedido de voz fora do cache), rodizio de chaves (as extras depois da principal, a do arquivo por ultimo, o fim do rodizio, o uso do dia por chave e, de ponta a ponta sem rede, a cota numa chave com o mesmo modelo na outra, a cota do modelo em todas, a chave ruim, o erro do modelo, o outro erro no fim da lista, o registro ja cheio antes do primeiro pedido e tudo cheio), nivel resposta (so o audio, com o M4A na pasta da conversa; capa, foco, outra saida, apresentacao pronta e fala acima de 250 palavras recusadas)' + $extra + '.'
