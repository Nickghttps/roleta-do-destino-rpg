-- Local no Studio: StarterPlayer/StarterPlayerScripts/PvPUI.client.lua
-- O que faz: mostra na tela se o jogador está em zona segura ou em
-- zona PvP. Dentro de uma cidade aparece "🛡️ Zona Segura" (verde);
-- fora das cidades aparece "⚔️ Zona PvP — cuidado!" (vermelho), e ao
-- entrar em zona PvP surge um aviso breve no meio da tela.
-- A posição é checada a cada 2 segundos, comparando com as cidades de
-- Cidades.lua. Se o módulo não existir, usa só a praça central
-- (0, 3, 0) com raio de 80 studs. Autocontido: não precisa de remotes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local jogador = Players.LocalPlayer

-- Configuração do indicador.
local RAIO_ZONA_SEGURA = 60 -- studs ao redor da PosicaoSpawn de cada cidade
local RAIO_PRACA_CENTRAL = 80 -- studs, só quando Cidades.lua não existir
local INTERVALO_CHECAGEM = 2 -- segundos entre as checagens de posição
local DURACAO_AVISO_PVP = 3 -- segundos que o aviso de entrada em PvP fica na tela

-- Lista de cidades carregada de Cidades.lua, com a praça central como
-- reserva quando o módulo não existir.
local cidades = nil
local cidadesOk, cidadesModulo = pcall(function()
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cidades"))
end)
if cidadesOk and cidadesModulo and cidadesModulo.Lista then
	cidades = cidadesModulo.Lista
else
	cidades = {
		{ Nome = "Praça Central", PosicaoSpawn = Vector3.new(0, 3, 0) },
	}
end

local function RaioDaCidade(cidade)
	if cidade.Nome == "Praça Central" and #cidades == 1 then
		return RAIO_PRACA_CENTRAL
	end
	return RAIO_ZONA_SEGURA
end

-- Distância horizontal (no plano XZ) entre duas posições.
local function DistanciaHorizontal(posicaoA, posicaoB)
	local dx = posicaoA.X - posicaoB.X
	local dz = posicaoA.Z - posicaoB.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- Devolve a cidade onde a posição está, ou nil quando está em zona PvP.
local function CidadeDaPosicao(posicao)
	if not posicao then
		return nil
	end
	for _, cidade in ipairs(cidades) do
		if cidade.PosicaoSpawn and DistanciaHorizontal(posicao, cidade.PosicaoSpawn) <= RaioDaCidade(cidade) then
			return cidade
		end
	end
	return nil
end

-- Interface: um rótulo no topo da tela e um aviso central temporário.
local gui = Instance.new("ScreenGui")
gui.Name = "PvPUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = jogador:WaitForChild("PlayerGui")

local indicador = Instance.new("TextLabel")
indicador.Name = "IndicadorZona"
indicador.Size = UDim2.new(0, 260, 0, 36)
indicador.Position = UDim2.new(0.5, -130, 0, 12)
indicador.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
indicador.BackgroundTransparency = 0.3
indicador.BorderSizePixel = 0
indicador.TextColor3 = Color3.fromRGB(255, 255, 255)
indicador.TextSize = 18
indicador.Font = Enum.Font.SourceSansBold
indicador.Text = "🛡️ Zona Segura"
indicador.Parent = gui

local canto = Instance.new("UICorner")
canto.CornerRadius = UDim.new(0, 8)
canto.Parent = indicador

local aviso = Instance.new("TextLabel")
aviso.Name = "AvisoPvP"
aviso.Size = UDim2.new(0, 420, 0, 48)
aviso.Position = UDim2.new(0.5, -210, 0, 70)
aviso.BackgroundColor3 = Color3.fromRGB(120, 0, 0)
aviso.BackgroundTransparency = 0.2
aviso.BorderSizePixel = 0
aviso.TextColor3 = Color3.fromRGB(255, 255, 255)
aviso.TextSize = 20
aviso.Font = Enum.Font.SourceSansBold
aviso.Text = "⚔️ Você entrou em zona PvP! Outros jogadores podem te atacar."
aviso.Visible = false
aviso.Parent = gui

local cantoAviso = Instance.new("UICorner")
cantoAviso.CornerRadius = UDim.new(0, 8)
cantoAviso.Parent = aviso

-- Mostra o aviso de entrada em PvP por alguns segundos.
local avisoAtivo = false
local function MostrarAvisoPvP()
	if avisoAtivo then
		return
	end
	avisoAtivo = true
	aviso.Visible = true
	task.delay(DURACAO_AVISO_PVP, function()
		aviso.Visible = false
		avisoAtivo = false
	end)
end

-- Atualiza o indicador conforme a posição atual do jogador. Quando o
-- jogador sai de uma zona segura para uma zona PvP, mostra o aviso.
local estavaEmZonaSegura = true
local function AtualizarIndicador()
	local personagem = jogador.Character
	local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart")
	if not raiz then
		return
	end
	local cidade = CidadeDaPosicao(raiz.Position)
	local emZonaSegura = cidade ~= nil
	if emZonaSegura then
		indicador.Text = "🛡️ Zona Segura"
		indicador.TextColor3 = Color3.fromRGB(120, 255, 120)
	else
		indicador.Text = "⚔️ Zona PvP — cuidado!"
		indicador.TextColor3 = Color3.fromRGB(255, 90, 90)
		if estavaEmZonaSegura then
			MostrarAvisoPvP()
		end
	end
	estavaEmZonaSegura = emZonaSegura
end

-- Checa a posição a cada 2 segundos.
task.spawn(function()
	while true do
		local ok, erro = pcall(AtualizarIndicador)
		if not ok then
			warn("[PvPUI] Falha ao atualizar o indicador: " .. tostring(erro))
		end
		task.wait(INTERVALO_CHECAGEM)
	end
end)
