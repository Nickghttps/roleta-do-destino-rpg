-- MusicService.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: toca a trilha sonora do jogo no cliente. A cada meio
-- segundo descobre qual musica deve tocar, nesta ordem de prioridade:
--   1. CHEFE por perto (a menos de 80 studs) -> trilha daquele chefe
--   2. COMBATE (o jogador usou habilidade ou causou dano nos ultimos
--      8 segundos) -> trilha de Combate
--   3. BIOMA onde o jogador esta -> trilha do bioma (ou a trilha
--      generica de Exploracao, se o bioma nao tiver musica propria)
-- A troca entre musicas e suave: o volume some em 1 segundo (fade
-- out), troca o audio e volta em 1 segundo (fade in). Se a trilha
-- escolhida nao tem audio configurado (AudioId = 0), fica em silencio
-- — sem erro. Volume e mudo sao lidos do servidor ao entrar (o
-- jogador salva a preferencia pela janelinha de musica, ver
-- MusicUI.client.lua) e podem ser mudados na hora pelas funcoes
-- globais _G.DefinirVolumeMusica e _G.DefinirMudoMusica.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local jogador = Players.LocalPlayer

-- Carrega a tabela de musicas (Musicas.lua). Se falhar, o servico
-- continua com uma tabela vazia: tudo fica em silencio, sem erro.
local Musicas = nil
local musicasOk, musicasModulo = pcall(function()
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Musicas"))
end)
if musicasOk and type(musicasModulo) == "table" then
	Musicas = musicasModulo
else
	warn("[MusicService] Não foi possível carregar Musicas.lua; música desativada.")
	Musicas = { Biomas = {}, Situacoes = {}, Chefes = {}, Zonas = {},
		DISTANCIA_CHEFE = 80, TEMPO_COMBATE = 8, TEMPO_FADE = 1 }
end

-- Carrega Inimigos.lua (só para saber o nome de exibição de cada
-- chefe). Se falhar, a detecção de chefe usa só o atributo InimigoId.
local Inimigos = nil
local inimigosOk, inimigosModulo = pcall(function()
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Inimigos"))
end)
if inimigosOk and type(inimigosModulo) == "table" then
	Inimigos = inimigosModulo
end

-- Carrega Cidades.lua (só como reserva para descobrir o bioma pela
-- cidade mais proxima, se a tabela de zonas de Musicas.lua falhar).
local Cidades = nil
local cidadesOk, cidadesModulo = pcall(function()
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cidades"))
end)
if cidadesOk and type(cidadesModulo) == "table" then
	Cidades = cidadesModulo
end

-- Mapa de nome de exibição do chefe -> Id do chefe ("Rei Goblin" ->
-- "rei_goblin"). Os modelos de inimigo no workspace tem Name igual ao
-- nome de exibição (ver CombatService.SpawnInimigo).
local nomeChefeParaId = {}
if Inimigos then
	if type(Inimigos.Chefes) == "table" then
		for id, chefe in pairs(Inimigos.Chefes) do
			if chefe.Nome then
				nomeChefeParaId[chefe.Nome] = id
			end
		end
	end
	if type(Inimigos.Lista) == "table" then
		for id, inimigo in pairs(Inimigos.Lista) do
			if inimigo.MiniChefe and inimigo.Nome then
				nomeChefeParaId[inimigo.Nome] = id
			end
		end
	end
end

-- Preferencias do jogador (volume de 0 a 1, mudo). Comecam no padrao
-- e sao atualizadas com o que esta salvo no servidor.
local volumeUsuario = 0.5
local mudo = false

-- Estado atual da musica.
local trilhaAtual = nil -- tabela da trilha que esta tocando (ou nil)
local nomeTrilhaAtual = "Sem música"
local ultimoCombate = 0 -- os.clock da ultima acao de combate
local som = nil -- o Sound que toca a musica
local tweenAtual = nil -- o fade em andamento (para cancelar se trocar)

-- Cria o Sound que toca a musica. Ele fica dentro deste script, toca
-- em loop e comeca mudo (volume 0) ate a primeira trilha com audio.
som = Instance.new("Sound")
som.Name = "MusicaDoJogo"
som.Looped = true
som.Volume = 0
som.Parent = script

-- Devolve o volume final de uma trilha: volume base da trilha vezes
-- o volume escolhido pelo jogador (0 se estiver mudo).
local function VolumeFinal(trilha)
	if mudo then
		return 0
	end
	if not trilha then
		return 0
	end
	return (trilha.Volume or 0.5) * volumeUsuario
end

-- Faz o fade do volume atual ate o volume alvo, em TEMPO_FADE
-- segundos. Cancela o fade anterior, se houver um em andamento.
local function FadePara(volumeAlvo, aoTerminar)
	if tweenAtual then
		tweenAtual:Cancel()
		tweenAtual = nil
	end
	local info = TweenInfo.new(Musicas.TEMPO_FADE or 1, Enum.EasingStyle.Linear)
	tweenAtual = TweenService:Create(som, info, { Volume = volumeAlvo })
	if aoTerminar then
		tweenAtual.Completed:Connect(aoTerminar)
	end
	tweenAtual:Play()
end

-- Troca a musica que esta tocando para a trilha dada (ou para o
-- silencio, se trilha for nil ou nao tiver audio). Se ja for a mesma
-- trilha, so ajusta o volume. "nome" e o que aparece na janelinha.
local function TocarTrilha(trilha, nome)
	local temAudio = trilha ~= nil and (trilha.AudioId or 0) ~= 0
	if trilhaAtual == trilha and temAudio and som.IsPlaying then
		-- Mesma musica: so ajusta o volume (ex.: o jogador mexeu no slider).
		FadePara(VolumeFinal(trilha))
		return
	end
	trilhaAtual = trilha
	if temAudio then
		nomeTrilhaAtual = nome or trilha.Nome or "Música"
		local idAudio = "rbxassetid://" .. tostring(trilha.AudioId)
		if som.SoundId ~= idAudio then
			-- Fade out, troca o audio e fade in com o volume da trilha.
			FadePara(0, function()
				som.SoundId = idAudio
				som:Play()
				FadePara(VolumeFinal(trilha))
			end)
		else
			som:Play()
			FadePara(VolumeFinal(trilha))
		end
	else
		nomeTrilhaAtual = "Sem música"
		if som.IsPlaying then
			FadePara(0, function()
				som:Stop()
			end)
		end
	end
end

-- Descobre o bioma onde o jogador esta, pela posicao do personagem.
-- Compara com os centros das zonas de Musicas.lua (os mesmos do
-- WorldBuilder). Se a tabela de zonas nao estiver disponivel, usa a
-- cidade mais proxima de Cidades.lua; se nem isso funcionar, usa a
-- distancia da praça central (0, 0, 0): perto dela e Cidade, longe
-- dela nao ha bioma conhecido (volta nil e toca a trilha generica de
-- Exploracao).
local function BiomaDoJogador(posicao)
	if not posicao then
		return nil
	end
	-- Caminho principal: centros das zonas de Musicas.lua.
	if type(Musicas.Zonas) == "table" and #Musicas.Zonas > 0 then
		local melhorId = nil
		local melhorDistancia = nil
		for _, zona in ipairs(Musicas.Zonas) do
			local dentroDaAltura = true
			if zona.YMin and posicao.Y < zona.YMin then
				dentroDaAltura = false
			end
			if zona.YMax and posicao.Y > zona.YMax then
				dentroDaAltura = false
			end
			if dentroDaAltura then
				local dx = posicao.X - zona.Centro.X
				local dz = posicao.Z - zona.Centro.Z
				local distancia = math.sqrt(dx * dx + dz * dz)
				if distancia <= zona.Raio then
					if melhorDistancia == nil or distancia < melhorDistancia then
						melhorDistancia = distancia
						melhorId = zona.Id
					end
				end
			end
		end
		if melhorId then
			return melhorId
		end
	end
	-- Reserva 1: cidade mais proxima de Cidades.lua.
	if Cidades and type(Cidades.Lista) == "table" then
		local mapaBiomaParaId = {
			["Floresta Verde"] = "Floresta",
			["Deserto"] = "Deserto",
			["Montanha de Gelo"] = "Gelo",
			["Pântano Sombrio"] = "Pantano",
			["Vulcão"] = "Vulcao",
			["Mar"] = "Mar",
			["Praça Central"] = "Cidade",
		}
		local melhorBioma = nil
		local melhorDistancia = nil
		for _, cidade in ipairs(Cidades.Lista) do
			local spawn = cidade.PosicaoSpawn
			if spawn then
				local dx = posicao.X - spawn.X
				local dz = posicao.Z - spawn.Z
				local distancia = math.sqrt(dx * dx + dz * dz)
				if melhorDistancia == nil or distancia < melhorDistancia then
					melhorDistancia = distancia
					melhorBioma = cidade.Bioma
				end
			end
		end
		if melhorBioma and mapaBiomaParaId[melhorBioma] then
			return mapaBiomaParaId[melhorBioma]
		end
	end
	-- Reserva 2: distancia da praça central (0, 0, 0).
	local distanciaPraca = math.sqrt(posicao.X * posicao.X + posicao.Z * posicao.Z)
	if distanciaPraca <= 60 then
		return "Cidade"
	end
	return nil
end

-- Procura um chefe perto do jogador (a menos de DISTANCIA_CHEFE
-- studs). Olha os modelos de inimigo no workspace: vale o atributo
-- "InimigoId" igual a um Id de chefe, o atributo "Chefe" marcado, ou
-- o nome do modelo igual ao nome de exibição de um chefe. Devolve o
-- Id do chefe mais proximo, ou nil.
local function ChefePerto(posicao)
	if not posicao then
		return nil
	end
	local distanciaMax = Musicas.DISTANCIA_CHEFE or 80
	local melhorId = nil
	local melhorDistancia = nil
	for _, objeto in ipairs(workspace:GetDescendants()) do
		if objeto:IsA("Model") then
			local idChefe = nil
			local inimigoId = objeto:GetAttribute("InimigoId")
			if type(inimigoId) == "string" and Musicas.Chefes[inimigoId] then
				idChefe = inimigoId
			elseif objeto:GetAttribute("Chefe") == true then
				if type(inimigoId) == "string" and Musicas.Chefes[inimigoId] then
					idChefe = inimigoId
				else
					-- Chefe marcado, mas sem Id conhecido: usa a trilha
					-- generica do Abismo quando estiver na Zona Hardcore.
					idChefe = "chefe_hardcore"
				end
			elseif nomeChefeParaId[objeto.Name] then
				idChefe = nomeChefeParaId[objeto.Name]
			end
			if idChefe then
				-- So vale chefe vivo: precisa ter Humanoid com vida.
				local humanoide = objeto:FindFirstChildOfClass("Humanoid")
				if humanoide and humanoide.Health > 0 then
					local raiz = objeto:FindFirstChild("HumanoidRootPart")
					if raiz then
						local distancia = (raiz.Position - posicao).Magnitude
						if distancia <= distanciaMax then
							if melhorDistancia == nil or distancia < melhorDistancia then
								melhorDistancia = distancia
								melhorId = idChefe
							end
						end
					end
				end
			end
		end
	end
	return melhorId
end

-- Marca o instante de combate: o jogador usou uma habilidade ou
-- causou dano. A trilha de Combate fica ate 8 segundos sem acao.
local function MarcarCombate()
	ultimoCombate = os.clock()
end

-- RE_DanoFlutuante: o servidor manda para todo mundo (FireAllClients)
-- quando alguem causa dano; o primeiro argumento e o jogador que
-- causou o dano. Se foi o jogador local, entra em modo combate.
local pastaRemotes = ReplicatedStorage:WaitForChild("Remotes", 30)
if pastaRemotes then
	local eventoDano = pastaRemotes:WaitForChild("RE_DanoFlutuante", 30)
	if eventoDano then
		eventoDano.OnClientEvent:Connect(function(jogadorQueCausou, posicao, valor, foiCritico)
			if jogadorQueCausou == jogador then
				MarcarCombate()
			end
		end)
	else
		warn("[MusicService] RE_DanoFlutuante não encontrado; combate só será detectado por habilidade.")
	end
else
	warn("[MusicService] Pasta Remotes não encontrada; detecção de combate por dano desativada.")
end

-- RE_UsarHabilidade: o cliente dispara para o servidor (FireServer),
-- entao nao da para ouvir pelo OnClientEvent. Por isso o combate por
-- habilidade e detectado envolvendo a funcao global _G.UsarHabilidade
-- do ClientMain: quando ela e chamada, marca o combate e depois chama
-- a funcao original normalmente. Espera ate 10 segundos por ela
-- existir (o ClientMain pode carregar depois deste script).
task.spawn(function()
	local tentativas = 0
	while _G.UsarHabilidade == nil and tentativas < 100 do
		task.wait(0.1)
		tentativas = tentativas + 1
	end
	if type(_G.UsarHabilidade) ~= "function" then
		warn("[MusicService] _G.UsarHabilidade não encontrada; combate por habilidade desativado.")
		return
	end
	local usarOriginal = _G.UsarHabilidade
	_G.UsarHabilidade = function(numero)
		MarcarCombate()
		return usarOriginal(numero)
	end
end)

-- Le a config salva do jogador (volume e mudo) pelo servidor.
local function CarregarConfigSalva()
	if not pastaRemotes then
		return
	end
	local rfObter = pastaRemotes:WaitForChild("RF_ObterConfigMusica", 30)
	if not rfObter then
		return
	end
	local ok, config = pcall(function()
		return rfObter:InvokeServer()
	end)
	if ok and type(config) == "table" then
		if type(config.Volume) == "number" then
			volumeUsuario = math.clamp(config.Volume, 0, 1)
		end
		if type(config.Mudo) == "boolean" then
			mudo = config.Mudo
		end
	end
end

-- Funcoes globais usadas pela janelinha de musica (MusicUI.client.lua)
-- e por qualquer outro script que queira mexer na musica.
function _G.DefinirVolumeMusica(novoVolume)
	if type(novoVolume) ~= "number" then
		return
	end
	volumeUsuario = math.clamp(novoVolume, 0, 1)
	if trilhaAtual then
		FadePara(VolumeFinal(trilhaAtual))
	end
end

function _G.DefinirMudoMusica(novoMudo)
	mudo = novoMudo == true
	if trilhaAtual then
		FadePara(VolumeFinal(trilhaAtual))
	elseif not mudo then
		-- Estava mudo e sem trilha: forca uma reavaliacao na proxima volta.
		trilhaAtual = nil
	end
end

function _G.ObterVolumeMusica()
	return volumeUsuario
end

function _G.ObterMudoMusica()
	return mudo
end

function _G.ObterNomeTrilhaAtual()
	return nomeTrilhaAtual
end

-- Decide qual trilha deve tocar agora e troca, se mudou.
local function AtualizarMusica()
	local personagem = jogador.Character
	if not personagem then
		return
	end
	local raiz = personagem:FindFirstChild("HumanoidRootPart")
	if not raiz then
		return
	end
	local posicao = raiz.Position

	-- 1. Chefe por perto tem prioridade sobre tudo.
	local idChefe = ChefePerto(posicao)
	if idChefe then
		local trilhaChefe = Musicas.Chefes[idChefe]
		if trilhaChefe then
			TocarTrilha(trilhaChefe, trilhaChefe.Nome)
			return
		end
	end

	-- 2. Combate: acao nos ultimos TEMPO_COMBATE segundos.
	if os.clock() - ultimoCombate <= (Musicas.TEMPO_COMBATE or 8) then
		local trilhaCombate = Musicas.Situacoes and Musicas.Situacoes.Combate
		if trilhaCombate then
			TocarTrilha(trilhaCombate, trilhaCombate.Nome)
			return
		end
	end

	-- 3. Bioma atual; se o bioma nao tiver musica, usa a trilha
	-- generica de Exploracao (que tambem pode estar sem audio).
	local idBioma = BiomaDoJogador(posicao)
	local trilhaBioma = idBioma and Musicas.Biomas[idBioma] or nil
	if trilhaBioma and (trilhaBioma.AudioId or 0) ~= 0 then
		TocarTrilha(trilhaBioma, trilhaBioma.Nome)
		return
	end
	local trilhaExploracao = Musicas.Situacoes and Musicas.Situacoes.Exploracao
	TocarTrilha(trilhaExploracao, trilhaExploracao and trilhaExploracao.Nome or "Sem música")
end

-- Inicio: carrega a config salva e comeca a verificar a musica a
-- cada meio segundo (o bastante para trocar de bioma sem atraso
-- visivel, sem pesar no jogo). Tambem reavalia quando o personagem
-- nasce de novo.
CarregarConfigSalva()
task.spawn(function()
	while true do
		task.wait(0.5)
		local ok, erro = pcall(AtualizarMusica)
		if not ok then
			warn("[MusicService] Erro ao atualizar música: " .. tostring(erro))
		end
	end
end)
jogador.CharacterAdded:Connect(function()
	trilhaAtual = nil
end)
