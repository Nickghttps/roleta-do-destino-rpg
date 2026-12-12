-- ConfigGraficos.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: aplica o nível de qualidade dos gráficos no cliente. Ao
-- entrar, lê o nível salvo no servidor pela RF_ObterConfigGraficos
-- (padrão "Alto" quando não há nada salvo) e aplica na hora. Cada
-- ajuste é feito dentro de um pcall, para nada quebrar se uma
-- propriedade não existir no dispositivo do jogador.
--
-- Níveis:
--   Baixo: sem sombras, sem partículas, sem efeitos de pós-processamento,
--     qualidade de renderização mínima. Para PC/celular fraco.
--   Medio: sem sombras, com partículas e efeitos, qualidade média.
--   Alto (padrão): sombras, partículas e efeitos ligados, qualidade alta.
--   Ultra: tudo ligado, qualidade de renderização máxima.
--
-- Expõe _G.AplicarGraficos(nivel) e _G.ObterNivelGraficos(), usados pela
-- janela de configurações (ConfigGraficosUI.client.lua).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local jogador = Players.LocalPlayer

-- Níveis aceitos. "Medio" é escrito sem acento no valor salvo (a UI
-- mostra "Médio").
local NIVEIS_VALIDOS = {
	Baixo = true,
	Medio = true,
	Alto = true,
	Ultra = true,
}

-- Qualidade de renderização de cada nível (Enum.QualityLevel).
local QUALIDADE_POR_NIVEL = {
	Baixo = Enum.QualityLevel.Level01,
	Medio = Enum.QualityLevel.Level08,
	Alto = Enum.QualityLevel.Level14,
	Ultra = Enum.QualityLevel.Level21,
}

-- Classes de efeitos de pós-processamento que são ligados/desligados.
local CLASSES_POS_PROCESSAMENTO = {
	"BloomEffect",
	"SunRaysEffect",
	"DepthOfFieldEffect",
	"ColorCorrectionEffect",
}

local nivelAtual = "Alto"

-- Liga ou desliga todos os ParticleEmitters do workspace.
local function AplicarParticulas(ligadas)
	for _, descendente in ipairs(Workspace:GetDescendants()) do
		if descendente:IsA("ParticleEmitter") then
			pcall(function()
				descendente.Enabled = ligadas
			end)
		end
	end
end

-- Liga ou desliga os efeitos de pós-processamento do Lighting.
local function AplicarPosProcessamento(ligados)
	for _, filho in ipairs(Lighting:GetChildren()) do
		for _, nomeClasse in ipairs(CLASSES_POS_PROCESSAMENTO) do
			if filho:IsA(nomeClasse) then
				pcall(function()
					filho.Enabled = ligados
				end)
			end
		end
	end
end

-- Aplica um nível de qualidade no cliente. Nível inválido é ignorado.
-- Devolve true quando aplicou, false quando o nível era inválido.
local function AplicarGraficos(nivel)
	if type(nivel) ~= "string" or not NIVEIS_VALIDOS[nivel] then
		return false
	end
	nivelAtual = nivel

	local sombras = (nivel == "Alto" or nivel == "Ultra")
	local particulas = (nivel ~= "Baixo")
	local posProcessamento = (nivel ~= "Baixo")

	-- Sombras globais.
	pcall(function()
		Lighting.GlobalShadows = sombras
	end)

	-- Partículas do mundo (magias, fogueiras, poeira e afins).
	pcall(AplicarParticulas, particulas)

	-- Efeitos de pós-processamento (brilho, raios de sol, profundidade
	-- de campo e correção de cor).
	pcall(AplicarPosProcessamento, posProcessamento)

	-- Qualidade de renderização (texturas, malhas e luzes).
	pcall(function()
		settings().Rendering.QualityLevel = QUALIDADE_POR_NIVEL[nivel]
	end)

	return true
end

-- Devolve o nível de gráficos aplicado no momento.
local function ObterNivelGraficos()
	return nivelAtual
end

_G.AplicarGraficos = AplicarGraficos
_G.ObterNivelGraficos = ObterNivelGraficos

-- Partículas criadas depois da aplicação (por exemplo, ao entrar numa
-- dungeon ou ao surgir um efeito novo): no nível Baixo elas nascem
-- desligadas, para o desempenho não piorar no meio do jogo.
Workspace.DescendantAdded:Connect(function(descendente)
	if nivelAtual == "Baixo" and descendente:IsA("ParticleEmitter") then
		pcall(function()
			descendente.Enabled = false
		end)
	end
end)

-- Ao entrar, lê o nível salvo no servidor e aplica. Se o servidor não
-- responder, fica no padrão "Alto".
task.spawn(function()
	local pasta = ReplicatedStorage:FindFirstChild("Remotes")
	if pasta == nil then
		pasta = ReplicatedStorage:WaitForChild("Remotes", 10)
	end
	if pasta == nil then
		return
	end
	local remote = pasta:FindFirstChild("RF_ObterConfigGraficos")
	if remote == nil then
		remote = pasta:WaitForChild("RF_ObterConfigGraficos", 10)
	end
	if remote == nil then
		return
	end
	local ok, nivelSalvo = pcall(function()
		return remote:InvokeServer()
	end)
	if ok and type(nivelSalvo) == "string" and NIVEIS_VALIDOS[nivelSalvo] then
		AplicarGraficos(nivelSalvo)
	end
end)
