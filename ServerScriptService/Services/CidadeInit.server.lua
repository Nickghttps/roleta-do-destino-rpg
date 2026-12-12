-- Local no Studio: ServerScriptService/Services/CidadeInit.server.lua
-- O que faz: liga o CidadeService sozinho, sem precisar editar o
-- Main.server.lua. Espera a pasta de remotes que o Main cria (ele roda
-- junto no início do servidor), encontra o CidadeService na mesma
-- pasta e chama o Init dele. Se algo falhar, só avisa no console: o
-- resto do jogo continua funcionando, e quem ainda não escolheu a
-- cidade inicial nasce na praça central como antes.

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Espera a pasta ReplicatedStorage/Remotes que o Main.server.lua cria.
-- O limite é de 30 segundos; se a pasta não aparecer, o CidadeService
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
local ok, CidadeService = pcall(function()
	return require(services:WaitForChild("CidadeService"))
end)
if not ok or not CidadeService then
	warn("[CidadeInit] Não foi possível carregar o CidadeService: " .. tostring(CidadeService))
	return
end

local initOk, initErro = pcall(CidadeService.Init, remotes)
if not initOk then
	warn("[CidadeInit] Falha ao iniciar o CidadeService: " .. tostring(initErro))
end
