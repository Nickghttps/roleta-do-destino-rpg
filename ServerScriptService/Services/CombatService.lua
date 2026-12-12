-- Local no Studio: ServerScriptService/Services/CombatService.lua
-- O que faz: todo o combate do jogo. Ataque básico por clique na arma da
-- classe (corpo a corpo, arco com projétil ou magia com projétil),
-- habilidades pelo RE_UsarHabilidade (com mana e cooldown), IA dos
-- inimigos (perseguir, atacar, morrer e renascer), XP e níveis, drops
-- de itens e o aviso de abate para quests e dungeons (EventoAbate).
--
-- Decisões de jogabilidade (detalhes em hidden_files/notas-sistemas.md):
-- a vida em combate usa o Humanoid do personagem; os atributos Vida e
-- VidaMax dos dados são os valores base do RPG e sincronizam com o
-- Humanoid no login e ao subir de nível. O dano sofrido é reduzido pela
-- Defesa do jogador. Inimigos comuns derrubam materiais da sua zona.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Classes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Classes"))
local Inimigos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Inimigos"))
local Itens = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Itens"))
local Util = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Util"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local CombatService = {}

-- Configuração do combate.
local ALCANCE_CORPO_A_CORPO = 8 -- studs
local ALCANCE_ATAQUE_INIMIGO = 4 -- studs
local DISTANCIA_PERSEGUICAO = 40 -- studs: além disso o inimigo não persegue
local TEMPO_RESPAWN = 10 -- segundos para o inimigo renascer no pad
local CHANCE_DROP = 0.25 -- 25% de chance de dropar um material ao morrer
local COOLDOWN_ATAQUE = 0.5 -- segundos entre ataques básicos

-- Classes que atacam de longe. As demais são corpo a corpo.
local CLASSES_DISTANCIA = {
	Mago = true,
	Arqueiro = true,
	Necromante = true,
	Druida = true,
}

-- Materiais que cada zona pode dropar quando um inimigo morre.
local DROPS_POR_ZONA = {
	["Floresta Verde"] = { "erva_cura", "minerio_ferro" },
	["Deserto"] = { "minerio_ferro", "erva_cura" },
	["Montanha de Gelo"] = { "cristal_gelo", "minerio_ferro" },
	["Pântano Sombrio"] = { "essencia_sombra", "erva_cura" },
	["Vulcão"] = { "escama_dragao", "cristal_gelo" },
	-- Mar (região pirata): drops dos monstros marinhos.
	["Mar"] = { "minerio_ferro", "escama_dragao", "essencia_sombra" },
}

-- Controle interno: cooldowns, bônus temporários e inimigos ativos.
local cooldownAtaque = {}
local cooldownHabilidade = {}
local bonusDano = {}
local inimigosAtivos = {}
local eventoAbate = nil
local remotes = nil

-- Killstreak: abates seguidos sem morrer, por UserId. Morrer zera.
local killstreak = {}

-- EventService e DuelService são carregados com preguiça (FindFirstChild
-- + pcall), para o CombatService não depender deles na hora de carregar:
-- o XP em dobro e o dano PvP só usam esses serviços se eles existirem.
local eventServiceCache = nil
local duelServiceCache = nil

-- Devolve true quando o XP em dobro está ativo (EventService). Se o
-- EventService não existir, o XP é normal.
local function EstaComXPEmDobro()
	if not eventServiceCache then
		local modulo = script.Parent:FindFirstChild("EventService")
		if modulo then
			local ok, servico = pcall(require, modulo)
			if ok then
				eventServiceCache = servico
			end
		end
	end
	if eventServiceCache and eventServiceCache.EstaComXPEmDobro then
		local ok, resultado = pcall(eventServiceCache.EstaComXPEmDobro)
		return ok and resultado == true
	end
	return false
end

-- Devolve o DuelService, se ele existir (para o dano PvP nos duelos).
local function ObterDuelService()
	if not duelServiceCache then
		local modulo = script.Parent:FindFirstChild("DuelService")
		if modulo then
			local ok, servico = pcall(require, modulo)
			if ok then
				duelServiceCache = servico
			end
		end
	end
	return duelServiceCache
end

-- AntiCheatService é carregado com preguiça (FindFirstChild + pcall),
-- para o CombatService não depender dele na hora de carregar: se ele
-- não existir, as recompensas são normais e o jogo não quebra.
local antiCheatServiceCache = nil

-- Devolve o AntiCheatService, se ele existir.
local function ObterAntiCheatService()
	if not antiCheatServiceCache then
		local modulo = script.Parent:FindFirstChild("AntiCheatService")
		if modulo then
			local ok, servico = pcall(require, modulo)
			if ok then
				antiCheatServiceCache = servico
			end
		end
	end
	return antiCheatServiceCache
end

-- Devolve true quando o jogador está marcado (shadowban): não ganha
-- XP, ouro nem itens.
local function JogadorMarcado(player)
	local servico = ObterAntiCheatService()
	if servico and servico.EstaMarcado then
		local ok, resultado = pcall(servico.EstaMarcado, player)
		return ok and resultado == true
	end
	return false
end

-- Multiplicador da raridade do jogador (para o crescimento por nível):
-- lido de Raridades.PorNome com preguiça; 1.0 se não existir.
local raridadesCache = nil
local function MultiplicadorRaridade(nomeRaridade)
	if not raridadesCache then
		local ok, modulo = pcall(function()
			return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Raridades"))
		end)
		if ok then
			raridadesCache = modulo
		end
	end
	if raridadesCache and raridadesCache.PorNome then
		local entrada = raridadesCache.PorNome[nomeRaridade]
		if entrada and entrada.Multiplicador then
			return entrada.Multiplicador
		end
	end
	return 1
end

-- Chance de crítico: 5% + Sorte × 0,5% (máximo 30%). Dano crítico ×2.
-- Devolve o dano final e se foi crítico.
local function AplicarCritico(player, dano)
	local foiCritico = false
	if player then
		local ok, dados = pcall(DataService.ObterDados, player)
		if ok and dados and dados.Atributos then
			local sorte = dados.Atributos.Sorte or 0
			local chance = math.min(30, 5 + sorte * 0.5)
			if math.random() * 100 < chance then
				foiCritico = true
				dano = dano * 2
			end
		end
	end
	return dano, foiCritico
end

-- Mostra o número de dano flutuante para todos os clientes, pelo
-- RE_DanoFlutuante (criado pelo EventInit). Se o evento não existir
-- ainda, nada acontece.
local function MostrarDanoFlutuante(jogador, posicao, valor, foiCritico)
	if not remotes then
		return
	end
	local evento = remotes:FindFirstChild("RE_DanoFlutuante")
	if evento then
		evento:FireAllClients(jogador, posicao, valor, foiCritico)
	end
end

-- XP necessário para sair do nível atual para o próximo.
function CombatService.XPParaProximoNivel(nivel)
	return 100 * nivel
end

-- Procura a zona de um inimigo pelo Id dele.
local function ZonaDoInimigo(inimigoId)
	for _, zona in ipairs(Inimigos.Zonas) do
		for _, id in ipairs(zona.Inimigos) do
			if id == inimigoId then
				return zona.Nome
			end
		end
	end
	return "Floresta Verde"
end

-- Adiciona um item ao inventário do jogador (empilha se já tiver).
local function AdicionarItem(player, dados, itemId, quantidade)
	quantidade = quantidade or 1
	for _, entrada in ipairs(dados.Inventario) do
		if entrada.Id == itemId then
			entrada.Qtd = entrada.Qtd + quantidade
			return
		end
	end
	table.insert(dados.Inventario, { Id = itemId, Qtd = quantidade })
end

-- Dano total do ataque básico: atributo Dano + bônus da arma equipada,
-- com o bônus temporário de habilidades, se houver.
local function DanoTotal(player, dados)
	local dano = dados.Atributos.Dano
	local armaId = dados.Equipado.Arma
	if armaId then
		local arma = Itens.BuscarPorId(armaId)
		if arma then
			dano = dano + (arma.Dano or 0)
		end
	end
	local bonus = bonusDano[player.UserId]
	if bonus and os.clock() < bonus.Ate then
		dano = math.floor(dano * bonus.Multiplicador + 0.5)
	end
	return dano
end

-- Sincroniza a vida do Humanoid com VidaMax dos dados do jogador.
function CombatService.SincronizarVida(player, dados)
	dados = dados or DataService.ObterDados(player)
	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	humanoid.MaxHealth = math.max(1, dados.Atributos.VidaMax)
	if humanoid.Health > humanoid.MaxHealth then
		humanoid.Health = humanoid.MaxHealth
	end
end

-- Dá XP ao jogador e sobe de nível quantas vezes for preciso.
-- Ao subir: +15 VidaMax, +5 ManaMax, +2 Dano, +1 Defesa, vida e mana cheias.
-- Com o XP em dobro ativo (EventService), o XP ganho é multiplicado por 2.
function CombatService.GanharXP(player, quantidade)
	local dados = DataService.ObterDados(player)
	if EstaComXPEmDobro() then
		quantidade = quantidade * 2
	end
	dados.XP = dados.XP + quantidade
	while dados.XP >= CombatService.XPParaProximoNivel(dados.Nivel) do
		dados.XP = dados.XP - CombatService.XPParaProximoNivel(dados.Nivel)
		dados.Nivel = dados.Nivel + 1
		-- Os bônus de nível vão para os atributos base e depois o total
		-- é recalculado (para o bônus não se perder ao trocar de item).
		DataService.GarantirAtributosBase(dados)
		local base = dados.AtributosBase
		-- Crescimento por nível multiplicado pela raridade do jogador
		-- (Balanceamento.CLASSES.CrescimentoPorNivel x multiplicador da
		-- raridade): fecha o gap da curva de poder rumo aos ~10.000 de
		-- vida no fim do jogo. Mitico (x4): +60 VidaMax por nível.
		local mult = MultiplicadorRaridade(dados.Raridade)
		base.VidaMax = base.VidaMax + 15 * mult
		base.ManaMax = base.ManaMax + 5 * mult
		base.Dano = base.Dano + 2 * mult
		base.Defesa = base.Defesa + 1 * mult
		DataService.RecalcularAtributos(dados, player.UserId)
		dados.Atributos.Vida = dados.Atributos.VidaMax
		dados.Atributos.Mana = dados.Atributos.ManaMax
		if remotes and remotes:FindFirstChild("RE_Notificar") then
			remotes.RE_Notificar:FireClient(player, "Você subiu para o nível " .. dados.Nivel .. "!")
		end
	end
	CombatService.SincronizarVida(player, dados)
	DataService.SalvarDados(player, dados)
	DataService.EnviarDados(player)
end

-- Avisa quests e dungeons que o jogador abateu um inimigo.
-- Dispara o BindableEvent "EventoAbate" criado pelo Main.
function CombatService.RegistrarAbate(player, inimigoId)
	if eventoAbate then
		eventoAbate:Fire(player, inimigoId)
	end
end

-- Efeito visual simples: uma esfera colorida que some aos poucos.
local function CriarEfeito(posicao, cor, tamanho)
	local parte = Instance.new("Part")
	parte.Name = "Efeito"
	parte.Shape = Enum.PartType.Ball
	parte.Size = Vector3.new(tamanho, tamanho, tamanho)
	parte.Color = cor
	parte.Material = Enum.Material.Neon
	parte.Anchored = true
	parte.CanCollide = false
	parte.CFrame = CFrame.new(posicao)
	parte.Parent = workspace
	local tween = TweenService:Create(parte, TweenInfo.new(0.5), { Transparency = 1, Size = Vector3.new(tamanho * 2, tamanho * 2, tamanho * 2) })
	tween:Play()
	Debris:AddItem(parte, 0.6)
end

-- Procura inimigos (modelos com o atributo InimigoId) perto de uma posição.
local function InimigosPerto(posicao, raio)
	local lista = {}
	for _, modelo in ipairs(inimigosAtivos) do
		if modelo.Parent then
			local raiz = modelo.PrimaryPart
			if raiz and Util.Distancia(raiz.Position, posicao) <= raio then
				table.insert(lista, modelo)
			end
		end
	end
	return lista
end

-- Causa dano a um modelo de inimigo. Se a vida acabar, trata a morte.
-- Aplica o crítico (chance pela Sorte) e mostra o número flutuante.
local function DanificarInimigo(modelo, dano, jogador)
	local humanoid = modelo:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local danoFinal, foiCritico = AplicarCritico(jogador, dano)
	local raiz = modelo.PrimaryPart
	if raiz then
		MostrarDanoFlutuante(jogador, raiz.Position, danoFinal, foiCritico)
	end
	humanoid:TakeDamage(danoFinal)
	if humanoid.Health <= 0 then
		CombatService.TratarMorteInimigo(modelo, jogador)
	end
end

-- Dano de um jogador contra outro jogador (duelos PvP): aplica crítico,
-- reduz pela Defesa do alvo (mínimo 1) e mostra o número flutuante.
-- Devolve true quando o dano foi aplicado.
function CombatService.DanoJogador(atacante, alvo)
	if not atacante or not alvo then
		return false
	end
	local personagemAlvo = alvo.Character
	if not personagemAlvo then
		return false
	end
	local humanoidAlvo = personagemAlvo:FindFirstChildOfClass("Humanoid")
	local raizAlvo = personagemAlvo:FindFirstChild("HumanoidRootPart")
	if not humanoidAlvo or humanoidAlvo.Health <= 0 or not raizAlvo then
		return false
	end
	local dadosAlvo = DataService.ObterDados(alvo)
	local dano, foiCritico = AplicarCritico(atacante, DanoTotal(atacante, DataService.ObterDados(atacante)))
	local danoFinal = math.max(1, dano - math.floor((dadosAlvo.Atributos.Defesa or 0) * 0.5))
	MostrarDanoFlutuante(atacante, raizAlvo.Position, danoFinal, foiCritico)
	humanoidAlvo:TakeDamage(danoFinal)
	return true
end

-- O que acontece quando um inimigo morre: recompensas, drop, abate e respawn.
function CombatService.TratarMorteInimigo(modelo, jogador)
	local inimigoId = modelo:GetAttribute("InimigoId")
	local padOrigem = modelo:GetAttribute("PadOrigem")
	-- Atributos lidos antes de destruir o modelo: o chefe mundial e os
	-- monstros de invasão não renascem, e elites/mini-chefes renascem
	-- com a mesma variante no mesmo pad.
	local semRespawn = modelo:GetAttribute("SemRespawn")
	local variante = modelo:GetAttribute("Variante")
	if not inimigoId then
		return
	end

	local dadosInimigo = Inimigos.BuscarInimigo(inimigoId) or Inimigos.BuscarChefe(inimigoId)
	if not dadosInimigo then
		return
	end

	-- Tira o modelo da lista de ativos e some com ele.
	for i, ativo in ipairs(inimigosAtivos) do
		if ativo == modelo then
			table.remove(inimigosAtivos, i)
			break
		end
	end
	modelo:Destroy()

	if jogador and jogador.Parent then
		local dados = DataService.ObterDados(jogador)
		-- Shadowban (AntiCheatService): jogador marcado não ganha ouro,
		-- XP, drop nem bônus de killstreak. O abate ainda é registrado,
		-- para as quests continuarem contando.
		local marcado = JogadorMarcado(jogador)
		if not marcado then
			dados.Ouro = dados.Ouro + dadosInimigo.Ouro
			CombatService.GanharXP(jogador, dadosInimigo.XP)
		end
		CombatService.RegistrarAbate(jogador, inimigoId)

		-- Drop de material da zona (25% de chance). Jogador marcado
		-- (shadowban) não recebe drop.
		if not marcado and math.random() <= CHANCE_DROP then
			local zona = ZonaDoInimigo(inimigoId)
			local possiveis = DROPS_POR_ZONA[zona] or DROPS_POR_ZONA["Floresta Verde"]
			local dropId = possiveis[math.random(1, #possiveis)]
			local item = Itens.BuscarPorId(dropId)
			AdicionarItem(jogador, dados, dropId, 1)
			DataService.SalvarDados(jogador, dados)
			DataService.EnviarDados(jogador)
			if item and remotes and remotes:FindFirstChild("RE_Notificar") then
				remotes.RE_Notificar:FireClient(jogador, "Você encontrou: " .. item.Nome .. "!")
			end
		end

		-- Killstreak: abates seguidos sem morrer. A 3 abates "TRIPLO
		-- ABATE!", a 5 "FÚRIA!" e a 10 "LENDÁRIO!", com anúncio para
		-- todo o servidor e bônus de ouro/XP. Morrer zera a sequência.
		local userId = jogador.UserId
		killstreak[userId] = (killstreak[userId] or 0) + 1
		local sequencia = killstreak[userId]
		local tituloStreak = nil
		local bonusOuroStreak = 0
		local bonusXPStreak = 0
		if sequencia == 3 then
			tituloStreak = "TRIPLO ABATE!"
			bonusOuroStreak = 25
		elseif sequencia == 5 then
			tituloStreak = "FÚRIA!"
			bonusOuroStreak = 50
			bonusXPStreak = 50
		elseif sequencia == 10 then
			tituloStreak = "LENDÁRIO!"
			bonusOuroStreak = 150
			bonusXPStreak = 150
		end
		if tituloStreak and not marcado then
			dados.Ouro = dados.Ouro + bonusOuroStreak
			if remotes and remotes:FindFirstChild("RE_Notificar") then
				remotes.RE_Notificar:FireAllClients("🔥 " .. jogador.Name .. ": " .. tituloStreak)
			end
			if bonusXPStreak > 0 then
				CombatService.GanharXP(jogador, bonusXPStreak)
			end
			DataService.SalvarDados(jogador, dados)
			DataService.EnviarDados(jogador)
		end
	end

	-- Renasce o inimigo no mesmo pad depois de 10 segundos, com a mesma
	-- variante. Não renasce quando o modelo tem o atributo SemRespawn
	-- (chefe mundial e monstros de invasão).
	if padOrigem and not semRespawn then
		local pad = workspace:FindFirstChild(padOrigem, true)
		if pad then
			-- Tempo de renascimento do próprio inimigo (elites 60s,
			-- mini-chefes 180s); comuns usam TEMPO_RESPAWN (10s).
			local tempoRespawn = dadosInimigo.TempoRespawn or TEMPO_RESPAWN
			task.delay(tempoRespawn, function()
				CombatService.SpawnInimigo(pad, inimigoId, variante)
			end)
		end
	end
end

-- Dispara um projétil simples do jogador: uma esfera que anda em linha
-- reta até o alcance máximo e fere o primeiro inimigo que tocar.
local function DispararProjetil(jogador, origem, direcao, alcance, velocidade, dano, cor)
	local projetil = Instance.new("Part")
	projetil.Name = "Projetil"
	projetil.Shape = Enum.PartType.Ball
	projetil.Size = Vector3.new(1, 1, 1)
	projetil.Color = cor
	projetil.Material = Enum.Material.Neon
	projetil.Anchored = true
	projetil.CanCollide = false
	projetil.CFrame = CFrame.new(origem)
	projetil.Parent = workspace

	task.spawn(function()
		local percorrido = 0
		local passo = velocidade * 0.05
		while percorrido < alcance and projetil.Parent do
			projetil.CFrame = projetil.CFrame + direcao * passo
			percorrido = percorrido + passo
			local atingidos = InimigosPerto(projetil.Position, 3)
			if #atingidos > 0 then
				DanificarInimigo(atingidos[1], dano, jogador)
				break
			end
			task.wait(0.05)
		end
		projetil:Destroy()
	end)
end

-- Ataque básico do jogador, ao clicar com a arma equipada.
-- Corpo a corpo: atinge inimigos na frente, até 8 studs.
-- Arco e magia: dispara um projétil na direção que o jogador olha.
function CombatService.AtaqueBasico(player)
	local agora = os.clock()
	if cooldownAtaque[player.UserId] and agora - cooldownAtaque[player.UserId] < COOLDOWN_ATAQUE then
		return
	end
	cooldownAtaque[player.UserId] = agora

	local dados = DataService.ObterDados(player)
	if not dados.Classe then
		return
	end
	local character = player.Character
	if not character then
		return
	end
	local raiz = character:FindFirstChild("HumanoidRootPart")
	if not raiz then
		return
	end

	local dano = DanoTotal(player, dados)

	-- Duelo PvP: se o jogador está lutando num duelo, o ataque básico
	-- atinge o oponente vivo mais próximo do time adversário (corpo a
	-- corpo até 8 studs; à distância, até 30 studs e na direção do
	-- olhar). Na arena não há inimigos, então o ataque não continua
	-- para o PvE quando acerta um oponente.
	local duelService = ObterDuelService()
	if duelService and duelService.ObterDuelo and duelService.ObterOponentes then
		local dueloOk, duelo = pcall(duelService.ObterDuelo, player)
		if dueloOk and duelo and duelo.Estado == "Lutando" then
			local oponentesOk, oponentes = pcall(duelService.ObterOponentes, player)
			if oponentesOk and type(oponentes) == "table" then
				local alcance = ALCANCE_CORPO_A_CORPO
				if CLASSES_DISTANCIA[dados.Classe] then
					alcance = 30
				end
				local melhorAlvo = nil
				local menorDistancia = alcance + 1
				for _, oponente in ipairs(oponentes) do
					if oponente and oponente.Character then
						local raizOponente = oponente.Character:FindFirstChild("HumanoidRootPart")
						local humanoidOponente = oponente.Character:FindFirstChildOfClass("Humanoid")
						if raizOponente and humanoidOponente and humanoidOponente.Health > 0 then
							local distancia = Util.Distancia(raiz.Position, raizOponente.Position)
							if distancia <= alcance and distancia < menorDistancia then
								local naFrente = true
								if CLASSES_DISTANCIA[dados.Classe] and distancia > 0.5 then
									local direcao = (raizOponente.Position - raiz.Position).Unit
									naFrente = raiz.CFrame.LookVector:Dot(direcao) > 0.3
								end
								if naFrente then
									melhorAlvo = oponente
									menorDistancia = distancia
								end
							end
						end
					end
				end
				if melhorAlvo then
					CombatService.DanoJogador(player, melhorAlvo)
					return
				end
			end
		end
	end

	if CLASSES_DISTANCIA[dados.Classe] then
		local cor = Color3.fromRGB(255, 200, 80)
		if dados.Classe == "Mago" or dados.Classe == "Necromante" then
			cor = Color3.fromRGB(120, 80, 255)
		elseif dados.Classe == "Druida" then
			cor = Color3.fromRGB(80, 200, 80)
		end
		local origem = raiz.Position + raiz.CFrame.LookVector * 2 + Vector3.new(0, 1, 0)
		DispararProjetil(player, origem, raiz.CFrame.LookVector, 30, 40, dano, cor)
	else
		local alvos = InimigosPerto(raiz.Position, ALCANCE_CORPO_A_CORPO)
		for _, modelo in ipairs(alvos) do
			DanificarInimigo(modelo, dano, player)
		end
	end
end

-- Usa uma habilidade da classe do jogador (slots 1 a 4, sendo 4 a ultimate).
-- Checa mana e cooldown, gasta a mana e aplica o efeito pelo Tipo.
function CombatService.UsarHabilidade(player, numero)
	numero = tonumber(numero)
	if not numero or numero < 1 or numero > 4 then
		return
	end

	local dados = DataService.ObterDados(player)
	local classe = Classes.Buscar(dados.Classe)
	if not classe then
		return
	end
	local habilidade = classe.Habilidades[numero]
	if not habilidade then
		return
	end

	local agora = os.clock()
	cooldownHabilidade[player.UserId] = cooldownHabilidade[player.UserId] or {}
	local ultimoUso = cooldownHabilidade[player.UserId][numero] or 0
	if agora - ultimoUso < habilidade.Cooldown then
		return
	end
	if dados.Atributos.Mana < habilidade.CustoMana then
		if remotes and remotes:FindFirstChild("RE_Notificar") then
			remotes.RE_Notificar:FireClient(player, "Mana insuficiente para " .. habilidade.Nome .. "!")
		end
		return
	end

	cooldownHabilidade[player.UserId][numero] = agora
	dados.Atributos.Mana = dados.Atributos.Mana - habilidade.CustoMana
	DataService.SalvarDados(player, dados)
	DataService.EnviarDados(player)

	local character = player.Character
	if not character then
		return
	end
	local raiz = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not raiz or not humanoid then
		return
	end

	local danoBase = habilidade.Dano + dados.Atributos.Dano

	if habilidade.Tipo == "Dano" then
		-- Projétil na direção que o jogador olha; corpo a corpo atinge na frente.
		if CLASSES_DISTANCIA[dados.Classe] or habilidade.Alcance > ALCANCE_CORPO_A_CORPO then
			local origem = raiz.Position + raiz.CFrame.LookVector * 2 + Vector3.new(0, 1, 0)
			DispararProjetil(player, origem, raiz.CFrame.LookVector, habilidade.Alcance, 40, danoBase, classe.Cor)
		else
			local alvos = InimigosPerto(raiz.Position, math.max(habilidade.Alcance, ALCANCE_CORPO_A_CORPO))
			for _, modelo in ipairs(alvos) do
				DanificarInimigo(modelo, danoBase, player)
			end
		end
		-- Fúria Sangrenta e Dreno de Alma recuperam parte do dano como vida.
		if habilidade.Nome == "Fúria Sangrenta" or habilidade.Nome == "Dreno de Alma" then
			humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + math.floor(danoBase * 0.3 + 0.5))
		end
	elseif habilidade.Tipo == "Area" then
		CriarEfeito(raiz.Position, classe.Cor, 3)
		local alvos = InimigosPerto(raiz.Position, habilidade.Alcance)
		for _, modelo in ipairs(alvos) do
			DanificarInimigo(modelo, danoBase, player)
		end
	elseif habilidade.Tipo == "Cura" then
		-- O campo Dano guarda a quantidade curada nas habilidades de cura.
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + habilidade.Dano)
		CriarEfeito(raiz.Position + Vector3.new(0, 2, 0), Color3.fromRGB(80, 220, 100), 2)
	elseif habilidade.Tipo == "Escudo" then
		local campo = Instance.new("ForceField")
		campo.Parent = character
		Debris:AddItem(campo, 5)
		CriarEfeito(raiz.Position, Color3.fromRGB(120, 180, 255), 2)
	elseif habilidade.Tipo == "Movimento" then
		-- Teleporte e Evasão: desloca o jogador para frente.
		local distancia = 15
		if habilidade.Nome == "Evasão" then
			distancia = 8
		end
		character:SetPrimaryPartCFrame(raiz.CFrame + raiz.CFrame.LookVector * distancia)
		CriarEfeito(raiz.Position, classe.CorSecundaria, 2)
	elseif habilidade.Tipo == "Buff" then
		bonusDano[player.UserId] = { Ate = os.clock() + 8, Multiplicador = 1.5 }
		CriarEfeito(raiz.Position, Color3.fromRGB(255, 80, 80), 2)
	end
end

-- Cria o modelo de um inimigo num pad: Humanoid, partes do corpo com a
-- cor do inimigo e uma placa com nome e nível. Devolve o modelo criado.
-- "variante" é opcional: "Comum" (padrão), "Elite" ou "MiniChefe".
-- Elites e mini-chefes são maiores, têm aura (ParticleEmitter +
-- PointLight com a AuraCor do inimigo, ou a Cor dele) e uma barra de
-- vida própria (roxa para elite, vermelha e maior para mini-chefe).
function CombatService.SpawnInimigo(pad, inimigoId, variante)
	local dadosInimigo = Inimigos.BuscarInimigo(inimigoId) or Inimigos.BuscarChefe(inimigoId)
	if not dadosInimigo or not pad then
		return nil
	end
	variante = variante or "Comum"

	-- Fator de escala do modelo: elite 1.5x, mini-chefe 2x.
	local fatorEscala = 1
	if variante == "Elite" then
		fatorEscala = 1.5
	elseif variante == "MiniChefe" then
		fatorEscala = 2
	end

	local modelo = Instance.new("Model")
	modelo.Name = dadosInimigo.Nome
	modelo:SetAttribute("InimigoId", inimigoId)
	modelo:SetAttribute("PadOrigem", pad.Name)
	modelo:SetAttribute("Variante", variante)

	local humanoid = Instance.new("Humanoid")
	humanoid.Health = dadosInimigo.Vida
	humanoid.MaxHealth = dadosInimigo.Vida
	humanoid.WalkSpeed = 12
	humanoid.Parent = modelo

	local raiz = Instance.new("Part")
	raiz.Name = "HumanoidRootPart"
	raiz.Size = Vector3.new(2, 2, 1) * fatorEscala
	raiz.Color = dadosInimigo.Cor
	raiz.Transparency = 1
	raiz.CanCollide = false
	raiz.CFrame = CFrame.new(pad.Position + Vector3.new(0, 3, 0))
	raiz.Parent = modelo
	modelo.PrimaryPart = raiz

	local corpo = Instance.new("Part")
	corpo.Name = "Corpo"
	corpo.Size = dadosInimigo.Tamanho * fatorEscala
	corpo.Color = dadosInimigo.Cor
	corpo.CFrame = CFrame.new(pad.Position + Vector3.new(0, dadosInimigo.Tamanho.Y * fatorEscala / 2 + 0.5, 0))
	corpo.Parent = modelo

	local cabeca = Instance.new("Part")
	cabeca.Name = "Head"
	cabeca.Shape = Enum.PartType.Ball
	cabeca.Size = Vector3.new(1.5, 1.5, 1.5) * fatorEscala
	cabeca.Color = dadosInimigo.Cor
	cabeca.CFrame = CFrame.new(pad.Position + Vector3.new(0, dadosInimigo.Tamanho.Y * fatorEscala + 1.5, 0))
	cabeca.Parent = modelo

	local soldaCorpo = Instance.new("Weld")
	soldaCorpo.Part0 = raiz
	soldaCorpo.Part1 = corpo
	soldaCorpo.Parent = raiz
	local soldaCabeca = Instance.new("Weld")
	soldaCabeca.Part0 = corpo
	soldaCabeca.Part1 = cabeca
	soldaCabeca.Parent = corpo

	-- Placa com nome e nível do inimigo.
	local placa = Instance.new("BillboardGui")
	placa.Size = UDim2.new(0, 120, 0, 40)
	placa.StudsOffset = Vector3.new(0, 3, 0)
	placa.AlwaysOnTop = true
	placa.Parent = cabeca
	local texto = Instance.new("TextLabel")
	texto.Size = UDim2.new(1, 0, 1, 0)
	texto.BackgroundTransparency = 1
	texto.Text = dadosInimigo.Nome .. "  Nv " .. dadosInimigo.Nivel
	texto.TextColor3 = Color3.fromRGB(255, 255, 255)
	texto.TextStrokeTransparency = 0
	texto.TextScaled = true
	texto.Font = Enum.Font.SourceSansBold
	texto.Parent = placa

	-- Aura e barra de vida de elite/mini-chefe. A cor da aura é a
	-- AuraCor do inimigo, quando existir, ou a Cor dele.
	if variante == "Elite" or variante == "MiniChefe" then
		local corAura = dadosInimigo.AuraCor or dadosInimigo.Cor
		local luz = Instance.new("PointLight")
		luz.Color = corAura
		luz.Range = 10
		luz.Brightness = 2
		luz.Parent = corpo
		local particulas = Instance.new("ParticleEmitter")
		particulas.Color = ColorSequence.new(corAura)
		particulas.Rate = 20
		particulas.Lifetime = NumberRange.new(0.5, 1)
		particulas.Speed = NumberRange.new(2, 4)
		particulas.Size = NumberSequence.new(0.5)
		particulas.Parent = corpo

		-- Barra de vida própria: roxa para elite, vermelha e maior
		-- para mini-chefe. Os comuns mantêm só a placa de nome.
		local corBarra = Color3.fromRGB(170, 80, 220)
		local larguraBarra = 120
		local alturaBarra = 12
		if variante == "MiniChefe" then
			corBarra = Color3.fromRGB(220, 40, 40)
			larguraBarra = 180
			alturaBarra = 18
		end
		local barraGui = Instance.new("BillboardGui")
		barraGui.Name = "BarraVida"
		barraGui.Size = UDim2.new(0, larguraBarra, 0, alturaBarra)
		barraGui.StudsOffset = Vector3.new(0, 4.5, 0)
		barraGui.AlwaysOnTop = true
		barraGui.Parent = cabeca
		local fundoBarra = Instance.new("Frame")
		fundoBarra.Name = "Fundo"
		fundoBarra.Size = UDim2.new(1, 0, 1, 0)
		fundoBarra.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
		fundoBarra.BorderSizePixel = 0
		fundoBarra.Parent = barraGui
		local preenchimento = Instance.new("Frame")
		preenchimento.Name = "Preenchimento"
		preenchimento.Size = UDim2.new(1, 0, 1, 0)
		preenchimento.BackgroundColor3 = corBarra
		preenchimento.BorderSizePixel = 0
		preenchimento.Parent = fundoBarra
		humanoid.HealthChanged:Connect(function(vidaAtual)
			if preenchimento.Parent then
				local fracao = math.clamp(vidaAtual / humanoid.MaxHealth, 0, 1)
				preenchimento.Size = UDim2.new(fracao, 0, 1, 0)
			end
		end)
	end

	modelo.Parent = workspace
	table.insert(inimigosAtivos, modelo)
	CombatService.IniciarIA(modelo, dadosInimigo, variante)
	return modelo
end

-- IA do inimigo: persegue o jogador mais próximo até 40 studs e ataca
-- quando chega perto, com 1.5 segundo entre ataques. Se não houver
-- ninguém perto, volta andando para o pad de origem.
-- "variante" é "Comum", "Elite" ou "MiniChefe" (só muda a IA quando o
-- inimigo tem o campo Mecanica: hoje nenhum inimigo de Inimigos.lua tem
-- esse campo, então as mecânicas ficam prontas para quando ele existir).
--   "slam" = dano em área ao redor a cada 5 segundos.
--   "invocar" = invoca 2 lacaios ao chegar a 50% da vida.
--   "furia" = +50% de dano abaixo de 30% da vida.
function CombatService.IniciarIA(modelo, dadosInimigo, variante)
	task.spawn(function()
		local humanoid = modelo:FindFirstChildOfClass("Humanoid")
		local raiz = modelo.PrimaryPart
		if not humanoid or not raiz then
			return
		end
		local posicaoOrigem = raiz.Position
		local ultimoAtaque = 0
		local ultimoSlam = 0
		local lacaiosInvocados = false
		while modelo.Parent and humanoid.Health > 0 do
			-- Mecânica "slam": dano em área ao redor a cada 5 segundos.
			if dadosInimigo.Mecanica == "slam" and os.clock() - ultimoSlam >= 5 then
				ultimoSlam = os.clock()
				CriarEfeito(raiz.Position, dadosInimigo.Cor, 4)
				for _, player in ipairs(Players:GetPlayers()) do
					local character = player.Character
					local raizJogador = character and character:FindFirstChild("HumanoidRootPart")
					local humanoidJogador = character and character:FindFirstChildOfClass("Humanoid")
					if raizJogador and humanoidJogador and humanoidJogador.Health > 0 then
						if Util.Distancia(raiz.Position, raizJogador.Position) <= 10 then
							local dados = DataService.ObterDados(player)
							local danoSlam = math.max(1, dadosInimigo.Dano - math.floor((dados.Atributos.Defesa or 0) * 0.5))
							humanoidJogador:TakeDamage(danoSlam)
						end
					end
				end
			end

			-- Mecânica "invocar": ao chegar a 50% da vida, invoca 2 lacaios.
			if dadosInimigo.Mecanica == "invocar" and not lacaiosInvocados and humanoid.Health <= humanoid.MaxHealth * 0.5 then
				lacaiosInvocados = true
				for i = 1, 2 do
					local posicaoLacaio = raiz.Position + Vector3.new(math.random(-6, 6), 0, math.random(-6, 6))
					local padLacaio = Instance.new("Part")
					padLacaio.Name = "PadLacaio_" .. modelo.Name .. "_" .. i
					padLacaio.Size = Vector3.new(2, 1, 2)
					padLacaio.Position = posicaoLacaio
					padLacaio.Anchored = true
					padLacaio.Transparency = 1
					padLacaio.CanCollide = false
					padLacaio.Parent = workspace
					local lacaio = CombatService.SpawnInimigo(padLacaio, dadosInimigo.Id)
					if lacaio then
						-- Lacaios não renascem no pad.
						lacaio:SetAttribute("SemRespawn", true)
					end
					task.delay(1, function()
						if padLacaio.Parent then
							padLacaio:Destroy()
						end
					end)
				end
			end

			local alvo = nil
			local menorDistancia = DISTANCIA_PERSEGUICAO
			for _, player in ipairs(Players:GetPlayers()) do
				local character = player.Character
				if character then
					local raizJogador = character:FindFirstChild("HumanoidRootPart")
					local humanoidJogador = character:FindFirstChildOfClass("Humanoid")
					if raizJogador and humanoidJogador and humanoidJogador.Health > 0 then
						local distancia = Util.Distancia(raiz.Position, raizJogador.Position)
						if distancia < menorDistancia then
							menorDistancia = distancia
							alvo = player
						end
					end
				end
			end

			if alvo and alvo.Character then
				local raizAlvo = alvo.Character:FindFirstChild("HumanoidRootPart")
				local humanoidAlvo = alvo.Character:FindFirstChildOfClass("Humanoid")
				if raizAlvo and humanoidAlvo then
					humanoid:MoveTo(raizAlvo.Position)
					if menorDistancia <= ALCANCE_ATAQUE_INIMIGO and os.clock() - ultimoAtaque >= 1.5 then
						ultimoAtaque = os.clock()
						-- Mecânica "furia": +50% de dano abaixo de 30% da vida.
						local danoAtaque = dadosInimigo.Dano
						if dadosInimigo.Mecanica == "furia" and humanoid.Health <= humanoid.MaxHealth * 0.3 then
							danoAtaque = math.floor(danoAtaque * 1.5 + 0.5)
						end
						-- A Defesa do jogador reduz o dano recebido (mínimo 1).
						local dados = DataService.ObterDados(alvo)
						local danoRecebido = math.max(1, danoAtaque - math.floor((dados.Atributos.Defesa or 0) * 0.5))
						humanoidAlvo:TakeDamage(danoRecebido)
					end
				end
			else
				-- Sem alvo por perto: volta para o pad de origem.
				if Util.Distancia(raiz.Position, posicaoOrigem) > 3 then
					humanoid:MoveTo(posicaoOrigem)
				end
			end
			task.wait(0.5)
		end
	end)
end

-- Percorre o workspace procurando os pads "SpawnInimigo_<Zona>_<n>"
-- criados pelo WorldBuilder e gera um inimigo daquela zona em cada um.
-- Também procura os pads "SpawnElite_<Zona>_<n>" e
-- "SpawnMiniChefe_<Zona>" (o WorldBuilder atual não cria esses pads;
-- se não existirem, nada acontece e o jogo continua normal).
function CombatService.SpawnDePads()
	for _, objeto in ipairs(workspace:GetDescendants()) do
		if objeto:IsA("BasePart") then
			local zona, numero = string.match(objeto.Name, "^SpawnInimigo_(.+)_(%d+)$")
			if zona and numero then
				local inimigosZona = Inimigos.InimigosDaZona(zona)
				if #inimigosZona > 0 then
					local sorteado = inimigosZona[math.random(1, #inimigosZona)]
					CombatService.SpawnInimigo(objeto, sorteado.Id)
				end
			else
				local zonaElite, numeroElite = string.match(objeto.Name, "^SpawnElite_(.+)_(%d+)$")
				if zonaElite and numeroElite then
					-- Pad de elite: nasce o elite DAQUELA zona (não um
					-- monstro comum aleatório), respeitando ChanceSpawn.
					local elites = Inimigos.ElitesDaZona(zonaElite)
					if #elites > 0 then
						local elite = elites[math.random(1, #elites)]
						if math.random() <= (elite.ChanceSpawn or 1) then
							CombatService.SpawnInimigo(objeto, elite.Id, "Elite")
						end
					end
				else
					local zonaChefe = string.match(objeto.Name, "^SpawnMiniChefe_(.+)$")
					if zonaChefe then
						-- Pad de mini-chefe: nasce o mini-chefe DAQUELA zona.
						local chefe = Inimigos.MiniChefeDaZona(zonaChefe)
						if chefe and math.random() <= (chefe.ChanceSpawn or 1) then
							CombatService.SpawnInimigo(objeto, chefe.Id, "MiniChefe")
						end
					end
				end
			end
		end
	end
end

-- Liga o ataque básico (clique) a uma Tool de arma de classe.
local function ConectarArma(tool, player)
	if not tool:IsA("Tool") then
		return
	end
	tool.Activated:Connect(function()
		CombatService.AtaqueBasico(player)
	end)
end

-- Inicializa o serviço: guarda os remotes, conecta o RE_UsarHabilidade,
-- liga o clique das armas de classe, sincroniza a vida ao nascer e
-- gera os inimigos dos pads do mundo.
-- O Main chama esta função e passa a pasta de remotes.
function CombatService.Init(pastaRemotes)
	remotes = pastaRemotes

	-- O BindableEvent "EventoAbate" é criado pelo Main. Se não existir
	-- ainda, cria um de reserva para o jogo não quebrar.
	eventoAbate = ServerStorage:FindFirstChild("EventoAbate")
	if not eventoAbate then
		eventoAbate = Instance.new("BindableEvent")
		eventoAbate.Name = "EventoAbate"
		eventoAbate.Parent = ServerStorage
	end

	local reUsarHabilidade = remotes:WaitForChild("RE_UsarHabilidade")
	reUsarHabilidade.OnServerEvent:Connect(function(player, numero)
		CombatService.UsarHabilidade(player, numero)
	end)

	-- Liga o clique em toda arma de classe que aparecer (e nas que já existem).
	CollectionService:GetInstanceAddedSignal("ArmaDeClasse"):Connect(function(tool)
		for _, player in ipairs(Players:GetPlayers()) do
			if tool:IsDescendantOf(player.Backpack) or (player.Character and tool:IsDescendantOf(player.Character)) then
				ConectarArma(tool, player)
				break
			end
		end
	end)

	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(character)
			local dados = DataService.ObterDados(player)
			CombatService.SincronizarVida(player, dados)
			-- Morrer zera a sequência de abates (killstreak).
			local humanoidPersonagem = character:FindFirstChildOfClass("Humanoid")
			if humanoidPersonagem then
				humanoidPersonagem.Died:Connect(function()
					killstreak[player.UserId] = 0
				end)
			end
			task.wait(1)
			for _, item in ipairs(player.Backpack:GetChildren()) do
				if CollectionService:HasTag(item, "ArmaDeClasse") then
					ConectarArma(item, player)
				end
			end
		end)
	end)

	-- Limpa o killstreak de quem sai do jogo.
	Players.PlayerRemoving:Connect(function(player)
		killstreak[player.UserId] = nil
	end)

	-- Gera os inimigos depois de um tempo, para o WorldBuilder já ter
	-- criado os pads de spawn do mundo.
	task.spawn(function()
		task.wait(2)
		CombatService.SpawnDePads()
	end)
end

return CombatService
