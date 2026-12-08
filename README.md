# Respostas estruturadas

Uma skill para o **Claude Code** (e o Codex) que transforma uma resposta em **PDF com slides, áudio com a voz do Gemini e um vídeo** com as páginas avançando junto da fala, mais uma nota em Markdown. Também **narra uma apresentação que você já tem**: exporte o PDF e peça a voz por cima.

- **Para quê:** o checkpoint de uma spec, o fim de uma entrega, uma decisão, um assunto para revisar ouvindo, um deck para narrar.
- **Quanto custa:** **nada** além do Claude. A voz usa uma chave **grátis** do Google AI Studio, que qualquer conta Google (um Gmail) cria em um minuto. O plano grátis dá uns 40 pedidos de voz por dia (uns 10 em cada um dos 4 modelos), e um vídeo padrão gasta 1 ou 2: perto de 20 vídeos por dia.
- **Onde roda:** Windows 10 ou 11, no **Claude Code** (a aba **Code** do app do Claude) ou no Codex. O PDF sai pelo Edge, e o vídeo, pelo próprio Windows. No Chat e no Cowork, o Claude não roda programas no seu computador, e a skill não funciona lá.

## Como instalar

**Com dois cliques, sem terminal:**

1. [Baixe o ZIP](https://github.com/kaiosmacedo/respostas-estruturadas/archive/refs/heads/main.zip) e descompacte: botão direito no arquivo → **Extrair tudo** → **Extrair**.
2. Na pasta que abrir, entre em `respostas-estruturadas-main` e dê dois cliques em **`INSTALAR.cmd`**. Se o Windows perguntar, clique em **Executar**; no aviso azul ("O Windows protegeu o computador"), em **Mais informações** → **Executar assim mesmo**. O arquivo é um texto curto: dá para abrir no Bloco de Notas e ler antes. Se o computador da empresa bloquear de vez, use o caminho do Claude Code, abaixo.
3. Responda na janela que abrir (Enter é sim). Ela instala a skill e, se faltar, o PowerShell 7 (pela Microsoft Store, sem administrador), abre a página da chave grátis do Gemini para você colar ali mesmo, confere tudo e faz o vídeo de boas-vindas.

**Ou pelo Claude Code:** na aba **Code** do app do Claude (não no Chat nem no Cowork: lá o Claude não roda programas no seu computador), numa pasta qualquer, escreva:

> Instala esta skill para mim e siga o PRIMEIRO-USO.md dela: https://github.com/kaiosmacedo/respostas-estruturadas

**Combina com o [painel-obsidian](https://github.com/kaiosmacedo/painel-obsidian):** com `-CopiarPara` apontando para o cofre, a nota de cada resumo fica no Obsidian ao lado do PDF, do áudio e do vídeo, e entra na Home e no calendário do painel como qualquer nota.

Pelos dois caminhos, leva uns 10 minutos, e a chave não passa pelo chat. No fim, você vê o vídeo de boas-vindas, em que a própria skill se explica.

## Como pedir, depois de instalada

Em qualquer conversa, sem instalar de novo:

- "Me dá um output estruturado disso." O Claude já entende.
- "Fechei a spec: me dá o checkpoint em output estruturado."
- "Usa a skill de respostas estruturadas para resumir o que a gente fez hoje."
- "Narra esta apresentação: `C:\...\deck.pdf`."
- "Modo alto", quando vale ver melhor, com números e gráficos.
- Ou chame pelo nome: `/respostas-estruturadas`.

| Nível | Quando | Vídeo |
| --- | --- | --- |
| Padrão | O dia a dia: fechar, decidir, revisar | Até 2 min |
| Alto | Ver muito melhor: números, gráficos, comparação | Até 5 min |

## Bom saber

- **A chave é sua e fica no seu computador**, na variável `GEMINI_API_KEY`. Nunca cole a chave no chat.
- **A cota grátis** volta todo dia às 5h (horário de Brasília). Quando um modelo esgota, a skill passa sozinha para o próximo.
- A voz é a única parte que sai do computador: o PDF, os slides e o vídeo são montados nele.

## O que vem no pacote

| Arquivo | Para quê |
| --- | --- |
| `INSTALAR.cmd` | Instala com dois cliques: a skill, o PowerShell 7 se faltar, a chave e o vídeo de boas-vindas |
| `PRIMEIRO-USO.md` | O roteiro que o Claude segue na primeira vez |
| `SKILL.md` | O que o Claude lê a cada pedido |
| `instalar.ps1`, `conferir.ps1`, `guardar-chave.ps1` | Instalar, conferir o computador e guardar a chave |
| `publicar.ps1` e as pastas `audio` e `video` | O motor: roteiro → PDF, voz, vídeo e nota |
| `testar.ps1` | Confere o motor sem usar a API |
| `VERSAO.txt` | A versão deste pacote |
