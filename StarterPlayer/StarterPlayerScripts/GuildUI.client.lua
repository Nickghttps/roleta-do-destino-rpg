-- GuildUI.client.lua
-- Onde vai no Studio: StarterPlayer > StarterPlayerScripts
-- O que faz: o botão "🛡️ Guilda" no canto da tela e a janela das
-- guildas de Aethelgard, com 5 abas: Minha Guilda (nome, tag, nível,
-- XP, membros com cargos e botões Sair/Expulsar/Promover, convite e
-- invocação do Chefe da Guilda), Criar/Entrar (formulário de criação
-- por 1000 ouro + lista de guildas com botão Entrar), Quests da Guilda
-- (progresso compartilhado, com Aceitar e Concluir), Ranking (top 10
-- guildas) e Chat (mensagens só entre membros da guilda). Também
-- mostra o popup de convite recebido, com Aceitar e Recusar.
-- Tudo é autocontido: espera os remotes com WaitForChild e não mexe
-- em nenhum outro script do cliente.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

-- ---------------------------------------------------------------------------
-- Remotes (espera a pasta e cada remote, com limite de tempo)
-- ---------------------------------------------------------------------------

local Remotes = {}

local function ObterRemote(nome)
	local pasta = ReplicatedStorage:FindFirstChild("Remotes")
	if not pasta then
		pasta = ReplicatedStorage:WaitForChild("Remotes", 10)
	end
	if not pasta then
		return nil
	end
	local remote = pasta:FindFirstChild(nome)
	if not remote then
		remote = pasta:WaitForChild(nome, 10)
	end
	return remote
end

local NOMES_REMOTES = {
	"RF_CriarGuilda", "RF_ConvidarGuilda", "RF_ResponderConviteGuilda",
	"RF_SairGuilda", "RF_ExpulsarMembro", "RF_PromoverMembro",
	"RF_ListarGuildas", "RF_EntrarGuilda", "RF_ObterDadosGuilda",
	"RF_ObterRankingGuildas", "RF_InvocarChefeGuilda",
	"RF_AceitarQuestGuilda", "RF_ConcluirQuestGuilda",
	"RF_ObterChatGuilda", "RE_ChatGuilda", "RE_ConviteGuilda",
}
for _, nome in ipairs(NOMES_REMOTES) do
	Remotes[nome] = ObterRemote(nome)
end

-- Chama uma RemoteFunction e devolve a resposta (ou nil se falhar).
local function Chamar(nome, ...)
	local remote = Remotes[nome]
	if not remote then
		return nil
	end
	local ok, resultado = pcall(remote.InvokeServer, remote, ...)
	if ok then
		return resultado
	end
	return nil
end

-- Mostra uma resposta {Sucesso, Mensagem} na barra de status da janela.
local function MostrarResultado(resultado, mensagemPadrao)
	if type(resultado) == "table" and resultado.Mensagem then
		MostrarStatus(resultado.Mensagem, resultado.Sucesso)
	elseif mensagemPadrao then
		MostrarStatus(mensagemPadrao, false)
	end
	return resultado
end

-- ---------------------------------------------------------------------------
-- Interface: botão no canto e janela
-- ---------------------------------------------------------------------------

local COR_FUNDO = Color3.fromRGB(22, 22, 34)
local COR_TITULO = Color3.fromRGB(255, 214, 90)
local COR_TEXTO = Color3.fromRGB(255, 255, 255)
local COR_CINZA = Color3.fromRGB(180, 180, 180)
local COR_BOTAO = Color3.fromRGB(90, 60, 160)
local COR_BOTAO_VERDE = Color3.fromRGB(60, 160, 80)
local COR_BOTAO_VERMELHO = Color3.fromRGB(200, 60, 60)
local COR_ABA_ATIVA = Color3.fromRGB(120, 80, 200)
local COR_ABA = Color3.fromRGB(50, 50, 70)

local gui = Instance.new("ScreenGui")
gui.Name = "GuildGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Parent = playerGui

local botaoGuilda = Instance.new("TextButton")
botaoGuilda.Name = "BotaoGuilda"
botaoGuilda.AnchorPoint = Vector2.new(1, 0)
botaoGuilda.Position = UDim2.new(1, -12, 0, 60)
botaoGuilda.Size = UDim2.new(0, 150, 0, 44)
botaoGuilda.BackgroundColor3 = Color3.fromRGB(120, 80, 200)
botaoGuilda.Font = Enum.Font.GothamBlack
botaoGuilda.TextSize = 18
botaoGuilda.TextColor3 = Color3.fromRGB(255, 255, 255)
botaoGuilda.Text = "🛡️ Guilda"
botaoGuilda.Parent = gui

local cantoBotao = Instance.new("UICorner")
cantoBotao.CornerRadius = UDim.new(0, 12)
cantoBotao.Parent = botaoGuilda

local janela = Instance.new("Frame")
janela.Name = "JanelaGuilda"
janela.AnchorPoint = Vector2.new(0.5, 0.5)
janela.Position = UDim2.new(0.5, 0, 0.5, 0)
janela.Size = UDim2.new(0, 540, 0, 580)
janela.BackgroundColor3 = COR_FUNDO
janela.BorderSizePixel = 0
janela.Visible = false
janela.Parent = gui

local cantoJanela = Instance.new("UICorner")
cantoJanela.CornerRadius = UDim.new(0, 16)
cantoJanela.Parent = janela

local titulo = Instance.new("TextLabel")
titulo.Name = "Titulo"
titulo.Size = UDim2.new(1, -60, 0, 36)
titulo.Position = UDim2.new(0, 16, 0, 12)
titulo.BackgroundTransparency = 1
titulo.Font = Enum.Font.GothamBlack
titulo.TextSize = 22
titulo.TextColor3 = COR_TITULO
titulo.TextXAlignment = Enum.TextXAlignment.Left
titulo.Text = "GUILDAS DE AETHELGARD"
titulo.Parent = janela

local botaoFechar = Instance.new("TextButton")
botaoFechar.Name = "BotaoFechar"
botaoFechar.AnchorPoint = Vector2.new(1, 0)
botaoFechar.Position = UDim2.new(1, -10, 0, 10)
botaoFechar.Size = UDim2.new(0, 36, 0, 36)
botaoFechar.BackgroundColor3 = COR_BOTAO_VERMELHO
botaoFechar.Font = Enum.Font.GothamBold
botaoFechar.TextSize = 18
botaoFechar.TextColor3 = COR_TEXTO
botaoFechar.Text = "X"
botaoFechar.Parent = janela

local cantoFechar = Instance.new("UICorner")
cantoFechar.CornerRadius = UDim.new(0, 10)
cantoFechar.Parent = botaoFechar

-- Barra de status (mensagens de sucesso/erro das ações).
local statusLabel = Instance.new("TextLabel")
statusLabel.Name = "Status"
statusLabel.Size = UDim2.new(1, -24, 0, 28)
statusLabel.Position = UDim2.new(0, 12, 1, -36)
statusLabel.BackgroundTransparency = 1
statusLabel.Font = Enum.Font.Gotham
statusLabel.TextSize = 14
statusLabel.TextColor3 = COR_CINZA
statusLabel.TextWrapped = true
statusLabel.Text = "Junte-se a uma guilda para caçar junto e ficar mais forte!"
statusLabel.Parent = janela

function MostrarStatus(texto, sucesso)
	statusLabel.Text = texto
	if sucesso == true then
		statusLabel.TextColor3 = Color3.fromRGB(120, 255, 140)
	elseif sucesso == false then
		statusLabel.TextColor3 = Color3.fromRGB(255, 120, 120)
	else
		statusLabel.TextColor3 = COR_CINZA
	end
end

-- ---------------------------------------------------------------------------
-- Abas
-- ---------------------------------------------------------------------------

local NOMES_ABAS = { "Minha Guilda", "Criar/Entrar", "Quests", "Ranking", "Chat" }
local abas = {}
local botoesAba = {}
local abaAtual = "Minha Guilda"

local barraAbas = Instance.new("Frame")
barraAbas.Name = "BarraAbas"
barraAbas.Size = UDim2.new(1, -24, 0, 36)
barraAbas.Position = UDim2.new(0, 12, 0, 52)
barraAbas.BackgroundTransparency = 1
barraAbas.Parent = janela

local function CriarAba(nome, indice)
	local botao = Instance.new("TextButton")
	botao.Name = "Aba" .. indice
	botao.Size = UDim2.new(0, 100, 0, 36)
	botao.Position = UDim2.new(0, (indice - 1) * 104, 0, 0)
	botao.BackgroundColor3 = COR_ABA
	botao.Font = Enum.Font.GothamBold
	botao.TextSize = 14
	botao.TextColor3 = COR_TEXTO
	botao.Text = nome
	botao.Parent = barraAbas
	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(0, 8)
	canto.Parent = botao
	botoesAba[nome] = botao

	local quadro = Instance.new("Frame")
	quadro.Name = "Aba" .. nome
	quadro.Size = UDim2.new(1, -24, 1, -132)
	quadro.Position = UDim2.new(0, 12, 0, 96)
	quadro.BackgroundTransparency = 1
	quadro.Visible = false
	quadro.Parent = janela
	abas[nome] = quadro

	botao.MouseButton1Click:Connect(function()
		MostrarAba(nome)
	end)
	return quadro
end

function MostrarAba(nome)
	abaAtual = nome
	for nomeAba, quadro in pairs(abas) do
		quadro.Visible = (nomeAba == nome)
		local botao = botoesAba[nomeAba]
		if botao then
			if nomeAba == nome then
				botao.BackgroundColor3 = COR_ABA_ATIVA
			else
				botao.BackgroundColor3 = COR_ABA
			end
		end
	end
	if nome == "Minha Guilda" then
		AtualizarMinhaGuilda()
	elseif nome == "Criar/Entrar" then
		AtualizarListaGuildas()
	elseif nome == "Quests" then
		AtualizarQuests()
	elseif nome == "Ranking" then
		AtualizarRanking()
	elseif nome == "Chat" then
		AtualizarChat()
	end
end

-- ---------------------------------------------------------------------------
-- Ajudantes de construção
-- ---------------------------------------------------------------------------

local function CriarTexto(pai, nome, texto, tamanho, cor, posicao, largura)
	local rotulo = Instance.new("TextLabel")
	rotulo.Name = nome
	rotulo.Size = UDim2.new(0, largura or 480, 0, 24)
	rotulo.Position = posicao
	rotulo.BackgroundTransparency = 1
	rotulo.Font = Enum.Font.Gotham
	rotulo.TextSize = tamanho
	rotulo.TextColor3 = cor or COR_TEXTO
	rotulo.TextXAlignment = Enum.TextXAlignment.Left
	rotulo.TextWrapped = true
	rotulo.Text = texto
	rotulo.Parent = pai
	return rotulo
end

local function CriarBotao(pai, nome, texto, posicao, tamanho, cor)
	local botao = Instance.new("TextButton")
	botao.Name = nome
	botao.Size = tamanho
	botao.Position = posicao
	botao.BackgroundColor3 = cor or COR_BOTAO
	botao.Font = Enum.Font.GothamBold
	botao.TextSize = 14
	botao.TextColor3 = COR_TEXTO
	botao.Text = texto
	botao.Parent = pai
	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(0, 8)
	canto.Parent = botao
	return botao
end

local function CriarCaixaTexto(pai, nome, placeholder, posicao, tamanho)
	local caixa = Instance.new("TextBox")
	caixa.Name = nome
	caixa.Size = tamanho
	caixa.Position = posicao
	caixa.BackgroundColor3 = Color3.fromRGB(40, 40, 56)
	caixa.Font = Enum.Font.Gotham
	caixa.TextSize = 15
	caixa.TextColor3 = COR_TEXTO
	caixa.PlaceholderColor3 = COR_CINZA
	caixa.PlaceholderText = placeholder
	caixa.Text = ""
	caixa.ClearTextOnFocus = false
	caixa.Parent = pai
	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(0, 8)
	canto.Parent = caixa
	return caixa
end

local function CriarLista(pai, nome, posicao, tamanho)
	local lista = Instance.new("ScrollingFrame")
	lista.Name = nome
	lista.Size = tamanho
	lista.Position = posicao
	lista.BackgroundColor3 = Color3.fromRGB(30, 30, 46)
	lista.BorderSizePixel = 0
	lista.ScrollBarThickness = 6
	lista.AutomaticCanvasSize = Enum.AutomaticSize.Y
	lista.CanvasSize = UDim2.new(0, 0, 0, 0)
	lista.Parent = pai
	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(0, 8)
	canto.Parent = lista
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.Parent = lista
	local preenchimento = Instance.new("UIPadding")
	preenchimento.PaddingTop = UDim.new(0, 6)
	preenchimento.PaddingLeft = UDim.new(0, 6)
	preenchimento.PaddingRight = UDim.new(0, 6)
	preenchimento.PaddingBottom = UDim.new(0, 6)
	preenchimento.Parent = lista
	return lista
end

local function LimparLista(lista)
	for _, filho in ipairs(lista:GetChildren()) do
		if filho:IsA("Frame") or filho:IsA("TextLabel") then
			filho:Destroy()
		end
	end
end

local function CriarLinha(lista, altura)
	local linha = Instance.new("Frame")
	linha.Size = UDim2.new(1, -12, 0, altura or 40)
	linha.BackgroundColor3 = Color3.fromRGB(45, 45, 66)
	linha.BorderSizePixel = 0
	linha.Parent = lista
	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(0, 8)
	canto.Parent = linha
	return linha
end

-- ---------------------------------------------------------------------------
-- Aba: Minha Guilda
-- ---------------------------------------------------------------------------

local abaMinha = CriarAba("Minha Guilda", 1)
local infoGuilda = CriarTexto(abaMinha, "Info", "Você não está numa guilda.", 16, COR_TITULO, UDim2.new(0, 0, 0, 0), 500)
local infoNivel = CriarTexto(abaMinha, "Nivel", "", 14, COR_TEXTO, UDim2.new(0, 0, 0, 26), 500)
local infoBonus = CriarTexto(abaMinha, "Bonus", "", 14, COR_CINZA, UDim2.new(0, 0, 0, 50), 500)

local listaMembros = CriarLista(abaMinha, "ListaMembros", UDim2.new(0, 0, 0, 78), UDim2.new(1, 0, 0, 190))

local caixaConvite = CriarCaixaTexto(abaMinha, "CaixaConvite", "Nome do jogador para convidar", UDim2.new(0, 0, 0, 276), UDim2.new(0, 300, 0, 36))
local botaoConvidar = CriarBotao(abaMinha, "BotaoConvidar", "Convidar", UDim2.new(0, 308, 0, 276), UDim2.new(0, 100, 0, 36), COR_BOTAO_VERDE)
local botaoChefe = CriarBotao(abaMinha, "BotaoChefe", "👑 Invocar Chefe da Guilda", UDim2.new(0, 0, 0, 320), UDim2.new(0, 240, 0, 40), COR_BOTAO_VERMELHO)
local botaoSair = CriarBotao(abaMinha, "BotaoSair", "Sair da Guilda", UDim2.new(0, 248, 0, 320), UDim2.new(0, 160, 0, 40), COR_BOTAO_VERMELHO)
local infoChefe = CriarTexto(abaMinha, "InfoChefe", "", 13, COR_CINZA, UDim2.new(0, 0, 0, 368), 500)

botaoConvidar.MouseButton1Click:Connect(function()
	local nomeAlvo = caixaConvite.Text
	if nomeAlvo == "" then
		MostrarStatus("Digite o nome do jogador para convidar.", false)
		return
	end
	local resultado = Chamar("RF_ConvidarGuilda", nomeAlvo)
	if resultado then
		MostrarResultado(resultado)
		caixaConvite.Text = ""
	end
end)

botaoChefe.MouseButton1Click:Connect(function()
	local resultado = Chamar("RF_InvocarChefeGuilda")
	if resultado then
		MostrarResultado(resultado)
		AtualizarMinhaGuilda()
	end
end)

botaoSair.MouseButton1Click:Connect(function()
	local resultado = Chamar("RF_SairGuilda")
	if resultado then
		MostrarResultado(resultado)
		AtualizarMinhaGuilda()
	end
end)

function AtualizarMinhaGuilda()
	local dados = Chamar("RF_ObterDadosGuilda")
	LimparLista(listaMembros)
	if not dados then
		infoGuilda.Text = "Você não está numa guilda."
		infoNivel.Text = "Crie uma guilda ou entre numa guilda na aba Criar/Entrar."
		infoBonus.Text = ""
		infoChefe.Text = ""
		botaoChefe.Visible = false
		botaoSair.Visible = false
		botaoConvidar.Visible = false
		caixaConvite.Visible = false
		return
	end
	botaoChefe.Visible = true
	botaoSair.Visible = true
	botaoConvidar.Visible = true
	caixaConvite.Visible = true

	infoGuilda.Text = dados.Nome .. " [" .. dados.Tag .. "]"
	local textoNivel = "Nível " .. dados.Nivel .. "  •  " .. dados.XP .. " XP"
	if dados.XPProximoNivel then
		textoNivel = textoNivel .. "  •  próximo nível: " .. dados.XPProximoNivel .. " XP"
	else
		textoNivel = textoNivel .. "  •  nível máximo!"
	end
	infoNivel.Text = textoNivel
	infoBonus.Text = "Membros: " .. #dados.Membros .. "/" .. dados.MaxMembros .. "  •  Bônus de ouro nas quests: +" .. math.floor(dados.BonusOuro * 100 + 0.5) .. "%"

	if dados.ChefeAtivo then
		infoChefe.Text = "👑 O Chefe da Guilda está na arena! Vá lutar com sua guilda!"
	elseif dados.CooldownChefe and dados.CooldownChefe > 0 then
		local minutos = math.ceil(dados.CooldownChefe / 60)
		infoChefe.Text = "👑 O Chefe da Guilda pode ser invocado de novo em " .. minutos .. " minuto(s)."
	else
		infoChefe.Text = "👑 O Chefe da Guilda está pronto para ser invocado (só o líder)."
	end
	botaoChefe.Visible = dados.SouLider

	for _, membro in ipairs(dados.Membros) do
		local linha = CriarLinha(listaMembros, 40)
		local textoMembro = membro.Nome .. "  •  " .. membro.Cargo
		if membro.Online then
			textoMembro = textoMembro .. "  •  online"
		end
		local rotulo = Instance.new("TextLabel")
		rotulo.Size = UDim2.new(1, -190, 1, 0)
		rotulo.Position = UDim2.new(0, 10, 0, 0)
		rotulo.BackgroundTransparency = 1
		rotulo.Font = Enum.Font.Gotham
		rotulo.TextSize = 14
		rotulo.TextColor3 = COR_TEXTO
		rotulo.TextXAlignment = Enum.TextXAlignment.Left
		rotulo.Text = textoMembro
		rotulo.Parent = linha
		if membro.UserId ~= jogador.UserId then
			if dados.SouLider and membro.Cargo == "Membro" then
				local botaoPromover = CriarBotao(linha, "Promover", "Promover", UDim2.new(1, -180, 0, 5), UDim2.new(0, 84, 0, 30), COR_BOTAO_VERDE)
				botaoPromover.MouseButton1Click:Connect(function()
					local resultado = Chamar("RF_PromoverMembro", membro.UserId)
					if resultado then
						MostrarResultado(resultado)
						AtualizarMinhaGuilda()
					end
				end)
			end
			if dados.SouLider or dados.SouOficial then
				local podeExpulsar = dados.SouLider or membro.Cargo == "Membro"
				if podeExpulsar then
					local botaoExpulsar = CriarBotao(linha, "Expulsar", "Expulsar", UDim2.new(1, -90, 0, 5), UDim2.new(0, 80, 0, 30), COR_BOTAO_VERMELHO)
					botaoExpulsar.MouseButton1Click:Connect(function()
						local resultado = Chamar("RF_ExpulsarMembro", membro.UserId)
						if resultado then
							MostrarResultado(resultado)
							AtualizarMinhaGuilda()
						end
					end)
				end
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Aba: Criar/Entrar
-- ---------------------------------------------------------------------------

local abaCriar = CriarAba("Criar/Entrar", 2)
CriarTexto(abaCriar, "TituloCriar", "Criar uma guilda (custo: 1000 ouro)", 16, COR_TITULO, UDim2.new(0, 0, 0, 0), 500)
local caixaNomeGuilda = CriarCaixaTexto(abaCriar, "CaixaNome", "Nome da guilda", UDim2.new(0, 0, 0, 28), UDim2.new(0, 300, 0, 36))
local caixaTagGuilda = CriarCaixaTexto(abaCriar, "CaixaTag", "Tag (2 a 4 letras)", UDim2.new(0, 308, 0, 28), UDim2.new(0, 180, 0, 36))
local botaoCriar = CriarBotao(abaCriar, "BotaoCriar", "Criar Guilda", UDim2.new(0, 0, 0, 72), UDim2.new(0, 160, 0, 40), COR_BOTAO_VERDE)
CriarTexto(abaCriar, "TituloLista", "Guildas de Aethelgard", 16, COR_TITULO, UDim2.new(0, 0, 0, 124), 500)
local listaGuildas = CriarLista(abaCriar, "ListaGuildas", UDim2.new(0, 0, 0, 152), UDim2.new(1, 0, 0, 220))
local botaoAtualizarLista = CriarBotao(abaCriar, "BotaoAtualizarLista", "Atualizar", UDim2.new(0, 0, 0, 380), UDim2.new(0, 120, 0, 36), COR_BOTAO)

botaoCriar.MouseButton1Click:Connect(function()
	local nome = caixaNomeGuilda.Text
	local tag = caixaTagGuilda.Text
	if nome == "" or tag == "" then
		MostrarStatus("Digite o nome e a tag da guilda.", false)
		return
	end
	local resultado = Chamar("RF_CriarGuilda", nome, tag)
	if resultado then
		MostrarResultado(resultado)
		if resultado.Sucesso then
			caixaNomeGuilda.Text = ""
			caixaTagGuilda.Text = ""
			MostrarAba("Minha Guilda")
		end
	end
end)

botaoAtualizarLista.MouseButton1Click:Connect(function()
	AtualizarListaGuildas()
end)

function AtualizarListaGuildas()
	local guildas = Chamar("RF_ListarGuildas")
	LimparLista(listaGuildas)
	if not guildas or #guildas == 0 then
		local linha = CriarLinha(listaGuildas, 40)
		CriarTexto(linha, "Vazio", "Ainda não há guildas em Aethelgard. Crie a primeira!", 14, COR_CINZA, UDim2.new(0, 10, 0, 8), 460)
		return
	end
	for _, guilda in ipairs(guildas) do
		local linha = CriarLinha(listaGuildas, 44)
		local rotulo = Instance.new("TextLabel")
		rotulo.Size = UDim2.new(1, -110, 1, 0)
		rotulo.Position = UDim2.new(0, 10, 0, 0)
		rotulo.BackgroundTransparency = 1
		rotulo.Font = Enum.Font.Gotham
		rotulo.TextSize = 14
		rotulo.TextColor3 = COR_TEXTO
		rotulo.TextXAlignment = Enum.TextXAlignment.Left
		rotulo.Text = guilda.Nome .. " [" .. guilda.Tag .. "]  •  Nv " .. guilda.Nivel .. "  •  " .. guilda.Membros .. "/" .. guilda.MaxMembros .. " membros  •  Líder: " .. guilda.LiderNome
		rotulo.Parent = linha
		local botaoEntrar = CriarBotao(linha, "Entrar", "Entrar", UDim2.new(1, -96, 0, 6), UDim2.new(0, 86, 0, 32), COR_BOTAO_VERDE)
		botaoEntrar.MouseButton1Click:Connect(function()
			local resultado = Chamar("RF_EntrarGuilda", guilda.Id)
			if resultado then
				MostrarResultado(resultado)
				if resultado.Sucesso then
					MostrarAba("Minha Guilda")
				else
					AtualizarListaGuildas()
				end
			end
		end)
	end
end

-- ---------------------------------------------------------------------------
-- Aba: Quests da Guilda
-- ---------------------------------------------------------------------------

local abaQuests = CriarAba("Quests", 3)
CriarTexto(abaQuests, "TituloQuests", "Quests da guilda — progresso de todos os membros juntos", 15, COR_TITULO, UDim2.new(0, 0, 0, 0), 500)
local listaQuests = CriarLista(abaQuests, "ListaQuests", UDim2.new(0, 0, 0, 30), UDim2.new(1, 0, 0, 330))
local botaoAtualizarQuests = CriarBotao(abaQuests, "BotaoAtualizarQuests", "Atualizar", UDim2.new(0, 0, 0, 368), UDim2.new(0, 120, 0, 36), COR_BOTAO)

botaoAtualizarQuests.MouseButton1Click:Connect(function()
	AtualizarQuests()
end)

function AtualizarQuests()
	local dados = Chamar("RF_ObterDadosGuilda")
	LimparLista(listaQuests)
	if not dados then
		local linha = CriarLinha(listaQuests, 40)
		CriarTexto(linha, "Vazio", "Você não está numa guilda.", 14, COR_CINZA, UDim2.new(0, 10, 0, 8), 460)
		return
	end
	for _, quest in ipairs(dados.Quests) do
		local linha = CriarLinha(listaQuests, 72)
		local rotuloNome = Instance.new("TextLabel")
		rotuloNome.Size = UDim2.new(1, -140, 0, 22)
		rotuloNome.Position = UDim2.new(0, 10, 0, 6)
		rotuloNome.BackgroundTransparency = 1
		rotuloNome.Font = Enum.Font.GothamBold
		rotuloNome.TextSize = 14
		rotuloNome.TextColor3 = COR_TEXTO
		rotuloNome.TextXAlignment = Enum.TextXAlignment.Left
		rotuloNome.Text = quest.Nome
		rotuloNome.Parent = linha
		local rotuloDesc = Instance.new("TextLabel")
		rotuloDesc.Size = UDim2.new(1, -140, 0, 20)
		rotuloDesc.Position = UDim2.new(0, 10, 0, 28)
		rotuloDesc.BackgroundTransparency = 1
		rotuloDesc.Font = Enum.Font.Gotham
		rotuloDesc.TextSize = 12
		rotuloDesc.TextColor3 = COR_CINZA
		rotuloDesc.TextXAlignment = Enum.TextXAlignment.Left
		rotuloDesc.TextWrapped = true
		rotuloDesc.Text = quest.Descricao
		rotuloDesc.Parent = linha
		local rotuloProg = Instance.new("TextLabel")
		rotuloProg.Size = UDim2.new(1, -140, 0, 18)
		rotuloProg.Position = UDim2.new(0, 10, 0, 50)
		rotuloProg.BackgroundTransparency = 1
		rotuloProg.Font = Enum.Font.Gotham
		rotuloProg.TextSize = 13
		rotuloProg.TextColor3 = COR_TITULO
		rotuloProg.TextXAlignment = Enum.TextXAlignment.Left
		rotuloProg.Text = "Progresso: " .. quest.Progresso .. "/" .. quest.Meta .. "  •  Recompensa: " .. quest.Ouro .. " ouro + " .. quest.XPGilda .. " XP de guilda"
		rotuloProg.Parent = linha
		if quest.Recompensada then
			local selo = Instance.new("TextLabel")
			selo.Size = UDim2.new(0, 120, 0, 32)
			selo.Position = UDim2.new(1, -130, 0, 20)
			selo.BackgroundTransparency = 1
			selo.Font = Enum.Font.GothamBold
			selo.TextSize = 14
			selo.TextColor3 = Color3.fromRGB(120, 255, 140)
			selo.Text = "✓ Concluída"
			selo.Parent = linha
		elseif quest.Pronta then
			local botaoConcluir = CriarBotao(linha, "Concluir", "Resgatar!", UDim2.new(1, -130, 0, 20), UDim2.new(0, 120, 0, 32), COR_BOTAO_VERDE)
			botaoConcluir.MouseButton1Click:Connect(function()
				local resultado = Chamar("RF_ConcluirQuestGuilda", quest.Id)
				if resultado then
					MostrarResultado(resultado)
					AtualizarQuests()
				end
			end)
		elseif not quest.Aceita then
			local botaoAceitar = CriarBotao(linha, "Aceitar", "Aceitar", UDim2.new(1, -130, 0, 20), UDim2.new(0, 120, 0, 32), COR_BOTAO)
			botaoAceitar.MouseButton1Click:Connect(function()
				local resultado = Chamar("RF_AceitarQuestGuilda", quest.Id)
				if resultado then
					MostrarResultado(resultado)
					AtualizarQuests()
				end
			end)
		else
			local selo = Instance.new("TextLabel")
			selo.Size = UDim2.new(0, 120, 0, 32)
			selo.Position = UDim2.new(1, -130, 0, 20)
			selo.BackgroundTransparency = 1
			selo.Font = Enum.Font.GothamBold
			selo.TextSize = 13
			selo.TextColor3 = COR_CINZA
			selo.Text = "Em andamento..."
			selo.Parent = linha
		end
	end
end

-- ---------------------------------------------------------------------------
-- Aba: Ranking
-- ---------------------------------------------------------------------------

local abaRanking = CriarAba("Ranking", 4)
CriarTexto(abaRanking, "TituloRanking", "Top 10 guildas — as mais fortes de Aethelgard", 15, COR_TITULO, UDim2.new(0, 0, 0, 0), 500)
local listaRanking = CriarLista(abaRanking, "ListaRanking", UDim2.new(0, 0, 0, 30), UDim2.new(1, 0, 0, 330))
local botaoAtualizarRanking = CriarBotao(abaRanking, "BotaoAtualizarRanking", "Atualizar", UDim2.new(0, 0, 0, 368), UDim2.new(0, 120, 0, 36), COR_BOTAO)

botaoAtualizarRanking.MouseButton1Click:Connect(function()
	AtualizarRanking()
end)

function AtualizarRanking()
	local ranking = Chamar("RF_ObterRankingGuildas")
	LimparLista(listaRanking)
	if not ranking or #ranking == 0 then
		local linha = CriarLinha(listaRanking, 40)
		CriarTexto(linha, "Vazio", "Ainda não há guildas no ranking.", 14, COR_CINZA, UDim2.new(0, 10, 0, 8), 460)
		return
	end
	for _, entrada in ipairs(ranking) do
		local linha = CriarLinha(listaRanking, 40)
		local corPosicao = COR_TEXTO
		if entrada.Posicao == 1 then
			corPosicao = Color3.fromRGB(255, 214, 90)
		elseif entrada.Posicao == 2 then
			corPosicao = Color3.fromRGB(200, 200, 210)
		elseif entrada.Posicao == 3 then
			corPosicao = Color3.fromRGB(220, 150, 80)
		end
		local rotulo = Instance.new("TextLabel")
		rotulo.Size = UDim2.new(1, -20, 1, 0)
		rotulo.Position = UDim2.new(0, 10, 0, 0)
		rotulo.BackgroundTransparency = 1
		rotulo.Font = Enum.Font.GothamBold
		rotulo.TextSize = 15
		rotulo.TextColor3 = corPosicao
		rotulo.TextXAlignment = Enum.TextXAlignment.Left
		rotulo.Text = entrada.Posicao .. ". " .. entrada.Nome .. " [" .. entrada.Tag .. "]  •  Nv " .. entrada.Nivel .. "  •  " .. entrada.Pontuacao .. " pts  •  " .. entrada.Membros .. " membros"
		rotulo.Parent = linha
	end
end

-- ---------------------------------------------------------------------------
-- Aba: Chat da guilda
-- ---------------------------------------------------------------------------

local abaChat = CriarAba("Chat", 5)
local listaChat = CriarLista(abaChat, "ListaChat", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 340))
local caixaChat = CriarCaixaTexto(abaChat, "CaixaChat", "Fale com a sua guilda...", UDim2.new(0, 0, 0, 348), UDim2.new(0, 380, 0, 36))
local botaoEnviarChat = CriarBotao(abaChat, "BotaoEnviarChat", "Enviar", UDim2.new(0, 388, 0, 348), UDim2.new(0, 100, 0, 36), COR_BOTAO_VERDE)

local function AdicionarMensagemChat(mensagem)
	local linha = CriarLinha(listaChat, 30)
	local rotulo = Instance.new("TextLabel")
	rotulo.Size = UDim2.new(1, -20, 1, 0)
	rotulo.Position = UDim2.new(0, 10, 0, 0)
	rotulo.BackgroundTransparency = 1
	rotulo.Font = Enum.Font.Gotham
	rotulo.TextSize = 14
	rotulo.TextColor3 = COR_TEXTO
	rotulo.TextXAlignment = Enum.TextXAlignment.Left
	rotulo.TextWrapped = true
	rotulo.Text = mensagem.De .. ": " .. mensagem.Texto
	rotulo.Parent = linha
	listaChat.CanvasPosition = Vector2.new(0, 100000)
end

local function EnviarChat()
	local texto = caixaChat.Text
	if texto == "" then
		return
	end
	local remote = Remotes["RE_ChatGuilda"]
	if remote then
		remote:FireServer(texto)
	end
	caixaChat.Text = ""
end

botaoEnviarChat.MouseButton1Click:Connect(EnviarChat)
caixaChat.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		EnviarChat()
	end
end)

function AtualizarChat()
	LimparLista(listaChat)
	local historico = Chamar("RF_ObterChatGuilda")
	if type(historico) == "table" then
		for _, mensagem in ipairs(historico) do
			AdicionarMensagemChat(mensagem)
		end
	end
end

if Remotes["RE_ChatGuilda"] then
	Remotes["RE_ChatGuilda"].OnClientEvent:Connect(function(mensagem)
		if type(mensagem) == "table" and mensagem.De and mensagem.Texto then
			AdicionarMensagemChat(mensagem)
		end
	end)
end

-- ---------------------------------------------------------------------------
-- Popup de convite recebido
-- ---------------------------------------------------------------------------

local conviteAtual = nil

local popupConvite = Instance.new("Frame")
popupConvite.Name = "PopupConvite"
popupConvite.AnchorPoint = Vector2.new(0.5, 0.5)
popupConvite.Position = UDim2.new(0.5, 0, 0.35, 0)
popupConvite.Size = UDim2.new(0, 380, 0, 170)
popupConvite.BackgroundColor3 = Color3.fromRGB(35, 25, 60)
popupConvite.BorderSizePixel = 0
popupConvite.Visible = false
popupConvite.Parent = gui

local cantoPopup = Instance.new("UICorner")
cantoPopup.CornerRadius = UDim.new(0, 14)
cantoPopup.Parent = popupConvite

local textoConvite = Instance.new("TextLabel")
textoConvite.Name = "TextoConvite"
textoConvite.Size = UDim2.new(1, -24, 0, 80)
textoConvite.Position = UDim2.new(0, 12, 0, 12)
textoConvite.BackgroundTransparency = 1
textoConvite.Font = Enum.Font.GothamBold
textoConvite.TextSize = 16
textoConvite.TextColor3 = COR_TEXTO
textoConvite.TextWrapped = true
textoConvite.Text = ""
textoConvite.Parent = popupConvite

local botaoAceitarConvite = CriarBotao(popupConvite, "Aceitar", "Aceitar", UDim2.new(0, 30, 0, 110), UDim2.new(0, 150, 0, 40), COR_BOTAO_VERDE)
local botaoRecusarConvite = CriarBotao(popupConvite, "Recusar", "Recusar", UDim2.new(0, 200, 0, 110), UDim2.new(0, 150, 0, 40), COR_BOTAO_VERMELHO)

botaoAceitarConvite.MouseButton1Click:Connect(function()
	if conviteAtual then
		local resultado = Chamar("RF_ResponderConviteGuilda", true, conviteAtual.GuildaId)
		if resultado then
			MostrarResultado(resultado)
			if resultado.Sucesso then
				MostrarAba("Minha Guilda")
			end
		end
	end
	conviteAtual = nil
	popupConvite.Visible = false
end)

botaoRecusarConvite.MouseButton1Click:Connect(function()
	if conviteAtual then
		Chamar("RF_ResponderConviteGuilda", false, conviteAtual.GuildaId)
	end
	conviteAtual = nil
	popupConvite.Visible = false
end)

if Remotes["RE_ConviteGuilda"] then
	Remotes["RE_ConviteGuilda"].OnClientEvent:Connect(function(convite)
		if type(convite) == "table" and convite.GuildaId then
			conviteAtual = convite
			textoConvite.Text = "🛡️ " .. (convite.De or "Um herói") .. " convidou você para a guilda " .. (convite.Nome or "?") .. " [" .. (convite.Tag or "?") .. "]! Aceita?"
			popupConvite.Visible = true
		end
	end)
end

-- ---------------------------------------------------------------------------
-- Abrir e fechar
-- ---------------------------------------------------------------------------

botaoGuilda.MouseButton1Click:Connect(function()
	janela.Visible = not janela.Visible
	if janela.Visible then
		MostrarAba(abaAtual)
	end
end)

botaoFechar.MouseButton1Click:Connect(function()
	janela.Visible = false
end)

MostrarAba("Minha Guilda")
