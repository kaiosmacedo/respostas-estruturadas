# Roteiro (JSON) -> HTML pelo modelo fixo -> PDF pelo Edge local. Um slide por segmento.
# Dois niveis: "padrao" (pontos, tabela, destaque) e "alto" (o visual dos decks de decisao: secao, titulo que afirma,
# numeros, graficos, cartoes, chamada, passos, coluna da direita e fonte). O nivel vem de "nivel" no roteiro.
# Uso: pwsh -NoProfile -File gerar_pdf.ps1 -Roteiro <roteiro.json> -Saida <pasta> [-Quadros]   (a ultima linha e o caminho do PDF)
# Cada bloco sai com data-f='<caminho no roteiro>' (numeros, numeros.2, tabela.1, direita.cartoes.3...): e o alvo do foco no video.
# -Quadros: o PDF do video. Cada slide sai uma vez inteiro e mais uma vez por item de "focos" do segmento, com o alvo aceso e o resto esmaecido.
#           Cada quadro leva a barra de avanco no pe e o contador de slides maior (classe "video" do modelo).
param(
    [Parameter(Mandatory)] [string] $Roteiro,
    [Parameter(Mandatory)] [string] $Saida,
    [switch] $Quadros
)
$ErrorActionPreference = 'Stop'

$rot = Get-Content -LiteralPath $Roteiro -Raw -Encoding utf8 | ConvertFrom-Json
$segs = @($rot.segmentos)
if ($segs.Count -eq 0) { throw 'Roteiro sem segmentos.' }
$alto = $rot.nivel -in 'alto', 'estudo'   # o estudo usa o visual do alto

# Todo texto do roteiro e escapado; a unica marcacao aceita e **negrito**.
function Esc($s) { ([Net.WebUtility]::HtmlEncode([string]$s)) -replace '\*\*(.+?)\*\*', '<strong>$1</strong>' }

# ---- blocos do nivel alto
$cores = @{ laranja = '#c55a11'; 'laranja-claro' = '#e8a25e'; azul = '#2f5d8a'; 'azul-claro' = '#7aa0c8'; verde = '#2e7d4f'
    vermelho = '#b23b3b'; cinza = '#8a94a0'; roxo = '#6b4fa0'; escuro = '#14213d' }
$sequencia = 'laranja', 'azul', 'verde', 'laranja-claro', 'cinza', 'roxo'

# ---- tema (opcional): "tema": "<nome>" no roteiro. A pasta do tema tem tema.css ({{PASTA}} vira o endereco dela)
# e, se quiser, tema.json com "cores" (troca as cores nomeadas). Procura em temas\ desta skill e em <pasta>\temas\ de cada
# pasta da raiz do kit em que a skill mora (os temas de empresa ficam fora da skill, que tambem vai para fora).
$temaCss = ''; $temaClasse = ''
if ($rot.tema) {
    $nomeTema = [string]$rot.tema
    if ($nomeTema -notmatch '^[a-z0-9-]+$') { throw "tema `"$nomeTema`": use so letras minusculas, numeros e hifen." }
    # A skill costuma ser chamada por ~\.claude\skills, um atalho para a pasta do kit: subir dois niveis a partir do
    # atalho nao chega ao kit, e o tema da empresa sumia (06/12/2026). Sobe a partir da pasta de verdade.
    $daSkill = Get-Item -LiteralPath $PSScriptRoot -Force
    $daSkill = @($daSkill.LinkTarget, $daSkill.Target, $PSScriptRoot) | Where-Object { $_ } | Select-Object -First 1
    $raizKit = Join-Path $daSkill '..\..'
    $doKit = if (Test-Path -LiteralPath (Join-Path $raizKit '.claude-plugin')) { @(Get-ChildItem -LiteralPath $raizKit -Directory | ForEach-Object { Join-Path $_.FullName "temas\$nomeTema" }) } else { @() }
    $pastaTema = @(@(Join-Path $daSkill "temas\$nomeTema") + $doKit) |
        Where-Object { Test-Path -LiteralPath (Join-Path $_ 'tema.css') } | Select-Object -First 1
    if (-not $pastaTema) { throw "tema `"$nomeTema`" nao encontrado (procurei em temas\ desta skill e nas pastas temas\ do kit)." }
    $pastaTema = (Resolve-Path -LiteralPath $pastaTema).Path
    $uri = ([Uri]($pastaTema.TrimEnd('\') + '\')).AbsoluteUri.TrimEnd('/')
    $temaCss = "<style>`n" + (Get-Content -LiteralPath (Join-Path $pastaTema 'tema.css') -Raw -Encoding utf8).Replace('{{PASTA}}', $uri) + "`n</style>"
    $temaClasse = " tema-$nomeTema"
    $json = Join-Path $pastaTema 'tema.json'
    if (Test-Path -LiteralPath $json) {
        $cfg = Get-Content -LiteralPath $json -Raw -Encoding utf8 | ConvertFrom-Json
        if ($cfg.cores) { foreach ($p in $cfg.cores.PSObject.Properties) { $cores[$p.Name] = [string]$p.Value } }
    }
}
function Cor($c, [int] $i) {
    $c = [string]$c
    if ($c -and $cores.ContainsKey($c)) { return $cores[$c] }
    if ($c -match '^#[0-9a-fA-F]{3,8}$') { return $c }
    $cores[$sequencia[$i % $sequencia.Count]]
}
function Lista($pontos, $f) { if ($pontos) { $i = 0; "<ul data-f='$f' style='--n:$(@($pontos).Count)'>" + ((@($pontos) | ForEach-Object { $i++; "<li data-f='$f.$i'><span>$(Esc $_)</span></li>" }) -join '') + '</ul>' } }
function Tabela($t, $f) {
    $i = 0
    $cab = (@($t.colunas) | ForEach-Object { "<th>$(Esc $_)</th>" }) -join ''
    $lin = (@($t.linhas) | ForEach-Object { $i++; "<tr data-f='$f.$i'>" + ((@($_) | ForEach-Object { "<td>$(Esc $_)</td>" }) -join '') + '</tr>' }) -join ''
    "<table data-f='$f'><thead><tr>$cab</tr></thead><tbody>$lin</tbody></table>"
}
function Numeros($ns) {
    $ns = @($ns); $i = 0
    "<div class='numeros' data-f='numeros' style='--n:$($ns.Count)'>" + (($ns | ForEach-Object { $c = Cor $_.cor $i; $i++; "<div class='num' data-f='numeros.$i' style='--c:$c'><b>$(Esc $_.valor)</b><span>$(Esc $_.texto)</span></div>" }) -join '') + '</div>'
}
function Cartoes($cs, $f) {
    $i = 0
    (@($cs) | ForEach-Object { $c = Cor $_.cor $i; $i++; $x = if ($_.extra) { "<i>$(Esc $_.extra)</i>" } else { '' }
        "<div class='kpi' data-f='$f.$i' style='--c:$c'><b>$(Esc $_.valor)</b>$x<span>$(Esc $_.texto)</span></div>" }) -join ''
}
function Grafico($g, $f) {
    $itens = @($g.itens)
    $max = ($itens | ForEach-Object { [double]$_.valor } | Measure-Object -Maximum).Maximum
    if (-not $max) { $max = 1 }
    $h = "<div class='graf' data-f='$f'>" + $(if ($g.titulo) { "<h3>$(Esc $g.titulo)</h3>" })
    $i = 0
    if ($g.horizontal) {
        $h += "<div class='hbarras'>" + (($itens | ForEach-Object {
                    $c = Cor $_.cor $i; $i++; $pct = [math]::Round(100 * [double]$_.valor / $max, 1); $txt = if ($_.texto) { $_.texto } else { $_.valor }
                    "<div class='hb' data-f='$f.$i' style='--c:$c'><span>$(Esc $_.rotulo)</span><div class='trilho'><div style='width:$pct%'></div></div><em>$(Esc $txt)</em></div>" }) -join '') + '</div>'
    } else {
        $barras = ($itens | ForEach-Object {
                $c = Cor $_.cor $i; $i++; $px = [math]::Max(4, [math]::Round(180 * [double]$_.valor / $max)); $txt = if ($_.texto) { $_.texto } else { $_.valor }
                "<div class='barra' data-f='$f.$i' style='--c:$c'><em>$(Esc $txt)</em><div style='height:${px}px'></div></div>" }) -join ''
        $j = 0; $rotulos = ($itens | ForEach-Object { $j++; "<span data-f='$f.$j'>$(Esc $_.rotulo)</span>" }) -join ''
        $h += "<div class='barras'>$barras</div><div class='rotulos'>$rotulos</div>"
    }
    if ($g.legenda) { $h += "<p class='leg'>$(Esc $g.legenda)</p>" }
    $h + '</div>'
}
function Passos($ps, $f) {
    $ps = @($ps); $i = 0
    "<div class='passos' data-f='$f' style='--n:$($ps.Count)'>" + (($ps | ForEach-Object { $c = Cor $_.cor $i; $i++
                $r = if ($_.rotulo) { "<b>$(Esc $_.rotulo)</b>" } else { '' }
                "<div class='passo' data-f='$f.$i' style='--c:$c'>$r<h4>$(Esc $_.titulo)</h4><p>$(Esc $_.texto)</p></div>" }) -join '') + '</div>'
}
function Chamada($c, $f) {
    $h = "<div class='chamada' data-f='$f'>"
    if ($c.rotulo) { $h += "<p class='rot'>$(Esc $c.rotulo)</p>" }
    if ($c.titulo) { $h += "<h3>$(Esc $c.titulo)</h3>" }
    if ($c.texto) { $h += "<p>$(Esc $c.texto)</p>" }
    if ($c.decidir) { $h += "<p><strong>Para decidir:</strong> $(Esc $c.decidir)</p>" }
    $h + '</div>'
}
# um conjunto de blocos, na ordem em que aparecem no roteiro (quem escreve decide o que vem primeiro)
function Blocos($b, [string] $pre) {
    if (-not $b) { return '' }
    $h = ''
    foreach ($p in $b.PSObject.Properties) {
        $v = $p.Value; $f = $pre + $p.Name
        switch ($p.Name) {
            'painel' { $h += "<div class='painel' data-f='$f'>" + $(if ($v.titulo) { "<h3>$(Esc $v.titulo)</h3>" }) + (Lista $v.pontos $f) + '</div>' }
            'pontos' { $h += Lista $v $f }
            'grafico' { $h += Grafico $v $f }
            'tabela' { $h += Tabela $v $f }
            'passos' { $h += Passos $v $f }
            'cartoes' { $h += Cartoes $v $f }
            'chamada' { $h += Chamada $v $f }
            'imagem' {
                # Um desenho pronto (diagrama, print): caminho absoluto no roteiro; a imagem fica na maquina.
                if (-not (Test-Path -LiteralPath $v.arquivo)) { throw "imagem nao encontrada: $($v.arquivo)" }
                $src = ([Uri](Resolve-Path -LiteralPath $v.arquivo).Path).AbsoluteUri
                $h += "<figure class='imagem' data-f='$f'><img src='$src' alt='$(Esc $v.legenda)'>" + $(if ($v.legenda) { "<figcaption>$(Esc $v.legenda)</figcaption>" }) + '</figure>'
            }
            'caixa' { $h += "<div class='caixa' data-f='$f'>" + $(if ($v.titulo) { "<strong>$(Esc $v.titulo)</strong> " }) + "$(Esc $v.texto)</div>" }
            'destaque' { $h += "<p class='destaque' data-f='$f'>$(Esc $v)</p>" }
            'nota' { $h += "<p class='nota' data-f='$f'>$(Esc $v)</p>" }
        }
    }
    $h
}

$n = 0
$slides = foreach ($s in $segs) {
    $n++
    $rodape = "<footer><span>$(Esc $rot.titulo)</span><span>$n / $($segs.Count)</span></footer>"
    # "nivel": "alto" num segmento de um roteiro padrao: so aquele slide sai no visual do alto (a classe vai no proprio slide)
    $umAlto = if (-not $alto -and $s.nivel -eq 'alto') { ' alto' } else { '' }
    if ($alto -or $umAlto) {
        $secao = if ($s.secao) { "<p class='secao'>$(Esc $s.secao)</p>" } else { '' }
        $sub = if ($s.subtitulo) { "<p class='sub'>$(Esc $s.subtitulo)</p>" } else { '' }
        if ($s.capa) { "<section class='slide capa$umAlto'>$secao<h2>$(Esc $s.titulo)</h2>$sub$rodape</section>"; continue }
        $num = if ($s.numeros) { Numeros $s.numeros } else { '' }
        $esq = Blocos $s ''
        $dir = Blocos $s.direita 'direita.'
        $meio = if ($dir) { "<div class='duas'><div class='col'>$esq</div><div class='col'>$dir</div></div>" } else { $esq }
        if (-not ($num + $meio) -and $s.texto) { $meio = "<p class='fala'>$(Esc $s.texto)</p>" }
        $fonte = if ($s.fonte) { "<p class='fonte'>Fonte: $(Esc $s.fonte)</p>" } else { '' }
        "<section class='slide$umAlto'>$secao<h2>$(Esc $s.titulo)</h2>$sub<div class='corpo'>$num$meio</div>$fonte$rodape</section>"
        continue
    }
    $corpo = ''
    if ($s.subtitulo) { $corpo += "<p class='sub'>$(Esc $s.subtitulo)</p>" }
    if ($s.pontos) { $corpo += Lista $s.pontos 'pontos' }
    if ($s.tabela) { $corpo += Tabela $s.tabela 'tabela' }
    if ($s.destaque) { $corpo += "<p class='destaque' data-f='destaque'>$(Esc $s.destaque)</p>" }
    if ($s.nota) { $corpo += "<p class='nota' data-f='nota'>$(Esc $s.nota)</p>" }
    # Roteiro so de falas (sem campos visuais): o slide mostra a propria fala.
    if (-not $corpo -and $s.texto) { $corpo = "<p class='fala'>$(Esc $s.texto)</p>" }
    if ($s.capa) { "<section class='slide capa'><h2>$(Esc $s.titulo)</h2>$corpo$rodape</section>" }
    else { "<section class='slide'><h2>$(Esc $s.titulo)</h2><div class='miolo'>$corpo</div>$rodape</section>" }
}

# ---- quadros do video: o slide inteiro e, para cada foco, o mesmo slide com o alvo aceso (CSS [data-foco] / [data-on] do modelo)
# "titulo" esmaece todos os blocos (a fala esta no titulo); "tudo" acende tudo de novo; "numeros" acende o bloco e os itens; "numeros.2", so o item.
function ComFoco([string] $html, [string] $alvo, [int] $n) {
    if ($alvo -eq 'tudo') { return $html }
    $h = $html -replace "^<section class='slide", "<section data-foco class='slide"
    if ($alvo -eq 'titulo') { return $h }
    $re = "data-f='" + [regex]::Escape($alvo) + "(\.\d+)?'"
    if ($h -notmatch $re) {
        $alvos = @([regex]::Matches($html, "data-f='([^']+)'") | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
        throw "slide ${n}: o foco {$alvo} nao existe neste slide. Alvos: titulo, tudo$(if ($alvos) { ', ' + ($alvos -join ', ') })."
    }
    $h -replace $re, '$0 data-on'
}
# O que esta no slide e a fala nunca acende fica apagado o tempo todo, e quem assiste estranha (pedido de 08/12/2026:
# no slide do alto das boas-vindas, o terceiro numero e os passos nunca acenderam). Num slide com focos, cada item
# precisa de um foco: o dele ou o do bloco inteiro ({passos} acende os tres passos). Um bloco todo apagado sai pelo nome.
function Apagados([string] $html, $focos) {
    $ids = @([regex]::Matches($html, "data-f='([^']+)'") | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
    $folhas = @($ids | Where-Object { $id = $_; -not @($ids | Where-Object { $_.StartsWith("$id.") }).Count })
    $alvos = @($focos | ForEach-Object { [string]$_.alvo })
    if ($alvos -contains 'tudo') { return @() }
    $apagadas = @($folhas | Where-Object { $f = $_; -not @($alvos | Where-Object { $f -eq $_ -or $f.StartsWith("$_.") }).Count })
    @(foreach ($f in $apagadas) {
            $pai = $f -replace '\.\d+$', ''
            if ($pai -ne $f -and $pai -in $ids -and -not @($folhas | Where-Object { $_.StartsWith("$pai.") -and $_ -notin $apagadas }).Count) { $pai } else { $f }
        }) | Select-Object -Unique
}
$slides = @($slides)
if ($Quadros) {
    $faltam = @(for ($i = 0; $i -lt $slides.Count; $i++) {
            $fs = @($segs[$i].focos | Where-Object { $_ })
            if ($fs.Count) { $a = @(Apagados $slides[$i] $fs); if ($a.Count) { "slide $($i + 1): $(($a | ForEach-Object { "{$_}" }) -join ', ')" } }
        })
    if ($faltam) { throw "a fala nunca acende o que esta na tela ($($faltam -join '; ')). Cite cada um com o marcador dele, ou o do bloco inteiro ({passos} acende todos), ou tire do slide." }
    $n = 0
    $slides = @(foreach ($h in $slides) { $s = $segs[$n]; $n++; $h; foreach ($f in @($s.focos)) { if ($f) { ComFoco $h ([string]$f.alvo) $n } } })
    # barra de avanco no pe de cada quadro: cresce a cada troca, para quem recebe o arquivo ver que e um video que anda
    $k = 0; $total = $slides.Count
    $slides = @($slides | ForEach-Object { $k++; $_ -replace '</section>$', "<div class='avanco'><div style='width:$([math]::Round(100 * $k / $total, 1))%'></div></div></section>" })
}

New-Item -ItemType Directory -Force -Path $Saida | Out-Null
$Saida = (Resolve-Path -LiteralPath $Saida).Path
$htmlPath = Join-Path $Saida "$($rot.titulo).html"
$pdf = Join-Path $Saida "$($rot.titulo).pdf"
$modelo = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'modelo.html') -Raw -Encoding utf8
$html = $modelo.Replace('{{TITULO}}', (Esc $rot.titulo)).Replace('{{NIVEL}}', $(if ($alto) { 'alto' } else { 'padrao' }) + $(if ($Quadros) { ' video' }) + $temaClasse).Replace('{{TEMA}}', $temaCss).Replace('{{SLIDES}}', ($slides -join "`n"))
[IO.File]::WriteAllText($htmlPath, $html, [Text.UTF8Encoding]::new($false))

$edge = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") |
    Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $edge) { throw 'Edge nao encontrado nesta maquina.' }
if (Test-Path -LiteralPath $pdf) { Remove-Item -LiteralPath $pdf -Force }
# Perfil descartavel: nao toca no Edge do usuario e nao depende de haver um aberto.
# O Edge headless as vezes trava sem gerar nada (visto em 08/12/2026): fecha o que ficou preso e tenta de novo, uma vez.
$pronto = $false
for ($tentativa = 1; $tentativa -le 2 -and -not $pronto; $tentativa++) {
    $perfil = Join-Path ([IO.Path]::GetTempPath()) ('kit-edge-' + [guid]::NewGuid().ToString('N'))
    $argsEdge = @('--headless', '--disable-gpu', '--no-pdf-header-footer', "--user-data-dir=`"$perfil`"", "--print-to-pdf=`"$pdf`"", ([Uri]$htmlPath).AbsoluteUri)
    Start-Process -FilePath $edge -ArgumentList $argsEdge -WindowStyle Hidden
    # O msedge.exe lancado devolve o controle antes de o PDF existir (medido): espera o arquivo fechado, com teto.
    $fim = (Get-Date).AddSeconds(60)
    while (-not $pronto -and (Get-Date) -lt $fim) {
        Start-Sleep -Milliseconds 300
        if ((Test-Path -LiteralPath $pdf) -and (Get-Item -LiteralPath $pdf).Length -gt 0) {
            try { $fs = [IO.File]::Open($pdf, 'Open', 'Read', 'None'); $fs.Dispose(); $pronto = $true } catch { }
        }
    }
    if (-not $pronto) {
        # so os processos deste perfil descartavel: o Edge do usuario nao e tocado
        Get-CimInstance Win32_Process -Filter "Name='msedge.exe'" -ErrorAction SilentlyContinue |
            Where-Object { $_.CommandLine -and $_.CommandLine.Contains($perfil) } |
            ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
        Start-Sleep -Milliseconds 500
        if (Test-Path -LiteralPath $pdf) { Remove-Item -LiteralPath $pdf -Force -ErrorAction SilentlyContinue }
    }
    else { Start-Sleep -Milliseconds 500 }
    Remove-Item -LiteralPath $perfil -Recurse -Force -ErrorAction SilentlyContinue
}
if (-not $pronto) { throw 'O Edge nao gerou o PDF (duas tentativas de 60 s).' }

$bytes = [IO.File]::ReadAllBytes($pdf)
if ([Text.Encoding]::ASCII.GetString($bytes, 0, 5) -ne '%PDF-') { throw 'O arquivo gerado nao e um PDF.' }
# Uma pagina por slide. Pagina a mais = algum slide estourou a altura.
# Acima de 8 paginas o PDF tem nos /Pages intermediarios (medido: 9 slides = um no de 8 e a raiz de 9): vale o maior.
$ms = [regex]::Matches([Text.Encoding]::Latin1.GetString($bytes), '/Type\s*/Pages\b[^>]*?/Count\s+(\d+)|/Count\s+(\d+)[^>]*?/Type\s*/Pages\b')
if ($ms.Count -eq 0) { throw 'Nao consegui contar as paginas do PDF.' }
$paginas = ($ms | ForEach-Object { [int]($_.Groups[1].Value + $_.Groups[2].Value) } | Measure-Object -Maximum).Maximum
if ($paginas -ne $slides.Count) {
    throw "O PDF saiu com $paginas paginas para $($slides.Count) $(if ($Quadros) { 'quadros' } else { 'slides' }): algum slide tem conteudo demais. Reduza os pontos ou divida o slide."
}
$pdf
