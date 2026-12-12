-- InventoryUI.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: janela de inventario do jogador. Mostra os itens em grade
-- (nome, raridade com cor e quantidade), o equipamento atual (arma, armadura
-- e acessorio) e, para cada item, os botoes Usar (pocoes e consumiveis) e
-- Equipar (arma, armadura e acessorio). Usar chama RF_UsarItem e Equipar
-- chama RF_EquiparItem (remotes novos criados pela interface; ver
-- notas-interface.md — o servidor precisa implementa-los). Abre pela tecla I,
-- pelo botao da mochila na HUD ou pela funcao global _G.AbrirInventario().

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

local CORES_RARIDADE = {
	Comum = Color3.fromRGB(200, 200, 200),
	Incomum = Color3.fromRGB(85, 200, 85),
	Raro = Color3.fromRGB(85, 140, 255),
	Epico = Color3.fromRGB(170, 85, 255),
	Lendario = Color3.fromRGB(255, 165, 0),
	Mitico = Color3.fromRGB(255, 85, 150),
}

-- Catalogo de itens para exibicao (mesmos Ids usados pela ShopUI).
-- O servidor e a autoridade sobre o que o jogador realmente possui.
local ITENS = {
	EspadaFerro = {Id = "EspadaFerro", Nome = "Espada de Ferro", Raridade = "Comum", Tipo = "Arma", Descricao = "Dano +8"},
	EspadaAco = {Id = "EspadaAco", Nome = "Espada de Aço", Raridade = "Incomum", Tipo = "Arma", Descricao = "Dano +15"},
	ArcoCaca = {Id = "ArcoCaca", Nome = "Arco de Caça", Raridade = "Comum", Tipo = "Arma", Descricao = "Dano +8"},
	ArcoElfico = {Id = "ArcoElfico", Nome = "Arco Élfico", Raridade = "Raro", Tipo = "Arma", Descricao = "Dano +28, Velocidade +2"},
	CajadoAprendiz = {Id = "CajadoAprendiz", Nome = "Cajado de Aprendiz", Raridade = "Comum", Tipo = "Arma", Descricao = "Dano +9, Mana +20"},
	CajadoArcano = {Id = "CajadoArcano", Nome = "Cajado Arcano", Raridade = "Epico", Tipo = "Arma", Descricao = "Dano +45, Mana +60"},
	AdagaSombra = {Id = "AdagaSombra", Nome = "Adaga da Sombra", Raridade = "Raro", Tipo = "Arma", Descricao = "Dano +26, Sorte +3"},
	MachadoGuerra = {Id = "MachadoGuerra", Nome = "Machado de Guerra", Raridade = "Incomum", Tipo = "Arma", Descricao = "Dano +17"},
	ArmaduraCouro = {Id = "ArmaduraCouro", Nome = "Armadura de Couro", Raridade = "Comum", Tipo = "Armadura", Descricao = "Defesa +6, Vida +20"},
	ArmaduraFerro = {Id = "ArmaduraFerro", Nome = "Armadura de Ferro", Raridade = "Incomum", Tipo = "Armadura", Descricao = "Defesa +12, Vida +40"},
	ArmaduraDragao = {Id = "ArmaduraDragao", Nome = "Armadura de Dragão", Raridade = "Lendario", Tipo = "Armadura", Descricao = "Defesa +35, Vida +150"},
	MantoMago = {Id = "MantoMago", Nome = "Manto do Mago", Raridade = "Raro", Tipo = "Armadura", Descricao = "Defesa +10, Mana +50"},
	AnelSorte = {Id = "AnelSorte", Nome = "Anel da Sorte", Raridade = "Incomum", Tipo = "Acessorio", Descricao = "Sorte +5"},
	AmuletoVida = {Id = "AmuletoVida", Nome = "Amuleto da Vida", Raridade = "Raro", Tipo = "Acessorio", Descricao = "Vida +80"},
	ColarMana = {Id = "ColarMana", Nome = "Colar de Mana", Raridade = "Incomum", Tipo = "Acessorio", Descricao = "Mana +60"},
	PocaoVida = {Id = "PocaoVida", Nome = "Poção de Vida", Raridade = "Comum", Tipo = "Pocao", Descricao = "Restaura 50 de Vida"},
	PocaoMana = {Id = "PocaoMana", Nome = "Poção de Mana", Raridade = "Comum", Tipo = "Pocao", Descricao = "Restaura 50 de Mana"},
	PocaoGrandeVida = {Id = "PocaoGrandeVida", Nome = "Poção Grande de Vida", Raridade = "Incomum", Tipo = "Pocao", Descricao = "Restaura 150 de Vida"},
	ElixirPoder = {Id = "ElixirPoder", Nome = "Elixir do Poder", Raridade = "Epico", Tipo = "Pocao", Descricao = "Dano +10 por 5 minutos"},
	BolsaEter = {Id = "BolsaEter", Nome = "Bolsa de Éter", Raridade = "Incomum", Tipo = "Material", Descricao = "Material raro de troca"},
	EscamaDragao = {Id = "EscamaDragao", Nome = "Escama de Dragão", Raridade = "Epico", Tipo = "Material", Descricao = "Material lendário de troca"},
}

local function nomeDoItem(itemId)
	local item = ITENS[itemId]
	if item ~= nil then
		return item.Nome
	end
	return tostring(itemId)
end

local function chamarRemote(nome, ...)
	local remote = nil
	if _G.Remotes ~= nil then
		remote = _G.Remotes[nome]
	end
	if remote == nil then
		local pasta = ReplicatedStorage:FindFirstChild("Remotes")
		if pasta ~= nil then
			remote = pasta:FindFirstChild(nome)
		end
	end
	if remote == nil then
		return false, "indisponivel"
	end
	local ok, resultado = pcall(function(...)
		return remote:InvokeServer(...)
	end, ...)
	if not ok then
		return false, "erro"
	end
	return true, resultado
end

local function avisar(texto)
	if _G.MostrarNotificacao ~= nil then
		_G.MostrarNotificacao(texto)
	end
end

-- ---------------------------------------------------------------------------
-- Interface da janela de inventario.
-- ---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "InventoryGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 70
gui.Enabled = false
gui.Parent = playerGui

local janela = Instance.new("Frame")
janela.Name = "Janela"
janela.AnchorPoint = Vector2.new(0.5, 0.5)
janela.Position = UDim2.new(0.5, 0, 0.5, 0)
janela.Size = UDim2.new(0, 560, 0, 460)
janela.BackgroundColor3 = Color3.fromRGB(22, 22, 34)
janela.BorderSizePixel = 0
janela.Parent = gui

local cantoJanela = Instance.new("UICorner")
cantoJanela.CornerRadius = UDim.new(0, 14)
cantoJanela.Parent = janela

local titulo = Instance.new("TextLabel")
titulo.Name = "Titulo"
titulo.Size = UDim2.new(1, -60, 0, 36)
titulo.Position = UDim2.new(0, 16, 0, 10)
titulo.BackgroundTransparency = 1
titulo.Font = Enum.Font.GothamBlack
titulo.TextSize = 22
titulo.TextColor3 = Color3.fromRGB(255, 255, 255)
titulo.TextXAlignment = Enum.TextXAlignment.Left
titulo.Text = "Inventário"
titulo.Parent = janela

local botaoFechar = Instance.new("TextButton")
botaoFechar.Name = "BotaoFechar"
botaoFechar.AnchorPoint = Vector2.new(1, 0)
botaoFechar.Position = UDim2.new(1, -10, 0, 10)
botaoFechar.Size = UDim2.new(0, 36, 0, 36)
botaoFechar.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
botaoFechar.Font = Enum.Font.GothamBold
botaoFechar.TextSize = 18
botaoFechar.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoFechar.Text = "X"
botaoFechar.Parent = janela

local cantoFechar = Instance.new("UICorner")
cantoFechar.CornerRadius = UDim.new(0, 8)
cantoFechar.Parent = botaoFechar

botaoFechar.MouseButton1Click:Connect(function()
	gui.Enabled = false
end)

-- Faixa do equipamento atual.
local faixaEquipado = Instance.new("Frame")
faixaEquipado.Name = "FaixaEquipado"
faixaEquipado.Size = UDim2.new(1, -32, 0, 56)
faixaEquipado.Position = UDim2.new(0, 16, 0, 52)
faixaEquipado.BackgroundColor3 = Color3.fromRGB(15, 15, 25)
faixaEquipado.BorderSizePixel = 0
faixaEquipado.Parent = janela

local cantoEquipado = Instance.new("UICorner")
cantoEquipado.CornerRadius = UDim.new(0, 10)
cantoEquipado.Parent = faixaEquipado

local textoEquipado = Instance.new("TextLabel")
textoEquipado.Name = "TextoEquipado"
textoEquipado.Size = UDim2.new(1, -20, 1, 0)
textoEquipado.Position = UDim2.new(0, 10, 0, 0)
textoEquipado.BackgroundTransparency = 1
textoEquipado.Font = Enum.Font.Gotham
textoEquipado.TextSize = 14
textoEquipado.TextColor3 = Color3.fromRGB(230, 230, 230)
textoEquipado.TextWrapped = true
textoEquipado.TextXAlignment = Enum.TextXAlignment.Left
textoEquipado.Text = "Equipado: —"
textoEquipado.Parent = faixaEquipado

-- Grade de itens.
local grade = Instance.new("ScrollingFrame")
grade.Name = "Grade"
grade.Size = UDim2.new(1, -32, 1, -128)
grade.Position = UDim2.new(0, 16, 0, 118)
grade.BackgroundColor3 = Color3.fromRGB(15, 15, 25)
grade.BorderSizePixel = 0
grade.ScrollBarThickness = 6
grade.CanvasSize = UDim2.new(0, 0, 0, 0)
grade.AutomaticCanvasSize = Enum.AutomaticSize.Y
grade.Parent = janela

local cantoGrade = Instance.new("UICorner")
cantoGrade.CornerRadius = UDim.new(0, 10)
cantoGrade.Parent = grade

local layoutGrade = Instance.new("UIGridLayout")
layoutGrade.CellSize = UDim2.new(0, 158, 0, 132)
layoutGrade.CellPadding = UDim2.new(0, 8, 0, 8)
layoutGrade.SortOrder = Enum.SortOrder.LayoutOrder
layoutGrade.Parent = grade

local paddingGrade = Instance.new("UIPadding")
paddingGrade.PaddingTop = UDim.new(0, 8)
paddingGrade.PaddingLeft = UDim.new(0, 8)
paddingGrade.PaddingRight = UDim.new(0, 8)
paddingGrade.PaddingBottom = UDim.new(0, 8)
paddingGrade.Parent = grade

local textoVazio = Instance.new("TextLabel")
textoVazio.Name = "TextoVazio"
textoVazio.Size = UDim2.new(1, 0, 0, 40)
textoVazio.Position = UDim2.new(0, 0, 0, 8)
textoVazio.BackgroundTransparency = 1
textoVazio.Font = Enum.Font.Gotham
textoVazio.TextSize = 16
textoVazio.TextColor3 = Color3.fromRGB(200, 200, 200)
textoVazio.Text = "Seu inventário está vazio."
textoVazio.Visible = false
textoVazio.Parent = grade

-- ---------------------------------------------------------------------------
-- Preenchimento da grade e do equipamento.
-- ---------------------------------------------------------------------------
local function limparGrade()
	for _, filho in ipairs(grade:GetChildren()) do
		if filho:IsA("Frame") then
			filho:Destroy()
		end
	end
end

local function criarCartaoItem(entrada)
	local itemId = entrada.Id
	local qtd = entrada.Qtd or 1
	local item = ITENS[itemId]
	local nome = nomeDoItem(itemId)
	local raridade = "Comum"
	local tipo = "Material"
	local descricao = ""
	if item ~= nil then
		raridade = item.Raridade
		tipo = item.Tipo
		descricao = item.Descricao
	end
	local cor = CORES_RARIDADE[raridade] or CORES_RARIDADE.Comum

	local cartao = Instance.new("Frame")
	cartao.Name = "Item_" .. tostring(itemId)
	cartao.BackgroundColor3 = Color3.fromRGB(30, 30, 48)
	cartao.BorderSizePixel = 0
	cartao.Parent = grade
	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(0, 8)
	canto.Parent = cartao

	-- Faixa colorida da raridade no topo do cartao.
	local faixaCor = Instance.new("Frame")
	faixaCor.Size = UDim2.new(1, 0, 0, 6)
	faixaCor.BackgroundColor3 = cor
	faixaCor.BorderSizePixel = 0
	faixaCor.Parent = cartao

	local textoNome = Instance.new("TextLabel")
	textoNome.Size = UDim2.new(1, -12, 0, 34)
	textoNome.Position = UDim2.new(0, 6, 0, 10)
	textoNome.BackgroundTransparency = 1
	textoNome.Font = Enum.Font.GothamBold
	textoNome.TextSize = 14
	textoNome.TextColor3 = cor
	textoNome.TextWrapped = true
	textoNome.Text = nome
	textoNome.Parent = cartao

	local textoInfo = Instance.new("TextLabel")
	textoInfo.Size = UDim2.new(1, -12, 0, 32)
	textoInfo.Position = UDim2.new(0, 6, 0, 46)
	textoInfo.BackgroundTransparency = 1
	textoInfo.Font = Enum.Font.Gotham
	textoInfo.TextSize = 12
	textoInfo.TextColor3 = Color3.fromRGB(210, 210, 210)
	textoInfo.TextWrapped = true
	textoInfo.Text = raridade .. "  •  x" .. tostring(qtd) .. "\n" .. descricao
	textoInfo.Parent = cartao

	-- Botao de acao: Usar para pocao, Equipar para arma/armadura/acessorio.
	if tipo == "Pocao" then
		local botaoUsar = Instance.new("TextButton")
		botaoUsar.Size = UDim2.new(1, -12, 0, 36)
		botaoUsar.Position = UDim2.new(0, 6, 1, -42)
		botaoUsar.BackgroundColor3 = Color3.fromRGB(60, 180, 90)
		botaoUsar.Font = Enum.Font.GothamBold
		botaoUsar.TextSize = 15
		botaoUsar.TextColor3 = Color3.fromRGB(255, 255, 255)
		botaoUsar.Text = "Usar"
		botaoUsar.Parent = cartao
		local cantoUsar = Instance.new("UICorner")
		cantoUsar.CornerRadius = UDim.new(0, 8)
		cantoUsar.Parent = botaoUsar
		botaoUsar.MouseButton1Click:Connect(function()
			local ok, resultado = chamarRemote("RF_UsarItem", itemId)
			if not ok then
				avisar("Usar item ainda não está disponível no servidor.")
				return
			end
			if type(resultado) == "table" and resultado.Sucesso == true then
				avisar("Você usou: " .. nome .. "!")
				_G.AtualizarInventario(_G.DadosJogador)
			elseif type(resultado) == "table" and resultado.Mensagem ~= nil then
				avisar(resultado.Mensagem)
			else
				avisar("Nao foi possivel usar este item.")
			end
		end)
	elseif tipo == "Arma" or tipo == "Armadura" or tipo == "Acessorio" then
		local botaoEquipar = Instance.new("TextButton")
		botaoEquipar.Size = UDim2.new(1, -12, 0, 36)
		botaoEquipar.Position = UDim2.new(0, 6, 1, -42)
		botaoEquipar.BackgroundColor3 = Color3.fromRGB(70, 130, 220)
		botaoEquipar.Font = Enum.Font.GothamBold
		botaoEquipar.TextSize = 15
		botaoEquipar.TextColor3 = Color3.fromRGB(255, 255, 255)
		botaoEquipar.Text = "Equipar"
		botaoEquipar.Parent = cartao
		local cantoEquipar = Instance.new("UICorner")
		cantoEquipar.CornerRadius = UDim.new(0, 8)
		cantoEquipar.Parent = botaoEquipar
		botaoEquipar.MouseButton1Click:Connect(function()
			local ok, resultado = chamarRemote("RF_EquiparItem", itemId)
			if not ok then
				avisar("Equipar ainda não está disponível no servidor.")
				return
			end
			if type(resultado) == "table" and resultado.Sucesso == true then
				-- Atualiza o equipamento local para o jogador ver na hora;
				-- o servidor confirma os dados com RE_AtualizarDados.
				if _G.DadosJogador ~= nil and _G.DadosJogador.Equipado ~= nil then
					_G.DadosJogador.Equipado[tipo] = itemId
				end
				avisar("Você equipou: " .. nome .. "!")
				_G.AtualizarInventario(_G.DadosJogador)
			elseif type(resultado) == "table" and resultado.Mensagem ~= nil then
				avisar(resultado.Mensagem)
			else
				avisar("Nao foi possivel equipar este item.")
			end
		end)
	end
	return cartao
end

function _G.AtualizarInventario(dados)
	local dadosUsados = dados or _G.DadosJogador
	if dadosUsados == nil then
		return
	end
	-- Equipamento atual.
	local equipado = dadosUsados.Equipado or {}
	local arma = equipado.Arma
	if arma == nil or arma == "" then arma = "—" else arma = nomeDoItem(arma) end
	local armadura = equipado.Armadura
	if armadura == nil or armadura == "" then armadura = "—" else armadura = nomeDoItem(armadura) end
	local acessorio = equipado.Acessorio
	if acessorio == nil or acessorio == "" then acessorio = "—" else acessorio = nomeDoItem(acessorio) end
	textoEquipado.Text = "Equipado:  Arma: " .. arma .. "   •   Armadura: " .. armadura .. "   •   Acessório: " .. acessorio
	-- Grade.
	limparGrade()
	local inventario = dadosUsados.Inventario or {}
	textoVazio.Visible = (#inventario == 0)
	for _, entrada in ipairs(inventario) do
		criarCartaoItem(entrada)
	end
end

-- Abre (ou fecha, se ja estiver aberta) o inventario.
function _G.AbrirInventario()
	if gui.Enabled then
		gui.Enabled = false
	else
		_G.AtualizarInventario(_G.DadosJogador)
		gui.Enabled = true
	end
end

-- Primeira pintura com os dados que ja existirem.
if _G.DadosJogador ~= nil then
	_G.AtualizarInventario(_G.DadosJogador)
end
