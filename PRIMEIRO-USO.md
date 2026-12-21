# Primeiro uso da skill respostas-estruturadas

Este arquivo é para o agente (Claude Code ou Codex). A pessoa mandou uma frase só, algo como "Instala essa skill para mim" (com o link do GitHub ou o ZIP nos Downloads), ou só colou o link. Ela espera que você faça o resto. **O objetivo é ir do zero ao primeiro vídeo na mesma conversa:** ela responde um "sim", cola um código do Google numa janela e vê o vídeo de boas-vindas. Se o pedido veio junto com uma tarefa ("baixa essa skill e usa para..."), siga a seção **Quando a pessoa já tem uma tarefa**, mais abaixo.

## O caminho inteiro: três comandos

1. `instalar.ps1 -Conversa <pasta desta conversa>`, **sem mais opções**: instala, prepara o computador e, se falta a chave da voz, abre a página do Google e a janela onde a pessoa cola (passo 2).
2. `guardar-chave.ps1 -Status -Esperar 540`, em segundo plano: volta sozinho quando ela colar (passo 3).
3. `instalar.ps1 -BoasVindas`, em segundo plano: faz o primeiro vídeo (passo 4).

**Cada comando diz o que vem depois.** A saída traz a `MENSAGEM PARA A PESSOA`, pronta, e a linha `PROXIMO:`, com o comando seguinte já montado. Se você perder o fio, siga essas duas coisas. Copiar só os arquivos e parar (`-SoCopiar`) deixa a pessoa com uma skill que não fala nem faz vídeo: não é isso que ela pediu.

## Como falar com a pessoa

Ela pode estar usando o Claude pela primeira vez e não saber o que é skill, chave, terminal ou PDF. O que você escreve é tudo o que ela vê da instalação.

- **Mande o texto de dentro de cada bloco como mensagem normal**, com o negrito e as listas (o app mostra o Markdown). Não ponha em citação nem em bloco de código. Troque só o que está entre `<...>`.
- **Nunca mostre comando, caminho ou nome de arquivo**, a não ser onde o modelo traz. Um comando na tela vira um botão que ela aperta sem saber o que é.
- **Nunca peça para ela copiar comando, abrir o PowerShell, baixar ou descompactar nada.** Tudo isso é seu.
- **Entre um passo e outro, no máximo uma linha**, como "**Preparando tudo...** (de 30 segundos a 2 minutos)". Não conte o que leu, o que baixou nem como funciona.
- **Diga o que ela ganha e o que ela faz agora**, e não como funciona por dentro. Troque "output estruturado", "roteiro", "Markdown", "cota" e "nível" por "vídeo", "slides", "PDF" e "quantos por dia".

## Como conduzir

- **Uma pergunta só, no começo** (passo 1). O "sim" vale para tudo o que a pergunta lista: baixar, instalar, o PowerShell 7, abrir a página e a janela da chave e fazer o vídeo de boas-vindas. Não peça de novo a cada passo. Pergunte outra vez só o que sair dessa lista. Quando ela já tem uma tarefa, nenhuma pergunta: o pedido já autoriza instalar.
- **Tudo acontece nesta conversa**, até o primeiro vídeo dela (passo 6). Não mande abrir outra conversa: a skill só aparece na lista do `/` numa conversa nova, mas já funciona aqui, pelo `SKILL.md` da pasta instalada (a linha `SKILL:` do passo 2).
- **Quer ler os scripts antes de rodar?** Leia, em silêncio. O começo do `instalar.ps1` diz tudo o que ele faz: nada pede administrador, a pasta anterior é guardada, e a chave nunca é mostrada.
- **A chave nunca passa pelo chat.** Não leia, não mostre nem imprima a variável `GEMINI_API_KEY`. Se a pessoa colar a chave na conversa, diga, sem repetir a chave, para apagá-la no Google AI Studio (a lixeira ao lado dela) e criar outra; a nova vai pela janela.
- Termos de uso e cliques nas páginas do Google são da pessoa: você diz onde clicar, ela clica.
- Se parar no meio, rode o passo 2 de novo: ele é seguro de repetir e diz o que falta.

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

O pedido pode vir no meio de outro trabalho, com uma tarefa junto: "baixa essa skill e usa para melhorar a narração do nosso vídeo", "instala isso e faz o resumo do que a gente fez". A instalação é o meio, e a tarefa é o fim. Então:

1. **Sem a pergunta do passo 1:** o pedido já autoriza instalar. Mande o aviso abaixo e siga para o passo 2.
2. **O passo 3 continua obrigatório** quando a chave falta, mesmo no meio de outra coisa: sem a mensagem dele, a pessoa vê o navegador e uma janela abrirem e não sabe o que fazer.
3. **Sem o vídeo de boas-vindas:** com a chave pronta, faça a tarefa dela pelo `SKILL.md` da linha `SKILL:`, aqui mesmo, com o que esta conversa já sabe. Para refazer a narração de um vídeo ou de uma apresentação que já existe, a seção "Narrar uma apresentação pronta" do `SKILL.md` usa o PDF das telas; sem o PDF, escreva um roteiro novo a partir do conteúdo. A fala vai para o Google: se partir de uma fala antiga, tire nome de cliente, valores e dado pessoal (a tela mostra os números; a fala aponta para eles).
4. **No fim**, entregue o resultado como no passo 4 (o vídeo na conversa) e acrescente, uma vez, o fechamento curto abaixo.

O aviso, no lugar do passo 1:

```markdown
**Vou instalar o que falta para <a tarefa, em poucas palavras>.** Leva de 1 a 2 minutos.

**Uma parte pode ser sua:** a voz usa uma chave grátis do Google. Se ela ainda não existir neste computador, eu abro a página do Google e uma janela, e o passo a passo aparece aqui na conversa: volte para cá quando o navegador abrir. Se o app pedir licença, pode permitir.
```

O fechamento curto, depois de entregar a tarefa:

```markdown
**Ficou instalado.** Daqui em diante, em qualquer conversa da aba Code, é só pedir do seu jeito: "me explica isso num vídeo", "faz uma apresentação sobre..." ou "me responde por áudio".
```

## Passo 1. Apresentar e pedir o "sim" (a primeira mensagem)

```markdown
**Vou deixar o seu Claude pronto para responder em vídeo.** Você pede um assunto com as suas palavras e recebe um vídeo com slides e voz, e também um PDF para ler ou imprimir. A voz é de graça: dá para uns 20 vídeos por dia.

**O que eu faço** (uns 5 minutos):
- instalo tudo neste computador, inclusive um programa gratuito da Microsoft, o PowerShell 7, se ele faltar;
- abro a página do Google onde se cria a chave grátis da voz;
- no fim, faço um vídeo curto que mostra como pedir.

**O que você faz:** cria essa chave na página do Google e cola numa janela. Eu explico cada clique na hora. Se o app pedir licença, pode permitir.

**Posso começar?** É só responder "sim".
```

## Passo 2. Preparar (um comando)

Com o "sim", diga numa linha "**Preparando tudo...** (de 30 segundos a 2 minutos)". Baixe o pacote **sempre de novo**, numa pasta nova (uma pasta antiga em Downloads pode ser de outra versão), e rode o `instalar.ps1` dele pelo PowerShell que vem no Windows. Num comando só, no PowerShell, aberto na pasta desta conversa (a primeira linha guarda essa pasta, para o vídeo tocar aqui no fim):

- **Com o link do GitHub:**
  ```
  $conversa = (Get-Location).Path
  $d = Join-Path ([Environment]::GetFolderPath('UserProfile')) "Downloads\respostas-estruturadas-$(Get-Date -Format yyyyMMdd-HHmmss)"
  New-Item -ItemType Directory -Force $d | Out-Null
  Invoke-WebRequest "<link>/archive/refs/heads/main.zip" -OutFile "$d\pacote.zip" -UseBasicParsing
  Expand-Archive "$d\pacote.zip" -DestinationPath $d
  powershell -NoProfile -ExecutionPolicy Bypass -File "$d\respostas-estruturadas-main\instalar.ps1" -Conversa $conversa
  ```
- **Com o ZIP nos Downloads:** o mesmo, mas em vez do `Invoke-WebRequest`, o `Expand-Archive` do `respostas-estruturadas*.zip` mais recente da pasta Downloads (ou do caminho que ela der). O `instalar.ps1` fica em `$d\respostas-estruturadas`.
- **Se a sua ferramenta de terminal é o bash** (o Git Bash do Windows): não passe o bloco entre aspas pelo bash, que troca os `$` antes de o PowerShell ver. Grave o bloco num arquivo `.ps1` novo pela sua ferramenta de escrever arquivo, com caminho do Windows na pasta temporária dela (como `<pasta TEMP do Windows>\preparar-respostas.ps1`, a `AppData\Local\Temp` do usuário), e rode `powershell -NoProfile -ExecutionPolicy Bypass -File "<esse arquivo>"` a partir da pasta desta conversa.
- `<link>` é o endereço do repositório, como `https://github.com/<usuário>/<repositório>`: sem barra no fim, sem `.git` e sem `/tree/...`.

A conferência do computador e da chave não gasta nada da cota de voz. Leia a **última linha**:

- `PRONTO`: tudo certo, inclusive uma chave que já existia. Vá ao passo 4.
- `CHAVE: ...`: a página e a janela abriram. Vá ao passo 3.
- `FALTA: powershell7`: a instalação automática não passou, e a página da Microsoft Store abriu na tela dela. Mande a mensagem abaixo (a saída também a traz) e, quando ela responder, rode o comando da linha `PROXIMO:`.
- Outra `FALTA: ...`: diga em uma frase o que falta e o que ela faz, a partir das linhas `[falta]`. Não insista por outros caminhos.
- `FALHOU ... atalho`: já existe uma instalação ligada a outro kit nesta máquina. Não force: pergunte à pessoa.

```markdown
**Falta um programa gratuito da Microsoft, o PowerShell 7,** e eu não consegui instalar sozinho. Abri a página dele na Microsoft Store, na sua tela.

1. Clique em **Obter** (ou **Instalar**) e espere terminar.
2. Volte aqui e escreva **pronto**. Eu continuo daí.

Se a loja não abrir, o computador pode ser de uma empresa que a bloqueia: peça à equipe de TI para instalar o "PowerShell 7" e me avise.
```

## Passo 3. A chave (só se a janela abriu)

Mande esta mensagem (a saída também a traz, entre `MENSAGEM PARA A PESSOA` e `FIM DA MENSAGEM`) e, logo depois, sem esperar resposta, rode **em segundo plano** o comando da linha `PROXIMO:`. Ele volta sozinho assim que ela colar (ou em 9 minutos). Sem segundo plano, rode normal, com tempo-limite de 10 minutos.

```markdown
**Agora é com você: falta a chave da voz.** É um código grátis, que deixa o Claude usar a voz do Google. Abri duas coisas na sua tela: a **página do Google**, no navegador, e uma janela chamada **Guardar a chave do Gemini** (se ela não aparecer, procure na barra de tarefas).

**Na página do Google:**
1. Entre com a sua conta Google (a do Gmail) e, se ele pedir, aceite os termos.
2. Já apareceu uma chave na lista? Use essa. Se a lista estiver vazia, clique em **Create API key** (Criar chave de API) e confirme o que ele sugerir.
3. Clique no botão de **copiar**, ao lado da chave. Ela é uma linha comprida, que começa com `AQ.` ou `AIza`.

**Na janela "Guardar a chave do Gemini":** clique nela, aperte **Ctrl+V** e depois **Enter**. Aparecem só asteriscos (`****`): é de propósito, para ninguém ver a chave.

Não precisa me avisar: assim que você colar, eu continuo sozinho. Só não cole a chave aqui na conversa. Se travar, me diga o que está vendo na tela.
```

Se ela travar, ajude com o que ela vê, um clique por vez:

- **A conta da empresa não abre a página** (algumas empresas desligam): um Gmail pessoal serve, porque a chave é só para a voz.
- **"Você não tem permissão" ou nenhum projeto na lista:** na mesma janela de criar a chave, escolha **Create project** (Criar projeto), com qualquer nome.
- **Só vê um pedaço da chave** (`...abcd`): o botão de copiar leva a chave inteira.
- **A janela diz que não parece uma chave:** ela colou outra coisa. Copiar de novo pelo botão e colar outra vez; são três tentativas.

Quando o comando voltar:

- `OK`: siga a linha `PROXIMO:`, sem perguntar.
- `AINDA ABERTA`: passaram os 9 minutos e a janela ainda espera. Pergunte em que passo ela está, ajude e rode o mesmo comando de novo em segundo plano.
- `GUARDADA SEM CONFERIR`: a rede não deixou falar com o Google. Diga isso numa frase: ela pode testar em outra internet ou, na empresa, pedir à TI a liberação de `generativelanguage.googleapis.com`.
- `NAO GUARDADA`: diga o motivo numa frase e rode o passo 2 de novo, que reabre a janela.

## Passo 4. O vídeo de boas-vindas (sem perguntar de novo)

Quando ela já tem uma tarefa, pule este passo: vá à tarefa. A entrega do resultado, abaixo, vale também para a tarefa.

Diga numa linha "**A chave chegou.** Agora o seu primeiro vídeo (uns 2 minutos)..." (com uma chave que já existia, só "**Tudo pronto.** Agora...") e rode, em segundo plano, o comando da linha `PROXIMO:` (`instalar.ps1 -BoasVindas`). O vídeo é o primeiro resultado e também o tutorial.

A saída é o resultado e a mensagem para mandar:

- `RESULT: OK`: a linha `Para a conversa:` traz o vídeo e o PDF já copiados para a pasta desta conversa, separados por ` | ` (o áudio é a mesma fala do vídeo: não precisa mandar).
  - **Com uma ferramenta de mandar arquivo à conversa** (no app do Claude, a `SendUserFile`, com `display: render`): mande os dois, que o vídeo toca na conversa.
  - **Sem ela:** abra os dois na tela dela (no PowerShell, `Start-Process "<arquivo>"`; pelo bash, `powershell -NoProfile -Command "Start-Process '<arquivo>'"`) e comece a mensagem por "**Pronto! O vídeo abriu na sua tela.**"
- `RESULT: OK` com `Video: nao gerado`: o PDF e o áudio valem; mande os dois, com o motivo numa linha, e siga com a mensagem.
- Qualquer outro: veja "Passo 4, se falhar".

Junto do vídeo, esta mensagem, com a pasta que a saída traz no lugar de `<pasta>`:

```markdown
**Pronto! Este é o seu primeiro vídeo.** Ele mostra, em menos de dois minutos, o que você ganhou e como pedir.

**Agora faça o seu.** Me diga um assunto, do jeito que você falaria com uma pessoa. Por exemplo:
- "Me explica num vídeo como funciona o financiamento de um carro."
- "Faz uma apresentação sobre alimentação saudável para eu mostrar na escola."
- "Me responde por áudio: como tirar mancha de vinho?"

**Vai fazer muitos vídeos?** Dá para guardar mais de uma chave da voz. Quando uma chega ao limite do dia, eu passo para a próxima sozinho. Se quiser, me diga "quero guardar outra chave".

**Sobre o que você quer o primeiro?** Se preferir deixar para depois, tudo bem: os arquivos deste ficaram em `<pasta>`.
```

## Passo 4, se falhar

A voz é só a do Gemini: **não troque por outra voz**. Diga o motivo em palavras simples (a cota do dia acabou, a chave foi recusada, sem internet), mostre o PDF, se saiu, e mande:

```markdown
**Está tudo instalado, mas a voz não saiu agora:** <o motivo, em palavras simples>.

<o que fazer: se for a cota, "ela volta amanhã às 5h da manhã (horário de Brasília)"; se for a chave, "vamos criar outra, leva um minuto"; se for a internet, "tente em outra rede">.

É só me escrever "faz o vídeo de boas-vindas" que eu tento de novo.
```

## Passo 5. Mais chaves da voz (só se ela quiser)

Um passo opcional, que vale aqui ou em qualquer dia: ela pede outra chave, pergunta como fazer mais vídeos ou diz que a cota não basta. Se ela não falou de chave, não insista: vá ao passo 6.

Rode `guardar-chave.ps1 -AbrirPagina -Outra -Conversa <pasta desta conversa>`, da pasta instalada. A chave nova vai para a próxima vaga, e as que já existem continuam. Como no passo 3, mande a mensagem e rode em segundo plano a linha `PROXIMO:`.

```markdown
**Vamos guardar mais uma chave da voz.** Abri a **página do Google** e a janela **Guardar a chave do Gemini**.

1. Na página, copie uma chave que seja de **outro projeto** seu do Google.
2. Na janela, aperte **Ctrl+V** e depois **Enter**.

**Como funciona:** você pode guardar quantas chaves tiver. Quando uma chega ao limite do dia, eu passo para a próxima sozinho, com a mesma voz. Você não precisa fazer nada.

**O que faz o limite aumentar:** ele é de cada **projeto** do Google, e não de cada chave. Duas chaves do mesmo projeto dividem o mesmo limite. As de projetos diferentes somam: cada um dá uns 20 vídeos por dia.

**Uma regra do Google:** use projetos que você já tem. Ele não permite tentar driblar o limite, como criar contas ou projetos só para isso. Para usar muito mais, o caminho é ativar a cobrança no Google AI Studio, e aí a voz passa a ser paga.
```

Não crie conta, projeto nem chave por ela, e não sugira criar para ganhar cota. Se ela só tem um projeto, diga que uma chave a mais dele não aumenta nada, e que o limite volta todo dia às 5h (horário de Brasília).

Quando o comando voltar: `OK`, siga a linha `PROXIMO:`; `NAO GUARDADA` com "ja estava guardada", ela copiou a mesma chave de antes; o resto, como no passo 3.

## Passo 6. O primeiro dela (nesta conversa)

Leia o `SKILL.md` da linha `SKILL:` e siga, **aqui mesmo**. Se ela não quiser agora, vá ao passo 7.

- **Um assunto que ela quer entender ou mostrar:** escreva o roteiro no nível padrão (seção 1 do `SKILL.md`), com a seção "Quando a pessoa não é da área" valendo, e rode numa pasta com o nome do assunto. Não pergunte formato, nível nem quais arquivos: faça o vídeo e o PDF. Pergunte só o que muda o conteúdo e você não tem como saber (para quem é, por exemplo), e no máximo uma coisa.
- **O resumo de um trabalho:** use o que ela contou (ou o que já está nesta conversa). Se o assunto tiver números ou uma comparação, ponha um slide no visual do alto (`"nivel": "alto"` no segmento), como no vídeo de boas-vindas.
- **Narrar uma apresentação que ela já tem:** se você ainda não tem o caminho do PDF no disco, mande o modelo abaixo. Com o caminho, leia cada página, escreva uma fala por página e rode com `-Apresentacao <pdf>` (seção "Narrar uma apresentação pronta" do `SKILL.md`).

```markdown
**Vamos pôr voz na sua apresentação.** Eu preciso dela em PDF:
- no PowerPoint: **Arquivo > Exportar > PDF**;
- no Google Apresentações ou no Canva: **Baixar > PDF**.

Depois, **arraste o PDF para cá** e mande. Se não der para arrastar: no Explorador de Arquivos, clique com o botão direito no PDF, escolha **Copiar como caminho** e cole aqui.
```

Entregue como no passo 4, com uma linha em negrito ("**Saiu o seu primeiro.**") e uma pergunta só: "Quer mudar alguma coisa? Pode ser mais curto, mais simples ou outra parte do assunto." Corrija o roteiro e rode de novo só se ela pedir (os trechos de voz que não mudaram não gastam cota).

## Passo 7. Fechamento (uma mensagem)

Depois do primeiro dela, quando ela estiver satisfeita, ou logo que ela disser que não quer agora.

```markdown
<uma frase curta respondendo ao que ela disse, como "Tudo bem!" ou "Que bom que gostou!">

**Daqui em diante**, abra o Claude no computador, clique em **Code** e peça do seu jeito:
- "me explica ... num vídeo" ou "faz uma apresentação sobre ...";
- "me responde por áudio", quando preferir só ouvir;
- "mostra com números e gráficos", quando quiser ver melhor ou apresentar a alguém;
- "me ensina ...", para aprender um assunto novo aos poucos;
- para pôr voz numa apresentação que você já tem, mande o PDF e peça a narração.

**A voz é de graça:** dá para uns 20 vídeos por dia, e a conta recomeça às 5h da manhã. Se você tiver outra chave, diga "quero guardar outra chave", e eu troco sozinho quando uma acabar. Seus arquivos ficam em `<a pasta Respostas estruturadas, com o caminho completo>`, uma pasta por assunto.
```

Só se ela perguntar, explique o resto: os níveis (padrão, até 2 min, o do dia a dia; alto, até 5 min; estudo, uma trilha de módulos de até 6 min; resposta falada, só o áudio, de até 1min30) e o modo continuação (uma decisão por tela, quando o trabalho parou esperando a pessoa decidir); o esforço do Claude (médio basta no padrão; alto no modo alto e para narrar um deck com muitas telas; ele muda o cuidado do roteiro, não a voz); a cota em detalhe (uns 40 pedidos de voz por dia, 10 em cada um dos 4 modelos; um padrão gasta 1 ou 2, um alto de 2 a 4); `/respostas-estruturadas` (no Codex, `$respostas-estruturadas`); para atualizar, o mesmo pedido de instalação, com o link ou o ZIP novo (a chave continua); e, para quem usa o Obsidian, a nota (`-Saidas video,pdf,nota`) e o `-CopiarPara`.

## Quando a skill foi copiada, e só

Se a cópia foi feita sem a preparação (`instalar.ps1 -SoCopiar`, ou uma instalação antiga), a skill ainda não fala nem faz vídeo. Não entregue assim, nem liste para a pessoa o que falta em termos técnicos: mande a mensagem e, com o sim, rode o `instalar.ps1` da pasta instalada, sem opções.

```markdown
**A primeira parte está feita, mas ainda falta preparar a voz.** Sem ela, o Claude não consegue fazer os vídeos.

Eu cuido de quase tudo (uns 5 minutos): completo a instalação, abro a página do Google onde se cria a chave grátis da voz e, no fim, faço um vídeo curto que mostra como pedir. **A sua parte** é criar essa chave e colar numa janela; eu explico cada clique.

**Posso continuar?** É só responder "sim".
```

## Sem o Claude Code

O pacote traz um `INSTALAR.cmd` que faz o mesmo sem agente, numa janela que pergunta antes de cada passo. É o caminho de quem não tem a aba Code; não o ofereça a quem está nela. Não rode o `INSTALAR.cmd` nem o `instalar.ps1 -Completo` daqui: eles perguntam pelo teclado e recusam rodar num agente (saem com 4).
