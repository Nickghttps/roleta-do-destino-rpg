-- Local no Studio: ServerScriptService/Services/MusicaInit.server.lua
-- O que faz: liga o MusicaService sozinho, sem precisar editar o
-- Main.server.lua. Espera a pasta de remotes que o Main cria (ele roda
-- junto no início do servidor), encontra o MusicaService na mesma
-- pasta e chama o Init dele. Se algo falhar, só avisa no console: o
-- resto do jogo continua funcionando, e a música fica no volume
-- padrão (0.5, sem mudo) até o jogador mudar na janelinha de música.

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Espera a pasta ReplicatedStorage/Remotes que o Main.server.lua cria.
-- O limite é de 30 segundos; se a pasta não aparecer, o MusicaService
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
local ok, MusicaService = pcall(function()
	return require(services:WaitForChild("MusicaService"))
end)
if not ok or not MusicaService then
	warn("[MusicaInit] Não foi possível carregar o MusicaService: " .. tostring(MusicaService))
	return
end

local initOk, initErro = pcall(MusicaService.Init, remotes)
if not initOk then
	warn("[MusicaInit] Falha ao iniciar o MusicaService: " .. tostring(initErro))
end
