-- PenguinGame : hub, monture, course de glisse, récompenses, boutique (serveur autoritaire)
-- Propriétaire : agent Monture.
-- Attributs joueur écrits ici : Zone ("Hub"/"Track"), State ("Loading"/"Hub"/"Idle"/"Charging"/"Sliding"/"Result"), ChargeStart
-- Attributs lus : CarryingEgg (agent Œufs) -> départ en glisse refusé tant que c'est true.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PhysicsService = game:GetService("PhysicsService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

Players.CharacterAutoLoads = true

local Config = require(RS:WaitForChild("Config"))
local Rarities = require(RS:WaitForChild("PenguinRarities"))
local TrackBuilder = require(ServerStorage:WaitForChild("TrackBuilder"))
local PenguinBuilder = require(ServerStorage:WaitForChild("PenguinBuilder"))
local PlayerData = require(ServerStorage:WaitForChild("PlayerData"))

local Remotes = RS:WaitForChild("Remotes")
local ActionRemote = Remotes:WaitForChild("Action")
local ShopRemote = Remotes:WaitForChild("Shop")
local RunRemote = Remotes:WaitForChild("Run")
local FXRemote = Remotes:WaitForChild("FX")

-- Groupes de collision : pingouins entre eux non, cavaliers avec rien
pcall(function() PhysicsService:RegisterCollisionGroup("Penguins") end)
pcall(function() PhysicsService:RegisterCollisionGroup("Riders") end)
PhysicsService:CollisionGroupSetCollidable("Penguins", "Penguins", false)
local function refreshRiderGroup()
	for _, g in ipairs(PhysicsService:GetRegisteredCollisionGroups()) do
		pcall(function() PhysicsService:CollisionGroupSetCollidable("Riders", g.name, false) end)
	end
end
refreshRiderGroup()

local tracksFolder = Workspace:FindFirstChild("Tracks") or Instance.new("Folder")
tracksFolder.Name = "Tracks"
tracksFolder.Parent = Workspace
local penguinsFolder = Workspace:FindFirstChild("Penguins") or Instance.new("Folder")
penguinsFolder.Name = "Penguins"
penguinsFolder.Parent = Workspace

-- Aperçus des pingouins pour l'interface (ViewportFrame côté client)
do
	local previews = RS:FindFirstChild("PenguinPreviews")
	if previews then previews:Destroy() end
	previews = Instance.new("Folder")
	previews.Name = "PenguinPreviews"
	for _, r in ipairs(Rarities.Rarities) do
		local ok, m = pcall(PenguinBuilder.BuildForRarity, r.Id, CFrame.new(0, PenguinBuilder.GroundOffset, 0), { Static = true })
		if ok and m then
			m.Name = r.Id
			m.Parent = previews
		end
	end
	previews.Parent = RS
end

local SLOT_SPACING = 400
local MAX_SLOTS = 40
local START_Z = 4
local START_Y = 1 + PenguinBuilder.GroundOffset + 0.15 -- dessus de la piste (Y=1) + demi-hauteur du Root
local FADE_TIME = 0.45
local slots = {}
local sessions = {}

local hub = Workspace:WaitForChild("Hub")
local hubSpawn = hub:WaitForChild("HubSpawn")

-- Utilitaires -------------------------------------------------------------------
local function setZone(player, s, zone)
	s.zone = zone
	player:SetAttribute("Zone", zone)
end

local function setState(player, s, st)
	s.state = st
	player:SetAttribute("State", st)
end

local function toast(player, msg, good)
	FXRemote:FireClient(player, "Toast", msg, good == true)
end

local function getAlive(player)
	local char = player.Character
	if not char or not char.Parent then return nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hum or not hrp or hum.Health <= 0 then return nil end
	return char, hum, hrp
end

local function spawnCFrame()
	local p = hubSpawn.Position + Vector3.new(math.random(-6, 6), 4, math.random(-6, 6))
	return CFrame.new(p)
end

local function saveData(player)
	PlayerData.Save(player)
end

-- Cavalier : collisions coupées + sans masse pendant la course
local function setRider(s, char, on)
	if on then
		s.riderParts = s.riderParts or {}
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("BasePart") and not s.riderParts[d] then
				s.riderParts[d] = { d.CollisionGroup, d.Massless }
				d.CollisionGroup = "Riders"
				d.Massless = true
			end
		end
	elseif s.riderParts then
		for part, saved in pairs(s.riderParts) do
			if part.Parent then
				part.CollisionGroup = saved[1]
				part.Massless = saved[2]
			end
		end
		s.riderParts = nil
	end
end

local function mount(player, s)
	local char, hum = getAlive(player)
	if not char or not s.seat or not s.seat.Parent then return false end
	setRider(s, char, true)
	if s.seat.Occupant == hum then return true end
	hum.Sit = false
	char:PivotTo(s.seat.CFrame * CFrame.new(0, 3, 0))
	s.seat:Sit(hum)
	return true
end

local function dismount(player, s)
	if s.seat then
		local w = s.seat:FindFirstChild("SeatWeld")
		if w then w:Destroy() end
	end
	local char = player.Character
	if char then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then hum.Sit = false end
		setRider(s, char, false)
	end
	s.riderParts = nil
end

local function teardownTrack(s)
	if s.track then s.track:Destroy() end
	if s.penguin then s.penguin:Destroy() end
	s.track, s.penguin, s.root, s.seat, s.velocity = nil, nil, nil, nil, nil
end

-- Cycle d'une course -----------------------------------------------------------
local function prepareRun(player)
	local s = sessions[player]
	if not s or not s.loaded then return end
	teardownTrack(s)

	local data = s.data
	local mapCfg = Config.MapById[data.Map] or Config.Maps[1]
	local slotX = s.slot * SLOT_SPACING
	local track, obstacles, boosts = TrackBuilder.Build(mapCfg, slotX, player.UserId, math.random(1, 2147483646))
	track.Parent = tracksFolder

	local eq = PlayerData.GetEquipped(player)
	local rarityId = (eq and Rarities.RarityById[eq.Rarity]) and eq.Rarity or "commun"
	local penguin = PenguinBuilder.BuildForRarity(rarityId, CFrame.new(slotX, START_Y, START_Z), { Fur = data.Fur })
	penguin.Name = tostring(player.UserId)
	penguin.Parent = penguinsFolder
	penguin.Root.RootPriority = 10

	s.track, s.penguin, s.root, s.seat = track, penguin, penguin.Root, penguin:FindFirstChild("RideSeat")
	s.rarityId, s.rarity = rarityId, Rarities.RarityById[rarityId]
	s.mapCfg = mapCfg
	s.centerX = slotX
	s.overlap = OverlapParams.new()
	s.overlap.FilterType = Enum.RaycastFilterType.Include
	s.overlap.FilterDescendantsInstances = { obstacles, boosts }
	s.speed, s.lat, s.stun, s.hits, s.runTime = 0, 0, 0, 0, 0
	s.hitGroups = {}
	s.steer = 0
	setState(player, s, "Idle")
	mount(player, s)
end

local function launch(player, s, power)
	local root = s.root
	if not root or not root.Parent then return end
	setState(player, s, "Sliding")
	s.runTime = 0
	s.speed = Config.LaunchSpeed(s.data.Power) * power * (s.rarity and s.rarity.Speed or 1)
	s.lat, s.stun, s.hits = 0, 0, 0
	s.hitGroups = {}
	s.velocity = root:FindFirstChild("Slide")
	s.velocity.PlaneVelocity = Vector2.new(0, -s.speed)
	s.velocity.Enabled = true
	root.Upright.Enabled = true
	root.Anchored = false
	pcall(function() root:SetNetworkOwner(nil) end)
	root.SnowAttachment.SnowFX.Enabled = true
	for _, n in ipairs({ "SprayL", "SprayR" }) do
		local a = root:FindFirstChild(n)
		if a and a:FindFirstChild("SprayFX") then a.SprayFX.Enabled = true end
	end
end

local function finishRun(player, s, silent)
	if s.state ~= "Sliding" then return end
	s.state = "Result"
	local root = s.root
	local dist = 0
	if root and root.Parent then
		dist = math.max(0, math.floor(-root.Position.Z))
		if s.velocity then s.velocity.Enabled = false end
		root.AssemblyLinearVelocity = Vector3.zero
		root.Anchored = true
		root.SnowAttachment.SnowFX.Enabled = false
		for _, n in ipairs({ "SprayL", "SprayR" }) do
			local a = root:FindFirstChild(n)
			if a and a:FindFirstChild("SprayFX") then a.SprayFX.Enabled = false end
		end
	end
	local data = s.data
	local mapCfg = s.mapCfg
	local fur = Config.FurById[data.Fur] or Config.Furs[1]
	local rarity = s.rarity or Rarities.RarityById.commun
	local reachedEnd = dist >= mapCfg.Length - 30
	local noHit = (s.hits == 0 and dist > 50)
	local mult = 1 + fur.Bonus + rarity.Money + (noHit and Config.NoHitBonus or 0)
	local earned = math.floor(dist * Config.RewardPerStud * mapCfg.Reward * mult)
	local newRecord = dist > data.Best
	if newRecord then data.Best = dist end
	PlayerData.AddMoney(player, earned) -- recopie aussi les attributs (Sync)
	task.spawn(saveData, player)
	if not silent then
		RunRemote:FireClient(player, {
			distance = dist,
			earned = earned,
			best = data.Best,
			newRecord = newRecord,
			noHit = noHit,
			furBonus = fur.Bonus,
			rarityId = rarity.Id,
			rarityName = rarity.Name,
			rarityBonus = rarity.Money,
			raritySpeed = rarity.Speed,
			mapReward = mapCfg.Reward,
			reachedEnd = reachedEnd,
			hits = s.hits,
		})
	end
	setState(player, s, "Result")
end

local function updateSlide(player, s, dt)
	local root = s.root
	if not root or not root.Parent then
		finishRun(player, s)
		return
	end
	local pos = root.Position
	s.runTime += dt

	-- Décélération (Glisse améliorée + rareté réduisent les frottements)
	local glide = Config.GlideFactor(s.data.Glide) * (s.rarity and s.rarity.Glide or 1)
	local decel = (Config.BaseDecel + Config.DragDecel * s.speed) * glide
	s.speed = math.max(0, s.speed - decel * dt)

	-- Direction gauche/droite
	s.stun = math.max(0, s.stun - dt)
	local steer = (s.stun > 0) and 0 or (s.steer or 0)
	local maxLat = math.clamp(s.speed * 0.55, 0, 34)
	s.lat += (steer * maxLat - s.lat) * math.min(1, dt * 9)
	local half = s.mapCfg.Width / 2 - 3
	local dx = pos.X - s.centerX
	if (dx > half and s.lat > 0) or (dx < -half and s.lat < 0) then
		s.lat = 0
	end
	s.velocity.PlaneVelocity = Vector2.new(s.lat, -s.speed)
	-- le pingouin se penche dans les virages
	root.Upright.CFrame = CFrame.Angles(0, -s.lat * 0.006, -s.lat * 0.009)

	-- Obstacles et boosts
	local parts = Workspace:GetPartBoundsInBox(root.CFrame, Vector3.new(4.8, 4, 7.8), s.overlap)
	for _, part in ipairs(parts) do
		local kind = part:GetAttribute("Kind")
		local gid = part:GetAttribute("Group")
		if kind and gid and not s.hitGroups[gid] then
			s.hitGroups[gid] = true
			if kind == "Hit" then
				local slow = part:GetAttribute("Slow") or 0.5
				s.speed *= slow
				s.hits += 1
				s.stun = 0.35
				local dirx = pos.X - part.Position.X
				if math.abs(dirx) < 0.5 then dirx = (math.random() < 0.5) and -1 or 1 end
				s.lat = math.sign(dirx) * 14
				root:ApplyImpulse(Vector3.new(0, root.AssemblyMass * 36, 0))
				root.HitAttachment.HitFX:Emit(30)
				FXRemote:FireClient(player, "Hit", 1 - slow)
			elseif kind == "Boost" then
				s.speed = math.min(s.speed + 28, 300)
				FXRemote:FireClient(player, "Boost")
			end
		end
	end

	-- Fin de glissade
	if s.speed < Config.MinSpeed or pos.Z <= -(s.mapCfg.Length - 14) or s.runTime > 150 or pos.Y < -40 then
		finishRun(player, s)
	end
end

-- Transitions hub <-> piste ------------------------------------------------------------
local function startGlide(player, s)
	if not s.loaded or s.busy or s.zone ~= "Hub" then return end
	if player:GetAttribute("CarryingEgg") == true then
		toast(player, "Pose ton œuf avant de glisser !", false)
		return
	end
	if not getAlive(player) then return end
	s.busy = true
	FXRemote:FireClient(player, "Fade", true)
	task.wait(FADE_TIME)
	if sessions[player] ~= s or not getAlive(player) or player:GetAttribute("CarryingEgg") == true then
		s.busy = false
		if player.Parent then FXRemote:FireClient(player, "Fade", false) end
		return
	end
	refreshRiderGroup()
	setZone(player, s, "Track")
	local ok, err = pcall(prepareRun, player)
	if not ok then
		warn("[PenguinGame] Départ impossible : " .. tostring(err))
		dismount(player, s)
		teardownTrack(s)
		setZone(player, s, "Hub")
		setState(player, s, "Hub")
	end
	s.busy = false
	FXRemote:FireClient(player, "Fade", false)
end

local function returnToHub(player, s)
	if not s.loaded or s.busy or s.zone ~= "Track" then return end
	if s.state == "Sliding" then return end
	s.busy = true
	FXRemote:FireClient(player, "Fade", true)
	task.wait(FADE_TIME)
	if sessions[player] ~= s then return end
	dismount(player, s)
	teardownTrack(s)
	local char, _, hrp = getAlive(player)
	if char then
		-- le client redevient propriétaire de son personnage, puis on le téléporte (serveur + client)
		pcall(function() hrp:SetNetworkOwner(player) end)
		local cf = spawnCFrame()
		char:PivotTo(cf)
		hrp.AssemblyLinearVelocity = Vector3.zero
		FXRemote:FireClient(player, "Teleport", cf)
		task.delay(0.3, function()
			local c2, _, h2 = getAlive(player)
			if c2 == char and s.zone == "Hub" and (h2.Position - hubSpawn.Position).Magnitude > 60 then
				char:PivotTo(cf)
			end
		end)
	end
	setZone(player, s, "Hub")
	setState(player, s, "Hub")
	s.busy = false
	FXRemote:FireClient(player, "Fade", false)
end

-- Personnage mort / réinitialisé sur la piste : on termine proprement
local function onCharacterLost(player)
	local s = sessions[player]
	if not s or s.zone ~= "Track" then return end
	if s.state == "Sliding" then
		finishRun(player, s, true) -- l'argent parcouru est quand même gagné
	end
	s.riderParts = nil
	teardownTrack(s)
	s.busy = false
	setZone(player, s, "Hub")
	if s.loaded then setState(player, s, "Hub") end
end

-- Tapis de lancement du hub ----------------------------------------------------------------
local function getPad()
	local area = hub:FindFirstChild("LaunchArea")
	return area and area:FindFirstChild("LaunchPad", true)
end

local function onPad(pos)
	local pad = getPad()
	if not pad then return false end
	local rel = pad.CFrame:PointToObjectSpace(pos)
	local h = pad.Size / 2
	return math.abs(rel.X) <= h.X + 0.5 and math.abs(rel.Z) <= h.Z + 0.5 and rel.Y > -2 and rel.Y < 10
end

local function periodic(player, s)
	if not s.loaded or s.busy then return end
	if s.zone == "Hub" then
		local _, _, hrp = getAlive(player)
		if hrp and onPad(hrp.Position) then
			local now = os.clock()
			if player:GetAttribute("CarryingEgg") == true then
				if now - (s.lastPadToast or 0) > 2.5 then
					s.lastPadToast = now
					toast(player, "Pose ton œuf avant de glisser !", false)
				end
			elseif now - (s.lastPad or 0) > 2 then
				s.lastPad = now
				task.spawn(startGlide, player, s)
			end
		end
	elseif s.zone == "Track" then
		-- garde-fou : le cavalier reste en selle
		local _, hum = getAlive(player)
		if hum and s.seat and s.seat.Parent and s.seat.Occupant ~= hum then
			mount(player, s)
		end
	end
end

local tick = 0
RunService.Heartbeat:Connect(function(dt)
	for player, s in pairs(sessions) do
		if s.state == "Sliding" then
			local ok, err = pcall(updateSlide, player, s, dt)
			if not ok then
				warn("[Penguin] Erreur de glisse : " .. tostring(err))
				finishRun(player, s)
			end
		end
	end
	tick += dt
	if tick >= 0.2 then
		tick = 0
		for player, s in pairs(sessions) do
			local ok, err = pcall(periodic, player, s)
			if not ok then warn("[Penguin] " .. tostring(err)) end
		end
	end
end)

-- Actions du joueur ------------------------------------------------------------
ActionRemote.OnServerEvent:Connect(function(player, action, arg)
	local s = sessions[player]
	if not s or not s.loaded or typeof(action) ~= "string" then return end
	if action == "Glide" then
		if s.zone == "Hub" then task.spawn(startGlide, player, s) end
		return
	elseif action == "Hub" then
		if s.zone == "Track" then task.spawn(returnToHub, player, s) end
		return
	end
	if s.zone ~= "Track" or s.busy then return end
	if action == "Charge" then
		if s.state == "Idle" then
			setState(player, s, "Charging")
			player:SetAttribute("ChargeStart", Workspace:GetServerTimeNow())
		end
	elseif action == "Release" then
		if s.state == "Charging" then
			local t = Workspace:GetServerTimeNow() - (player:GetAttribute("ChargeStart") or 0)
			local phase = (t / Config.ChargePeriod) % 1
			local expected = 1 - math.abs(2 * phase - 1)
			local p = expected
			-- on accepte la valeur affichée côté client (compense la latence) si elle est cohérente
			if typeof(arg) == "number" and arg == arg and math.abs(arg - expected) <= 0.2 then
				p = arg
			end
			launch(player, s, math.clamp(p, 0.1, 1))
		end
	elseif action == "Steer" then
		if typeof(arg) == "number" and arg == arg then
			s.steer = (arg > 0.1) and 1 or ((arg < -0.1) and -1 or 0)
		end
	elseif action == "Replay" then
		if s.state == "Result" then
			s.busy = true
			local ok, err = pcall(prepareRun, player)
			s.busy = false
			if not ok then warn("[PenguinGame] Rejouer : " .. tostring(err)) end
		end
	end
end)

-- Boutique -----------------------------------------------------------------------
local function canRebuild(s)
	return s.zone == "Track" and not s.busy and (s.state == "Idle" or s.state == "Result")
end

ShopRemote.OnServerInvoke = function(player, action, id)
	local s = sessions[player]
	if not s or not s.loaded then return false, "Chargement en cours..." end
	if typeof(action) ~= "string" or typeof(id) ~= "string" or #id > 40 then return false, "Requête invalide" end
	local data = s.data

	if action == "BuyUpgrade" then
		local u = Config.Upgrades[id]
		if not u then return false, "Amélioration inconnue" end
		local lvl = data[id]
		if lvl >= u.Max then return false, "Niveau maximum atteint" end
		local cost = Config.UpgradeCost(id, lvl)
		if not PlayerData.TrySpend(player, cost) then return false, "Pas assez d'argent" end
		data[id] = lvl + 1
		PlayerData.Sync(player)
		task.spawn(saveData, player)
		return true, u.Name .. " niveau " .. (lvl + 1) .. " !"

	elseif action == "BuyFur" then
		local fur = Config.FurById[id]
		if not fur then return false, "Fourrure inconnue" end
		if data.Furs[id] then return false, "Déjà possédée" end
		if not PlayerData.TrySpend(player, fur.Price) then return false, "Pas assez d'argent" end
		data.Furs[id] = true
		data.Fur = id
		if s.penguin then PenguinBuilder.ApplyFur(s.penguin, id) end
		PlayerData.Sync(player)
		task.spawn(saveData, player)
		return true, "Fourrure " .. fur.Name .. " achetée !"

	elseif action == "EquipFur" then
		if not Config.FurById[id] or not data.Furs[id] then return false, "Fourrure non possédée" end
		data.Fur = id
		if s.penguin then PenguinBuilder.ApplyFur(s.penguin, id) end
		PlayerData.Sync(player)
		task.spawn(saveData, player)
		return true, "Fourrure équipée"

	elseif action == "EquipPenguin" then
		if s.state == "Sliding" or s.state == "Charging" then return false, "Attends la fin de la glissade" end
		if not PlayerData.Equip(player, id) then return false, "Pingouin introuvable" end
		task.spawn(saveData, player)
		local eq = PlayerData.GetEquipped(player)
		local r = eq and Rarities.RarityById[eq.Rarity]
		if canRebuild(s) then
			s.busy = true
			local ok, err = pcall(prepareRun, player)
			s.busy = false
			if not ok then warn("[PenguinGame] Équiper : " .. tostring(err)) end
		end
		return true, "🐧 Pingouin " .. (r and r.Name or "") .. " équipé !"

	elseif action == "BuyMap" or action == "SelectMap" then
		local map = Config.MapById[id]
		if not map then return false, "Map inconnue" end
		if action == "BuyMap" then
			if data.Maps[id] then return false, "Déjà débloquée" end
			if not PlayerData.TrySpend(player, map.Price) then return false, "Pas assez d'argent" end
			data.Maps[id] = true
		elseif not data.Maps[id] then
			return false, "Map verrouillée"
		end
		if s.zone == "Track" and not canRebuild(s) then
			PlayerData.Sync(player)
			return false, "Attends la fin de la glissade"
		end
		data.Map = id
		PlayerData.Sync(player)
		task.spawn(saveData, player)
		if canRebuild(s) then
			s.busy = true
			local ok, err = pcall(prepareRun, player)
			s.busy = false
			if not ok then warn("[PenguinGame] Map : " .. tostring(err)) end
		end
		return true, map.Name
	end
	return false, "Action inconnue"
end

-- Joueurs ---------------------------------------------------------------------------
local function takeSlot(player)
	for i = 0, MAX_SLOTS - 1 do
		if not slots[i] then
			slots[i] = player
			return i
		end
	end
	return nil
end

local function onCharacterAdded(player, char)
	local s = sessions[player]
	if not s then return end
	for _, c in ipairs(s.charConns) do c:Disconnect() end
	table.clear(s.charConns)
	s.riderParts = nil
	local hum = char:WaitForChild("Humanoid", 10)
	if hum then
		table.insert(s.charConns, hum.Died:Connect(function() onCharacterLost(player) end))
	end
	-- un nouveau personnage apparaît toujours au hub
	if s.zone == "Track" then onCharacterLost(player) end
	setZone(player, s, "Hub")
	if s.loaded and s.state ~= "Hub" then setState(player, s, "Hub") end
end

local function onPlayerAdded(player)
	if sessions[player] then return end
	local slot = takeSlot(player)
	if slot == nil then
		player:Kick("Serveur plein")
		return
	end
	local s = { slot = slot, loaded = false, state = "Loading", zone = "Hub", data = {}, steer = 0, charConns = {}, busy = false }
	sessions[player] = s
	player:SetAttribute("State", "Loading")
	player:SetAttribute("Zone", "Hub")

	s.connAdded = player.CharacterAdded:Connect(function(char) onCharacterAdded(player, char) end)
	s.connRemoving = player.CharacterRemoving:Connect(function() onCharacterLost(player) end)
	if player.Character then task.spawn(onCharacterAdded, player, player.Character) end

	local data = PlayerData.Load(player)
	if sessions[player] ~= s or not data then return end -- le joueur est parti pendant le chargement

	s.data = data
	s.loaded = true
	PlayerData.Sync(player)
	setState(player, s, "Hub")
	if not player.Character then
		pcall(function() player:LoadCharacter() end)
	end
end

local function onPlayerRemoving(player)
	local s = sessions[player]
	if not s then return end
	sessions[player] = nil
	if s.connAdded then s.connAdded:Disconnect() end
	if s.connRemoving then s.connRemoving:Disconnect() end
	for _, c in ipairs(s.charConns) do c:Disconnect() end
	teardownTrack(s)
	slots[s.slot] = nil
	PlayerData.Release(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, p)
end

-- (sauvegarde à la fermeture gérée par PlayerData)
