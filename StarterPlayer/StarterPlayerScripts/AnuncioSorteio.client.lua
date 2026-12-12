-- AnuncioSorteio.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: ouve o RE_AnuncioSorteioRaro e mostra a celebração quando
-- alguém tira Épico, Lendário ou Mítico na Roleta do Destino. Todo o
-- servidor vê o banner com o nome do jogador, a raridade na cor dela e
-- a classe, com fanfarra sonora. Para Épico a celebração é menor
-- (banner + som, sem efeito de tela cheia); para Lendário e Mítico é
-- completa (banner + som + partículas douradas + flash + tween de escala).
-- O banner ainda convida os outros a rolarem: "A Roleta do Destino
-- sorriu para {nome}!".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

-- ID do som da fanfarra (som de comemoração).
-- COMO COLOCAR UM SOM: no Studio, abra a Toolbox, procure uma fanfarra
-- (por exemplo "fanfare" ou "victory"), copie o ID do som e cole só o
-- número aqui, entre as aspas. Enquanto estiver vazio, a celebração
-- acontece sem som. NÃO coloque um ID inventado: um ID que não existe
-- deixa o som mudo e gera erro no console.
local ID_FANFARRA = ""

-- Cores das raridades. Tenta ler o módulo compartilhado; se ele não
-- existir, usa os valores padrão do contrato.
local CORES_RARIDADE = {
	Epico = Color3.fromRGB(170, 85, 255),
	Lendario = Color3.fromRGB(255, 165, 0),
	Mitico = Color3.fromRGB(255, 85, 150),
}
local ORDEM_RARIDADES = { "Epico", "Lendario", "Mitico" }

local pastaShared = ReplicatedStorage:FindFirstChild("Shared")
if pastaShared ~= nil then
	local modulo = pastaShared:FindFirstChild("Raridades")
	if modulo ~= nil then
		local ok, tabela = pcall(require, modulo)
		if ok and type(tabela) == "table" then
			local porNome = tabela.PorNome
			if type(porNome) == "table" then
				for _, nome in ipairs(ORDEM_RARIDADES) do
					local entrada = porNome[nome]
					if type(entrada) == "table" and typeof(entrada.Cor) == "Color3" then
						CORES_RARIDADE[nome] = entrada.Cor
					end
				end
			end
			if type(tabela.Lista) == "table" then
				for _, entrada in ipairs(tabela.Lista) do
					if type(entrada) == "table" and entrada.Nome and typeof(entrada.Cor) == "Color3" then
						CORES_RARIDADE[entrada.Nome] = entrada.Cor
					end
				end
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Interface: flash de tela cheia e banner da celebração.
-- ---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "AnuncioSorteioGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 110
gui.Parent = playerGui

-- Flash dourado que cobre a tela por um instante (só Lendário e Mítico).
local flash = Instance.new("Frame")
flash.Name = "Flash"
flash.Size = UDim2.new(1, 0, 1, 0)
flash.BackgroundColor3 = Color3.fromRGB(255, 214, 90)
flash.BorderSizePixel = 0
flash.BackgroundTransparency = 1
flash.Visible = false
flash.Parent = gui

local banner = Instance.new("Frame")
banner.Name = "Banner"
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.new(0.5, 0, 0, 60)
banner.Size = UDim2.new(0, 560, 0, 190)
banner.BackgroundColor3 = Color3.fromRGB(22, 18, 34)
banner.BorderSizePixel = 0
banner.Visible = false
banner.Parent = gui

local cantoBanner = Instance.new("UICorner")
cantoBanner.CornerRadius = UDim.new(0, 16)
cantoBanner.Parent = banner

local bordaBanner = Instance.new("UIStroke")
bordaBanner.Color = Color3.fromRGB(255, 214, 90)
bordaBanner.Thickness = 3
bordaBanner.Parent = banner

local escalaBanner = Instance.new("UIScale")
escalaBanner.Scale = 1
escalaBanner.Parent = banner

local textoTitulo = Instance.new("TextLabel")
textoTitulo.Name = "Titulo"
textoTitulo.Size = UDim2.new(1, -24, 0, 34)
textoTitulo.Position = UDim2.new(0, 12, 0, 12)
textoTitulo.BackgroundTransparency = 1
textoTitulo.Font = Enum.Font.GothamBlack
textoTitulo.TextSize = 22
textoTitulo.TextColor3 = Color3.fromRGB(255, 255, 255)
textoTitulo.TextWrapped = true
textoTitulo.Text = ""
textoTitulo.Parent = banner

local textoRaridade = Instance.new("TextLabel")
textoRaridade.Name = "Raridade"
textoRaridade.Size = UDim2.new(1, -24, 0, 52)
textoRaridade.Position = UDim2.new(0, 12, 0, 50)
textoRaridade.BackgroundTransparency = 1
textoRaridade.Font = Enum.Font.GothamBlack
textoRaridade.TextSize = 40
textoRaridade.TextColor3 = CORES_RARIDADE.Epico
textoRaridade.Text = ""
textoRaridade.Parent = banner

local textoClasse = Instance.new("TextLabel")
textoClasse.Name = "Classe"
textoClasse.Size = UDim2.new(1, -24, 0, 30)
textoClasse.Position = UDim2.new(0, 12, 0, 104)
textoClasse.BackgroundTransparency = 1
textoClasse.Font = Enum.Font.GothamBold
textoClasse.TextSize = 20
textoClasse.TextColor3 = Color3.fromRGB(255, 255, 255)
textoClasse.Text = ""
textoClasse.Parent = banner

local textoChamada = Instance.new("TextLabel")
textoChamada.Name = "Chamada"
textoChamada.Size = UDim2.new(1, -24, 0, 26)
textoChamada.Position = UDim2.new(0, 12, 0, 138)
textoChamada.BackgroundTransparency = 1
textoChamada.Font = Enum.Font.Gotham
textoChamada.TextSize = 16
textoChamada.TextColor3 = Color3.fromRGB(255, 214, 90)
textoChamada.Text = "Gire a sua roleta e teste o seu destino!"
textoChamada.Parent = banner

-- ---------------------------------------------------------------------------
-- Celebração.
-- ---------------------------------------------------------------------------
-- Contador para não esconder um anúncio novo por causa do temporizador
-- de um anúncio antigo.
local tokenAnuncio = 0

-- Toca a fanfarra, se um ID de som tiver sido configurado no topo.
local function TocarFanfarra()
	if ID_FANFARRA == "" then
		return
	end
	local som = Instance.new("Sound")
	som.Name = "FanfarraSorteio"
	som.SoundId = "rbxassetid://" .. ID_FANFARRA
	som.Volume = 0.6
	som.Parent = SoundService
	som:Play()
	Debris:AddItem(som, 10)
end

-- Solta partículas douradas no personagem de quem tirou o sorteio raro
-- (ou no personagem do próprio jogador, se o outro não estiver visível).
local function SoltarParticulasDouradas(nomeJogador)
	local alvo = Players:FindFirstChild(nomeJogador)
	local personagem = nil
	if alvo ~= nil then
		personagem = alvo.Character
	end
	if personagem == nil then
		personagem = jogador.Character
	end
	if personagem == nil then
		return
	end
	local raiz = personagem:FindFirstChild("HumanoidRootPart")
	if raiz == nil then
		return
	end

	local anexo = Instance.new("Attachment")
	anexo.Name = "AnexoSorteioRaro"
	anexo.Parent = raiz

	local particulas = Instance.new("ParticleEmitter")
	particulas.Color = ColorSequence.new(Color3.fromRGB(255, 214, 90))
	particulas.Size = NumberSequence.new(0.5)
	particulas.Lifetime = NumberRange.new(1, 2)
	particulas.Speed = NumberRange.new(6, 12)
	particulas.SpreadAngle = Vector2.new(180, 180)
	-- Gravidade negativa: as partículas douradas sobem, como faíscas.
	particulas.Gravity = -5
	particulas.Rate = 0
	particulas.Parent = anexo
	particulas:Emit(60)

	Debris:AddItem(anexo, 3)
end

-- Mostra a celebração de um sorteio raro. "completo" é true para
-- Lendário e Mítico (flash + escala + partículas) e false para Épico
-- (só banner + som).
local function MostrarAnuncio(nomeJogador, raridade, classe)
	if type(nomeJogador) ~= "string" or nomeJogador == "" then
		return
	end
	raridade = raridade or "Epico"
	classe = classe or ""

	tokenAnuncio = tokenAnuncio + 1
	local meuToken = tokenAnuncio

	local completo = raridade == "Lendario" or raridade == "Mitico"
	local corRaridade = CORES_RARIDADE[raridade] or CORES_RARIDADE.Epico

	textoTitulo.Text = "🎲 A Roleta do Destino sorriu para " .. nomeJogador .. "!"
	textoRaridade.Text = string.upper(raridade) .. "!"
	textoRaridade.TextColor3 = corRaridade
	textoClasse.Text = classe ~= "" and ("Classe: " .. classe) or ""
	bordaBanner.Color = corRaridade

	banner.Visible = true
	TocarFanfarra()

	if completo then
		-- Flash dourado de tela cheia: aparece e some em menos de 1 s.
		flash.Visible = true
		flash.BackgroundTransparency = 1
		local tweenFlash = TweenService:Create(flash, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
		flash.BackgroundTransparency = 0.25
		tweenFlash:Play()
		tweenFlash.Completed:Connect(function()
			flash.Visible = false
		end)

		-- O banner cresce com um pulo até o tamanho normal.
		escalaBanner.Scale = 0.5
		local tweenEscala = TweenService:Create(escalaBanner, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		tweenEscala:Play()

		SoltarParticulasDouradas(nomeJogador)
	else
		escalaBanner.Scale = 1
	end

	-- Esconde o banner sozinho: 4 s no Épico, 6 s no Lendário e no Mítico.
	local duracao = 4
	if completo then
		duracao = 6
	end
	task.delay(duracao, function()
		if meuToken == tokenAnuncio then
			banner.Visible = false
		end
	end)
end

-- ---------------------------------------------------------------------------
-- Conexão com o servidor.
-- ---------------------------------------------------------------------------
local function ObterRemote()
	local pasta = ReplicatedStorage:FindFirstChild("Remotes")
	if pasta == nil then
		pasta = ReplicatedStorage:WaitForChild("Remotes", 30)
	end
	if pasta == nil then
		return nil
	end
	return pasta:WaitForChild("RE_AnuncioSorteioRaro", 30)
end

local remote = ObterRemote()
if remote == nil then
	warn("[AnuncioSorteio] RE_AnuncioSorteioRaro não encontrado; os anúncios de sorteio raro não vão aparecer.")
	return
end

remote.OnClientEvent:Connect(function(nomeJogador, raridade, classe)
	local ok, erro = pcall(MostrarAnuncio, nomeJogador, raridade, classe)
	if not ok then
		warn("[AnuncioSorteio] Falha ao mostrar o anúncio: " .. tostring(erro))
	end
end)
