-- RankingUI.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: o botão "🏆 Ranking" no canto da tela e a janela com o top 10
-- dos heróis mais fortes de Aethelgard. A janela mostra posição, nome,
-- classe, raridade (com a cor da raridade) e Poder, destaca a linha do
-- próprio jogador e tem botões Atualizar e Fechar. Atualiza sozinha a
-- cada 30 segundos enquanto estiver aberta, pedindo o ranking ao servidor
-- pela RF_ObterRanking. Quem está no topo é quem está mais perto de
-- derrotar o Rei Sombrio Malachar e se tornar a Lenda Viva.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

-- Cores das raridades. Tenta ler o módulo compartilhado; se ele não
-- existir, usa os valores padrão do contrato.
local CORES_RARIDADE = {
	Comum = Color3.fromRGB(200, 200, 200),
	Incomum = Color3.fromRGB(85, 200, 85),
	Raro = Color3.fromRGB(85, 140, 255),
	Epico = Color3.fromRGB(170, 85, 255),
	Lendario = Color3.fromRGB(255, 165, 0),
	Mitico = Color3.fromRGB(255, 85, 150),
}
local ORDEM_RARIDADES = { "Comum", "Incomum", "Raro", "Epico", "Lendario", "Mitico" }

local pastaShared = ReplicatedStorage:FindFirstChild("Shared")
if pastaShared ~= nil then
	local modulo = pastaShared:FindFirstChild("Raridades")
	if modulo ~= nil then
		local ok, tabela = pcall(require, modulo)
		if ok and type(tabela) == "table" then
			-- Aceita as formas do módulo: PorNome["Raro"].Cor,
			-- Lista (array com Nome e Cor) ou tabela direta {Raro = Color3}.
			local porNome = tabela.PorNome
			if type(porNome) == "table" then
				for _, nome in ipairs(ORDEM_RARIDADES) do
					local entrada = porNome[nome]
					if type(entrada) == "table" and typeof(entrada.Cor) == "Color3" then
						CORES_RARIDADE[nome] = entrada.Cor
					elseif typeof(entrada) == "Color3" then
						CORES_RARIDADE[nome] = entrada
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
			for _, nome in ipairs(ORDEM_RARIDADES) do
				if typeof(tabela[nome]) == "Color3" then
					CORES_RARIDADE[nome] = tabela[nome]
				end
			end
		end
	end
end

-- Converte um Color3 em texto hexadecimal ("#FF9628"), para o RichText.
local function CorParaHex(cor)
	local r = math.floor(cor.R * 255 + 0.5)
	local g = math.floor(cor.G * 255 + 0.5)
	local b = math.floor(cor.B * 255 + 0.5)
	return string.format("#%02X%02X%02X", r, g, b)
end

-- ---------------------------------------------------------------------------
-- Interface: botão no canto e janela do ranking.
-- ---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "RankingGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Parent = playerGui

local botaoRanking = Instance.new("TextButton")
botaoRanking.Name = "BotaoRanking"
botaoRanking.AnchorPoint = Vector2.new(1, 0)
botaoRanking.Position = UDim2.new(1, -12, 0, 12)
botaoRanking.Size = UDim2.new(0, 150, 0, 44)
botaoRanking.BackgroundColor3 = Color3.fromRGB(255, 180, 0)
botaoRanking.Font = Enum.Font.GothamBlack
botaoRanking.TextSize = 18
botaoRanking.TextColor3 = Color3.fromRGB(40, 20, 0)
botaoRanking.Text = "🏆 Ranking"
botaoRanking.Parent = gui

local cantoBotao = Instance.new("UICorner")
cantoBotao.CornerRadius = UDim.new(0, 12)
cantoBotao.Parent = botaoRanking

local janela = Instance.new("Frame")
janela.Name = "JanelaRanking"
janela.AnchorPoint = Vector2.new(0.5, 0.5)
janela.Position = UDim2.new(0.5, 0, 0.5, 0)
janela.Size = UDim2.new(0, 460, 0, 540)
janela.BackgroundColor3 = Color3.fromRGB(22, 22, 34)
janela.BorderSizePixel = 0
janela.Visible = false
janela.Parent = gui

local cantoJanela = Instance.new("UICorner")
cantoJanela.CornerRadius = UDim.new(0, 16)
cantoJanela.Parent = janela

local titulo = Instance.new("TextLabel")
titulo.Name = "Titulo"
titulo.Size = UDim2.new(1, 0, 0, 36)
titulo.Position = UDim2.new(0, 0, 0, 14)
titulo.BackgroundTransparency = 1
titulo.Font = Enum.Font.GothamBlack
titulo.TextSize = 22
titulo.TextColor3 = Color3.fromRGB(255, 214, 90)
titulo.Text = "RANKING DOS MAIS FORTES"
titulo.Parent = janela

local subtitulo = Instance.new("TextLabel")
subtitulo.Name = "Subtitulo"
subtitulo.Size = UDim2.new(1, -32, 0, 40)
subtitulo.Position = UDim2.new(0, 16, 0, 50)
subtitulo.BackgroundTransparency = 1
subtitulo.Font = Enum.Font.Gotham
subtitulo.TextSize = 14
subtitulo.TextColor3 = Color3.fromRGB(200, 200, 200)
subtitulo.TextWrapped = true
subtitulo.Text = "Os heróis mais fortes de Aethelgard. Suba no ranking, derrote Malachar e torne-se a Lenda Viva!"
subtitulo.Parent = janela

local lista = Instance.new("ScrollingFrame")
lista.Name = "Lista"
lista.Size = UDim2.new(1, -24, 1, -180)
lista.Position = UDim2.new(0, 12, 0, 96)
lista.BackgroundTransparency = 1
lista.BorderSizePixel = 0
lista.ScrollBarThickness = 6
lista.AutomaticCanvasSize = Enum.AutomaticSize.Y
lista.CanvasSize = UDim2.new(0, 0, 0, 0)
lista.Parent = janela

local layoutLista = Instance.new("UIListLayout")
layoutLista.Padding = UDim.new(0, 6)
layoutLista.SortOrder = Enum.SortOrder.LayoutOrder
layoutLista.Parent = lista

local status = Instance.new("TextLabel")
status.Name = "Status"
status.Size = UDim2.new(1, -32, 0, 24)
status.Position = UDim2.new(0, 16, 1, -84)
status.BackgroundTransparency = 1
status.Font = Enum.Font.Gotham
status.TextSize = 14
status.TextColor3 = Color3.fromRGB(200, 200, 200)
status.TextXAlignment = Enum.TextXAlignment.Left
status.Text = "Sua posição: —  •  Poder: 0"
status.Parent = janela

local botaoAtualizar = Instance.new("TextButton")
botaoAtualizar.Name = "BotaoAtualizar"
botaoAtualizar.Position = UDim2.new(0, 16, 1, -56)
botaoAtualizar.Size = UDim2.new(0, 200, 0, 44)
botaoAtualizar.BackgroundColor3 = Color3.fromRGB(60, 140, 220)
botaoAtualizar.Font = Enum.Font.GothamBlack
botaoAtualizar.TextSize = 17
botaoAtualizar.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoAtualizar.Text = "Atualizar"
botaoAtualizar.Parent = janela

local cantoAtualizar = Instance.new("UICorner")
cantoAtualizar.CornerRadius = UDim.new(0, 10)
cantoAtualizar.Parent = botaoAtualizar

local botaoFechar = Instance.new("TextButton")
botaoFechar.Name = "BotaoFechar"
botaoFechar.AnchorPoint = Vector2.new(1, 0)
botaoFechar.Position = UDim2.new(1, -16, 1, -56)
botaoFechar.Size = UDim2.new(0, 200, 0, 44)
botaoFechar.BackgroundColor3 = Color3.fromRGB(120, 120, 120)
botaoFechar.Font = Enum.Font.GothamBlack
botaoFechar.TextSize = 17
botaoFechar.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoFechar.Text = "Fechar"
botaoFechar.Parent = janela

local cantoFechar = Instance.new("UICorner")
cantoFechar.CornerRadius = UDim.new(0, 10)
cantoFechar.Parent = botaoFechar

-- ---------------------------------------------------------------------------
-- Lógica do ranking.
-- ---------------------------------------------------------------------------
local atualizando = false

-- Procura a RF_ObterRanking na pasta de remotes.
local function ObterRemote()
	local pasta = ReplicatedStorage:FindFirstChild("Remotes")
	if pasta == nil then
		pasta = ReplicatedStorage:WaitForChild("Remotes", 10)
	end
	if pasta == nil then
		return nil
	end
	return pasta:FindFirstChild("RF_ObterRanking")
end

-- Limpa as linhas antigas da lista.
local function LimparLista()
	for _, filho in ipairs(lista:GetChildren()) do
		if filho:IsA("Frame") then
			filho:Destroy()
		end
	end
end

-- Cria uma linha do ranking: posição, nome, classe, raridade com cor e Poder.
-- A linha do próprio jogador fica com fundo dourado para destacar.
local function CriarLinha(entrada, souEu)
	local linha = Instance.new("Frame")
	linha.Name = "Linha" .. tostring(entrada.Posicao)
	linha.Size = UDim2.new(1, -6, 0, 38)
	if souEu then
		linha.BackgroundColor3 = Color3.fromRGB(90, 70, 10)
	else
		linha.BackgroundColor3 = Color3.fromRGB(35, 35, 50)
	end
	linha.BorderSizePixel = 0
	linha.Parent = lista

	local cantoLinha = Instance.new("UICorner")
	cantoLinha.CornerRadius = UDim.new(0, 8)
	cantoLinha.Parent = linha

	local corRaridade = CORES_RARIDADE[entrada.Raridade] or CORES_RARIDADE.Comum
	local texto = string.format(
		"%d.  %s  •  %s  •  <font color=\"%s\">%s</font>  •  Poder: %d",
		entrada.Posicao,
		entrada.Nome,
		entrada.Classe,
		CorParaHex(corRaridade),
		entrada.Raridade,
		entrada.Poder
	)

	local rotulo = Instance.new("TextLabel")
	rotulo.Name = "Texto"
	rotulo.Size = UDim2.new(1, -16, 1, 0)
	rotulo.Position = UDim2.new(0, 8, 0, 0)
	rotulo.BackgroundTransparency = 1
	rotulo.Font = Enum.Font.GothamBold
	rotulo.TextSize = 15
	rotulo.TextColor3 = Color3.fromRGB(255, 255, 255)
	rotulo.TextXAlignment = Enum.TextXAlignment.Left
	rotulo.RichText = true
	rotulo.TextTruncate = Enum.TextTruncate.AtEnd
	rotulo.Text = texto
	rotulo.Parent = linha
end

-- Pede o ranking ao servidor e redesenha a janela.
local function AtualizarRanking()
	if atualizando then
		return
	end
	atualizando = true

	local remote = ObterRemote()
	if remote == nil then
		status.Text = "Não foi possível falar com o servidor. Tente de novo."
		atualizando = false
		return
	end

	local ok, resultado = pcall(function()
		return remote:InvokeServer()
	end)
	if not ok or type(resultado) ~= "table" then
		status.Text = "Não foi possível carregar o ranking. Tente de novo."
		atualizando = false
		return
	end

	LimparLista()
	local topo = resultado.Top or {}
	if #topo == 0 then
		status.Text = "Nenhum herói no ranking ainda. Gire a Roleta do Destino!"
	else
		for _, entrada in ipairs(topo) do
			CriarLinha(entrada, entrada.Nome == jogador.Name)
		end
		if resultado.MinhaPosicao ~= nil then
			status.Text = "Sua posição: #" .. tostring(resultado.MinhaPosicao)
				.. "  •  Poder: " .. tostring(resultado.MeuPoder or 0)
		else
			status.Text = "Você ainda não está no ranking  •  Poder: "
				.. tostring(resultado.MeuPoder or 0)
		end
	end

	atualizando = false
end

botaoRanking.MouseButton1Click:Connect(function()
	janela.Visible = not janela.Visible
	if janela.Visible then
		AtualizarRanking()
	end
end)

botaoFechar.MouseButton1Click:Connect(function()
	janela.Visible = false
end)

botaoAtualizar.MouseButton1Click:Connect(function()
	AtualizarRanking()
end)

-- Atualização automática a cada 30 segundos, enquanto a janela estiver aberta.
task.spawn(function()
	while true do
		task.wait(30)
		if janela.Visible then
			AtualizarRanking()
		end
	end
end)
