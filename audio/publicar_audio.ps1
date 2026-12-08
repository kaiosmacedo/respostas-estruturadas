# Faz o resumo em áudio inteiro num comando só: gera pelo Gemini (pedidos agrupados), confere por uma transcrição,
# converte para M4A, copia a cópia pedida e imprime um resumo curto. Assim, quem conduz (Claude ou Codex) gasta
# poucas chamadas: escreve o roteiro, roda este comando em segundo plano e lê só o resumo.
# Uso: pwsh -NoProfile -File publicar_audio.ps1 -Roteiro <roteiro.json> -Saida <pasta> [-CopiarPara <arquivo.m4a>] [-Bitrate 96000]
param(
    [Parameter(Mandatory)] [string] $Roteiro,
    [Parameter(Mandatory)] [string] $Saida,
    [string] $CopiarPara,
    [int] $Bitrate = 96000
)
$ErrorActionPreference = 'Stop'
trap {
    Write-Output ("Áudio Gemini interrompido. " + $_.Exception.Message)
    Write-Output 'ACAO_USUARIO: informar o impedimento e perguntar ao usuário como resolvê-lo. O áudio permanece pendente e o provedor Gemini é obrigatório.'
    exit 2
}
$aqui = $PSScriptRoot
$pwsh = (Get-Process -Id $PID).Path
Import-Module (Join-Path $aqui 'GeminiAudio.psm1') -Force
New-Item -ItemType Directory -Force -Path $Saida | Out-Null
$Saida = (Resolve-Path -LiteralPath $Saida).Path

function Passo([string] $nome, [string] $log, [scriptblock] $acao) {
    & $acao *> (Join-Path $Saida $log)
    if ($LASTEXITCODE -ne 0) {
        Write-Output "FALHOU em ${nome} (código $LASTEXITCODE). Últimas linhas de ${log}:"
        Get-Content (Join-Path $Saida $log) -Tail 8
        throw "Falha na etapa $nome do áudio Gemini."
    }
}

Passo 'geração' 'geracao.log' { & $pwsh -NoProfile -ExecutionPolicy Bypass -File (Join-Path $aqui 'gerar_audio_gemini.ps1') -Roteiro $Roteiro -Saida $Saida }
Passo 'conferência' 'conferencia.log' { & $pwsh -NoProfile -ExecutionPolicy Bypass -File (Join-Path $aqui 'conferir_audio_gemini.ps1') -Roteiro $Roteiro -Saida $Saida }

$man = Get-Content (Join-Path $Saida 'manifesto-audio.json') -Raw -Encoding utf8 | ConvertFrom-Json
Assert-AudioGemini -Manifesto $man -Pasta $Saida
$wav = Join-Path $Saida $man.arquivo
$m4a = [IO.Path]::ChangeExtension($wav, 'm4a')
Passo 'conversão' 'conversao.log' { powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $aqui 'converter_m4a.ps1') -Entrada $wav -Saida $m4a -Bitrate $Bitrate -ManifestoGemini (Join-Path $Saida 'manifesto-audio.json') }

$hash = (Get-FileHash -LiteralPath $m4a -Algorithm SHA256).Hash.ToLower()
$man | Add-Member -NotePropertyName m4a_sha256 -NotePropertyValue $hash -Force
$man | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $Saida 'manifesto-audio.json') -Encoding utf8
if ($CopiarPara) {
    New-Item -ItemType Directory -Force -Path (Split-Path $CopiarPara) | Out-Null
    Copy-Item -LiteralPath $m4a -Destination $CopiarPara -Force
    if ((Get-FileHash -LiteralPath $CopiarPara -Algorithm SHA256).Hash.ToLower() -ne $hash) { throw 'A cópia do M4A não confere pelo hash.' }
}

# Resumo curto: duração, pedidos, início de cada trecho, conferência e uso do dia no plano gratuito.
$conf = (Get-Content (Join-Path $Saida 'conferencia.log') -Encoding utf8 | Where-Object { $_ -like 'Transcrição: wer*' } | Select-Object -Last 1)
if ($conf -and $conf.Length -gt 200) { $conf = $conf.Substring(0, 200) + '…' }
Write-Output ("Áudio: {0}, {1} pedido(s), modelos {2}." -f $man.duracao, $man.pedidos, ($man.modelos -join ', '))
Write-Output ("Trechos: " + (($man.slides | ForEach-Object { "{0} em {1}" -f $_.slide, $_.inicio }) -join '; '))
Write-Output ("Conferência: " + $(if ($conf) { $conf } else { 'sem linha de resultado; ver conferencia.log' }))
Write-Output ("M4A: {0} ({1:N0} bytes, sha256 {2})" -f $m4a, (Get-Item -LiteralPath $m4a).Length, $hash)
if ($CopiarPara) { Write-Output "Cópia conferida: $CopiarPara" }
try {
    Import-Module (Join-Path $aqui 'GeminiAudio.psm1') -Force
    Write-Output ("Uso do dia da cota {0}:" -f (Get-DiaDaCota))
    Get-UsoDoDia | Format-Table -AutoSize | Out-String -Width 160 | Write-Output
} catch { Write-Output "Uso do dia: ver uso-gemini.jsonl ($($_.Exception.Message))" }
