---
name: respostas-estruturadas
description: "Transforma um assunto ou uma resposta em vídeo narrado, PDF com slides e áudio, com a voz do Gemini, a partir de um roteiro JSON, nos níveis padrão (até 2 min), alto (até 5 min) e estudo (uma trilha de módulos), ou só a resposta falada. Também narra uma apresentação pronta (um PDF que já existe). Use quando a pessoa pedir, com as palavras dela, um vídeo sobre um assunto (\"me explica num vídeo\", \"faz um vídeo sobre\"), uma apresentação, slides ou um deck, um resumo em vídeo ou falado, um output estruturado ou resposta estruturada, um checkpoint (de uma spec, entrega ou decisão), o modo alto ou as decisões uma por tela; a resposta em áudio (\"me responde por áudio\"); para aprender um assunto (\"me ensina\", \"modo estudo\"); para narrar um PDF; para mudar um vídeo que ela fez (\"mais curto\", \"mais simples\"); e na primeira vez, para preparar o computador (siga o PRIMEIRO-USO.md)."
---

# Respostas estruturadas: PDF, voz e vídeo a partir de um pedido

Você escreve um roteiro curto em JSON, roda **um comando** e lê **um arquivo** de resultado. Saem o PDF, o áudio (M4A), o vídeo (MP4) e a nota, ou só os que a pessoa usa.

## Primeira vez neste computador

Antes do primeiro pedido, rode o diagnóstico (só lê; com `-TestarChave`, confere a chave com o Google sem gastar cota de voz). Se você acabou de rodar o `instalar.ps1` e ele terminou em `PRONTO`, ou a espera da chave voltou `OK`, pule: já está conferido.

```
pwsh -NoProfile -ExecutionPolicy Bypass -File "<pasta desta skill>\conferir.ps1" -TestarChave
```

Se a última linha não for `PRONTO`, ou se a pessoa disser que acabou de instalar, **leia e siga o `PRIMEIRO-USO.md` desta pasta** antes de qualquer outra coisa. Em resumo: rode o `instalar.ps1` desta pasta, sem opções; ele prepara o que falta, e a saída traz a mensagem pronta para a pessoa e o comando seguinte. Não liste para ela o que falta em termos técnicos nem mande comando para ela rodar. Se ela já pediu uma tarefa, siga lá o caminho curto ("Quando a pessoa já tem uma tarefa"): a chave, com a mensagem que explica o que ela faz, e depois a tarefa, sem o vídeo de boas-vindas.

## Quando a pessoa não é da área

Muita gente que instala esta skill nunca viu um terminal. Se ela não usa termos técnicos, você também não usa.

- **Na conversa:** nada de skill, roteiro, JSON, output, nível, cota, caminho nem comando. Diga "o vídeo", "os slides", "o PDF". Enquanto roda, uma linha só ("Fazendo o seu vídeo, uns 2 minutos..."). No fim, os arquivos e uma linha com o que ela pode pedir ("Quer mais curto, mais simples ou outra parte?").
- **Não pergunte o que dá para decidir:** formato, nível e arquivos são seus (o vídeo e o PDF, no padrão). Pergunte só o que muda o conteúdo, uma coisa por vez, e só se faltar.
- **No conteúdo:** comece pelo que ela quer saber, e não pela definição. Cada termo novo ganha uma explicação na mesma frase; sigla, só por extenso. Um exemplo do dia a dia dela por ideia (dinheiro, casa, comida, trabalho), com número quando couber. Título que diz a conclusão ("O barato sai caro no parcelamento longo"), e não o tema ("Parcelamento").
- **Na tela, variedade:** quando houver número, comparação ou passo a passo, use ao menos um slide no visual do alto (`"nivel": "alto"` no segmento, com `numeros`, `grafico` ou `passos`). Só pontos do começo ao fim cansa.
- **Assunto de saúde, dinheiro, lei ou que muda com o tempo: pesquise antes de escrever**, uma ou duas buscas em fonte oficial, também quando você acha que sabe. De memória, sai fácil uma meia verdade, e ela vai decidir com isso. Diga a fonte na tela (`fonte` no slide do alto, `nota` nos outros) e aconselhe a falar com quem é da área quando a decisão for grande, sem alarme. Conta de exemplo vai com o rótulo "exemplo". O que não deu para conferir, diga que não conferiu.
- **No fim do vídeo,** o próximo passo dela, em uma frase, e nunca "dúvidas?".

## A voz: só pelo Gemini

- A voz sai **somente** da API do Gemini, com a chave da própria pessoa (variável `GEMINI_API_KEY` do usuário). Não troque por voz do Windows, outro provedor ou um script improvisado: a voz e a conferência da fala dependem do Gemini.
- Se faltar chave, rede, cota ou modelo, ou se a geração ou a conferência falhar, pare o áudio, diga o motivo concreto e pergunte à pessoa como seguir. O resultado `PARCIAL` quer dizer isso: o PDF saiu, o áudio não.
- Antes de parar por cota, o comando já tentou sozinho todos os modelos de voz da lista, em todas as chaves que a pessoa guardou (ver "Os modelos de voz").
- `-SemAudio` só quando a pessoa pedir uma entrega sem voz.
- **A chave nunca passa pelo chat**, nem vai para roteiro, código, log ou documento. Não leia nem imprima a variável para conferir: use o `conferir.ps1 -TestarChave`. Se a pessoa colar a chave na conversa, diga para apagar essa chave no Google AI Studio e criar outra pelo `guardar-chave.ps1`.
- **O roteiro vai para o Google.** Nada de nome de cliente, valores ou dado pessoal na fala: diga "o cliente", "o sistema", "a empresa". É cuidado seu ao escrever; a pessoa já sabe, não precisa avisar a cada pedido.

**Regra de custo.** Escreva o roteiro, rode um comando, leia o resultado. Não ajuste slide por slide nem gere áudio à toa. Para corrigir, edite o roteiro e rode de novo: os trechos de voz que não mudaram vêm do cache.

## 0. O nível

| Nível | Quando | O que sai |
| --- | --- | --- |
| **Padrão** | O dia a dia: o checkpoint de uma spec, o fim de uma entrega, um ponto de decisão, um resumo falado | 5 a 7 slides com pontos e tabela, fala de 30 a 60 palavras por slide, **até 2 min** (380 palavras no total) |
| **Alto** (`"nivel": "alto"`) | Quando vale enxergar muito melhor ou mostrar a alguém (a gestão, o time, quem decide): números, gráficos, comparações, uma decisão grande ou uma pesquisa funda; ou a pessoa pede "completo", "profundo", "modo alto" | 9 a 12 slides no visual de deck de decisão: título que afirma a conclusão, números, gráficos, fonte no pé. Fala de 50 a 90 palavras por slide, **até 5 min** (900 palavras). Nota completa, com expansões e "Se perguntarem" |
| **Resposta falada** (`"nivel": "resposta"`) | A pessoa fez uma pergunta e quer **ouvir** a resposta ("me responde por áudio", "faz um áudio me explicando"), ou a resposta é uma explicação curta que cabe melhor falada | Só o M4A, de até 1min30 (250 palavras), em tom de conversa. Sem slide, PDF, vídeo nem nota. Ver "Resposta falada" |
| **Estudo** (`"nivel": "estudo"`) | A pessoa quer aprender um assunto novo a fundo, para entender o que está fazendo e conversar com quem sabe; ou pede "modo estudo", "me ensina", "quero estudar isso" | Uma trilha de 3 a 5 módulos no visual do alto, cada um com até 6 min (1.000 palavras), com `trilha`, `modulo` e `glossario` no topo do roteiro. A nota de cada módulo traz os nomes antes do vídeo, o Teste-se (as `perguntas` dos slides, com a resposta recolhida) e a revisão em três datas. Copie `exemplo-estudo.roteiro.json` |

- **Quem escolhe é você**, pelo sinal acima. Diga em uma linha qual nível usou e por quê. A pessoa troca com uma palavra ("modo alto", "só o resumo").
- **Vídeo curto.** O comando recusa fala acima do teto. Para caber, corte slides e leve o detalhe para a nota, não para a fala.
- **Curto não é incompleto:** o roteiro traz o que foi feito, o que falta e cada decisão com a recomendação. Corte o como e o porquê, nunca o resultado.
- **O que cada nível gasta** (medido; a unidade de cota é o **pedido**, e cada um leva até 3.000 caracteres de fala, uns 3 min): a resposta falada e o padrão, 1 pedido de voz; o alto, 2 (3 ou 4 se um trecho precisar voltar); cada módulo de estudo, 1 ou 2. Mais 1 pedido de transcrição, que tem cota própria. A cota grátis é de uns 10 por dia em cada um dos 4 modelos, uns 40 no total. Um alto por assunto; áudio curto, à vontade.
- **Um slide do alto dentro do padrão:** `"nivel": "alto"` num segmento faz só aquele slide sair no visual do alto, com os blocos dele (`secao`, `numeros`, `grafico`, `passos`, `direita`...). Serve para um número ou uma comparação que pede mais do que pontos. O vídeo de boas-vindas usa isso para mostrar o alto.
- **O esforço do agente** (no Claude, escolhido junto com o modelo) muda o cuidado do roteiro, não a voz: médio basta no padrão; alto no nível alto e ao narrar um deck com muitas telas.

## 1. Escreva o roteiro

Um arquivo JSON numa pasta de trabalho (por padrão, `Documentos\Respostas estruturadas\<assunto>\roteiro.json`). Copie o cabeçalho de `exemplo.roteiro.json` e troque o conteúdo.

| Campo | Para quê |
| --- | --- |
| `titulo` | Nome da apresentação e dos arquivos: sem `\ / : * ? " < > \|` |
| `modelo`, `voz`, `estilo`, `pausa_ms`, `modelos_reserva` | A voz. Mantenha os do exemplo, a não ser que a pessoa peça outra |
| `observacao` | Uma frase; vira a descrição da nota |
| `segmentos` | Um item por slide, na ordem |

Em cada segmento: `titulo` (obrigatório), `texto` (a fala, obrigatória com áudio), `pontos` (até 5 linhas; `**assim**` vira negrito), `destaque` (uma frase em caixa), `tabela` (`{"colunas": [...], "linhas": [[...]]}`), `nota` (linha no pé) e, no primeiro, `"capa": true` com `subtitulo`.

- Uma ideia por slide; o detalhe vai na fala. O slide que não couber numa página é recusado: reduza ou divida. Com `imagem`, ou com `passos` e `painel` juntos, o título fica em uma linha (uns 50 caracteres): em duas, o bloco de baixo passa para a página seguinte.
- Palavra de pronúncia difícil vai escrita como se fala, dentro de `texto`.
- **A fala narra, não lê, mas situa antes de entrar:** não comece pelo título nem diga "slide 2". A primeira frase de cada slide, curta, diz de que assunto ele trata e faz a ponte com o anterior ("Agora, o segundo formato."); só depois entram os pontos da tela. Abrir já no primeiro ponto faz quem assiste perder o fio.

### O foco do vídeo

O vídeo destaca o bloco de que a fala trata, com marcadores `{alvo}` no começo das frases de `texto`:

```
"texto": "{titulo}A dor tem duas partes. {pontos.1}A primeira são os projetos antigos. {pontos.2}A segunda é o trabalho novo. {destaque}Falta um lugar só."
```

- Alvos: `{pontos}`, `{tabela}`, `{destaque}`, `{nota}` e, no alto, `{numeros}`, `{painel}`, `{grafico}`, `{passos}`, `{cartoes}`, `{chamada}`, `{caixa}`. Na coluna da direita, `direita.` na frente (`{direita.cartoes}`). Um item só: `{pontos.3}`, `{tabela.1}` (a linha). `{titulo}` esmaece tudo; `{tudo}` acende tudo.
- **A capa fala até 30 palavras** (o comando recusa mais), e o slide seguinte já vem com um foco por item, para quem recebe perceber que o vídeo anda.
- Alvo que não existe no slide para o comando antes do áudio, com a lista dos válidos. Mexer nos marcadores não gasta pedido de voz.
- **Tudo o que está na tela acende em algum momento.** Num slide com focos, cada item (ponto, número, passo, linha, barra, cartão, o destaque, a nota) precisa do marcador dele ou do bloco inteiro: `{passos}` acende os três; `{passos.1}`, `{passos.2}` e `{passos.3}`, um de cada vez. O que a fala nunca acende fica apagado o slide inteiro: o comando recusa antes do áudio e diz quais faltam. Cite na fala ou tire do slide.

### Nível alto

Copie `exemplo-alto.roteiro.json`, que usa todos os blocos. No topo: `nivel: "alto"`, `resumo` (a conclusão em uma frase), `estado`, `publico` e `apoio` (links). Em cada slide, além dos blocos do padrão: `secao` (etiqueta em cima do título), `numeros` (`[{valor, texto, cor}]`), `painel` (`{titulo, pontos}`), `grafico` (`{titulo, itens: [{rotulo, valor, texto, cor}], legenda, horizontal}`), `passos`, `cartoes`, `chamada` (`{rotulo, titulo, texto, decidir}`), `caixa`, `imagem` (`{arquivo, legenda}`, caminho absoluto; a imagem não vai ao Google), `direita` (os mesmos blocos na coluna da direita), `fonte`, `fala`, `expansoes` e `perguntas` (`[{p, r}]`). Cores: `laranja`, `laranja-claro`, `azul`, `azul-claro`, `verde`, `vermelho`, `cinza`, `roxo` ou `#rrggbb`.

A espinha de um alto bom: capa curta → o caminho (agenda com um foco por item) → em uma página (números e a proposta) → um slide por achado, com número e fonte → o plano → para decidir (tabela com a recomendação) → onde está tudo.

### Continuação: uma decisão por tela

Para quando o trabalho parou em duas ou mais decisões de quem decide, e a pessoa vai responder por escrito ("1A, 2B"). Não é um nível: é uma ordem de telas, no padrão (até 3 decisões) ou no alto (4 ou 5 decisões, ou decisões com dúvidas). Copie `exemplo-continuacao.roteiro.json`.

A ordem: a capa (o resultado, em uma frase) → o caminho → o que entrou (o que foi feito com as respostas anteriores, e o que não foi conferido) → a prova, quando há → as dúvidas de quem decide, uma por tela → uma tela por decisão. O "como responder" vai no `destaque` da última decisão ("Tudo numa linha: 1A, 2A, 3A").

- **Tela de decisão:** `secao` "Decisão N de M · <a pergunta, como a pessoa faria>"; `titulo` com a recomendação, em uma linha; `caixa` "Do que se trata." com o caso que originou a decisão, em duas ou três frases, antes das opções; `tabela` com as colunas Opção, O que você ganha e O que custa, de A a C; `destaque` "Recomendo X. Responda: NA, NB ou NC."; o como funciona vai em `expansoes` e `perguntas`, para a nota. O comando recusa a tela sem `caixa`, sem `tabela` ou sem "Responda" no `destaque`.
- **Tela de dúvida:** `secao` "Suas dúvidas · N de M"; `caixa` "Sua pergunta." com a pergunta entre aspas; `titulo` com a resposta; se a pessoa pediu correção, um `painel` "Uma correção". O comando recusa a tela sem `caixa`.
- **Mais na tela, o principal na voz:** a fala de cada opção diz só o principal, com o foco `{tabela.N}` na linha inteira; a fala da tela de decisão fica entre 65 e 95 palavras e abre pelo caso (`{caixa}`).
- **No padrão:** cada tela de decisão e de dúvida leva `"nivel": "alto"` no segmento; sem isso, a `secao` e a `caixa` não aparecem no slide, e o comando recusa. O teto de palavras continua o do padrão.
- **Para caber:** três opções, título em uma linha. Confira com `-SemAudio` antes da voz. Três dúvidas e cinco decisões dão 12 telas e quase 900 palavras, o teto do alto.

### Resposta falada: a pergunta vem escrita, a resposta vai em áudio

Para quando a pessoa pergunta e quer ouvir a resposta. É a única entrega sem tela, e por isso o roteiro é o menor de todos: no topo, `titulo`, `"nivel": "resposta"`, `modelo`, `voz` e um `estilo` em tom de conversa; nos segmentos, só `titulo` (curto, só para o log) e `texto`.

- **Sem capa, sem bloco visual e sem marcador de foco:** não há tela para destacar, e o comando recusa `{alvo}` e `"capa": true`. O teto de 30 palavras da capa não vale aqui.
- **Até 250 palavras, uns 1min30** (medido: 205 palavras deram 1min11). O comando recusa acima disso: a resposta falada responde e para. Se precisa de mais, é um checkpoint no padrão.
- **De 2 a 6 trechos**, que não são telas: são onde a voz respira (o comando põe uma pausa longa entre um e outro). Nada de mínimo de slides.
- **A saída é só o áudio**, sem precisar de `-Saidas`: o comando recusa vídeo, PDF e nota, que sairiam vazios. Com `-Conversa`, o M4A vai para a pasta da conversa, para tocar ali.
- **Na resposta, o áudio e no máximo duas linhas:** uma com a resposta em resumo, para a pessoa decidir se ouve agora, e outra com a duração e o arquivo. Nada de transcrição embaixo: o áudio já é a resposta, e o texto grande faz ler duas vezes.

### Estudo: aprender um assunto novo

Para quando a pessoa quer **aprender**, e não decidir: chegou numa área nova e quer entender o assunto a fundo antes de entregar ou de conversar com quem sabe. O material é dela; o que vai para quem decide continua no padrão ou no alto. Copie `exemplo-estudo.roteiro.json`.

- **Uma trilha de 3 a 5 módulos, e não um vídeo longo.** Cada módulo é um roteiro com `"nivel": "estudo"`, no visual do alto, com 10 a 14 slides e até 6 min (1.000 palavras; o comando recusa mais). A atenção em vídeo cai depois de 6 min (Guo, Kim e Rubin, 2014). A ordem da trilha: os nomes e o mapa → as peças, uma a uma → o mecanismo (como funciona e por quê) → o caso real e a conversa.
- **No topo do roteiro:** `trilha` (o `titulo` de cada módulo começa por ela, como `"Estudo X - 2 de 4 - As pecas"`, sem acento, porque vira nome de arquivo), `modulo` (`"2 de 4"`) e `glossario` (`[{termo, definicao}]`, obrigatório, de 6 a 12 nomes). A nota abre com os nomes, antes do vídeo: saber os nomes antes da explicação ajuda a entender (Mayer).
- **A espinha do módulo:** capa curta → **Lembra?** (do segundo módulo em diante: duas perguntas do anterior; a fala pede para pausar e depois responde) → o caminho → um slide por ideia (o que é, um exemplo do dia a dia, por que é assim e onde aparece) → **Teste-se** (três perguntas; a fala pede para pausar e responder em voz alta) → em uma frase.
- **As `perguntas` viram o Teste-se da nota:** juntas no fim, com a resposta recolhida e o slide citado (ao menos uma por módulo; o comando recusa sem nenhuma). A nota fecha com a revisão em três datas (1, 3 e 7 dias depois). Testar-se e espaçar a revisão fixam mais do que reler e grifar (Dunlosky e outros, 2013).
- **Fato e leitura separados:** o que vem da fonte (lei, norma, documentação) leva a `fonte` no pé do slide; o que é leitura sua diz "pelo que entendemos". Antes da voz, confira cada adjetivo, data e número da fala contra a fonte: escrevendo para ensinar, sai fácil um "o mais comum" que a fonte não diz.
- **A nota da trilha:** além das notas dos módulos, uma nota que amarra a trilha, com o objetivo, o plano (que módulo em que dia e quando refazer os testes), os links dos módulos, uma cola de uma página e as fontes.
- **Com `-Conversa`,** gerar um módulo não apaga os vídeos dos outros da mesma trilha: mande cada um quando sair.
- **A medida:** de 760 a 845 palavras deram módulos de 4min26 a 5min10, com uns 2 pedidos de voz cada; uma trilha de 4 módulos gasta uns 8.


## 2. Rode um comando, em segundo plano

```
pwsh -NoProfile -ExecutionPolicy Bypass -File "<pasta desta skill>\publicar.ps1" -Roteiro <roteiro.json> -Saida <pasta> [-Saidas video,pdf,audio,nota] [-Apresentacao <pdf pronto>] [-CopiarPara <pasta>] [-Conversa <pasta da conversa>] [-SemAudio]
```

Se o `pwsh` não for achado logo depois de instalado pela Microsoft Store, use o caminho inteiro: o da linha `PWSH:` do instalador, em geral `%LOCALAPPDATA%\Microsoft\WindowsApps\pwsh.exe`.

- `-Saida`: a pasta da entrega (a do roteiro serve).
- `-Saidas`: só as saídas que a pessoa usa, entre o vídeo, o PDF, o áudio e a nota (sem ele, as quatro; também vale `"saidas"` no roteiro). Vídeo e áudio pedem a voz do Gemini; sem eles, nada vai para o Gemini. O que não foi escolhido não vai para a saída, o `-CopiarPara` nem a conversa.
- **Quais saídas:** o que a pessoa pediu agora; senão, a escolha que ela já deu; senão, `-Saidas video,pdf`, **sem perguntar**. Se ela disser que prefere outra combinação, anote nas instruções do agente dela, para valer nas próximas. A nota (um `.md`) só serve a quem usa um editor de notas, como o Obsidian: ofereça a quem usa.
- `-CopiarPara`: leva as saídas escolhidas para outra pasta, como a de um cofre do Obsidian.
- `-Conversa`: a pasta em que a conversa do Claude Code está aberta. O comando copia o vídeo, o PDF e o áudio (os que foram escolhidos) para `.claude\video` dela, porque o app só toca na conversa o arquivo que está dentro da pasta dela.
- Leva de 1 a 3 minutos no padrão. O vídeo sai do áudio já conferido, sem gastar pedido de voz.

### Narrar uma apresentação pronta

Quando a pessoa já tem o deck (PowerPoint, Canva, Google Slides), não refaça os slides: ela exporta o PDF, e você roda com `-Apresentacao <pdf>`.

- **Leia cada página antes de escrever.** Um segmento por página, na ordem, com `titulo` (só para a nota) e `texto`. O comando conta as páginas e recusa a contagem diferente antes de gastar voz.
- **Sem marcador de foco:** cada página fica inteira na tela durante a fala dela. Página cheia pede uma fala que conduza o olhar ("à direita", "o quadro verde").
- Valem as outras regras: capa com até 30 palavras, teto do nível, nada de nome de cliente, valores ou dado pessoal na fala. O PDF não sai do computador, mas a fala vai para o Google: ao refazer a narração de um vídeo que já existe, parta da fala antiga sem esses dados (a tela mostra os números; a fala aponta para eles).

## 3. Leia só o `resultado.txt` da pasta de saída

A primeira linha é `RESULT: OK`, `REFAZER` (a voz pulou a fala de um slide), `PARCIAL` (o PDF saiu, o áudio não) ou `FALHOU`; as seguintes dizem onde está cada arquivo e o que deu errado. Não abra os logs se deu `OK`.

**`REFAZER`: refaça antes de mandar, sem perguntar.** A voz do Gemini às vezes deixa de fora a fala de um slide inteiro, e o vídeo mostraria o slide calado. O `ALERTA:` diz o slide e o começo do trecho sem voz, e o pedido de voz dele já saiu do cache; nada foi para o vídeo nem para a conversa. Reescreva a frase em que a voz parou (o fim do slide anterior ao pulado, ou o começo dele) e rode o mesmo comando: só esse pedido volta ao Gemini. Repita até sair `RESULT: OK`; se o mesmo slide cair três vezes, mostre o `ALERTA:` à pessoa.

Depois, sem esperar o pedido, mande para a conversa os arquivos da linha `Para a conversa:`: o vídeo e o PDF ou, na resposta falada, o áudio (no app do Claude, pela ferramenta `SendUserFile`, com `display: render`, para tocar ali; sem ela, dê o caminho e peça dois cliques) e feche com os caminhos do PDF, do vídeo, do áudio e da nota.

- `Video: nao gerado`, com `RESULT: OK`: o PDF e o áudio valem; mande os dois e diga o motivo.
- Se o áudio misturou modelos de voz, o resultado avisa: diga isso à pessoa.

## Os modelos de voz

A cota grátis é por projeto do Google (o da chave), por modelo e por dia (uns 10 pedidos em cada um, uns 40 somando os quatro: perto de 20 vídeos padrão por dia) e volta às 5h de Brasília (meia-noite do Pacífico). Quando um modelo esgota (em todas as chaves, se houver mais de uma), o comando passa sozinho para o próximo:

| Modelo | Observação |
| --- | --- |
| `gemini-3.8-flash-lite-tts` | O padrão dos exemplos |
| `gemini-3.8-flash-tts` | Mesma geração: o timbre quase não muda |
| `gemini-3.1-flash-tts-preview` | Geração anterior: o timbre muda um pouco |
| `gemini-2.5-flash-preview-tts` | Idem |

- Só é impedimento quando os quatro recusam, em todas as chaves: pare e pergunte (pode esperar a cota voltar ou entregar sem voz, se a pessoa pedir).
- A lista mora em `Get-ModelosTtsReserva`, no `audio\GeminiAudio.psm1`. Para ver o que a chave enxerga, sem gastar cota: `conferir.ps1 -TestarChave`.

### Mais de uma chave (opcional)

Quem tem mais de uma chave do Gemini pode guardar todas, e o comando troca sozinho quando uma chega ao limite do dia:

- **Como guardar:** rode `guardar-chave.ps1 -AbrirPagina -Outra` e siga o passo 5 do `PRIMEIRO-USO.md`, que traz a mensagem para a pessoa. A chave vai para a próxima vaga (`GEMINI_API_KEY_2` até `_9`), sem passar pelo chat. Da décima em diante, a própria pessoa põe uma por linha no arquivo `%LOCALAPPDATA%\respostas-estruturadas\chaves-gemini.txt`.
- **O limite é do projeto do Google, e não da chave:** chaves de projetos diferentes somam, e duas do mesmo projeto dividem a mesma cota. Os termos das APIs do Google proíbem tentar contornar os limites: a pessoa guarda as chaves que já tem; não sugira abrir contas ou projetos para ganhar cota, e não crie conta nem chave por ela. Para muito mais volume, o caminho do Google é ativar a cobrança.
- **A ordem:** o mesmo modelo em todas as chaves, para a voz não mudar no meio do vídeo; só quando nenhuma tem mais cota dele entra o próximo modelo da lista. Uma chave inválida, vencida ou bloqueada sai da vez, e a próxima assume com o mesmo modelo. Quando o erro é do modelo, o comando passa para o próximo modelo.
- **Antes de dizer que a cota acabou, olhe todas as chaves:** `audio\gerar_audio_gemini.ps1 -Roteiro <roteiro.json> -Saida <pasta> -Planejar` mostra, sem gastar pedido, o uso de cada chave por modelo e quantos pedidos sobram.
- **A chave nunca aparece** no chat, em log nem no roteiro: o que circula é o rótulo ("a chave 2 assumiu"). Esgotadas todas, pare e pergunte à pessoa; nunca troque de provedor.

## As peças

| Peça | O que faz |
| --- | --- |
| `conferir.ps1` | Diagnóstico do computador e da chave; termina em `PRONTO` ou `FALTA: ...` |
| `guardar-chave.ps1` | Abre a página da chave (`-AbrirPagina`) e uma janela onde a pessoa cola a chave, que não passa pelo chat; com `-Outra`, guarda mais uma |
| `INSTALAR.cmd` | A mesma instalação para quem não tem o Claude Code, com dois cliques (chama o `instalar.ps1 -Completo`, que pergunta pelo teclado e recusa rodar num agente) |
| `instalar.ps1` | Sem opções, leva do zero até pronto: instala ou atualiza a skill no Claude Code e no Codex, o PowerShell 7, a conferência e a janela da chave, sem perguntar nada, e traz as mensagens prontas para a pessoa. `-BoasVindas` faz o vídeo de boas-vindas; `-SoCopiar` só copia. Roda no PowerShell que vem no Windows |
| `PRIMEIRO-USO.md` e `primeiro-uso.roteiro.json` | O roteiro da primeira vez e o vídeo de boas-vindas |
| `publicar.ps1` | O comando único: confere o roteiro e chama as outras peças |
| `gerar_pdf.ps1`, `modelo.html` | O roteiro vira o PDF pelo Edge, sem abrir janela |
| `audio\` | A voz do Gemini: gerar, conferir pela transcrição e converter para M4A |
| `video\` | O vídeo, só com o Windows; a voz do MP4 é conferida contra o áudio |
| `testar.ps1` | Confere o fluxo sem usar a API (uns 2 minutos) |

## O que o computador precisa ter

Windows 10 ou 11, PowerShell 7 (`pwsh`; o `instalar.ps1` instala pela Microsoft Store, sem administrador), o Edge (já vem no Windows), o Claude Code ou o Codex e uma conta Google para a chave grátis do Gemini. O `conferir.ps1` diz o que falta.
