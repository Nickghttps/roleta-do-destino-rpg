# Roleta do Destino RPG

Jogo completo de RPG para Roblox, em português brasileiro. O jogador nasce,
escolhe uma cidade inicial, vai até a **Roleta do Destino** e faz **UM único
sorteio, para sempre**: a roleta decide a **raridade**, a **classe** e a
**força** do personagem. Não existe reroll no jogo hoje — o resultado é salvo
no DataStore e carregado em todo login. O objetivo é treinar, subir no
ranking de Poder, libertar as regiões, derrotar o Rei Sombrio Malachar no
topo da Torre do Poder e se tornar a **Lenda Viva**.

> **Versão:** 1.0 — entregue em 11 de dezembro de 2026.
> **Código:** 73 arquivos `.lua`, ~29.700 linhas, todos validados com
> `luaparse` (Lua 5.1). **Não testado dentro do Roblox Studio** — a
> validação feita aqui foi só de sintaxe; o primeiro teste em jogo deve
> seguir o passo a passo do `GUIA_PUBLICACAO.md`.

---

## 1. A história de Aethelgard

Há cem anos, o **Rei Sombrio Malachar** tomou o topo da **Torre do Poder** —
a torre que decide quem é o mais forte do mundo — e espalhou monstros pelas
cinco regiões. A deusa **Fortuna** criou a Roleta do Destino: todo herói
nasce, gira a roleta **uma única vez** e recebe raridade, classe e força. O
destino não se repete. Na praça central fica o **Quadro do Ranking**, um
monumento mágico que mostra o Poder de cada herói. O objetivo do jogador:
treinar, subir no ranking, libertar as cinco regiões, derrotar Malachar e
se tornar a **Lenda Viva** no topo do ranking. O **Dragão Ancião** guarda a
chave da torre.

**NPCs da vila:** Elder Maro (guardião do Ranking e mestre de quests),
Grom (ferreiro dos campeões), Lia (alquimista), Barto (comerciante) e
Zé do Escambo (colecionador de relíquias). Na vila também fica **Yuki, a
Estilista** (loja de cosméticos) e o **Mercador de Frutas** (perto do Porto
dos Corsários).

## 2. Fluxo do primeiro login

1. O jogador entra e vê a **tela de escolha da cidade inicial** (7 cidades).
2. Nasce na praça da cidade escolhida.
3. Vai até a roleta da praça e faz o **sorteio único** (raridade + classe +
   atributos). A roleta tem animação e, se sair Épico, Lendário ou Mítico,
   todo o servidor vê a celebração (banner com o nome do jogador, a
   raridade na cor dela, fanfarra, partículas e efeito de tela).
4. A partir daí: quests, monstros, dungeons, duelos, eventos, guildas e a
   subida no ranking.

## 3. As 7 cidades iniciais

| Cidade | Bioma | Posição | Clima |
|---|---|---|---|
| Aethelgard (capital) | Planície | (0, 0) | Verde |
| Vila Verdejante | Floresta | (0, -200) | Verde, pólen |
| Vila Areia | Deserto | (250, -100) | Areia |
| Vila Neve | Gelo | (-250, -100) | Neve |
| Vila Bruma | Pântano | (0, 250) | Chuva |
| Vila Brasa | Vulcão | (250, 200) | Brasas |
| Porto dos Corsários | Mar (pirata) | (-275, 225) | Mar, navios, ilhas |

Cada cidade tem praça própria com roleta, 3 construções e 3 NPCs. Caminhos
ligam as cidades; entre elas há pontos de interesse: acampamento, ruínas,
Lago Espelho e a **Torre do Poder** (0, 0, -380).

## 4. Raridades e classes

**Raridades do personagem** (a roleta): Comum 50% (x1.0), Incomum 25%
(x1.25), Raro 15% (x1.6), Épico 7% (x2.1), Lendário 2,5% (x2.8), Mítico
0,5% (x4.0). A raridade limita as classes possíveis: Comum só pode
Guerreiro, Mago ou Arqueiro; Raro abre Assassino e Paladino; Épico abre
Druida e Necromante; Lendário abre Berserker; Mítico pode ser qualquer
classe.

**Classes (8):** Guerreiro, Mago, Arqueiro, Assassino, Paladino,
Necromante, Druida, Berserker — cada uma com visual próprio (cores,
acessórios e arma de partes), 3 habilidades + 1 ultimate.

**Poder:** `Vida/10 + Dano×3 + Defesa×2 + Velocidade + Sorte×2`
(arredondado). Os atributos base são sorteados uma vez (±10%) e
multiplicados pela raridade.

## 5. Mapa de arquivos

Os arquivos já estão organizados pelo local do Roblox Studio. O
`GUIA_PUBLICACAO.md` explica onde colar cada um.

### ReplicatedStorage/Shared (módulos de dados, usados por cliente e servidor)

| Arquivo | O que é |
|---|---|
| `Balanceamento.lua` | **Único lugar com números de balanceamento** (ver §11) |
| `Raridades.lua` | Raridades do personagem (pesos e multiplicadores vêm do Balanceamento) |
| `Classes.lua` | 8 classes, atributos base, 3 habilidades + ultimate por classe |
| `Itens.lua` | 45 itens em 8 raridades (armas, armaduras, poções, acessórios, materiais) |
| `Inimigos.lua` | Monstros por bioma, elites, mini-chefes, chefes de dungeon |
| `Cidades.lua` | 7 cidades iniciais (posição, bioma, cor) |
| `Cosmeticos.lua` | 16 cosméticos estilo anime (partes 3D + Shirt/Pants opcionais) |
| `Frutas.lua` | 13 Frutas do Poder (ver §8) |
| `Musicas.lua` | Tabela de trilhas por bioma, combate e chefe (IDs = 0, ver §14) |
| `Util.lua` | Funções úteis compartilhadas |

### ReplicatedStorage/WorldBuilder

| Arquivo | O que é |
|---|---|
| `WorldBuilder.lua` | Constrói o mundo inteiro em tempo de execução (~1.040 partes): praças, vila, 5 zonas, região pirata, portais de dungeon, arenas no céu, Torre do Poder, iluminação e clima |

### ServerScriptService

| Arquivo | O que é |
|---|---|
| `Main.server.lua` | Ponto de entrada: cria os remotes, o EventoAbate, constrói o mundo, liga os Services, trata entrada/saída de jogadores, implementa usar/equipar item |

### ServerScriptService/Services (cada Service tem seu `*Init.server.lua`, que liga sozinho)

| Arquivo | O que é |
|---|---|
| `DataService.lua` | Dados do jogador (DataStore `RoletaDoDestinoRPG_v1`), AtributosBase, recálculo, autosave |
| `RouletteService.lua` | Sorteio único (`SortearDestinoPuro` reutilizável), visual da classe, anúncio de sorteio raro |
| `CombatService.lua` | Combate corpo a corpo/à distância/magia, XP/níveis, drops, killstreak, críticos, spawn de monstros/elites/mini-chefes |
| `NPCService.lua` | 5 NPCs da vila (diálogos da história, prompts) |
| `ShopService.lua` | Lojas (ferreiro, poções, geral), compra/venda/troca |
| `QuestService.lua` | 47 quests em cadeias (q1–q40 + Q1–Q7) |
| `DungeonService.lua` | 4 dungeons (Caverna, Templo, Castelo, Dragão): ondas + chefe + loot |
| `RankingService.lua` | Ranking de Poder (OrderedDataStore) + Quadro físico na praça |
| `RerollService.lua` | Reroll pago por Robux — **desligado** (ver §9) |
| `CosmeticoService.lua` | Loja da Yuki, equipar cosméticos, loja rotativa, teste de 30s, vitrine |
| `PasseService.lua` | Passe de batalha (20 níveis, trilha grátis + premium travada) |
| `CidadeService.lua` | Escolha e teleporte da cidade inicial |
| `DuelService.lua` | Duelos 1v1 por convite + filas 2v2, 5v5 e 10v10 com ranking por modo |
| `EventService.lua` | Chefe mundial (1h), invasão (30min), XP em dobro (2h), torneio (6h) |
| `ChestService.lua` | Baús de tesouro (5 min, máx. 5) |
| `DailyRewardService.lua` | Recompensa diária de 7 dias |
| `GuildService.lua` | Guildas: criar/entrar, cargos, chat, quests, chefe, ranking |
| `FrutaService.lua` | Frutas do Poder: drops do mar, Mercador de Frutas, habilidade (tecla 5) |
| `PvPService.lua` | PvP aberto, zonas seguras e **Zona Hardcore** (ver §10) |
| `AntiCheatService.lua` | Anti auto-farm: detecção + shadowban + log (ver §13) |
| `ConfigGraficosService.lua` | Gráficos Baixo/Médio/Alto/Ultra (salvo por jogador) |
| `ConfigMobileService.lua` | Configuração só de celular (botões, câmera, interface, gráficos) |
| `MusicaService.lua` | Volume/mudo da trilha sonora (salvo por jogador) |

### StarterPlayer/StarterPlayerScripts (cliente)

`ClientMain` (principal: dados, prompts, teclas, roleta, diálogo, botão de
sair da dungeon), `RouletteUI`, `HUD`, `ShopUI`, `QuestUI`, `InventoryUI`,
`RankingUI`, `AnuncioSorteio`, `CidadeUI`, `RerollUI`, `CosmeticosUI`,
`PasseUI`, `DuelUI`, `EventUI`, `DanoFlutuante`, `RecompensaDiariaUI`,
`GuildUI`, `FrutaUI`, `PvPUI`, `ConfigGraficos`, `ConfigGraficosUI`,
`MobileControls`, `ConfigMobileUI`, `MusicService`, `MusicUI`.

### Artes (`artes/`)

- `icone-512.png` (512×512) — ícone do jogo: roleta dourada com espada e cajado.
- `thumbnail-1280.png` (1280×720) — thumbnail: três heróis diante da roleta gigante.
- `emblemas/` — 8 emblemas de classe (256×256): guerreiro, mago, arqueiro, assassino, paladino, necromante, druida, berserker.

## 6. Quests — 47 no total, em cadeias

- **Cadeia principal (q1–q12):** primeiros passos, monstros, coletas, exploração e dungeons, terminando com o título **Lenda Viva**.
- **A Praga Goblin (q13–q17, Floresta)** → **O Selo Perdido (q18–q22, Deserto)** → **O Guardião Congelado (q23–q27, Gelo)** → **A Maldição da Bruxa (q28–q32, Pântano)** → **A Chave do Dragão (q33–q37, Vulcão)** → **A Torre do Poder (q38–q40):** subir no ranking, abrir o portão com a chave e derrotar Malachar (q40: 5.000 ouro + espada lendária + título Lenda Viva). A cadeia final usa o chefe `rei_sombrio` como representação de Malachar — se um inimigo `malachar` for criado depois, basta trocar o Alvo da q40.
- **Q1–Q7:** as 7 quests do quadro de quests do cliente (compatíveis com o servidor).
- A cadeia pirata ("Os Corsários do Mar Cinzento", q41–q44) ficou como **pendência** para depois.

## 7. Itens — 8 raridades

| # | Raridade | Cor | Mult. | Nv mín. | Zona mín. |
|---|---|---|---|---|---|
| 1 | Comum | cinza | 1.0 | 1 | Floresta |
| 2 | Incomum | verde | 1.25 | 3 | Deserto |
| 3 | Raro | azul | 1.6 | 6 | Gelo |
| 4 | Épico | roxo | 2.1 | 10 | Pântano |
| 5 | Lendário | laranja | 2.8 | 15 | Vulcão |
| 6 | Mítico | rosa | 4.0 | 20 | Vulcão |
| 7 | Divino | dourado | 6.0 | 30 | Dragão |
| 8 | Supremo | branco | 9.0 | 40 | Dragão |

Liberação progressiva: um item só pode ser comprado ou dropado quando o
jogador alcançou o nível mínimo (e a zona mínima, quando existir).
`Balanceamento.ItemDesbloqueado(item, nivelJogador, zonaAtualId)` responde
isso. Itens Divinos: Espada/Armadura Divina de Aethelgard. Itens Supremos:
Espada/Armadura Suprema do Guardião e Espada Suprema de Malachar — ver §10.

## 8. Frutas do Poder (poderes inspirados em anime, nomes originais)

13 frutas com habilidade ativa (tecla 5) e passivo. Conseguem-se com drop
de 2% dos monstros marinhos ou comprando do Mercador de Frutas (3 frutas
por vez, estoque muda a cada 5 min). Só 1 poder por vez — usar outra fruta
substitui o poder.

| Fruta | Conceito genérico de inspiração | Raridade |
|---|---|---|
| Fruta Elástica | poder de borracha | Raro |
| Fruta Chama Rubra | poder de fogo | Raro |
| Fruta Gelo Eterno | poder de gelo | Épico |
| Fruta Luz Celeste | poder de luz | Mítico |
| Fruta Tremor Terrestre | poder de terremoto | Lendário |
| Fruta Sombra Viva | poder de sombra | Lendário |
| Fruta Relâmpago Azul | poder de relâmpago | Épico |
| Fruta Vendaval | poder de vento | Incomum |
| Fruta Peso do Mundo | poder de gravidade | Épico |
| Fruta Espelho da Mente | poder de ilusão | Raro |
| Fruta Maré Vermelha | poder de sangue | Épico |
| Fruta Sussurro da Selva | poder de plantas | Incomum |
| Fruta Pele de Aço | poder de metal | Incomum |

Os passivos das frutas ainda são só texto — a integração dos bônus ao
`CombatService` ficou como trabalho futuro (ver `hidden_files/notas-frutas.md`).

## 9. Reroll no futuro + monetização por Robux (tudo DESLIGADO)

O sorteio inicial é único e gratuito. O reroll pago está **preparado no
código, mas desligado** — nada cobra Robux hoje.

### Como ativar a "Nova Chance na Roleta" depois

1. No **Creator Dashboard** (create.roblox.com) → seu jogo → **Monetization
   → Developer Products** → **Create a Developer Product** → nome "Nova
   Chance na Roleta", preço sugerido **99 Robux**, descrição curta.
2. Copie o **ID** do produto criado.
3. Em `ServerScriptService/Services/RerollService.lua`, troque a constante
   `PRODUTO_NOVA_CHANCE_ID = 0` pelo ID copiado.
4. Pronto: o botão "🎲 Nova chance" (que hoje mostra "em breve") passa a
   abrir a compra; ao confirmar, o `ProcessReceipt` concede 1 chance e o
   `RF_UsarNovaChance` sorteia um novo destino com a mesma fórmula do
   sorteio inicial. Detalhes em `hidden_files/notas-monetizacao.md` e
   `hidden_files/notas-reroll-futuro.md`.

**Fonte única das chances:** hoje existem dois lugares — o DataStore
próprio `RerollChances_v1` (usado pelo `RerollService`, ativo) e o campo
`RerollsDisponiveis` no `DataService` (reservado, com a função
`ConcederReroll`, sem chamadas). Ao ativar a venda, o passo 1 é unificar:
fazer o `ProcessReceipt` conceder via `DataService.ConcederReroll` e o
`RF_UsarNovaChance` consumir `RerollsDisponiveis`. O caminho exato em 4
passos está em `hidden_files/notas-reroll-futuro.md`.

### Outros produtos Robux (também desligados, IDs = 0)

- **Cosméticos:** 10 compráveis com ouro (funcionam) e 6 por Robux
  (desligados). IDs em `Cosmeticos.lua` / `CosmeticoService.lua`. Para
  ativar, crie os Developer Products e cole os IDs. Shirts/Pants reais
  exigem assets enviados ao Roblox: os cosméticos são feitos de partes
  3D (chapéus, capas, auras, armas decorativas) e funcionam sem upload;
  para usar Shirt/Pants, cole os IDs na tabela `Cosmeticos.lua`
  (`ShirtId`/`PantsId`, hoje 0).
- **Passe de batalha premium:** `PASSE_PREMIUM_PRODUTO_ID = 0` em
  `PasseService.lua`. Mesmo processo: criar o produto e colar o ID.
- **Loja rotativa:** 4 cosméticos em destaque trocam a cada 6h, com selo
  "⏰ TEMPO LIMITADO" e 10% de desconto no ouro.
- **Vitrine:** 3 manequins com os cosméticos mais raros perto da loja da
  Yuki + aba "Vitrine" na loja.
- **Teste antes de comprar:** botão "👀 Testar por 30s" equipa o
  cosmético temporariamente.
- **Prova social:** anúncios de sorteio raro para todo o servidor, roupas
  raras visíveis nos outros jogadores e o passe com recompensas visuais.

## 10. Zona Hardcore — Abismo de Malachar (risco total)

> ⚠️ **A Zona Hardcore é o ÚNICO lugar do jogo onde dropa o item da
> última raridade (Supremo).** Nenhum outro lugar dropa item Supremo —
> nem loja, nem outra dungeon, nem outro monstro. O drop é de **0,1%**
> por chefe/monstro forte da zona, e o item é muito forte (ex.: Espada
> Suprema do Guardião, Dano 250; Espada Suprema de Malachar, Dano 280).

- **Entrada:** portal na vila com placa de aviso ("aqui você perde tudo
  se morrer" + "único lugar do item Supremo") e os requisitos visíveis:
  **40 horas de jogo ativo + nível 30**. O requisito está nas constantes
  `HORAS_PARA_HARDCORE = 40` e `NIVEL_MINIMO_HARDCORE = 30` no topo do
  `PvPService.lua`.
- **As 40 horas:** o tempo conta apenas enquanto o jogador está **ativo**
  (movimento, habilidade ou abate); 5 minutos parado = AFK e não conta.
  Salvo no DataStore `TempoJogo_v1`.

> ⚠️ **Nota importante sobre as 40 horas:** "40 horas direto" numa única
> sessão não é humanamente viável — por isso a implementação conta **40
> horas de tempo ativo de jogo acumulado** (várias sessões somadas, sem
> AFK). Se quiser outro critério (por exemplo, 40h em menos sessões, ou
> outro número), basta mudar a constante `HORAS_PARA_HARDCORE` — ou
> mudar a regra de contagem no `PvPService.lua`.

- **Morrer na Zona Hardcore = PERDE TUDO:** itens, ouro e o personagem
  (morte permanente naquela zona). Depois, o jogador cria um personagem
  novo e roda a roleta de novo. Isso vale **só** nessa zona.
- **PvP totalmente aberto lá dentro:** qualquer um pode matar qualquer
  um (players e monstros). Os monstros são elites e mini-chefes de nível
  máximo (Senhor da Lava, Dragão Ancião, Bruxa Anciã, Rei Sombrio).
- A zona é uma arena no céu (y=800), visual sombrio/épico (chão escuro,
  lava, ossos, luz vermelha, trono de Malachar), com portal de saída de
  volta à vila.
- Isso **não quebra a venda de reroll por Robux**: o reroll "grátis" pela
  morte só existe depois de 40h de farm e custando tudo que o jogador
  tem.

**Penalidade de morte normal (fora da Zona Hardcore):** ainda **pendente
de decisão**. O módulo está pronto em `PvPService.lua` com a constante
`MODO_PENALIDADE = "nenhuma"` e as três funções implementadas —
`perder_tudo`, `perder_itens_ouro` (perde itens e ouro, mantém personagem
e sorteio) e `perder_parte_itens` (perde 30% dos itens). Basta trocar a
constante quando a decisão chegar. **PvP aberto fora das cidades** já
funciona: as 7 cidades são zonas seguras (raio 60 studs); fora delas,
qualquer jogador pode atacar outro (validação no servidor, dano
calculado no servidor).

## 11. Como rebalancear (código aberto para mudanças)

**Não há número mágico de balanceamento espalhado pela lógica.** Tudo vive
em `ReplicatedStorage/Shared/Balanceamento.lua`:

| Quero mudar... | Tabela |
|---|---|
| Chance de cada raridade na roleta | `ROLETA[i].Peso` (soma = 100) |
| Força de cada raridade de personagem | `ROLETA[i].Multiplicador` |
| Atributos base de uma classe (nv 1) | `CLASSES.AtributosBase[Classe]` |
| Quanto se ganha por nível | `CLASSES.CrescimentoPorNivel` (+15 VidaMax, +5 ManaMax, +2 Dano, +1 Defesa) |
| Fórmula do Poder | `CLASSES.FormulaPoder` |
| Cor, multiplicador e travas de uma raridade de item | `ITENS.Raridades` (8 raridades) |
| Fração de venda / ouro inicial | `ECONOMIA` |
| Vida/dano/XP/ouro de monstro por zona (alvo) | `MONSTROS.PorZona[Zona]` |
| Força de elite / mini-chefe / chefe | `MONSTROS.Elite`, `MONSTROS.MiniChefe`, `MONSTROS.ChefeDungeon` |
| Respawn | `MONSTROS.Respawn` (comum 10s, elite 60s, mini-chefe 180s) |
| XP por nível, crítico, drop, cooldowns | `COMBATE` |
| Timers de eventos | `EVENTOS` |
| Zona Hardcore (chance Supremo, nível mínimo) | `ZONA_HARDCORE` |
| Curva de poder alvo | `CURVA_PODER` |

Fora do módulo (por decisão): dano/custo/cooldown de cada **habilidade**
(ficam em `Classes.lua`, pois são por habilidade) e cores das raridades de
personagem (apresentação, em `Raridades.lua`). O mapa completo está em
`hidden_files/notas-balanceamento.md`.

## 12. Números-alvo de balanceamento

- **Jogador:** com itens e progressão, até **~10.000 de vida** no fim do
  jogo. O crescimento por nível é multiplicado pela raridade do jogador
  (Mitico x4: +60 VidaMax/nível). Estimativa atual: Berserker Mítico nv
  40 + Armadura Suprema fica em ~4.000–5.000 de VidaMax — se passar de
  10.000 ou ficar longe, ajuste `CLASSES.CrescimentoPorNivel` no
  Balanceamento; nunca infle os monstros para compensar.
- **Mini-chefes:** vida de **5x a 10x** a de um monstro comum da zona,
  nunca 50x (Rei Slime 250, General Escorpião 700 — corrigidos). Elites:
  2x–5x. Chefes de dungeon: 5x–10x.
- **Monstros por zona:** Floresta nv 1–5, Deserto 6–10, Gelo 11–15,
  Pântano 16–20, Vulcão 21–28, Dragão (alvo futuro) 29–50.

## 13. Anti-cheat (anti auto-farm)

Todo dano, XP, ouro e loot são calculados **no servidor** — o cliente só
envia o número da habilidade. O `AntiCheatService` detecta padrões de
auto-farm no servidor: inputs regulares demais (variação < 50 ms por 20+
usos), velocidade de kill impossível (> 40 abates/minuto) e movimento
impossível (> 60 studs/s). Com 2+ sinalizações, o jogador entra em
**shadowban**: continua jogando e matando monstros, mas **não ganha XP,
ouro nem itens** — nada. Cada detecção vai para o log (DataStore
`AntiCheatLog_v1` + `warn()` no servidor) para revisão manual. Ninguém é
banido ou expulso automaticamente; um administrador reverte com
`AntiCheatService.DesmarcarJogador(player)` no console do servidor.
Limites ajustáveis no topo do `AntiCheatService.lua`. A auditoria completa
(o que já é server-side e os 4 pontos de confiança no cliente que restam)
está em `hidden_files/notas-anticheat.md`.

## 14. Trilha sonora

`Musicas.lua` tem a tabela por bioma (8), combate e chefe (10). **Todos
os `AudioId` começam em 0** ("sem música configurada") — nenhum ID foi
inventado; o jogo fica em silêncio até o usuário colar IDs reais. O
`MusicService.client.lua` troca a trilha automaticamente pela região do
jogador, entra em modo combate por 8s após atacar e prioriza a trilha do
chefe por perto (80 studs), com fade de 1s. Volume e mudo ficam no botão
"🔊 Música". **Para colocar música:** envie seus áudios (ou use áudios da
biblioteca do Roblox) e cole os IDs na tabela `Musicas.lua`. As músicas
devem ser **originais ou licenciadas — nada de música com copyright**.
Passo a passo em `hidden_files/notas-musica.md`.

## 15. Mobile e gráficos

- **Mobile de verdade:** controles de toque (botão grande de ataque + 4
  botões de habilidade + botão de poder da fruta), câmera por arrastar com
  sensibilidade ajustável, interface com escala e **configuração só para
  celular** (tamanho dos botões, sensibilidade da câmera, escala da
  interface, qualidade gráfica própria), separada da de PC. O jogo
  detecta o dispositivo (`TouchEnabled`) e aplica o perfil certo.
- **Gráficos (PC):** níveis Baixo/Médio/Alto/Ultra no botão "⚙️ Gráficos"
  — Baixo desliga sombras, partículas pesadas e pós-processamento.
  Salvo por jogador.

## 16. Duelos, guildas e eventos

- **Duelos:** 1v1 por convite (arena y=600) e filas **2v2, 5v5 e 10v10**
  (times balanceados por Poder, arena y=700, ranking **por modo**).
- **Guildas:** criar/entrar (1.000 ouro), cargos Líder/Oficial/Membro,
  convites, chat da guilda, nível 1–5 com benefícios (+5% ouro em quests
  e +5 vagas por nível), 5 quests compartilhadas, chefe da guilda
  (1×/hora, só o líder) e ranking de guildas.
- **Eventos:** chefe mundial a cada 60 min, invasão de monstros a cada
  30 min, XP em dobro (20 min a cada 2h), torneio a cada 6h, baús a cada
  5 min, killstreaks (3/5/10), números de dano flutuantes, críticos e
  recompensa diária de 7 dias.

## 17. Conteúdo original — nada de copyright

**Todo o conteúdo do jogo é original e apenas inspirado em estética de
anime, sem uso de propriedade intelectual de terceiros.** Nomes,
personagens, lugares e poderes foram criados por nós: nada de Naruto,
Goku, One Piece, Demon Slayer, Jujutsu Kaisen ou qualquer outra obra —
nem nomes, nem personagens, nem frases, nem imagens copiadas. Termos
genéricos de arquétipo (ninja, samurai, kimono, dragão, maldição como
palavra comum) são permitidos. A cidade "Vila Folha" foi renomeada para
"Vila Verdejante" por lembrar Konoha; a habilidade "Fúria do Titã" virou
"Fúria Colossal". As músicas também devem ser originais ou licenciadas.

## 18. Pendências conhecidas e próximos passos

1. **Testar no Roblox Studio** (nunca foi rodado em jogo) — seguir o
   `GUIA_PUBLICACAO.md` e o checklist do §19.
2. **Decidir a penalidade de morte normal** (fora da Zona Hardcore) e
   trocar `MODO_PENALIDADE` no `PvPService.lua`.
3. **Cadeia pirata** (q41–q44, "Os Corsários do Mar Cinzento") — não foi
   feita; está documentada como pendência.
4. **Passivos das Frutas do Poder** ainda são só texto — integrar os
   bônus ao `CombatService` (ver `notas-frutas.md`).
5. **Reroll pago / cosméticos Robux / passe premium:** criar os Developer
   Products e colar os IDs (ver §9).
6. **Músicas:** colar os IDs de áudio em `Musicas.lua` (ver §14).
7. **Unificar as chances de reroll** (`RerollChances_v1` ×
   `RerollsDisponiveis`) ao ativar a venda (ver §9).
8. **`RF_UsarNovaChance` devolve o destino sorteado mas não o aplica** —
   aplicar (trocar Raridade/Classe/Atributos/Poder e reaplicar o visual)
   é trabalho de ativação, documentado em `notas-monetizacao.md`.
9. **RouletteUI se abre sozinha ~1s após carregar** — a CidadeUI esconde
   a roleta até a escolha da cidade terminar; o ideal futuro é a
   RouletteUI não se auto-abrir.
10. **Contagem de partes do mundo: ~1.040** (meta era ~900) — se o jogo
    ficar pesado, cortar decoração (sugestões em `notas-cidades.md`).
11. **Malachar** não existe como inimigo próprio — a q40 usa o
    `rei_sombrio` como representação dele.
12. **Chefe da Zona Hardcore:** não há um chefe exclusivo com Id próprio
    — o PvPService usa Senhor da Lava, Dragão Ancião, Bruxa Anciã e Rei
    Sombrio.

## 19. Checklist do primeiro teste no Studio

1. Seguir o `GUIA_PUBLICACAO.md` e abrir o jogo com 2 jogadores (ou 1 +
   o emulador).
2. Escolher a cidade inicial → nascer na praça → girar a roleta →
   confirmar que o sorteio só acontece uma vez (sair e entrar de novo:
   a roleta não pode girar de novo).
3. Falar com os 5 NPCs, comprar/vender na loja, aceitar e concluir uma
   quest, entrar numa dungeon pelo portal e sair pelo botão "🚪 Sair da
   dungeon".
4. Matar monstros em 2 biomas e confirmar XP, ouro e drops.
5. Abrir o ranking (botão 🏆) e confirmar que o Quadro na praça mostra o
   top 5.
6. Testar no celular (emulador mobile do Studio): botões de toque e a
   configuração "📱 Celular".
7. Olhar o console do servidor (`Output`): não pode haver erros em
   vermelho na inicialização. Se algum Service falhar no `Init`, o Main
   avisa com `[Main] ... .Init falhou`.
