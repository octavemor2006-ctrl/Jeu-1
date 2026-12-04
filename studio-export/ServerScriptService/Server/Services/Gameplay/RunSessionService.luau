-- RunSessionService : chef d'orchestre d'une course. Machine à états PAR JOUEUR, côté serveur.
--
--   Hub -> Preparing -> Launching -> Running -> Finishing -> Results -> Hub
--   (retour à Hub possible depuis n'importe quel état : annulation, mort, retour)
--
-- Le client ne fait que DEMANDER (RequestStartRun, LaunchPress, RequestReturnToHub).
-- Chaque demande n'est acceptée que dans l'état prévu. Chaque changement d'état est envoyé
-- au client (remote RunState) et copié dans l'attribut joueur "RunState".
--
-- Fin de course décidée par le serveur : ligne d'arrivée, arrêt (vitesse trop faible),
-- chute, temps maximal, ou vitesse anormale (course annulée, pas de record).
--
-- Données écrites via PlayerDataService (temporairement, en attendant ProgressionService) :
-- BestDistance, TotalRuns.
--
-- API :
--   RunSessionService:GetState(player) -> string
--   RunSessionService.RunFinished : Signal (player, run)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Remotes = require(Shared.Modules.Remotes)
local Signal = require(Shared.Modules.Signal)
local Formulas = require(Shared.Modules.Formulas)
local LaunchConfig = require(Shared.Config.LaunchConfig)
local RunConfig = require(Shared.Config.RunConfig)
local SnowballConfig = require(Shared.Config.SnowballConfig)
local RemoteGuard = require(script:FindFirstAncestor("Server").Modules.RemoteGuard)

local RunSessionService = {}
RunSessionService.RunFinished = Signal.new()

-- Transitions autorisées (en plus de "retour au Hub", toujours possible).
local TRANSITIONS = {
	Hub = { Preparing = true },
	Preparing = { Launching = true },
	Launching = { Running = true },
	Running = { Finishing = true },
	Finishing = { Results = true },
	Results = {},
}

local PlayerDataService, TrackService, LaunchService, SnowballService, ObstacleService, BaseService
local runStateRemote: RemoteEvent
local sessions = {} -- [Player] = { State, Token, Track?, Run? }

local function noArguments(...)
	return select("#", ...) == 0
end

local function getRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return root :: BasePart
	end
	return nil
end

local function transition(player: Player, session, newState: string, payload: any?): boolean
	if not player.Parent or session.State == "Left" then
		return false
	end
	if newState ~= "Hub" and not TRANSITIONS[session.State][newState] then
		warn(`[RunSession] transition refusée pour {player.Name} : {session.State} -> {newState}`)
		return false
	end
	session.State = newState
	session.Token += 1 -- invalide toutes les actions différées de l'état précédent
	player:SetAttribute("RunState", newState)
	runStateRemote:FireClient(player, newState, payload)
	return true
end

-- Exécute fn après `delay` secondes, seulement si l'état n'a pas changé entre-temps.
local function after(session, delay: number, fn: () -> ())
	local token = session.Token
	task.delay(delay, function()
		if session.Token == token then
			fn()
		end
	end)
end

local function updateRecordStat(player: Player, bestDistance: number)
	local leaderstats = PlayerDataService:GetLeaderstats(player)
	local record = leaderstats:FindFirstChild("Record") :: NumberValue?
	if not record then
		local created = Instance.new("NumberValue")
		created.Name = "Record"
		created.Parent = leaderstats
		record = created
	end
	(record :: NumberValue).Value = math.floor(bestDistance * RunConfig.StudsToMeters)
end

local function returnToHub(player: Player, session, teleport: boolean)
	if session.State == "Hub" then
		return
	end
	LaunchService:Cancel(player)
	SnowballService:Destroy(player)
	player.ReplicationFocus = nil
	session.Track, session.Run = nil, nil
	local root = getRoot(player)
	if root then
		root.Anchored = false
		if teleport and player.Character then
			player.Character:PivotTo(BaseService:GetSpawnCFrame(player)) -- retour dans sa base
		end
	end
	transition(player, session, "Hub")
end

local function showResults(player: Player, session)
	local run = session.Run
	local distance = math.floor(run.MaxDistance)
	local newRecord = false
	if PlayerDataService:IsReady(player) and not run.Invalid then
		PlayerDataService:Increment(player, "TotalRuns", 1)
		if distance > PlayerDataService:GetValue(player, "BestDistance") then
			PlayerDataService:Set(player, "BestDistance", distance)
			newRecord = true
			updateRecordStat(player, distance)
		end
	end
	transition(player, session, "Results", {
		Distance = distance,
		Best = PlayerDataService:GetValue(player, "BestDistance") or 0,
		NewRecord = newRecord,
		Grade = run.Grade,
		LaunchMultiplier = run.Multipliers and run.Multipliers.Total,
		Hits = run.Hits,
		Reason = run.Reason,
		Duration = run.Duration,
		Invalid = run.Invalid,
	})
	RunSessionService.RunFinished:Fire(player, run)
	after(session, RunConfig.ResultsTimeout, function()
		returnToHub(player, session, true)
	end)
end

local function finish(player: Player, session, reason: string, invalid: boolean?)
	if session.State ~= "Running" then
		return
	end
	local run = session.Run
	run.Reason = reason
	run.Invalid = invalid == true
	run.Duration = os.clock() - run.StartClock
	SnowballService:Freeze(player)
	transition(player, session, "Finishing", { Reason = reason })
	after(session, RunConfig.FinishTime, function()
		showResults(player, session)
	end)
end

local function launch(player: Player, session, automatic: boolean)
	if session.State ~= "Launching" then
		return
	end
	local result = LaunchService:Resolve(player, automatic)
	local ball = SnowballService:GetBall(player)
	if not result or not ball then
		returnToHub(player, session, true)
		return
	end
	-- Vitesse = base × (palier × Leg Power × neige × animaux), tout lu côté serveur.
	local multipliers = LaunchService:GetMultipliers(player, result.Multiplier)
	local speed = Formulas.LaunchSpeedFor(multipliers.Total)
	local _, _, direction = session.Track.Axis:Project(ball.Position)
	SnowballService:Launch(player, direction, speed)
	session.Run = {
		StartClock = os.clock(),
		MaxDistance = 0,
		SlowTime = 0,
		Violation = 0,
		Hits = 0,
		HitSet = {},
		SpeedHistory = {}, -- { { Time, Speed } } des ~0,5 dernières secondes
		HitChecks = {}, -- chocs francs dont on attend le ralentissement
		HitViolations = 0,
		Grade = result.Grade,
		LaunchSpeed = speed,
		Multipliers = multipliers,
		Cap = SnowballService:GetSpeedCap(speed),
	}
	transition(player, session, "Running", {
		Grade = result.Grade,
		Position = result.Position,
		Speed = speed,
		Multipliers = multipliers,
		Automatic = automatic,
	})
end

local function startRun(player: Player)
	local session = sessions[player]
	if not session or session.State ~= "Hub" or not PlayerDataService:IsReady(player) then
		return
	end
	local root = getRoot(player)
	local track = TrackService:Get(RunConfig.TrackId)
	if not root or not track then
		return
	end
	if not transition(player, session, "Preparing", { TrackId = track.Id }) then
		return
	end
	session.Track = track
	local model = SnowballService:Spawn(player, track.BallSpawn)
	-- Le personnage attend sur la plateforme de départ ; le streaming suit la boule.
	;(player.Character :: Model):PivotTo(track.Spectator)
	root.Anchored = true
	player.ReplicationFocus = model.PrimaryPart

	after(session, RunConfig.PrepareTime, function()
		local gauge = LaunchService:Begin(player)
		transition(player, session, "Launching", gauge)
		after(session, LaunchConfig.Timeout, function()
			launch(player, session, true)
		end)
	end)
end

-- Surveillance d'une course en cours (appelée à chaque Heartbeat).
local function updateRun(player: Player, session, dt: number)
	local run = session.Run
	local ball = SnowballService:GetBall(player)
	if not ball then
		finish(player, session, "Erreur", true)
		return
	end
	local position = ball.Position
	local speed = ball.AssemblyLinearVelocity.Magnitude
	local distance, lateral, _, closest = session.Track.Axis:Project(position)

	-- La distance retenue ne peut pas progresser plus vite que la vitesse autorisée.
	if distance > run.MaxDistance then
		run.MaxDistance = math.min(distance, run.MaxDistance + run.Cap * dt + 2)
	end

	if speed > run.Cap then
		run.Violation += dt
		if run.Violation > SnowballConfig.ServerViolationTime then
			warn(`[RunSession] vitesse anormale pour {player.Name} : {math.floor(speed)} > {math.floor(run.Cap)}`)
			finish(player, session, "Vitesse anormale", true)
			return
		end
	else
		run.Violation = math.max(0, run.Violation - dt)
	end

	-- Historique court des vitesses : la vitesse « avant le choc » est la plus haute de la dernière
	-- demi-seconde (le client applique la perte un peu avant que le serveur voie le contact).
	local now = os.clock()
	local history = run.SpeedHistory
	table.insert(history, { Time = now, Speed = speed })
	while history[1] and now - history[1].Time > 0.5 do
		table.remove(history, 1)
	end

	local radius = ball.Size.X / 2
	local from = run.LastPosition or position
	local hits = ObstacleService:CheckHits(player, session.Track.Id, run.HitSet, from, position, distance, radius)
	run.LastPosition = position
	for _, hit in hits do
		run.Hits += 1
		if hit.SpeedLoss > 0 then
			local before = 0
			for _, sample in history do
				before = math.max(before, sample.Speed)
			end
			table.insert(run.HitChecks, {
				At = now + SnowballConfig.HitCheckDelay,
				Max = before * (1 - hit.SpeedLoss) * SnowballConfig.HitSpeedTolerance + SnowballConfig.HitSpeedAllowance,
				Before = before,
				Name = hit.Part.Name,
				Part = hit.Part,
				MinGap = math.huge,
			})
		end
	end

	-- Vérification des ralentissements attendus
	for i = #run.HitChecks, 1, -1 do
		local check = run.HitChecks[i]
		-- Plus petit écart entre le centre de la boule et l'obstacle pendant la fenêtre de contrôle
		check.MinGap = math.min(check.MinGap, ObstacleService:GetGap(check.Part, from, position, radius))
		if now >= check.At then
			table.remove(run.HitChecks, i)
			-- Seul un choc FRANC (centre passé à moins d'un demi-rayon) doit ralentir ; un frôlement
			-- peut légitimement ne pas être vu comme un choc par le client.
			if check.MinGap <= radius * 0.5 and speed > check.Max then
				run.HitViolations += 1
				warn(string.format("[RunSession] %s : pas de ralentissement après %s (%.0f -> %.0f, max %.0f) [%d/%d]",
					player.Name, check.Name, check.Before, speed, check.Max, run.HitViolations, SnowballConfig.HitViolationLimit))
				if run.HitViolations >= SnowballConfig.HitViolationLimit then
					finish(player, session, "Vitesse anormale", true)
					return
				end
			end
		end
	end

	-- Progression le long de la piste (la vitesse seule ne suffit pas : on peut zigzaguer sur place)
	if not run.ProgressMark or run.MaxDistance >= run.ProgressMark + RunConfig.StallProgress then
		run.ProgressMark = run.MaxDistance
		run.ProgressClock = now
	end

	local elapsed = os.clock() - run.StartClock
	if run.MaxDistance >= session.Track.FinishDistance then
		finish(player, session, "Arrivée")
	elseif position.Y < closest.Y - RunConfig.FallDepth then
		finish(player, session, "Chute")
	elseif math.abs(lateral) > session.Track.HalfWidth + RunConfig.OffTrackMargin then
		finish(player, session, "Sortie de piste")
	elseif elapsed > RunConfig.MaxRunTime then
		finish(player, session, "Temps écoulé")
	elseif elapsed > RunConfig.StartGrace and now - run.ProgressClock > RunConfig.StallTime then
		finish(player, session, "Arrêt")
	elseif elapsed > RunConfig.StartGrace and speed < RunConfig.StopSpeed then
		run.SlowTime += dt
		if run.SlowTime >= RunConfig.StopDelay then
			finish(player, session, "Arrêt")
		end
	else
		run.SlowTime = 0
	end
end

function RunSessionService:GetState(player: Player): string
	local session = sessions[player]
	return if session then session.State else "Hub"
end

local function onPlayerAdded(player: Player)
	if sessions[player] then
		return
	end
	local session = { State = "Hub", Token = 0 }
	sessions[player] = session
	player:SetAttribute("RunState", "Hub")
	player.CharacterRemoving:Connect(function()
		-- Mort ou réapparition pendant une course : on l'annule.
		if session.State ~= "Hub" then
			returnToHub(player, session, false)
		end
	end)
end

function RunSessionService:Init(services)
	PlayerDataService = services.PlayerDataService
	TrackService = services.TrackService
	BaseService = services.BaseService
	LaunchService = services.LaunchService
	SnowballService = services.SnowballService
	ObstacleService = services.ObstacleService
	runStateRemote = Remotes.Get("RunState") :: RemoteEvent

	PlayerDataService:OnReady(function(player, data)
		updateRecordStat(player, data.BestDistance)
	end)
end

function RunSessionService:Start()
	RemoteGuard.OnEvent("RequestStartRun", { Rate = 1, Burst = 2, Validate = noArguments }, function(player)
		if RunConfig.StartPad then
			return -- départ uniquement par la plaque de la zone des bases
		end
		startRun(player)
	end)
	RemoteGuard.OnEvent("LaunchPress", { Rate = 4, Burst = 4, Validate = noArguments }, function(player)
		local session = sessions[player]
		if session and session.State == "Launching" then
			launch(player, session, false)
		else
			LaunchService:NoteIgnoredPress(player) -- 2e appui, ou appui hors jauge : sans effet
		end
	end)
	RemoteGuard.OnEvent("RequestReturnToHub", { Rate = 2, Burst = 2, Validate = noArguments }, function(player)
		local session = sessions[player]
		if session and session.State == "Results" then
			returnToHub(player, session, true)
		end
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		sessions[player] = nil
		if session then
			-- Annule toutes les actions différées (jauge, résultats, retour au hub) de ce joueur.
			session.Token += 1
			session.State = "Left"
		end
	end)

	-- Plaque de départ (zone des bases) : un joueur au hub qui marche dessus démarre sa course.
	-- Position lue par le serveur (pas de Touched, rien à envoyer par le client).
	local padClock = 0
	local function onStartPad(player: Player): boolean
		local hub = workspace:FindFirstChild("BaseHub")
		local pad = hub and hub:FindFirstChild("StartPad")
		local root = getRoot(player)
		if not (pad and pad:IsA("BasePart") and root) then
			return false
		end
		local rel = pad.CFrame:PointToObjectSpace(root.Position)
		return math.abs(rel.X) <= pad.Size.X / 2 and math.abs(rel.Z) <= pad.Size.Z / 2 and rel.Y > -1 and rel.Y < 8
	end

	RunService.Heartbeat:Connect(function(dt)
		if RunConfig.StartPad then
			padClock += dt
			if padClock >= RunConfig.StartPadCheck then
				padClock = 0
				for player, session in sessions do
					if session.State == "Hub" and onStartPad(player) then
						startRun(player)
					end
				end
			end
		end
		for player, session in sessions do
			if session.State == "Running" then
				local ok, err = pcall(updateRun, player, session, dt)
				if not ok then
					warn(`[RunSession] erreur de surveillance pour {player.Name} : {err}`)
					finish(player, session, "Erreur", true)
				end
			end
		end
	end)
end

return RunSessionService
