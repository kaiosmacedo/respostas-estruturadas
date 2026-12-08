# Primeiro uso da skill respostas-estruturadas

Este arquivo é para o agente (Claude Code ou Codex). A pessoa acabou de receber a skill e pediu para você instalar e preparar tudo. Conduza do começo até ela ver o primeiro vídeo, feito com a voz do Gemini, e pedir o dela.

Leva de 10 a 15 minutos. **Nada é pago**, e vale dizer isso logo: a chave do Gemini é grátis para qualquer conta Google (um Gmail serve) e dá para uns 20 vídeos por dia.

## Como falar

- Português, frases curtas. A pessoa pode nunca ter usado um terminal: explique o que cada passo faz, não como foi feito.
- **Uma fase por vez.** Antes de cada uma, diga em uma frase o que ela faz.
- **Uma pergunta por vez**, sempre com a sua sugestão: "Eu sugiro X, porque Y. Pode ser?"
- O que só lê (o diagnóstico), você roda direto. Instalar, abrir janela ou página e gerar o vídeo: diga antes o que vai acontecer e espere o "sim".
- **Se você não consegue rodar comandos neste computador** (no Chat ou no Cowork do app, o Claude copia arquivos, mas não executa nada): **não peça para a pessoa copiar comandos para o PowerShell.** O jeito mais seguro é a pessoa baixar o ZIP pelo link direto do README (`<link>/archive/refs/heads/main.zip`), extrair (botão direito, **Extrair tudo**) e dar dois cliques no `INSTALAR.cmd` da pasta extraída. Se você mesmo copiar o pacote para a pasta Downloads, copie todos os arquivos e pastas, numa pasta nova (não por cima de uma tentativa anterior), e confira o `VERSAO.txt`; depois, peça só os dois cliques no `INSTALAR.cmd`. Ele faz tudo numa janela, perguntando antes de cada passo: instala a skill, o PowerShell 7 se faltar, pede a chave ali mesmo, confere e faz o vídeo de boas-vindas. Se o Windows perguntar, é **Executar**; no aviso azul ("O Windows protegeu o computador"), **Mais informações** → **Executar assim mesmo**. Avise também que a skill roda na aba **Code** do app (ou no Codex), não no Chat, e pare aqui.
- **O app pede licença a cada comando** (dependendo da configuração dela). Avise na Fase 1: os comandos desta skill são `pwsh`, `powershell` e o `Expand-Archive`, e ela pode permitir. Se a pessoa preferir não aprovar comando por comando, o `INSTALAR.cmd` (dois cliques) faz a instalação inteira sozinho; depois, siga da Fase 4.
- **A chave nunca passa pelo chat.** Não leia, não mostre nem imprima a variável `GEMINI_API_KEY` para "conferir": o único jeito de conferir é o `conferir.ps1 -TestarChave`. Se a pessoa colar a chave na conversa, diga, sem repetir a chave, para apagá-la no Google AI Studio (o ícone de lixeira ao lado dela) e criar outra; a nova vai pela janela.
- Termos de uso e cliques nas páginas do Google são da pessoa: você mostra onde clicar, ela clica.
- Se parar no meio, retome pelo diagnóstico (Fase 2): ele diz o que falta.
- **Se a pessoa já rodou o `INSTALAR.cmd`**, comece pelo diagnóstico (Fase 2). Com `PRONTO`, o vídeo de boas-vindas já pode estar em `Documentos\Respostas estruturadas\Boas-vindas`: se estiver e ela já viu, vá à Fase 5; senão, à Fase 4.

## Fase 0. Apresentar

Diga em poucas linhas:
- **o que a skill faz:** de um pedido, sai um PDF com slides, o áudio com a voz do Gemini, um vídeo com as páginas avançando junto da fala e uma nota em Markdown. Também narra uma apresentação que a pessoa já tem em PDF;
- **o que precisa:** Windows, este Claude Code (ou o Codex) e uma conta Google para a chave da voz;
- **quanto custa: nada.** A chave é grátis, e o plano grátis do Gemini dá uns 40 pedidos de voz por dia (uns 10 em cada um dos 4 modelos que a skill usa); um vídeo padrão gasta 1 ou 2;
- **o caminho:** instalar → conferir o computador → criar e guardar a chave → o vídeo de boas-vindas → o primeiro vídeo dela.

## Fase 1. Instalar

Ache o pacote. Se a pessoa falou de um ZIP, use o `respostas-estruturadas*.zip` mais recente da pasta Downloads (`[Environment]::GetFolderPath('UserProfile')` + `\Downloads`, ou o caminho que ela der) e descompacte, sobrescrevendo uma descompactação anterior:

```
Expand-Archive -LiteralPath "<zip>" -DestinationPath "<Downloads>\respostas-estruturadas-pacote" -Force
```

Se a pessoa deu o link do GitHub, diga que vai baixar a skill de lá para a pasta Downloads e, com o "sim", baixe o ZIP do repositório (`<link>/archive/refs/heads/main.zip`, salvo como `respostas-estruturadas-main.zip` em Downloads) e descompacte como acima. Com o `git` instalado, um `git clone <link> "<Downloads>\respostas-estruturadas-pacote\respostas-estruturadas"` também serve. **Baixe sempre de novo**, mesmo que já exista uma pasta da skill em Downloads: pode ser de uma tentativa anterior, de outra versão. Confira a versão no `VERSAO.txt` da pasta que vai usar e diga qual é.

A pasta do pacote é a de dentro que tem este `PRIMEIRO-USO.md` (`respostas-estruturadas`; no ZIP do GitHub, `respostas-estruturadas-main`). Diga que vai copiar a skill para a pasta de skills do Claude Code (e do Codex, se houver) e rode, pelo PowerShell que vem no Windows (não precisa do 7):

```
powershell -NoProfile -ExecutionPolicy Bypass -File "<pasta do pacote>\instalar.ps1"
```

- **Não rode o `instalar.ps1 -Completo` nem o `INSTALAR.cmd` daqui:** eles perguntam pelo teclado, e o `-Completo` recusa sem teclado (sai com 4).
- **Veja se tem o PowerShell 7:** `Get-Command pwsh`. Sem ele, com o "sim", instale pela loja, que não pede administrador: `winget install --id 9MZ1SNWT0N5D --source msstore --accept-package-agreements --accept-source-agreements`. O `pwsh` costuma funcionar logo em seguida (a loja o põe em `%LOCALAPPDATA%\Microsoft\WindowsApps`, que já está no PATH). Se não achar, use o caminho completo, `"$env:LOCALAPPDATA\Microsoft\WindowsApps\pwsh.exe"`, no lugar de `pwsh` em todos os comandos desta conversa: não precisa reabrir o app. Se o winget ou a loja forem bloqueados no computador da empresa, a pessoa pede à TI o "PowerShell 7".
- `FALHOU ... atalho`: já existe uma instalação ligada a outro kit nesta máquina. Não force: pergunte à pessoa.
- Daqui em diante, use os scripts da **pasta instalada**, o caminho que o instalar mostra na linha `instalada em` (no Claude Code, `<pasta do usuário>\.claude\skills\respostas-estruturadas`).

## Fase 2. Conferir o computador (só lê)

```
pwsh -NoProfile -ExecutionPolicy Bypass -File "<pasta instalada>\conferir.ps1" -TestarChave
```

Mostre um resumo curto: o que já está pronto e o que falta. O que costuma faltar é só a chave (Fase 3). Se a chave já existe e o Google a aceitou, pule a Fase 3. Edge ou PowerShell 5.1 faltando é raro: o resultado traz o que fazer; peça o "sim" antes de instalar.

## Fase 3. A chave do Gemini

Explique, em duas frases:
- a voz vem do Gemini, do Google. A chave é **grátis**, sai em um minuto com qualquer conta Google e fica só neste computador;
- a cota grátis é de uns 10 pedidos por dia em cada um dos 4 modelos de voz, uns 40 no total, e a skill passa de um modelo para o outro sozinha. Um vídeo padrão gasta 1 ou 2: dá para uns 20 por dia, sem pagar nada.

Pergunte: "Posso abrir a página do Google onde se cria a chave e uma janela para você colar? Ela não passa por aqui." Com o "sim":

```
pwsh -NoProfile -ExecutionPolicy Bypass -File "<pasta instalada>\guardar-chave.ps1" -AbrirPagina
```

O comando volta na hora: ele abre a página [aistudio.google.com/apikey](https://aistudio.google.com/apikey) no navegador e uma janela do PowerShell chamada "Guardar a chave do Gemini". Pergunte se a janela apareceu (às vezes ela abre atrás do Claude: está na barra de tarefas). Depois, guie a pessoa, um passo por mensagem curta:

1. **Entrar** com a conta Google. Na primeira vez, o Google pode pedir para aceitar os termos do AI Studio: quem lê e aceita é ela. Se for uma conta Google da empresa e o AI Studio não abrir (algumas empresas desligam), ela pode usar um Gmail pessoal: a chave é só para a voz.
2. **Criar a chave:** o botão **"Create API key"** (ou "Criar chave de API"), no alto da página. Se abrir uma caixa pedindo um nome ou um projeto, pode aceitar o que o Google sugerir ou criar um novo: tanto faz para a voz.
3. **Copiar:** a chave aparece numa linha comprida que começa com `AIza`. O botão de copiar fica ao lado dela.
4. **Colar na janela** do PowerShell (Ctrl+V ou o botão direito do mouse) e apertar Enter. A chave não aparece enquanto ela cola: é de propósito. A janela confere com o Google, guarda e fecha sozinha.

Quando ela disser que colou (ou que a janela fechou), leia o resultado:

```
pwsh -NoProfile -ExecutionPolicy Bypass -File "<pasta instalada>\guardar-chave.ps1" -Status -Esperar 60
```

- `OK`: siga.
- `AINDA ABERTA`: a janela espera a chave; ajude a pessoa e rode o `-Status` de novo.
- `GUARDADA SEM CONFERIR`: a internet ou a rede da empresa não deixou falar com o Google. Diga isso; ela pode testar em outra rede ou pedir à TI a liberação de `generativelanguage.googleapis.com`.
- `NAO GUARDADA`: diga o motivo e abra de novo com `-AbrirPagina`.
- Se a janela não abriu de jeito nenhum, o resultado do `-AbrirPagina` traz a linha para a pessoa rodar no PowerShell dela.

Por fim, rode de novo o `conferir.ps1 -TestarChave`. Só siga com `PRONTO`.

## Fase 4. O vídeo de boas-vindas

É o primeiro resultado e também o tutorial: a própria skill explica, com a voz do Gemini, o que faz, como pedir em qualquer conversa, onde ajuda (o checkpoint de uma spec, o fim de uma entrega) e os dois níveis. O sexto slide já sai no visual do modo alto, para ela ver a diferença, e o assunto dele é a cota grátis. Gasta 1 ou 2 pedidos de voz e leva uns 2 minutos para gerar.

Diga isso, peça o "sim" e rode em segundo plano, com a saída em Documentos:

```
pwsh -NoProfile -ExecutionPolicy Bypass -File "<pasta instalada>\publicar.ps1" -Roteiro "<pasta instalada>\primeiro-uso.roteiro.json" -Saida "<Documentos>\Respostas estruturadas\Boas-vindas" -Conversa "<pasta desta conversa>"
```

- `<Documentos>` é `[Environment]::GetFolderPath('MyDocuments')`: o `conferir.ps1` mostra o caminho. Em computador da empresa, ele costuma estar dentro do OneDrive; diga à pessoa o caminho completo.
- `<pasta desta conversa>` é a pasta em que o Claude Code está aberto.

Leia só o `resultado.txt` da pasta de saída.
- `RESULT: OK` com a linha `Para a conversa:`: mande os arquivos dela para a conversa (no app do Claude, pela ferramenta `SendUserFile`, com `display: render`, para o vídeo tocar ali). Sem essa ferramenta, dê o caminho do vídeo e peça para ela abrir com dois cliques. Diga onde ficaram os quatro arquivos. Enquanto o vídeo roda, explique em uma linha cada coisa que aparece: o destaque andando junto da fala, a barra de avanço no pé, o slide 6 no visual do modo alto, o PDF para mandar e a nota.
- `RESULT: OK` com `Video: nao gerado`: o PDF e o áudio valem; mande os dois e diga o motivo que a linha traz.
- `PARCIAL` ou `FALHOU`: diga o motivo que o resultado traz. Se for a voz (cota, chave, rede), **não troque o Gemini por outra voz**: pergunte se a pessoa quer esperar a cota voltar (5h da manhã, horário de Brasília) ou ver só o PDF agora.

## Fase 5. O primeiro dela

Pergunte, com a sugestão:

"Agora um seu. Eu sugiro o checkpoint de algo em que você está trabalhando, como a spec de um projeto ou o que você fez esta semana: em 2 minutos, o que foi feito ou decidido, o que falta e o que precisa decidir. Ou, se você tem uma apresentação pronta, exporte em PDF e eu narro por cima. Qual prefere?"

- **Checkpoint ou resumo:** peça o assunto em poucas frases (ou use o que ela já contou nesta conversa), escreva o roteiro no nível padrão pelo `SKILL.md` (seção 1) e rode como na Fase 4, numa pasta com o nome do assunto. Se o assunto tiver números ou uma comparação, ponha um slide no visual do alto (`"nivel": "alto"` no segmento), como no vídeo de boas-vindas.
- **Narrar um deck:** peça para ela arrastar o PDF para a conversa ou copiar o caminho (botão direito no arquivo, "Copiar como caminho") e colar. Leia cada página, escreva uma fala por página e rode com `-Apresentacao <pdf>` (seção "Narrar uma apresentação pronta" do `SKILL.md`).

Entregue como na Fase 4 e pergunte o que ela mudaria: tom, tamanho, o que faltou. Corrija o roteiro e rode de novo só se ela pedir (os trechos de voz que não mudaram vêm do cache).

## Fase 6. Fechamento

Diga em poucas linhas:
- **Como pedir daqui em diante:** em qualquer conversa, basta pedir um "output estruturado" (o Claude já entende) ou pedir para usar a skill de respostas estruturadas. Também vale chamar `/respostas-estruturadas` (no Codex, `$respostas-estruturadas`).
- **Onde ajuda:** o checkpoint de uma spec ("fechei a spec: me dá o checkpoint em output estruturado"), o fim de uma entrega, uma decisão, um assunto para revisar ouvindo, um deck para narrar.
- **Os dois níveis:** padrão, até 2 min, o do dia a dia; alto, até 5 min, para enxergar muito melhor, com números, gráficos e comparações na tela. Para o alto, basta dizer "modo alto".
- **O esforço** (no Claude, escolhido junto com o modelo): médio basta no padrão; alto no modo alto e para narrar um deck com muitas telas. Ele muda o cuidado do roteiro, não a voz.
- **De graça:** uns 40 pedidos de voz por dia (10 em cada um dos 4 modelos); um padrão gasta 1 ou 2, um alto de 4 a 6. A cota volta às 5h de Brasília.
- **Onde ficam os arquivos:** `Documentos\Respostas estruturadas`, uma pasta por assunto. Quem usa o Obsidian pode mandar a nota e os arquivos para o cofre com `-CopiarPara`.
- **Atualizar:** quando chegar uma versão nova, dois cliques no `INSTALAR.cmd` do pacote novo (ou pedir para instalar de novo a partir dele); a anterior fica guardada, e a chave continua.
