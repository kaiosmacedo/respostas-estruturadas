@echo off
setlocal
title Instalar a skill respostas-estruturadas
rem Dois cliques: instala a skill, o PowerShell 7 se faltar, guarda a chave gratis do Gemini, confere e faz o video de boas-vindas.
rem So chama o instalar.ps1 -Completo pelo Windows PowerShell, que vem no Windows. Nada aqui pede administrador.
rem Sem rotulos nem goto: funciona mesmo se alguem copiar este arquivo com quebras de linha so LF.
if not exist "%~dp0instalar.ps1" (
    echo.
    echo   Nao achei o instalar.ps1 ao lado deste arquivo.
    echo   Se voce abriu direto de dentro do ZIP, descompacte antes: botao direito no ZIP,
    echo   "Extrair tudo", e de dois cliques no INSTALAR.cmd da pasta extraida.
    echo.
    echo   Aperte qualquer tecla para fechar esta janela.
    pause >nul
    exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0instalar.ps1" -Completo
echo.
echo   Aperte qualquer tecla para fechar esta janela.
pause >nul