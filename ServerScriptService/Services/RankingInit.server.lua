-- Local no Studio: ServerScriptService/Services/RankingInit.server.lua
-- O que faz: liga o RankingService sozinho, sem precisar editar o
-- Main.server.lua. Espera a pasta de remotes que o Main cria (ele roda
-- junto no início do servidor), encontra o RankingService na mesma
-- pasta e chama o Init dele. Se algo falhar, só avisa no console: o
-- resto do jogo continua funcionando sem o ranking.

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Espera a pasta ReplicatedStorage/Remotes que o Main.server.lua cria.
-- O limite é de 30 segundos; se a pasta não aparecer, o RankingService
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

local services = ServerScriptService:WaitForChild("Services")
local ok, RankingService = pcall(function()
	return require(services:WaitForChild("RankingService"))
end)
if not ok or not RankingService then
	warn("[RankingInit] Não foi possível carregar o RankingService: " .. tostring(RankingService))
	return
end

local initOk, initErro = pcall(RankingService.Init, remotes)
if not initOk then
	warn("[RankingInit] Falha ao iniciar o RankingService: " .. tostring(initErro))
end
