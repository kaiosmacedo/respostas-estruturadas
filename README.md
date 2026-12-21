# Respostas estruturadas

Uma skill para o **Claude Code** (e o Codex) que transforma uma resposta em **PDF com slides, áudio com a voz do Gemini e um vídeo** com as páginas avançando junto da fala, mais uma nota em Markdown. Também **narra uma apresentação que você já tem**: exporte o PDF e peça a voz por cima.

- **Para quê:** o checkpoint de uma spec, o fim de uma entrega, uma decisão, um assunto para revisar ouvindo, um deck para narrar.
- **Quanto custa:** **nada** além do Claude. A voz usa uma chave **grátis** do Google AI Studio, que qualquer conta Google (um Gmail) cria em um minuto. O plano grátis dá uns 40 pedidos de voz por dia (uns 10 em cada um dos 4 modelos), e um vídeo padrão gasta 1 ou 2: perto de 20 vídeos por dia.
- **Onde roda:** Windows 10 ou 11, no **Claude Code** (a aba **Code** do app do Claude) ou no Codex. O PDF sai pelo Edge, e o vídeo, pelo próprio Windows. No Chat e no Cowork, o Claude não roda programas no seu computador, e a skill não funciona lá.

## Como instalar

No app do Claude, abra a aba **Code** e escreva:

> Instala a skill respostas-estruturadas para mim: https://github.com/kaiosmacedo/respostas-estruturadas

É só isso. O Claude pergunta uma vez se pode preparar tudo e faz o resto. Você só cria a chave grátis da voz na página do Google que ele abre e cola na janela que aparece (a chave não passa pelo chat). Em uns 5 minutos, na mesma conversa, você vê o vídeo de boas-vindas, em que a própria skill se explica, e já pode fazer o seu primeiro ali mesmo.

**No meio de um trabalho também funciona.** Numa conversa da aba Code em que você já está, escreva, por exemplo: "Instala a skill respostas-estruturadas (https://github.com/kaiosmacedo/respostas-estruturadas) e usa para refazer a narração deste vídeo." O Claude instala, mostra o passo a passo da chave, se ela faltar, e faz o que você pediu, sem o vídeo de boas-vindas.

Se o Claude responder que não consegue rodar comandos, você está no Chat: troque para a aba **Code** e mande a mesma frase.

**Combina com o [painel-obsidian](https://github.com/kaiosmacedo/painel-obsidian):** com `-CopiarPara` apontando para o cofre, a nota de cada resumo fica no Obsidian ao lado do PDF, do áudio e do vídeo, e entra na Home e no calendário do painel como qualquer nota.

## Como pedir, depois de instalada

Em qualquer conversa da aba **Code**, sem instalar de novo:

- "Me dá um output estruturado disso." O Claude já entende.
- "Fechei a spec: me dá o checkpoint em output estruturado."
- "Usa a skill de respostas estruturadas para resumir o que a gente fez hoje."
- "Narra esta apresentação: `C:\...\deck.pdf`."
- "Modo alto", quando vale ver melhor ou mostrar a alguém, com números e gráficos.
- "Me ensina isso" ou "modo estudo", quando você quer aprender um assunto novo a fundo.
- "Me responde por áudio", quando você quer ouvir a resposta de uma pergunta, sem slide nem vídeo.
- "Me dá as decisões, uma por tela", quando o trabalho parou esperando você decidir.
- Ou chame pelo nome: `/respostas-estruturadas`.

| Nível | Quando | O que sai |
| --- | --- | --- |
| Padrão | O dia a dia: fechar, decidir, revisar | Vídeo de até 2 min |
| Alto | Ver muito melhor e mostrar a quem decide: números, gráficos, comparação | Vídeo de até 5 min |
| Estudo | Aprender um assunto novo: uma trilha de 3 a 5 módulos, com os nomes antes do vídeo, um teste no fim e três datas de revisão | Um vídeo de até 6 min por módulo |
| Resposta falada | Ouvir a resposta de uma pergunta, em tom de conversa | Só o áudio, de até 1min30 |

## Bom saber

- **A chave é sua e fica no seu computador**, na variável `GEMINI_API_KEY`. Nunca cole a chave no chat.
- **A cota grátis** volta todo dia às 5h (horário de Brasília). Quando um modelo esgota, a skill passa sozinha para o próximo. Se você já tem mais de uma chave, ela tenta o mesmo modelo nas outras antes, para a voz não mudar no meio do vídeo.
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

- **Você roda comandos no Windows dela** (a aba Code do app do Claude no computador dela, o Claude Code ou o Codex; o seu ambiente diz `win32`): antes da primeira resposta, leia o guia inteiro, [PRIMEIRO-USO.md](https://raw.githubusercontent.com/kaiosmacedo/respostas-estruturadas/main/PRIMEIRO-USO.md), e siga. A primeira mensagem tem modelo pronto lá: apresenta a skill em poucas linhas e pede um "sim" só. Tudo acontece na mesma conversa, até o primeiro uso. Se o pedido veio no meio de outro trabalho, com uma tarefa ("baixa essa skill e usa para..."), o guia tem um caminho curto: sem a pergunta e sem o vídeo de boas-vindas, mas com a mensagem da chave, que nunca fica de fora.
- **Você não roda comandos no Windows dela** (o Chat ou o Cowork do app, o site, o celular, uma sessão na nuvem ou um Linux): não baixe, não copie e não explique a skill. Mande só a mensagem abaixo, como texto normal (com o negrito e a lista, sem citação nem bloco de código), e pare.

```markdown
**Para instalar, eu preciso estar na aba Code do app, no seu computador.** Daqui eu não consigo rodar nada nele.

1. Abra o **app do Claude** no computador (o programa, não o site) e clique em **Code**.
2. Abra uma conversa nova e mande esta mensagem:
   `Instala a skill respostas-estruturadas para mim: <o link ou o pedido que ela mandou>`

Lá eu instalo tudo sozinho. Você só cria uma chave grátis do Google e cola numa janela.

Ainda não tem o app? Baixe em claude.ai/download.
```