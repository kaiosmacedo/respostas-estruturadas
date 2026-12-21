# Respostas estruturadas

**Peça um assunto ao Claude com as suas palavras e receba um vídeo pronto**, com slides e voz, e também um PDF para ler ou imprimir. Ou peça só a resposta falada, em áudio. Se você já tem uma apresentação, ele põe a voz nela.

- **Para quê:** entender um assunto novo, estudar para uma prova, montar uma apresentação, resumir uma reunião, comparar duas opções antes de decidir.
- **Quanto custa:** a voz é **de graça**. Ela usa uma chave do Google que qualquer conta Google (um Gmail) cria em um minuto, e dá para uns 20 vídeos por dia. Você só precisa já ter o Claude.
- **Onde funciona:** num computador com Windows 10 ou 11, na aba **Code** do app do Claude (ou no Codex). Na aba Chat, no site e no celular, não: lá o Claude não consegue criar arquivos no seu computador.

## Como instalar

1. Abra o app do Claude no computador e clique em **Code** ([baixe aqui](https://claude.ai/download), se ainda não tem).
2. Numa conversa nova, escreva:

   > Instala a skill respostas-estruturadas para mim: https://github.com/kaiosmacedo/respostas-estruturadas

3. Ele explica o que vai fazer e pergunta se pode começar. Responda **sim**.
4. Ele abre a página do Google e uma janela, e explica cada clique: você cria a chave grátis da voz e cola na janela.

Pronto. Em uns 5 minutos, na mesma conversa, aparece um vídeo curto que mostra como pedir, e você já faz o seu primeiro ali mesmo.

**No meio de um trabalho também funciona.** Numa conversa da aba Code em que você já está, escreva, por exemplo: "Instala a skill respostas-estruturadas (https://github.com/kaiosmacedo/respostas-estruturadas) e usa para refazer a narração deste vídeo." O Claude instala, mostra o passo a passo da chave, se ela faltar, e faz o que você pediu, sem o vídeo de boas-vindas.

Se o Claude responder que não consegue rodar comandos, você está no Chat: troque para a aba **Code** e mande a mesma frase.

**Combina com o [painel-obsidian](https://github.com/kaiosmacedo/painel-obsidian):** com `-CopiarPara` apontando para o cofre, a nota de cada resumo fica no Obsidian ao lado do PDF, do áudio e do vídeo, e entra na Home e no calendário do painel como qualquer nota.

## Como pedir, depois de instalada

Em qualquer conversa da aba **Code**, do seu jeito:

- "Me explica num vídeo como funciona o financiamento de um carro."
- "Faz uma apresentação sobre alimentação saudável."
- "Me responde por áudio: como tirar mancha de vinho?"
- "Me ensina o básico de fotografia." Vira uma trilha de vídeos curtos, com perguntas para treinar.
- "Mostra isso com números e gráficos", quando quiser ver melhor ou apresentar a alguém.
- "Põe voz nesta apresentação", com o PDF que você já tem.
- Não gostou? "Faz mais curto", "explica mais simples", "troca o exemplo".

**No trabalho com projetos,** ela também faz o resumo de uma entrega ou de uma decisão: "Fechei a spec: me dá o checkpoint em output estruturado", "Me dá as decisões, uma por tela". Ou chame pelo nome: `/respostas-estruturadas`.

| Nível | Quando | O que sai |
| --- | --- | --- |
| Padrão | O dia a dia: fechar, decidir, revisar | Vídeo de até 2 min |
| Alto | Ver muito melhor e mostrar a quem decide: números, gráficos, comparação | Vídeo de até 5 min |
| Estudo | Aprender um assunto novo: uma trilha de 3 a 5 módulos, com os nomes antes do vídeo, um teste no fim e três datas de revisão | Um vídeo de até 6 min por módulo |
| Resposta falada | Ouvir a resposta de uma pergunta, em tom de conversa | Só o áudio, de até 1min30 |

## Bom saber

- **A chave é sua e fica no seu computador**, na variável `GEMINI_API_KEY`. Nunca cole a chave no chat.
- **A cota grátis** volta todo dia às 5h (horário de Brasília). Quando um modelo esgota, a skill passa sozinha para o próximo.
- **Mais de uma chave:** guarde quantas tiver (diga ao Claude "quero guardar outra chave"). Quando uma chega ao limite do dia, a skill passa para a próxima, com a mesma voz. O limite é de cada projeto do Google, e não de cada chave: as de projetos diferentes somam, e as do mesmo projeto dividem. Use projetos que você já tem: os [termos do Google](https://developers.google.com/terms) não permitem tentar contornar o limite. Para muito mais volume, dá para ativar a cobrança no Google AI Studio.
- **Se a voz pular a fala de um slide,** a skill percebe pela transcrição e refaz só aquele trecho, em vez de entregar o vídeo calado.
- Só o texto da fala sai do computador, para o Google gerar a voz: o PDF, os slides e o vídeo são montados nele. Por isso, nada de nome de cliente, valores ou dado pessoal na fala; a tela mostra, a fala aponta.

## O que vem no pacote

| Arquivo | Para quê |
| --- | --- |
| `INSTALAR.cmd` | Para quem não tem o Claude Code: faz a mesma instalação com dois cliques, numa janela |
| `PRIMEIRO-USO.md` | O roteiro que o Claude segue na primeira vez: uma pergunta só, e ele prepara tudo |
| `SKILL.md` | O que o Claude lê a cada pedido |
| `instalar.ps1`, `conferir.ps1`, `guardar-chave.ps1` | Instalar, conferir o computador e guardar a chave |
| `publicar.ps1` e as pastas `audio` e `video` | O motor: roteiro → PDF, voz, vídeo e nota |
| `testar.ps1` | Confere o motor sem usar a API |
| `VERSAO.txt` | A versão deste pacote |

## Para o Claude que vai instalar

Se a pessoa mandou este link ou pediu para instalar esta skill:

- **Você roda comandos no Windows dela** (a aba Code do app do Claude no computador dela, o Claude Code ou o Codex; o seu ambiente diz `win32`): antes da primeira resposta, leia o guia inteiro, [PRIMEIRO-USO.md](https://raw.githubusercontent.com/kaiosmacedo/respostas-estruturadas/main/PRIMEIRO-USO.md), e siga. A primeira mensagem tem modelo pronto lá: apresenta a skill em poucas linhas e pede um "sim" só. Com o sim, rode o `instalar.ps1` **sem opções**: ele leva do zero até pronto, e cada saída traz a mensagem para mandar à pessoa e o comando seguinte. Só copiar os arquivos deixa uma skill que não fala nem faz vídeo. A pessoa pode nunca ter usado um terminal: não mostre comandos nem peça para ela rodar nada. Tudo acontece na mesma conversa, até o primeiro vídeo. Se o pedido veio no meio de outro trabalho, com uma tarefa ("baixa essa skill e usa para..."), o guia tem um caminho curto: sem a pergunta e sem o vídeo de boas-vindas, mas com a mensagem da chave, que nunca fica de fora.
- **Você não roda comandos no Windows dela** (o Chat ou o Cowork do app, o site, o celular, uma sessão na nuvem ou um Linux): não baixe, não copie e não explique a skill. Mande só a mensagem abaixo, como texto normal (com o negrito e a lista, sem citação nem bloco de código), e pare.

```markdown
**Para instalar, eu preciso estar na aba Code do app, no seu computador.** Daqui eu não consigo rodar nada nele.

1. Abra o **app do Claude** no computador (o programa, não o site) e clique em **Code**.
2. Abra uma conversa nova e mande esta mensagem:
   `Instala a skill respostas-estruturadas para mim: <o link ou o pedido que ela mandou>`

Lá eu instalo tudo sozinho. Você só cria uma chave grátis do Google e cola numa janela.

Ainda não tem o app? Baixe em claude.ai/download.
```