# Guia de publicação — Roleta do Destino RPG

Passo a passo para colocar o jogo no ar no Roblox Studio e publicar.
Tempo estimado: 5–10 minutos pelo caminho rápido (arquivo pronto) ou 30–60 minutos copiando script por script.

> Você precisa de uma **conta Roblox** com acesso ao Roblox Studio
> (gratuito, baixe em roblox.com/create). Nenhum passo aqui custa Robux.

---

## Caminho rápido — abrir o arquivo pronto (recomendado)

Na mesma pasta deste guia está **`Roleta-do-Destino-RPG.rbxlx`**: o lugar
inteiro já montado, com Baseplate, SpawnLocation e os **73 scripts** nos
lugares certos (14 Scripts, 25 LocalScripts e 34 ModuleScripts). Não precisa
copiar nada na mão.

1. Baixe `Roleta-do-Destino-RPG.rbxlx` para o PC.
2. Abra o arquivo com o **Roblox Studio** (dois cliques, ou **File → Open
   from File...** dentro do Studio).
3. Salve na sua conta: **File → Save to Roblox As...** → nome
   **"Roleta do Destino RPG"** → **Create**.
4. Ative o acesso à API (Passo 2 abaixo), teste (Passo 4), coloque ícone e
   thumbnail (Passo 5) e publique (Passo 6).

O `default.project.json` ao lado é o projeto do Rojo que gerou esse arquivo;
só serve se um dia você quiser sincronizar os scripts do PC com o Studio
pelo Rojo. Para publicar, o `.rbxlx` basta.

Os Passos 1 e 3 abaixo são o caminho manual, só para o caso de o arquivo
pronto não abrir.

## Passo 1 — Criar o lugar (5 min, caminho manual)

1. Abra o **Roblox Studio**.
2. Clique em **New** (Novo) → escolha o modelo **Baseplate** (o jogo
   constrói o mundo inteiro por código, sobre um Baseplate vazio — **não**
   use outro modelo com construções, para não duplicar o mapa).
3. Salve o lugar: **File → Save to Roblox As...** → dê o nome
   **"Roleta do Destino RPG"** → **Create**.
4. Deixe a janela do Studio aberta — é nela que você vai colar os scripts.

## Passo 2 — Ativar o acesso à API (DataStore) (2 min)

Sem isso, o sorteio único, o ranking, as guildas e os saves **não
funcionam** (o jogo cai para o modo de memória, e tudo se perde ao
reiniciar o servidor).

1. No Studio, vá em **Home → Game Settings** (Configurações do jogo).
2. Aba **Security** (Segurança).
3. Ligue **"Enable Studio Access to API Services"** (Permitir acesso do
   Studio aos serviços de API).
4. Clique em **Save**.

> Para o jogo **publicado** (não só no Studio), o acesso à API de
> DataStore já vem liberado por padrão. Essa configuração é só para
> testar no Studio.

## Passo 3 — Copiar os scripts para os lugares certos (20 min, caminho manual)

Os arquivos estão em `files/`, organizados pelo local do Studio. Para cada
arquivo `.lua`, crie o objeto correspondente no Studio e cole o conteúdo
**inteiro** (sem cortar nada):

### 3.1 ReplicatedStorage → Shared (módulos de dados)

1. No painel **Explorer**, clique com o botão direito em
   **ReplicatedStorage** → **Insert Object → Folder** → nome: `Shared`.
2. Para cada arquivo em `files/ReplicatedStorage/Shared/`:
   **botão direito na pasta Shared → Insert Object → ModuleScript**,
   renomeie para o nome do arquivo **sem o `.lua`** e cole o conteúdo:
   `Balanceamento`, `Cidades`, `Classes`, `Cosmeticos`, `Frutas`,
   `Inimigos`, `Itens`, `Musicas`, `Raridades`, `Util`.

### 3.2 ReplicatedStorage → WorldBuilder (o mundo)

1. Botão direito em **ReplicatedStorage** → **Insert Object → Folder** →
   nome: `WorldBuilder`.
2. Dentro dela, **Insert Object → ModuleScript** → nome: `WorldBuilder` →
   cole o conteúdo de `files/ReplicatedStorage/WorldBuilder/WorldBuilder.lua`.

### 3.3 ServerScriptService → Main

1. Botão direito em **ServerScriptService** → **Insert Object → Script**
   → nome: `Main` → cole o conteúdo de
   `files/ServerScriptService/Main.server.lua`.
   - O nome do arquivo no Studio tem que terminar em `.server.lua`? Não:
     o nome do objeto pode ser só `Main` — o Studio reconhece um Script
     comum. O sufixo `.server.lua` é só o nome do arquivo aqui fora.

### 3.4 ServerScriptService → Services (os sistemas)

1. Botão direito em **ServerScriptService** → **Insert Object → Folder**
   → nome: `Services`.
2. Para **cada** arquivo em `files/ServerScriptService/Services/`:
   - Terminado em `.lua` (sem `.server`): **ModuleScript** com o nome do
     arquivo sem o `.lua`.
   - Terminado em `.server.lua`: **Script** com o nome do arquivo sem o
     `.server.lua` (ex.: `RankingInit`).
   - Cole o conteúdo inteiro de cada um. São 36 arquivos (23 Services +
     13 Inits; os outros Services são ligados pelo `Main`). **Não pule
     nenhum** — cada `*Init.server.lua` liga o seu Service sozinho.

### 3.5 StarterPlayer → StarterPlayerScripts (cliente)

1. No Explorer, abra **StarterPlayer → StarterPlayerScripts**.
2. Para **cada** arquivo em
   `files/StarterPlayer/StarterPlayerScripts/`: **botão direito →
   Insert Object → LocalScript**, renomeie para o nome do arquivo sem o
   `.client.lua` (ex.: `ClientMain`, `HUD`, `RouletteUI`) e cole o
   conteúdo. São 25 arquivos.

### 3.6 Conferência rápida

No Explorer, você deve ter:

- `ReplicatedStorage/Shared` (10 ModuleScripts)
- `ReplicatedStorage/WorldBuilder/WorldBuilder` (1 ModuleScript)
- `ServerScriptService/Main` (1 Script)
- `ServerScriptService/Services` (23 ModuleScripts + 13 Scripts)
- `StarterPlayer/StarterPlayerScripts` (25 LocalScripts)

Se algum nome estiver errado (ex.: `Main.server` em vez de `Main`), o
jogo pode não ligar — os scripts se procuram pelos nomes exatos.

## Passo 4 — Testar no Studio (10 min)

1. Clique em **Play** (ou F5).
2. Siga o checklist do **§19 do README.md**: escolha da cidade, roleta
   (só uma vez), NPCs, loja, quest, dungeon, ranking.
3. Abra a aba **Output** (View → Output) e procure erros em vermelho.
   - `[Main] ... .Init falhou` = um Service não ligou; o nome do Service
     está na mensagem.
   - Erros de `DataStore` no Studio sem API liberada são esperados — o
     jogo usa o fallback em memória e avisa. Volte ao Passo 2.
4. Para testar com 2 jogadores: **Test → Clients and Servers → 2 Players
   → Start**. Assim dá para testar duelos, guildas e o anúncio de sorteio
   raro.

## Passo 5 — Colocar ícone e thumbnail (5 min)

1. No Studio: **Home → Game Settings → Basic Info**.
2. **Game Icon:** clique em **Upload** e envie `files/artes/icone-512.png`
   (512×512). O ícone aparece na página do jogo.
3. **Thumbnails:** em **Home → Game Settings → Thumbnails** (ou na página
   do jogo no site, em **⋯ → Configure this Place → Thumbnails**), envie
   `files/artes/thumbnail-1280.png` (1280×720) como imagem principal.
   - Dica: envie também uma captura de tela do jogo rodando no Studio
     como segunda thumbnail — jogadores clicam mais quando veem o jogo
     de verdade.
4. Os emblemas de classe (`files/artes/emblemas/`) são para usar onde
   quiser depois (ex.: imagem de Game Pass, post de divulgação, ou como
   `ImageLabel` nas interfaces — para isso, envie cada um como Decal no
   site do Roblox e use o ID gerado).

## Passo 6 — Publicar (2 min)

1. No Studio: **File → Publish to Roblox As...** → confirme o lugar
   criado no Passo 1 (ou crie um novo).
2. Na página do lugar no site (roblox.com), clique em **⋯ → Configure
   this Place → Access** e deixe **Public** (público) quando quiser que
   qualquer um entre. Enquanto testa, deixe **Private** e convide amigos
   pelo link.
3. Pronto — o jogo está no ar. Compartilhe o link da página do jogo.

## Passo 7 — Depois da publicação (opcional, quando quiser)

- **Reroll por Robux, cosméticos Robux e passe premium:** criar os
  Developer Products no Creator Dashboard e colar os IDs (passo a passo
  no **§9 do README.md**). Sem isso, tudo continua desligado e o jogo
  funciona 100% grátis.
- **Músicas:** enviar os áudios (ou usar a biblioteca do Roblox) e colar
  os IDs em `Musicas.lua` (ver **§14 do README.md**).
- **Decidir a penalidade de morte normal** e trocar `MODO_PENALIDADE` no
  `PvPService.lua` (ver **§10 do README.md**).
- **Atualizar o jogo:** edite os scripts no Studio e clique em
  **File → Publish to Roblox** de novo. Servidores já abertos com
  jogadores continuam na versão antiga até reiniciarem — para forçar a
  troca, no site do jogo use **Servers → Shutdown All Servers**.

## Problemas comuns

| Problema | Causa provável / solução |
|---|---|
| O mundo não aparece (só o Baseplate) | O `WorldBuilder` não foi colocado em `ReplicatedStorage/WorldBuilder/WorldBuilder` ou o `Main` falhou. Veja o Output. |
| A roleta não abre / o jogo não salva | API Services desligada (Passo 2) ou DataStore indisponível. Com API ligada, funciona. |
| Erro `Remotes não encontrado` no cliente | O `Main` não rodou (nome errado) ou um Service foi colocado no lugar errado. Confira o §3.6. |
| Um botão da interface não faz nada | O `*Init.server.lua` daquele sistema não foi criado (ex.: sem `RankingInit`, o ranking não liga). Confira o §3.4. |
| O jogo funciona, mas sem som | Normal: os IDs de música começam em 0. Cole os IDs em `Musicas.lua` (Passo 7). |
| Jogador fica preso na tela de escolha de cidade | A `CidadeUI` depende do `CidadeService` — confira se `CidadeInit` existe em Services. |
