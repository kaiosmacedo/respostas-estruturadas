# Primeiro uso da skill respostas-estruturadas

Este arquivo é para o agente (Claude Code ou Codex). A pessoa mandou uma frase só, algo como "Instala a skill respostas-estruturadas para mim" (com o link do GitHub ou o ZIP nos Downloads), ou só colou o link. Ela espera que você faça o resto. **O objetivo é atrito zero:** ela responde um "sim", cola a chave do Google numa janela e vê o vídeo de boas-vindas, tudo **nesta mesma conversa**. Se o pedido veio no meio de outro trabalho, junto com uma tarefa ("baixa essa skill e usa para..."), siga a seção **Quando a pessoa já tem uma tarefa**, mais abaixo.

## Como as mensagens aparecem

A pessoa pode estar usando o Claude pela primeira vez. As mensagens dela são o que ela vê da instalação, e por isso têm modelo pronto, abaixo de cada passo.

- **Mande o texto de dentro de cada bloco como mensagem normal**, com o negrito e as listas (o app mostra o Markdown). Não ponha o texto em citação nem em bloco de código. Troque só o que está entre `<...>`.
- **Uma ideia por bloco:** uma primeira linha em negrito dizendo o que acontece, uma lista curta, uma linha em branco entre os blocos. Nada de parágrafo longo.
- **Sem comandos, caminhos ou nomes de arquivo na conversa**, a não ser onde o modelo traz. Entre um passo e outro, no máximo uma linha, como "**Preparando tudo...** (de 30 segundos a 2 minutos)". Não narre cada comando.
- Português, frases curtas: diga o que acontece, não como.

## Como conduzir

- **Uma pergunta só, no começo** (passo 1). O "sim" dela vale para tudo o que a pergunta lista: baixar o pacote, instalar, o PowerShell 7, abrir a página e a janela da chave e gerar o vídeo de boas-vindas. Não peça de novo a cada passo. Pergunte outra vez só o que sair dessa lista. No caminho curto (quando ela já tem uma tarefa), nenhuma pergunta: o pedido dela já autoriza instalar.
- **Nunca peça para a pessoa copiar comando, abrir o PowerShell, baixar ou descompactar nada.** Tudo isso é seu.
- **Tudo acontece nesta conversa**, até o primeiro uso dela (passo 5). Não mande a pessoa abrir outra conversa: a skill só aparece na lista do `/` numa conversa nova, mas já funciona aqui, pelo `SKILL.md` da pasta instalada (a linha `SKILL:` do passo 2).
- O app pode pedir licença para cada comando, conforme a configuração dela: a mensagem do passo 1 já avisa ("permite quando o app pedir"). Não repita o aviso a cada passo; só o passo 3 lembra, porque a licença da espera da chave aparece quando ela está na página do Google. No computador dela, a instalação roda no máximo três comandos: o do passo 2 (baixa e prepara tudo), a espera da chave no passo 3 (em segundo plano) e o vídeo no passo 4; ler o guia, o resultado e abrir o vídeo não contam.
- **A chave nunca passa pelo chat.** Não leia, não mostre nem imprima a variável `GEMINI_API_KEY`. Se a pessoa colar a chave na conversa, diga, sem repetir a chave, para apagá-la no Google AI Studio (a lixeira ao lado dela) e criar outra; a nova vai pela janela.
- Termos de uso e cliques nas páginas do Google são da pessoa: você diz onde clicar, ela clica.
- Se parar no meio, retome pelo passo 2: ele é seguro de repetir e diz o que falta.

## Antes da primeira resposta: você roda no Windows dela?

A instalação precisa rodar comandos **no Windows do computador dela**. Confira antes de responder: o seu ambiente diz que o sistema é Windows (`win32`) e você tem uma ferramenta de terminal. No Chat ou no Cowork do app, no site do Claude, no celular, numa sessão do Code que roda na nuvem ou num Linux, não: aí não baixe, não copie e não explique a skill. Mande só isto e pare:

```markdown
**Para instalar, eu preciso estar na aba Code do app, no seu computador.** Daqui eu não consigo rodar nada nele.

1. Abra o **app do Claude** no computador (o programa, não o site) e clique em **Code**.
2. Abra uma conversa nova e mande esta mensagem:
   `Instala a skill respostas-estruturadas para mim: <o link ou o pedido que ela mandou>`

Lá eu instalo tudo sozinho. Você só cria uma chave grátis do Google e cola numa janela.

Ainda não tem o app? Baixe em claude.ai/download.
```

## Quando a pessoa já tem uma tarefa (o caminho curto)

O pedido pode vir no meio de outro trabalho, com uma tarefa junto: "baixa essa skill e usa para melhorar a narração do nosso vídeo", "instala isso e faz o checkpoint do que a gente fez". A instalação é o meio, e a tarefa é o fim. Então:

1. **Sem a pergunta do passo 1:** o pedido já autoriza instalar. Mande o aviso abaixo e siga para o passo 2.
2. **O passo 3 continua obrigatório** quando a chave falta, mesmo no meio de outra coisa. Sem a mensagem dele, a pessoa vê o navegador e uma janela abrirem e não sabe o que fazer. O próprio instalador imprime essa mensagem, entre `MENSAGEM PARA A PESSOA` e `FIM DA MENSAGEM`: mande-a antes de esperar a chave.
3. **Sem o vídeo de boas-vindas:** com a chave pronta, faça a tarefa dela pelo `SKILL.md` da linha `SKILL:`, aqui mesmo, com o que esta conversa já sabe. Para refazer a narração de um vídeo ou de uma apresentação que já existe, a seção "Narrar uma apresentação pronta" do `SKILL.md` usa o PDF das telas; sem o PDF, escreva um roteiro novo a partir do conteúdo. A fala vai para o Google: se partir de uma fala antiga, tire nome de cliente, valores e dado pessoal (a tela mostra os números; a fala aponta para eles).
4. **No fim**, entregue o resultado como no passo 4 (o vídeo na conversa) e acrescente, uma vez, o fechamento curto abaixo.

O aviso, no lugar do passo 1:

```markdown
**Vou instalar a skill respostas-estruturadas para <a tarefa, em poucas palavras>.** Leva de 1 a 2 minutos, e eu instalo junto o PowerShell 7, da Microsoft, se faltar (sem administrador).

**Uma parte pode ser sua:** a voz usa uma chave grátis do Google. Se ela ainda não existir neste computador, eu abro a página do Google e uma janela, e o passo a passo aparece aqui na conversa: volte para cá quando o navegador abrir. Se o app pedir licença para eu rodar a instalação, pode permitir.
```

O fechamento curto, depois de entregar a tarefa:

```markdown
**A skill ficou instalada.** Daqui em diante, em qualquer conversa da aba Code, é só pedir um **"output estruturado"** (ou **"modo alto"**, com números e gráficos). Se quiser o tutorial, peça o vídeo de boas-vindas da skill.
```

## Passo 1. Apresentar e pedir o "sim" (a primeira mensagem)

`<origem>` é "baixo o pacote do GitHub (o link que você mandou, menos de 1 MB)" ou "abro o ZIP dos seus Downloads".

```markdown
**Respostas estruturadas** transforma uma resposta do Claude em um **PDF com slides**, um **áudio** com a voz do Gemini e um **vídeo** com as páginas avançando junto da fala. É de graça: perto de 20 vídeos por dia.

**O que eu faço agora** (uns 5 minutos):
- <origem> e instalo a skill;
- instalo o PowerShell 7, da Microsoft, se faltar (sem administrador);
- abro a página do Google para você criar a chave grátis da voz;
- no fim, gero um vídeo de boas-vindas, em que a própria skill se explica.

**O que você faz:** permite quando o app pedir para eu rodar a instalação, cria a chave (um Gmail serve) e cola numa janela. Só isso.

**Posso começar?**
```

## Passo 2. Preparar (um comando)

Com o "sim", diga numa linha "**Preparando tudo...** (de 30 segundos a 2 minutos)". Baixe o pacote **sempre de novo**, numa pasta nova (uma pasta antiga em Downloads pode ser de outra versão), e rode o `instalar.ps1 -Preparar` dele pelo PowerShell que vem no Windows. Num comando só, no PowerShell, aberto na pasta desta conversa (a primeira linha guarda essa pasta, para o vídeo aparecer aqui no fim):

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
- **Se a sua ferramenta de terminal é o bash** (o Git Bash do Windows): não passe o bloco entre aspas pelo bash, que troca os `$` antes de o PowerShell ver. Grave o bloco num arquivo `.ps1` novo pela sua ferramenta de escrever arquivo, com caminho do Windows na pasta temporária dela (como `<pasta TEMP do Windows>\preparar-respostas.ps1`, a `AppData\Local\Temp` do usuário), e rode `powershell -NoProfile -ExecutionPolicy Bypass -File "<esse arquivo>"` a partir da pasta desta conversa. Gravar e rodar contam como um comando.
- `<link>` é o endereço do repositório, como `https://github.com/<usuário>/<repositório>`: sem barra no fim, sem `.git` e sem `/tree/...`.

O `-Preparar` instala a skill, instala o PowerShell 7 pela Microsoft Store se faltar, confere o computador e a chave com o Google (sem gastar cota de voz) e, se falta a chave, já abre a página do Google e a janela "Guardar a chave do Gemini". Não pergunta nada. A linha `SKILL:` diz onde ficou o `SKILL.md` (o do passo 5), e a linha `PROXIMO:` traz o comando exato do passo seguinte, com os caminhos certos: use-o. Leia a **última linha**:

- `PRONTO`: tudo certo, inclusive uma chave que já existia. Vá ao passo 4.
- `CHAVE: ...`: a página e a janela abriram. Vá ao passo 3.
- `FALTA: ...`: mande o modelo abaixo, com o que as linhas `[falta]` dizem. O mais comum é o PowerShell 7 quando a loja é bloqueada no computador da empresa. Não insista por outros caminhos.
- `FALHOU ... atalho`: já existe uma instalação ligada a outro kit nesta máquina. Não force: pergunte à pessoa.

```markdown
**Quase lá, mas falta uma coisa neste computador:** <o que falta, em palavras simples>.

**Como resolver:** <o que fazer; para o PowerShell 7 bloqueado: peça à TI para instalar o "PowerShell 7", da Microsoft>.

Depois, é só me dizer "pode continuar" aqui mesmo.
```

## Passo 3. A chave (só se a janela abriu)

Mande esta mensagem (o instalador também a imprime, entre `MENSAGEM PARA A PESSOA` e `FIM DA MENSAGEM`) e, logo depois, sem esperar resposta, rode **em segundo plano** o comando de `-Status` da linha `PROXIMO:` (`guardar-chave.ps1 -Status -Esperar 540`). Ele volta sozinho assim que ela colar (ou em 9 minutos). Sem segundo plano, rode normal, com tempo-limite de 10 minutos.

```markdown
**Falta só a chave da voz.** Abri a página do Google e uma janela chamada **Guardar a chave do Gemini** (se ela não aparecer, está na barra de tarefas).

Na página do Google:
1. Entre com uma conta Google (um Gmail serve) e, se pedir, aceite os termos.
2. Clique em **Create API key** (Criar chave de API). Se pedir um projeto, aceite o que o Google sugerir.
3. Copie a chave (a linha comprida que começa com `AIza`) pelo botão de copiar.
4. Cole na janela com **Ctrl+V** e aperte **Enter**. A chave não aparece enquanto você cola: é de propósito.

Não precisa me avisar: assim que você colar, eu sigo sozinho. Se o app pedir licença aqui na conversa, permita: é por ela que eu vejo que você colou.
```

Se a conta Google da empresa não abrir o AI Studio (algumas empresas desligam), diga numa linha que um Gmail pessoal serve: a chave é só para a voz. Se ela escrever antes de o `-Status` voltar, responda normalmente; o resultado chega sozinho. Quando ele voltar:

- `OK`: vá direto ao passo 4 (no caminho curto, à tarefa dela), sem perguntar.
- `AINDA ABERTA`: passaram os 9 minutos e a janela ainda espera. Pergunte em que passo ela está, ajude e rode o `-Status` de novo em segundo plano.
- `GUARDADA SEM CONFERIR`: a rede da empresa não deixou falar com o Google. Diga isso numa frase: ela pode testar em outra rede ou pedir à TI a liberação de `generativelanguage.googleapis.com`.
- `NAO GUARDADA`: diga o motivo numa frase e rode o passo 2 de novo, que reabre a janela.

## Passo 4. O vídeo de boas-vindas (sem perguntar de novo)

No caminho curto, pule este passo: vá à tarefa dela. A entrega do resultado, abaixo, vale também para a tarefa.

Diga numa linha "**Chave guardada.** Gerando o vídeo de boas-vindas (uns 2 minutos)..." (com uma chave que já existia, troque "Chave guardada" por "Tudo pronto") e rode, em segundo plano, o comando do vídeo da linha `PROXIMO:`. Ele sai completo, com os caminhos e a pasta desta conversa: não troque nada. O vídeo é o primeiro resultado e também o tutorial: a própria skill explica, com a voz do Gemini, o que faz, como pedir e os dois níveis, e o sexto slide sai no visual do modo alto.

Leia só o `resultado.txt` da pasta de saída (a do `-Saida` no comando do vídeo).
- `RESULT: OK`: a linha `Para a conversa:` traz o vídeo, o PDF e o áudio já copiados para a pasta desta conversa, separados por ` | `. Mostre o vídeo e o PDF aqui (o áudio é a mesma fala do vídeo):
  - **com uma ferramenta de mandar arquivo à conversa** (no app do Claude, a `SendUserFile`, com `display: render`): mande os dois, que o vídeo toca na conversa;
  - **sem ela:** abra o vídeo e o PDF na tela dela (no PowerShell, `Start-Process "<arquivo>"`; pelo bash, `powershell -NoProfile -Command "Start-Process '<arquivo>'"`), e troque a primeira linha da mensagem por "**Pronto, a skill está instalada!** Abri na sua tela o vídeo de boas-vindas e o PDF com os slides: a própria skill explica o que faz e como pedir."

  Junto, a mensagem abaixo, com o caminho da pasta que o resultado traz. (Nota para você: em computador da empresa, Documentos costuma estar dentro do OneDrive; use o caminho do resultado, não `Documentos\...`.)
- `RESULT: OK` com `Video: nao gerado`: o PDF e o áudio valem; mande os dois, com o motivo numa linha, e siga com a mensagem.
- `REFAZER`: a voz pulou a fala de um slide, e o vídeo não foi montado. Rode o mesmo comando mais uma vez, em segundo plano, sem avisar: o pedido que falhou já saiu do cache, e só ele volta ao Gemini. Se vier `REFAZER` de novo, siga como no `PARCIAL`, com o `ALERTA:` como motivo.
- `PARCIAL` ou `FALHOU`: diga o motivo numa frase. Se for a voz (cota, chave, rede), **não troque o Gemini por outra voz**: diga que a cota volta às 5h da manhã (horário de Brasília) e mostre o PDF, se saiu.

```markdown
**Pronto, a skill está instalada!** Este é o vídeo de boas-vindas: a própria skill explica o que faz e como pedir.

Os arquivos ficam em `<a pasta Boas-vindas, com o caminho completo>`.

**Quer fazer o seu primeiro agora, aqui mesmo?** Me conte um assunto em poucas frases, por exemplo:
- o checkpoint de um projeto: o que foi feito, o que falta e o que decidir;
- o resumo do que você fez esta semana;
- uma apresentação pronta: exporte em PDF e me diga onde ela está, que eu narro por cima.
```

## Passo 5. O primeiro dela (nesta conversa)

Leia o `SKILL.md` da linha `SKILL:` e siga, **aqui mesmo**. Se ela não quiser agora, vá ao passo 6.

- **Checkpoint ou resumo:** use o que ela contou (ou o que já está nesta conversa), escreva o roteiro no nível padrão pelo `SKILL.md` (seção 1) e rode como no passo 4, numa pasta com o nome do assunto. Se o assunto tiver números ou uma comparação, ponha um slide no visual do alto (`"nivel": "alto"` no segmento), como no vídeo de boas-vindas.
- **Narrar um deck:** se você ainda não tem o caminho do PDF no disco, mande o modelo abaixo. Com o caminho, leia cada página, escreva uma fala por página e rode com `-Apresentacao <pdf>` (seção "Narrar uma apresentação pronta" do `SKILL.md`).

```markdown
**Vamos narrar a sua apresentação.** Eu preciso dela em PDF:
- no PowerPoint: **Arquivo > Exportar > PDF**;
- no Google Apresentações ou no Canva: **Baixar > PDF**.

Depois, no Explorador de Arquivos, clique com o botão direito no PDF (no Windows 10, segurando **Shift**), escolha **Copiar como caminho** e cole aqui.
```

Entregue como no passo 4, com uma linha em negrito ("**Saiu o seu primeiro.**") e a pergunta: o que ela mudaria (tom, tamanho, o que faltou)? Corrija o roteiro e rode de novo só se ela pedir (os trechos de voz que não mudaram vêm do cache).

## Passo 6. Fechamento (uma mensagem)

Depois do primeiro dela, quando ela estiver satisfeita, ou logo que ela disser que não quer agora.

```markdown
<uma frase curta respondendo ao que ela disse, como "Tudo bem!" ou "Que bom que gostou!">

**Daqui em diante**, em qualquer conversa da aba Code:
- peça um **"output estruturado"** de qualquer assunto: o resumo de um projeto, o fim de uma entrega, uma decisão;
- diga **"me responde por áudio"** quando preferir ouvir a resposta, sem slide;
- diga **"modo alto"** quando quiser ver melhor ou mostrar a alguém, com números e gráficos (até 5 minutos);
- para narrar uma apresentação pronta, mande o PDF e peça a narração.

**De graça:** perto de 20 vídeos por dia; a cota volta às 5h (horário de Brasília). Os arquivos ficam em `<a pasta Respostas estruturadas, com o caminho completo>`, uma pasta por assunto.

Para atualizar, é só me mandar o pedido de instalação de novo, com o link ou o ZIP novo: a chave continua.
```

Só se ela perguntar, explique o resto: os níveis (padrão, até 2 min, o do dia a dia; alto, até 5 min; estudo, uma trilha de módulos de até 6 min para aprender um assunto novo, com "me ensina isso"; resposta falada, só o áudio, de até 1min30) e o modo continuação (uma decisão por tela, quando o trabalho parou esperando a pessoa decidir); o esforço do Claude (médio basta no padrão; alto no modo alto e para narrar um deck com muitas telas; ele muda o cuidado do roteiro, não a voz); a cota em detalhe (uns 40 pedidos de voz por dia, 10 em cada um dos 4 modelos; um padrão gasta 1 ou 2, um alto de 2 a 4); `/respostas-estruturadas` (no Codex, `$respostas-estruturadas`); e, para quem usa o Obsidian, o `-CopiarPara`.

## Sem o Claude Code

O pacote traz um `INSTALAR.cmd` que faz o mesmo sem agente, numa janela que pergunta antes de cada passo. É o caminho de quem não tem a aba Code; não o ofereça a quem está nela. Não rode o `INSTALAR.cmd` nem o `instalar.ps1 -Completo` daqui: eles perguntam pelo teclado e recusam rodar num agente (saem com 4).
