# Quantas paginas tem um PDF: o publicar.ps1 confere a apresentacao pronta (-Apresentacao) antes de gastar pedido de voz.
# So o Windows PowerShell 5.1 carrega o WinRT: no pwsh, o script se chama de novo no powershell.exe.
# Uso: pwsh -NoProfile -File paginas_pdf.ps1 -Pdf <pdf>   (escreve so o numero)
param([Parameter(Mandatory)] [string] $Pdf)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSEdition -eq 'Core') {
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath -Pdf $Pdf
    exit $LASTEXITCODE
}
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$asTask = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
function Esperar($op, [type] $tipo) { $t = $asTask.MakeGenericMethod($tipo).Invoke($null, @($op)); $t.Wait(-1) | Out-Null; $t.Result }
[void][Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
[void][Windows.Data.Pdf.PdfDocument, Windows.Data.Pdf, ContentType = WindowsRuntime]
$arq = Esperar ([Windows.Storage.StorageFile]::GetFileFromPathAsync((Resolve-Path -LiteralPath $Pdf).Path)) ([Windows.Storage.StorageFile])
(Esperar ([Windows.Data.Pdf.PdfDocument]::LoadFromFileAsync($arq)) ([Windows.Data.Pdf.PdfDocument])).PageCount
