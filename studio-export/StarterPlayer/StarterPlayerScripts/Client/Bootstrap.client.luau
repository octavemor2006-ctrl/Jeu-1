-- Bootstrap (client) : point d'entrée client UNIQUE.
-- Charge chaque ModuleScript de Client.Controllers puis appelle :Init() puis :Start().
-- Ordre : ceux de FIRST d'abord (dans cet ordre), puis les autres par ordre alphabétique.
-- Un contrôleur en erreur est signalé par son nom et n'empêche pas les autres de démarrer.
-- Le client n'envoie que des intentions au serveur ; il n'a autorité sur rien.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("Remotes"))

-- Notifications serveur -> client (provisoire : notification Roblox native).
;(Remotes.Get("Notify") :: RemoteEvent).OnClientEvent:Connect(function(message: string)
	if type(message) ~= "string" then
		return
	end
	print("[Notify]", message)
	pcall(StarterGui.SetCore, StarterGui, "SendNotification", {
		Title = "Snowball Rush",
		Text = message,
		Duration = 5,
	})
end)

local FIRST = { "DataController" }

local startClock = os.clock()
local controllers = {}
local order: { string } = {}
local failed = 0

local function report(name: string, step: string, err: any)
	failed += 1
	warn(`[Client] ÉCHEC du contrôleur {name} pendant {step} : {err}`)
end

local modules = {}
for _, module in script.Parent:WaitForChild("Controllers"):GetChildren() do
	if module:IsA("ModuleScript") then
		modules[module.Name] = module
	end
end
for _, name in FIRST do
	if modules[name] then
		table.insert(order, name)
	end
end
local others = {}
for name in modules do
	if not table.find(FIRST, name) then
		table.insert(others, name)
	end
end
table.sort(others)
for _, name in others do
	table.insert(order, name)
end

for _, name in table.clone(order) do
	local ok, result = pcall(require, modules[name])
	if ok then
		controllers[name] = result
	else
		report(name, "require", result)
		table.remove(order, table.find(order, name))
	end
end
for _, name in order do
	local controller = controllers[name]
	if controller.Init then
		local ok, err = pcall(controller.Init, controller, controllers)
		if not ok then
			report(name, "Init", err)
		end
	end
end
for _, name in order do
	local controller = controllers[name]
	if controller.Start then
		task.spawn(function()
			local ok, err = pcall(controller.Start, controller)
			if not ok then
				report(name, "Start", err)
			end
		end)
	end
end

print(string.format("[Client] prêt (%d contrôleurs, %d en échec, %.0f ms)", #order, failed, (os.clock() - startClock) * 1000))
