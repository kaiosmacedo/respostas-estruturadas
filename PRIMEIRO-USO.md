# Primeiro uso da skill respostas-estruturadas

Este arquivo é para o agente (Claude Code ou Codex). A pessoa mandou uma frase só, algo como "Instala a skill respostas-estruturadas para mim" (com o link do GitHub ou o ZIP nos Downloads), e espera que você faça o resto. **O objetivo é atrito zero:** ela responde um "sim", cola a chave do Google numa janela e vê o vídeo de boas-vindas. Mais nada.

## Como falar

- Português, frases curtas. A pessoa pode nunca ter usado um terminal: diga o que acontece, não como.
- **Uma pergunta só, no começo** (passo 1). O "sim" dela vale para tudo o que a pergunta lista: instalar, o PowerShell 7, abrir a página e a janela da chave e gerar o vídeo de boas-vindas. Não peça de novo a cada passo. Pergunte outra vez só o que sair dessa lista.
- **Nunca peça para a pessoa copiar comando, abrir o PowerShell, baixar ou descompactar nada.** Tudo isso é seu.
- **Se você não consegue rodar comandos neste computador** (no Chat ou no Cowork do app), não baixe nem copie nada. Diga só: "Para instalar, eu preciso estar na aba **Code** do app do Claude. Abra a aba Code e mande a mesma frase lá." E pare.
- O app pode pedir licença para cada comando, conforme a configuração dela. Se pedir, diga uma vez: "o app vai pedir licença para rodar os comandos da instalação; pode permitir". Esta instalação usa no máximo três comandos: o do passo 2 (baixa e prepara tudo), a espera da chave no passo 3 (em segundo plano) e o vídeo no passo 4.
- **A chave nunca passa pelo chat.** Não leia, não mostre nem imprima a variável `GEMINI_API_KEY`. Se a pessoa colar a chave na conversa, diga, sem repetir a chave, para apagá-la no Google AI Studio (a lixeira ao lado dela) e criar outra; a nova vai pela janela.
- Termos de uso e cliques nas páginas do Google são da pessoa: você diz onde clicar, ela clica.
- Se parar no meio, retome pelo passo 2: ele é seguro de repetir e diz o que falta.

## Passo 1. Apresentar e pedir o "sim" (uma mensagem)

Em três ou quatro linhas, e termine com a pergunta:

> Esta skill transforma uma resposta num PDF com slides, na voz do Gemini e num vídeo com as páginas avançando junto da fala. É de graça: a voz usa uma chave grátis do Google, que dá uns 40 pedidos de voz por dia, perto de 20 vídeos.
>
> Posso preparar tudo? Eu baixo o pacote do link que você mandou (o repositório público no GitHub, menos de 1 MB; ou abro o ZIP dos seus Downloads), instalo a skill, instalo o PowerShell 7 da Microsoft se faltar (sem administrador), abro a página do Google para você criar a chave e uma janela para colar, e no fim gero o vídeo de boas-vindas, em que a própria skill se explica. Leva uns 5 minutos no total; o vídeo, uns 2.

## Passo 2. Preparar (um comando)

Com o "sim", baixe o pacote **sempre de novo**, numa pasta nova (uma pasta antiga em Downloads pode ser de outra versão), e rode o `instalar.ps1 -Preparar` dele pelo PowerShell que vem no Windows. Num comando só, no PowerShell, aberto na pasta desta conversa (a primeira linha guarda essa pasta, para o vídeo aparecer aqui no fim):

- **Com o link do GitHub:**
  ```
  $conversa = (Get-Location).Path
  $d = Join-Path ([Environment]::GetFolderPath('UserProfile')) "Downloads\respostas-estruturadas-$(Get-Date -Format yyyyMMdd-HHmmss)"
  New-Item -ItemType Directory -Force $d | Out-Null
  Invoke-WebRequest "<link>/archive/refs/heads/main.zip" -OutFile "$d\pacote.zip"
  Expand-Archive "$d\pacote.zip" -DestinationPath $d
  powershell -NoProfile -ExecutionPolicy Bypass -File "$d\respostas-estruturadas-main\instalar.ps1" -Preparar -Conversa $conversa
  ```
- **Com o ZIP nos Downloads:** o mesmo, mas em vez do `Invoke-WebRequest`, o `Expand-Archive` do `respostas-estruturadas*.zip` mais recente da pasta Downloads (ou do caminho que ela der). O `instalar.ps1` fica em `$d\respostas-estruturadas`.
- **Sem PowerShell** (o shell do agente é o bash): rode o mesmo bloco com `powershell -NoProfile -Command "..."`.

O `-Preparar` instala a skill, instala o PowerShell 7 pela Microsoft Store se faltar, confere o computador e a chave com o Google (sem gastar cota de voz) e, se falta a chave, já abre a página do Google e a janela "Guardar a chave do Gemini". Não pergunta nada. Leia a **última linha**:

- `PRONTO`: tudo certo, inclusive uma chave que já existia. Vá ao passo 4.
- `CHAVE: ...`: a página e a janela abriram. Vá ao passo 3.
- `FALTA: ...`: diga em uma frase o que falta, com o que as linhas `[falta]` dizem para fazer. O mais comum é o PowerShell 7 quando a loja é bloqueada no computador da empresa: a pessoa pede à TI o "PowerShell 7" e, depois, você roda o passo 2 de novo. Não insista por outros caminhos.
- `FALHOU ... atalho`: já existe uma instalação ligada a outro kit nesta máquina. Não force: pergunte à pessoa.

A linha `PROXIMO:` traz o comando exato do passo seguinte, com os caminhos certos. Use-o.

## Passo 3. A chave (só se a janela abriu)

Mande **uma mensagem** com os passos e, logo depois, sem esperar resposta, rode **em segundo plano** o comando de `-Status` da linha `PROXIMO:` (`guardar-chave.ps1 -Status -Esperar 540`). Ele volta sozinho assim que ela colar (ou em 9 minutos): ela não precisa voltar ao chat para avisar. Sem segundo plano, rode normal, com tempo-limite de 10 minutos.

> Abri a página do Google e uma janela chamada "Guardar a chave do Gemini" (se não aparecer, está na barra de tarefas). Na página:
> 1. Entre com uma conta Google (um Gmail serve) e, se pedir, aceite os termos.
> 2. Clique em **Create API key** (Criar chave de API). Se pedir um projeto, aceite o que o Google sugerir.
> 3. Copie a chave (a linha comprida que começa com `AIza`) pelo botão de copiar.
> 4. Cole na janela, com Ctrl+V, e aperte Enter. A chave não aparece enquanto você cola: é de propósito.
>
> Não precisa me avisar: assim que você colar, eu sigo sozinho para o vídeo.

Se a conta Google da empresa não abrir o AI Studio (algumas empresas desligam), diga que um Gmail pessoal serve: a chave é só para a voz.

Se ela escrever antes de o `-Status` voltar, responda normalmente; o resultado chega sozinho. Quando ele voltar:

- `OK`: vá direto ao passo 4, sem perguntar.
- `AINDA ABERTA`: passaram os 9 minutos e a janela ainda espera. Pergunte em que passo ela está, ajude e rode o `-Status` de novo em segundo plano.
- `GUARDADA SEM CONFERIR`: a rede da empresa não deixou falar com o Google. Diga isso. Ela pode testar em outra rede ou pedir à TI a liberação de `generativelanguage.googleapis.com`.
- `NAO GUARDADA`: diga o motivo e rode o passo 2 de novo, que reabre a janela.

## Passo 4. O vídeo de boas-vindas (sem perguntar de novo)

Diga em uma linha que está gerando o vídeo de boas-vindas (uns 2 minutos) e rode, em segundo plano, o comando do vídeo da linha `PROXIMO:`. Ele sai completo, com os caminhos e a pasta desta conversa: não troque nada. O vídeo é o primeiro resultado e também o tutorial: a própria skill explica, com a voz do Gemini, o que faz, como pedir e os dois níveis, e o sexto slide sai no visual do modo alto.

Leia só o `resultado.txt` da pasta de saída (`Documentos\Respostas estruturadas\Boas-vindas`).
- `RESULT: OK` com a linha `Para a conversa:`: mande o vídeo e o PDF para a conversa (no app do Claude, pela ferramenta `SendUserFile`, com `display: render`, para o vídeo tocar ali). Sem essa ferramenta, dê o caminho do vídeo para ela abrir com dois cliques. Diga onde ficaram os arquivos, com o caminho completo: em computador da empresa, Documentos costuma estar dentro do OneDrive.
- `RESULT: OK` com `Video: nao gerado`: o PDF e o áudio valem; mande os dois e diga o motivo que a linha traz.
- `PARCIAL` ou `FALHOU`: diga o motivo que o resultado traz. Se for a voz (cota, chave, rede), **não troque o Gemini por outra voz**: diga que a cota volta às 5h da manhã (horário de Brasília) e mostre o PDF, se saiu.

## Passo 5. O primeiro dela (opcional)

Pergunte, com a sugestão:

"Quer fazer um seu agora? Eu sugiro o checkpoint de algo em que você está trabalhando, como a spec de um projeto ou o que você fez esta semana: em 2 minutos, o que foi feito ou decidido, o que falta e o que precisa decidir. Ou, se você tem uma apresentação pronta, exporte em PDF e eu narro por cima."

- **Checkpoint ou resumo:** peça o assunto em poucas frases (ou use o que ela já contou nesta conversa), escreva o roteiro no nível padrão pelo `SKILL.md` (seção 1) e rode como no passo 4, numa pasta com o nome do assunto. Se o assunto tiver números ou uma comparação, ponha um slide no visual do alto (`"nivel": "alto"` no segmento), como no vídeo de boas-vindas.
- **Narrar um deck:** peça para ela arrastar o PDF para a conversa ou copiar o caminho (botão direito no arquivo, "Copiar como caminho") e colar. Leia cada página, escreva uma fala por página e rode com `-Apresentacao <pdf>` (seção "Narrar uma apresentação pronta" do `SKILL.md`).

Entregue como no passo 4 e pergunte o que ela mudaria: tom, tamanho, o que faltou. Corrija o roteiro e rode de novo só se ela pedir (os trechos de voz que não mudaram vêm do cache).

## Passo 6. Fechamento

Diga em poucas linhas:
- **Como pedir daqui em diante:** em qualquer conversa da aba Code, basta pedir um "output estruturado" (o Claude já entende) ou pedir para usar a skill de respostas estruturadas. Também vale chamar `/respostas-estruturadas` (no Codex, `$respostas-estruturadas`).
- **Onde ajuda:** o checkpoint de uma spec ("fechei a spec: me dá o checkpoint em output estruturado"), o fim de uma entrega, uma decisão, um assunto para revisar ouvindo, um deck para narrar.
- **Os dois níveis:** padrão, até 2 min, o do dia a dia; alto, até 5 min, para enxergar muito melhor, com números, gráficos e comparações na tela. Para o alto, basta dizer "modo alto".
- **O esforço** (no Claude, escolhido junto com o modelo): médio basta no padrão; alto no modo alto e para narrar um deck com muitas telas. Ele muda o cuidado do roteiro, não a voz.
- **De graça:** uns 40 pedidos de voz por dia (10 em cada um dos 4 modelos); um padrão gasta 1 ou 2, um alto de 4 a 6. A cota volta às 5h de Brasília.
- **Onde ficam os arquivos:** `Documentos\Respostas estruturadas`, uma pasta por assunto. Quem usa o Obsidian pode mandar a nota e os arquivos para o cofre com `-CopiarPara`.
- **Atualizar:** quando sair uma versão nova, é só pedir de novo, com a mesma frase; a anterior fica guardada, e a chave continua.

## Sem o Claude Code

O pacote traz um `INSTALAR.cmd` que faz o mesmo sem agente, numa janela que pergunta antes de cada passo. É o caminho de quem não tem a aba Code; não o ofereça a quem está nela. Não rode o `INSTALAR.cmd` nem o `instalar.ps1 -Completo` daqui: eles perguntam pelo teclado e recusam rodar num agente (saem com 4).
