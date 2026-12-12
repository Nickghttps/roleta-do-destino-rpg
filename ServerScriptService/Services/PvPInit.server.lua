-- Local no Studio: ServerScriptService/Services/PvPInit.server.lua
-- O que faz: liga o PvPService sozinho, sem precisar editar o
-- Main.server.lua. Espera a pasta de remotes que o Main cria (ele roda
-- junto no início do servidor), encontra o PvPService na mesma pasta
-- e chama o Init dele. Se algo falhar, só avisa no console: o resto do
-- jogo continua funcionando sem o PvP em mundo aberto.

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Espera a pasta ReplicatedStorage/Remotes que o Main.server.lua cria.
-- O limite é de 30 segundos; se a pasta não aparecer, o PvPService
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
local ok, PvPService = pcall(function()
	return require(services:WaitForChild("PvPService"))
end)
if not ok or not PvPService then
	warn("[PvPInit] Não foi possível carregar o PvPService: " .. tostring(PvPService))
	return
end

local initOk, initErro = pcall(PvPService.Init, remotes)
if not initOk then
	warn("[PvPInit] Falha ao iniciar o PvPService: " .. tostring(initErro))
end
