-- Local no Studio: ServerScriptService/Services/EventInit.server.lua
-- O que faz: liga os serviços de eventos, dopamina e recompensa diária
-- sozinhos, sem precisar editar o Main.server.lua. Espera a pasta de
-- remotes que o Main cria, carrega o EventService, o ChestService e o
-- DailyRewardService (na mesma pasta) e chama o Init de cada um.
--
-- REMOTE CRIADO AQUI: RE_DanoFlutuante (RemoteEvent) — o CombatService
-- dispara este evento quando causa dano (args: jogador que causou,
-- posição, valor, foiCritico) e o cliente DanoFlutuante mostra os
-- números flutuantes na tela. Ele é criado aqui porque o EventInit é
-- quem centraliza os sistemas de dopamina.
--
-- Se algo falhar, só avisa no console: o resto do jogo continua
-- funcionando sem os eventos.

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Espera a pasta ReplicatedStorage/Remotes que o Main.server.lua cria.
-- O limite é de 30 segundos; se a pasta não aparecer, cada serviço
-- cria uma pasta de reserva no próprio Init, em último caso.
local remotes = nil
local tentativas = 0
while not remotes and tentativas < 300 do
	remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		task.wait(0.1)
		tentativas = tentativas + 1
	end
end

-- RemoteEvent dos números de dano flutuantes (criado aqui, ver acima).
if remotes then
	local reDano = remotes:FindFirstChild("RE_DanoFlutuante")
	if not reDano then
		reDano = Instance.new("RemoteEvent")
		reDano.Name = "RE_DanoFlutuante"
		reDano.Parent = remotes
	end
end

local services = ServerScriptService:WaitForChild("Services")

-- EventService: chefe mundial, invasão, XP em dobro e torneio.
local okEvento, EventService = pcall(function()
	return require(services:WaitForChild("EventService"))
end)
if not okEvento or not EventService then
	warn("[EventInit] Não foi possível carregar o EventService: " .. tostring(EventService))
else
	local initOk, initErro = pcall(EventService.Init, remotes)
	if not initOk then
		warn("[EventInit] Falha ao iniciar o EventService: " .. tostring(initErro))
	end
end

-- ChestService: baús de tesouro espalhados pelas zonas.
local okBau, ChestService = pcall(function()
	return require(services:WaitForChild("ChestService"))
end)
if not okBau or not ChestService then
	warn("[EventInit] Não foi possível carregar o ChestService: " .. tostring(ChestService))
else
	local initOk, initErro = pcall(ChestService.Init, remotes)
	if not initOk then
		warn("[EventInit] Falha ao iniciar o ChestService: " .. tostring(initErro))
	end
end

-- DailyRewardService: recompensa diária de 7 dias.
local okRecompensa, DailyRewardService = pcall(function()
	return require(services:WaitForChild("DailyRewardService"))
end)
if not okRecompensa or not DailyRewardService then
	warn("[EventInit] Não foi possível carregar o DailyRewardService: " .. tostring(DailyRewardService))
else
	local initOk, initErro = pcall(DailyRewardService.Init, remotes)
	if not initOk then
		warn("[EventInit] Falha ao iniciar o DailyRewardService: " .. tostring(initErro))
	end
end
