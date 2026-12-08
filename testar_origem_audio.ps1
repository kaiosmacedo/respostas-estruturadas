$ErrorActionPreference = 'Stop'
$aqui = $PSScriptRoot
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('kit-origem-audio-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp | Out-Null
Import-Module (Join-Path $aqui 'audio/GeminiAudio.psm1') -Force
$verificacoes = 0

function Exigir-Falha([scriptblock] $Acao, [string] $Mensagem) {
    $recusou = $false
    try { & $Acao } catch {
        if ($_.Exception.Message -notlike "*$Mensagem*") { throw }
        $recusou = $true
    }
    if (-not $recusou) { throw "A entrada deveria ser recusada. $Mensagem" }
    $script:verificacoes++
}

try {
    $audio = Join-Path $tmp 'resumo.wav'
    $null = Write-Wav $audio 1 24000 16 (New-Object byte[] 14400)
    $hash = (Get-FileHash -LiteralPath $audio -Algorithm SHA256).Hash.ToLowerInvariant()
    $manifesto = [pscustomobject]@{
        provedor = 'gemini'
        api = 'https://generativelanguage.googleapis.com/v1beta/interactions'
        interacoes = @('fixture-sem-chamada-externa')
        modelos = @('gemini-3.8-flash-lite-tts')
        arquivo = 'resumo.wav'
        sha256 = $hash
    }
    Assert-AudioGemini -Manifesto $manifesto -Pasta $tmp
    $verificacoes++
    $manifesto.provedor = 'microsoft'
    Exigir-Falha { Assert-AudioGemini -Manifesto $manifesto -Pasta $tmp } 'Origem Gemini'
    $manifesto.provedor = $null
    Exigir-Falha { Assert-AudioGemini -Manifesto $manifesto -Pasta $tmp } 'Origem Gemini'
    $manifesto.provedor = 'gemini'
    $manifesto.interacoes = @($null, '')
    Exigir-Falha { Assert-AudioGemini -Manifesto $manifesto -Pasta $tmp } 'Origem Gemini'
    $manifesto.interacoes = @('fixture-sem-chamada-externa')
    $manifesto.sha256 = 'incompatível'
    Exigir-Falha { Assert-AudioGemini -Manifesto $manifesto -Pasta $tmp } 'diverge do hash'
    $manifesto.sha256 = $hash
    Exigir-Falha { Assert-ModeloGeminiTts 'windows-speech' } 'modelo TTS do Gemini'

    $roteiro = [ordered]@{
        titulo = 'Teste de origem'
        modelo = 'windows-speech'
        modelos_reserva = @('gemini-3.8-flash-lite-tts')
        voz = 'Zephyr'
        estilo = 'Português do Brasil'
        segmentos = @(@{slide = 1; titulo = 'Teste'; texto = 'Texto sintético para teste de origem.'})
    }
    $roteiroPath = Join-Path $tmp 'roteiro.json'
    $roteiro | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $roteiroPath -Encoding utf8
    $saida = Join-Path $tmp 'cache'
    $log = @(& pwsh -NoProfile -File (Join-Path $aqui 'audio/gerar_audio_gemini.ps1') -Roteiro $roteiroPath -Saida $saida -Planejar 2>&1)
    if ($LASTEXITCODE -eq 0 -or ($log -join ' ') -notlike '*modelo TTS do Gemini*') { throw 'O gerador aceitou modelo externo ao Gemini.' }
    $verificacoes++

    $roteiro.modelo = 'gemini-3.8-flash-lite-tts'
    $roteiro | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $roteiroPath -Encoding utf8
    # a lista de reserva da skill entra depois dos modelos do roteiro, sem repetir
    $log = @(& pwsh -NoProfile -File (Join-Path $aqui 'audio/gerar_audio_gemini.ps1') -Roteiro $roteiroPath -Saida $saida -Planejar 6>&1 2>&1)
    $esperado = 'Modelos: ' + ((Get-ModelosTtsReserva) -join ' > ') + '.'
    if (($log -join ' ') -notlike "*$esperado*" -or @(Get-ModelosTtsReserva).Count -lt 3) { throw ('A lista de modelos de reserva não entrou no plano. ' + ($log -join ' ')) }
    $verificacoes++
    $grupos = Join-Path $saida 'grupos'
    New-Item -ItemType Directory -Path $grupos -Force | Out-Null
    Copy-Item -LiteralPath $audio -Destination (Join-Path $grupos 'G01.wav')
    $entrada = '{0}|{1}|{2}' -f $roteiro.voz, $roteiro.estilo, $roteiro.segmentos[0].texto
    $chave = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($entrada))).ToLowerInvariant()
    $meta = [ordered]@{
        modelo = $roteiro.modelo
        provedor = 'microsoft'
        api = $manifesto.api
        interacao_id = 'fixture-sem-chamada-externa'
        entrada_sha256 = $chave
        wav_sha256 = $hash
    }
    $metaPath = Join-Path $grupos 'G01.json'
    $meta | ConvertTo-Json | Set-Content -LiteralPath $metaPath -Encoding utf8
    $log = @(& pwsh -NoProfile -File (Join-Path $aqui 'audio/gerar_audio_gemini.ps1') -Roteiro $roteiroPath -Saida $saida -SoMontar 2>&1)
    if ($LASTEXITCODE -eq 0 -or ($log -join ' ') -notlike '*Falta o grupo G01*') { throw 'O cache de outro provedor foi aceito.' }
    $verificacoes++
    $meta.provedor = 'gemini'
    $meta | ConvertTo-Json | Set-Content -LiteralPath $metaPath -Encoding utf8
    $log = @(& pwsh -NoProfile -File (Join-Path $aqui 'audio/gerar_audio_gemini.ps1') -Roteiro $roteiroPath -Saida $saida -SoMontar 2>&1)
    if ($LASTEXITCODE -ne 0) { throw ('O cache íntegro deveria passar. ' + ($log -join ' ')) }
    $gerado = Get-Content -LiteralPath (Join-Path $saida 'manifesto-audio.json') -Raw -Encoding utf8 | ConvertFrom-Json
    Assert-AudioGemini -Manifesto $gerado -Pasta $saida
    $verificacoes++
    [IO.File]::AppendAllText((Join-Path $grupos 'G01.wav'), 'alteração')
    $log = @(& pwsh -NoProfile -File (Join-Path $aqui 'audio/gerar_audio_gemini.ps1') -Roteiro $roteiroPath -Saida $saida -SoMontar 2>&1)
    if ($LASTEXITCODE -eq 0 -or ($log -join ' ') -notlike '*Falta o grupo G01*') { throw 'O cache alterado foi aceito.' }
    $verificacoes++

    $manifesto.provedor = 'microsoft'
    $manifestoPath = Join-Path $tmp 'manifesto-audio.json'
    $manifesto | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $manifestoPath -Encoding utf8
    $log = @(& pwsh -NoProfile -File (Join-Path $aqui 'audio/converter_m4a.ps1') -Entrada $audio -Saida (Join-Path $tmp 'recusado.m4a') -ManifestoGemini $manifestoPath 2>&1)
    if ($LASTEXITCODE -eq 0 -or ($log -join ' ') -notlike '*Origem Gemini*' -or (Test-Path -LiteralPath (Join-Path $tmp 'recusado.m4a'))) { throw 'A conversão aceitou origem externa ao Gemini.' }
    $verificacoes++

    $skillTeste = Join-Path $tmp 'skill'
    New-Item -ItemType Directory -Path (Join-Path $skillTeste 'audio') -Force | Out-Null
    foreach ($nome in 'publicar.ps1', 'exemplo.roteiro.json') { Copy-Item -LiteralPath (Join-Path $aqui $nome) -Destination $skillTeste }
    @'
param([string]$Roteiro, [string]$Saida)
$rot = Get-Content -LiteralPath $Roteiro -Raw -Encoding utf8 | ConvertFrom-Json
New-Item -ItemType Directory -Force -Path $Saida | Out-Null   # como o gerar_pdf.ps1 de verdade (o PDF de quadros vai para <saida>\video)
$pdf = Join-Path $Saida "$($rot.titulo).pdf"
[IO.File]::WriteAllText($pdf, '%PDF-1.4 fixture da etapa independente de audio')
Write-Output $pdf
'@ | Set-Content -LiteralPath (Join-Path $skillTeste 'gerar_pdf.ps1') -Encoding utf8
    Copy-Item -LiteralPath (Join-Path $aqui 'audio/GeminiAudio.psm1') -Destination (Join-Path $skillTeste 'audio')
    $stub = Join-Path $skillTeste 'audio/publicar_audio.ps1'
    @'
param([string]$Roteiro, [string]$Saida)
Write-Output 'Falha simulada da API Gemini, HTTP 503.'
exit 2
'@ | Set-Content -LiteralPath $stub -Encoding utf8
    $chaveAnterior = $env:GEMINI_API_KEY
    $env:GEMINI_API_KEY = 'fixture-sem-chamada-externa'
    try {
        $parcial = Join-Path $tmp 'parcial'
        $log = @(& pwsh -NoProfile -File (Join-Path $skillTeste 'publicar.ps1') -Roteiro (Join-Path $skillTeste 'exemplo.roteiro.json') -Saida $parcial 2>&1)
        $resultado = Get-Content -LiteralPath (Join-Path $parcial 'resultado.txt') -Raw -Encoding utf8
        if ($LASTEXITCODE -ne 2 -or $resultado -notlike '*RESULT: PARCIAL*' -or $resultado -notlike '*ACAO_USUARIO:*' -or @(Get-ChildItem -LiteralPath $parcial -Filter '*.m4a').Count) { throw ("A falha do Gemini deveria pedir intervenção e manter o áudio pendente. $resultado") }
        $verificacoes++
        @'
param([string]$Roteiro, [string]$Saida)
New-Item -ItemType Directory -Force -Path $Saida | Out-Null
'{"provedor":"microsoft"}' | Set-Content -LiteralPath (Join-Path $Saida 'manifesto-audio.json')
exit 0
'@ | Set-Content -LiteralPath $stub -Encoding utf8
        $origemRecusada = Join-Path $tmp 'origem-recusada'
        $log = @(& pwsh -NoProfile -File (Join-Path $skillTeste 'publicar.ps1') -Roteiro (Join-Path $skillTeste 'exemplo.roteiro.json') -Saida $origemRecusada 2>&1)
        $resultado = Get-Content -LiteralPath (Join-Path $origemRecusada 'resultado.txt') -Raw -Encoding utf8
        if ($LASTEXITCODE -eq 0 -or $resultado -notlike '*Origem Gemini*' -or @(Get-ChildItem -LiteralPath $origemRecusada -Filter '*.m4a').Count) { throw 'O publicador aceitou áudio sem origem Gemini.' }
        $verificacoes++
    } finally { $env:GEMINI_API_KEY = $chaveAnterior }
} finally {
    $resolvido = [IO.Path]::GetFullPath($tmp)
    if (-not $resolvido.StartsWith([IO.Path]::GetTempPath(), [StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($resolvido) -notlike 'kit-origem-audio-*') { throw 'Caminho temporário inválido para limpeza.' }
    Remove-Item -LiteralPath $resolvido -Recurse -Force
}
"OK: $verificacoes verificações de origem, cache, integridade, conversão e publicação, com API simulada e sem geração de voz."
exit 0
