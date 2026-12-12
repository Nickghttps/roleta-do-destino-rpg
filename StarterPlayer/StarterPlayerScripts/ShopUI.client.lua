-- ShopUI.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: janela de loja do jogo. Aba "Comprar" lista os itens da loja
-- (nome, raridade com cor, preco e atributos) com botao Comprar
-- (RF_ComprarItem). Aba "Vender" mostra o inventario do jogador com botao
-- Vender (RF_VenderItem). Aba "Trocas" mostra as ofertas do Ze do Escambo
-- (RF_TrocarItem). Abre pelo ClientMain quando o prompt de um NPC de loja
-- ou de troca e acionado, pela funcao global _G.AbrirLoja(lojaId).
-- Para abrir direto nas trocas: _G.AbrirLoja("Escambo").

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

-- ---------------------------------------------------------------------------
-- Catalogo de itens (exibicao no cliente). O servidor e a autoridade sobre
-- preco e estoque: ele valida cada compra/venda/troca e pode recusar.
-- Os Ids abaixo sao os mesmos que o servidor deve usar no DataService.
-- ---------------------------------------------------------------------------
local ITENS = {
	-- Armas
	EspadaFerro = {Id = "EspadaFerro", Nome = "Espada de Ferro", Raridade = "Comum", Preco = 50, Tipo = "Arma", Descricao = "Dano +8"},
	EspadaAco = {Id = "EspadaAco", Nome = "Espada de Aço", Raridade = "Incomum", Preco = 150, Tipo = "Arma", Descricao = "Dano +15"},
	ArcoCaca = {Id = "ArcoCaca", Nome = "Arco de Caça", Raridade = "Comum", Preco = 50, Tipo = "Arma", Descricao = "Dano +8"},
	ArcoElfico = {Id = "ArcoElfico", Nome = "Arco Élfico", Raridade = "Raro", Preco = 400, Tipo = "Arma", Descricao = "Dano +28, Velocidade +2"},
	CajadoAprendiz = {Id = "CajadoAprendiz", Nome = "Cajado de Aprendiz", Raridade = "Comum", Preco = 60, Tipo = "Arma", Descricao = "Dano +9, Mana +20"},
	CajadoArcano = {Id = "CajadoArcano", Nome = "Cajado Arcano", Raridade = "Epico", Preco = 1200, Tipo = "Arma", Descricao = "Dano +45, Mana +60"},
	AdagaSombra = {Id = "AdagaSombra", Nome = "Adaga da Sombra", Raridade = "Raro", Preco = 380, Tipo = "Arma", Descricao = "Dano +26, Sorte +3"},
	MachadoGuerra = {Id = "MachadoGuerra", Nome = "Machado de Guerra", Raridade = "Incomum", Preco = 170, Tipo = "Arma", Descricao = "Dano +17"},
	-- Armaduras
	ArmaduraCouro = {Id = "ArmaduraCouro", Nome = "Armadura de Couro", Raridade = "Comum", Preco = 40, Tipo = "Armadura", Descricao = "Defesa +6, Vida +20"},
	ArmaduraFerro = {Id = "ArmaduraFerro", Nome = "Armadura de Ferro", Raridade = "Incomum", Preco = 140, Tipo = "Armadura", Descricao = "Defesa +12, Vida +40"},
	ArmaduraDragao = {Id = "ArmaduraDragao", Nome = "Armadura de Dragão", Raridade = "Lendario", Preco = 3000, Tipo = "Armadura", Descricao = "Defesa +35, Vida +150"},
	MantoMago = {Id = "MantoMago", Nome = "Manto do Mago", Raridade = "Raro", Preco = 350, Tipo = "Armadura", Descricao = "Defesa +10, Mana +50"},
	-- Acessorios
	AnelSorte = {Id = "AnelSorte", Nome = "Anel da Sorte", Raridade = "Incomum", Preco = 200, Tipo = "Acessorio", Descricao = "Sorte +5"},
	AmuletoVida = {Id = "AmuletoVida", Nome = "Amuleto da Vida", Raridade = "Raro", Preco = 450, Tipo = "Acessorio", Descricao = "Vida +80"},
	ColarMana = {Id = "ColarMana", Nome = "Colar de Mana", Raridade = "Incomum", Preco = 180, Tipo = "Acessorio", Descricao = "Mana +60"},
	-- Pocoes (consumiveis)
	PocaoVida = {Id = "PocaoVida", Nome = "Poção de Vida", Raridade = "Comum", Preco = 25, Tipo = "Pocao", Descricao = "Restaura 50 de Vida"},
	PocaoMana = {Id = "PocaoMana", Nome = "Poção de Mana", Raridade = "Comum", Preco = 25, Tipo = "Pocao", Descricao = "Restaura 50 de Mana"},
	PocaoGrandeVida = {Id = "PocaoGrandeVida", Nome = "Poção Grande de Vida", Raridade = "Incomum", Preco = 60, Tipo = "Pocao", Descricao = "Restaura 150 de Vida"},
	ElixirPoder = {Id = "ElixirPoder", Nome = "Elixir do Poder", Raridade = "Epico", Preco = 500, Tipo = "Pocao", Descricao = "Dano +10 por 5 minutos"},
	-- Materiais (para trocas)
	BolsaEter = {Id = "BolsaEter", Nome = "Bolsa de Éter", Raridade = "Incomum", Preco = 100, Tipo = "Material", Descricao = "Material raro de troca"},
	EscamaDragao = {Id = "EscamaDragao", Nome = "Escama de Dragão", Raridade = "Epico", Preco = 800, Tipo = "Material", Descricao = "Material lendário de troca"},
}

-- Lojas: cada lojaId mostra um conjunto de itens do catalogo.
local LOJAS = {
	Geral = {"EspadaFerro", "ArcoCaca", "CajadoAprendiz", "ArmaduraCouro", "AnelSorte", "PocaoVida", "PocaoMana"},
	Armas = {"EspadaFerro", "EspadaAco", "ArcoCaca", "ArcoElfico", "CajadoAprendiz", "CajadoArcano", "AdagaSombra", "MachadoGuerra"},
	Armaduras = {"ArmaduraCouro", "ArmaduraFerro", "ArmaduraDragao", "MantoMago", "AmuletoVida", "ColarMana"},
	Pocoes = {"PocaoVida", "PocaoMana", "PocaoGrandeVida", "ElixirPoder"},
	Escambo = {"BolsaEter", "EscamaDragao"},
}
local NOMES_LOJAS = {
	Geral = "Loja Geral",
	Armas = "Loja de Armas",
	Armaduras = "Loja de Armaduras",
	Pocoes = "Loja de Poções",
	Escambo = "Zé do Escambo",
}

-- Ofertas de troca do Ze do Escambo: dar itens e receber outro item.
-- trocaId, itens dados (Id + Qtd) e item recebido (Id + Qtd).
local TROCAS = {
	{TrocaId = "Troca1", Dar = {{Id = "BolsaEter", Qtd = 3}}, Receber = {Id = "PocaoGrandeVida", Qtd = 2}, Texto = "3x Bolsa de Éter  →  2x Poção Grande de Vida"},
	{TrocaId = "Troca2", Dar = {{Id = "PocaoVida", Qtd = 5}}, Receber = {Id = "ElixirPoder", Qtd = 1}, Texto = "5x Poção de Vida  →  1x Elixir do Poder"},
	{TrocaId = "Troca3", Dar = {{Id = "EscamaDragao", Qtd = 1}}, Receber = {Id = "ArmaduraDragao", Qtd = 1}, Texto = "1x Escama de Dragão  →  1x Armadura de Dragão"},
	{TrocaId = "Troca4", Dar = {{Id = "BolsaEter", Qtd = 2}, {Id = "PocaoMana", Qtd = 2}}, Receber = {Id = "AnelSorte", Qtd = 1}, Texto = "2x Bolsa de Éter + 2x Poção de Mana  →  1x Anel da Sorte"},
}

local function nomeDoItem(itemId)
	local item = ITENS[itemId]
	if item ~= nil then
		return item.Nome
	end
	return tostring(itemId)
end

local function precoDeVenda(itemId)
	local item = ITENS[itemId]
	if item ~= nil then
		return math.floor(item.Preco / 2)
	end
	return 1
end

local function chamarRemote(nome, ...)
	local remote = nil
	if _G.Remotes ~= nil then
		remote = _G.Remotes[nome]
	end
	if remote == nil then
		return false, "Remote " .. nome .. " nao encontrado."
	end
	local ok, resultado = pcall(function(...)
		return remote:InvokeServer(...)
	end, ...)
	if not ok then
		return false, "Erro ao falar com o servidor."
	end
	return true, resultado
end

local function avisar(texto)
	if _G.MostrarNotificacao ~= nil then
		_G.MostrarNotificacao(texto)
	end
end

-- ---------------------------------------------------------------------------
-- Interface da janela de loja.
-- ---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "ShopGui"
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
titulo.Text = "Loja"
titulo.Parent = janela

local textoOuro = Instance.new("TextLabel")
textoOuro.Name = "TextoOuro"
textoOuro.AnchorPoint = Vector2.new(1, 0)
textoOuro.Position = UDim2.new(1, -60, 0, 14)
textoOuro.Size = UDim2.new(0, 150, 0, 28)
textoOuro.BackgroundTransparency = 1
textoOuro.Font = Enum.Font.GothamBold
textoOuro.TextSize = 16
textoOuro.TextColor3 = Color3.fromRGB(255, 214, 90)
textoOuro.TextXAlignment = Enum.TextXAlignment.Right
textoOuro.Text = "🪙 0 ouro"
textoOuro.Parent = janela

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

-- Abas: Comprar / Vender / Trocas.
local barraAbas = Instance.new("Frame")
barraAbas.Name = "BarraAbas"
barraAbas.Size = UDim2.new(1, -32, 0, 44)
barraAbas.Position = UDim2.new(0, 16, 0, 52)
barraAbas.BackgroundTransparency = 1
barraAbas.Parent = janela

local abaAtual = "Comprar"
local lojaAtual = "Geral"
local botoesAba = {}

local function criarBotaoAba(nome, posicaoX)
	local botao = Instance.new("TextButton")
	botao.Name = "Aba" .. nome
	botao.Size = UDim2.new(0, 150, 0, 40)
	botao.Position = UDim2.new(0, posicaoX, 0, 0)
	botao.BackgroundColor3 = Color3.fromRGB(45, 45, 65)
	botao.Font = Enum.Font.GothamBold
	botao.TextSize = 16
	botao.TextColor3 = Color3.fromRGB(255, 255, 255)
	botao.Text = nome
	botao.Parent = barraAbas
	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(0, 10)
	canto.Parent = botao
	botoesAba[nome] = botao
	return botao
end

local botaoAbaComprar = criarBotaoAba("Comprar", 0)
local botaoAbaVender = criarBotaoAba("Vender", 160)
local botaoAbaTrocas = criarBotaoAba("Trocas", 320)

local lista = Instance.new("ScrollingFrame")
lista.Name = "Lista"
lista.Size = UDim2.new(1, -32, 1, -116)
lista.Position = UDim2.new(0, 16, 0, 104)
lista.BackgroundColor3 = Color3.fromRGB(15, 15, 25)
lista.BorderSizePixel = 0
lista.ScrollBarThickness = 6
lista.CanvasSize = UDim2.new(0, 0, 0, 0)
lista.AutomaticCanvasSize = Enum.AutomaticSize.Y
lista.Parent = janela

local cantoLista = Instance.new("UICorner")
cantoLista.CornerRadius = UDim.new(0, 10)
cantoLista.Parent = lista

local layoutLista = Instance.new("UIListLayout")
layoutLista.Padding = UDim.new(0, 8)
layoutLista.SortOrder = Enum.SortOrder.LayoutOrder
layoutLista.Parent = lista

local paddingLista = Instance.new("UIPadding")
paddingLista.PaddingTop = UDim.new(0, 8)
paddingLista.PaddingLeft = UDim.new(0, 8)
paddingLista.PaddingRight = UDim.new(0, 8)
paddingLista.PaddingBottom = UDim.new(0, 8)
paddingLista.Parent = lista

local function limparLista()
	for _, filho in ipairs(lista:GetChildren()) do
		if filho:IsA("Frame") then
			filho:Destroy()
		end
	end
end

local function criarLinhaItem(nome, detalhe, corNome, textoBotao, aoClicar)
	local linha = Instance.new("Frame")
	linha.Size = UDim2.new(1, -8, 0, 64)
	linha.BackgroundColor3 = Color3.fromRGB(30, 30, 48)
	linha.BorderSizePixel = 0
	linha.Parent = lista
	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(0, 8)
	canto.Parent = linha

	local textoNome = Instance.new("TextLabel")
	textoNome.Size = UDim2.new(1, -130, 0, 26)
	textoNome.Position = UDim2.new(0, 12, 0, 6)
	textoNome.BackgroundTransparency = 1
	textoNome.Font = Enum.Font.GothamBold
	textoNome.TextSize = 16
	textoNome.TextColor3 = corNome
	textoNome.TextXAlignment = Enum.TextXAlignment.Left
	textoNome.Text = nome
	textoNome.Parent = linha

	local textoDetalhe = Instance.new("TextLabel")
	textoDetalhe.Size = UDim2.new(1, -130, 0, 24)
	textoDetalhe.Position = UDim2.new(0, 12, 0, 32)
	textoDetalhe.BackgroundTransparency = 1
	textoDetalhe.Font = Enum.Font.Gotham
	textoDetalhe.TextSize = 14
	textoDetalhe.TextColor3 = Color3.fromRGB(210, 210, 210)
	textoDetalhe.TextXAlignment = Enum.TextXAlignment.Left
	textoDetalhe.Text = detalhe
	textoDetalhe.Parent = linha

	local botao = Instance.new("TextButton")
	botao.AnchorPoint = Vector2.new(1, 0)
	botao.Position = UDim2.new(1, -10, 0, 12)
	botao.Size = UDim2.new(0, 104, 0, 40)
	botao.BackgroundColor3 = Color3.fromRGB(60, 180, 90)
	botao.Font = Enum.Font.GothamBold
	botao.TextSize = 15
	botao.TextColor3 = Color3.fromRGB(255, 255, 255)
	botao.Text = textoBotao
	botao.Parent = linha
	local cantoBotao = Instance.new("UICorner")
	cantoBotao.CornerRadius = UDim.new(0, 8)
	cantoBotao.Parent = botao
	botao.MouseButton1Click:Connect(aoClicar)
	return linha
end

-- ---------------------------------------------------------------------------
-- Preenchimento das abas.
-- ---------------------------------------------------------------------------
local function mostrarComprar()
	limparLista()
	local ids = LOJAS[lojaAtual] or LOJAS.Geral
	if #ids == 0 then
		local vazio = Instance.new("TextLabel")
		vazio.Size = UDim2.new(1, 0, 0, 40)
		vazio.BackgroundTransparency = 1
		vazio.Font = Enum.Font.Gotham
		vazio.TextSize = 16
		vazio.TextColor3 = Color3.fromRGB(200, 200, 200)
		vazio.Text = "Esta loja nao tem itens no momento."
		vazio.Parent = lista
		return
	end
	for _, itemId in ipairs(ids) do
		local item = ITENS[itemId]
		if item ~= nil then
			local cor = CORES_RARIDADE[item.Raridade] or CORES_RARIDADE.Comum
			criarLinhaItem(item.Nome, item.Raridade .. "  •  " .. item.Descricao .. "  •  🪙 " .. tostring(item.Preco), cor, "Comprar", function()
				local ok, resultado = chamarRemote("RF_ComprarItem", lojaAtual, itemId)
				if not ok then
					avisar("Nao foi possivel comprar agora.")
					return
				end
				if type(resultado) == "table" and resultado.Sucesso == true then
					avisar("Você comprou: " .. item.Nome .. "!")
					if _G.AtualizarLoja ~= nil then
						_G.AtualizarLoja()
					end
				elseif type(resultado) == "table" and resultado.Mensagem ~= nil then
					avisar(resultado.Mensagem)
				else
					avisar("Nao foi possivel comprar este item.")
				end
			end)
		end
	end
end

local function mostrarVender()
	limparLista()
	local dados = _G.DadosJogador
	local inventario = {}
	if dados ~= nil and type(dados.Inventario) == "table" then
		inventario = dados.Inventario
	end
	if #inventario == 0 then
		local vazio = Instance.new("TextLabel")
		vazio.Size = UDim2.new(1, 0, 0, 40)
		vazio.BackgroundTransparency = 1
		vazio.Font = Enum.Font.Gotham
		vazio.TextSize = 16
		vazio.TextColor3 = Color3.fromRGB(200, 200, 200)
		vazio.Text = "Seu inventário está vazio."
		vazio.Parent = lista
		return
	end
	for _, entrada in ipairs(inventario) do
		local itemId = entrada.Id
		local qtd = entrada.Qtd or 1
		local item = ITENS[itemId]
		local nome = nomeDoItem(itemId)
		local cor = CORES_RARIDADE.Comum
		local descricao = ""
		if item ~= nil then
			cor = CORES_RARIDADE[item.Raridade] or CORES_RARIDADE.Comum
			descricao = item.Raridade .. "  •  " .. item.Descricao .. "  •  "
		end
		local preco = precoDeVenda(itemId)
		criarLinhaItem(nome .. "  (x" .. tostring(qtd) .. ")", descricao .. "Vende por 🪙 " .. tostring(preco) .. " cada", cor, "Vender", function()
			local ok, resultado = chamarRemote("RF_VenderItem", itemId, 1)
			if not ok then
				avisar("Nao foi possivel vender agora.")
				return
			end
			if type(resultado) == "table" and resultado.Sucesso == true then
				avisar("Você vendeu: " .. nome .. " por 🪙 " .. tostring(preco) .. ".")
				if _G.AtualizarLoja ~= nil then
					_G.AtualizarLoja()
				end
			elseif type(resultado) == "table" and resultado.Mensagem ~= nil then
				avisar(resultado.Mensagem)
			else
				avisar("Nao foi possivel vender este item.")
			end
		end)
	end
end

local function mostrarTrocas()
	limparLista()
	for _, troca in ipairs(TROCAS) do
		criarLinhaItem("Troca com o Zé do Escambo", troca.Texto, Color3.fromRGB(255, 214, 90), "Trocar", function()
			local ok, resultado = chamarRemote("RF_TrocarItem", troca.TrocaId)
			if not ok then
				avisar("Nao foi possivel trocar agora.")
				return
			end
			if type(resultado) == "table" and resultado.Sucesso == true then
				avisar("Troca feita com sucesso!")
				if _G.AtualizarLoja ~= nil then
					_G.AtualizarLoja()
				end
			elseif type(resultado) == "table" and resultado.Mensagem ~= nil then
				avisar(resultado.Mensagem)
			else
				avisar("Nao foi possivel fazer esta troca. Confira seus itens.")
			end
		end)
	end
end

local function pintarAbas()
	for nome, botao in pairs(botoesAba) do
		if nome == abaAtual then
			botao.BackgroundColor3 = Color3.fromRGB(70, 130, 220)
		else
			botao.BackgroundColor3 = Color3.fromRGB(45, 45, 65)
		end
	end
end

function _G.AtualizarLoja()
	if _G.DadosJogador ~= nil then
		textoOuro.Text = "🪙 " .. tostring(_G.DadosJogador.Ouro or 0) .. " ouro"
	end
	pintarAbas()
	if abaAtual == "Comprar" then
		mostrarComprar()
	elseif abaAtual == "Vender" then
		mostrarVender()
	elseif abaAtual == "Trocas" then
		mostrarTrocas()
	end
end

local function trocarAba(nome)
	abaAtual = nome
	_G.AtualizarLoja()
end

botaoAbaComprar.MouseButton1Click:Connect(function() trocarAba("Comprar") end)
botaoAbaVender.MouseButton1Click:Connect(function() trocarAba("Vender") end)
botaoAbaTrocas.MouseButton1Click:Connect(function() trocarAba("Trocas") end)

-- Abre a loja. lojaId "Escambo" abre direto na aba de trocas.
function _G.AbrirLoja(lojaId)
	lojaAtual = lojaId or "Geral"
	if LOJAS[lojaAtual] == nil then
		lojaAtual = "Geral"
	end
	titulo.Text = NOMES_LOJAS[lojaAtual] or "Loja"
	if lojaAtual == "Escambo" then
		abaAtual = "Trocas"
	else
		abaAtual = "Comprar"
	end
	_G.AtualizarLoja()
	gui.Enabled = true
end

function _G.AbrirTrocas()
	_G.AbrirLoja("Escambo")
end
