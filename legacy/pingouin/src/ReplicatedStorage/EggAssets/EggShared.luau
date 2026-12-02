--!strict
-- EggShared : données partagées client + serveur du système d'œufs (agent Œufs)
-- Trajet de la rivière, couleurs des bases, constantes.

local M = {}

M.RIVER_CENTER = Vector3.new(0, 0, 420)
M.RIVER_X0 = -56          -- départ (dans la grotte)
M.RIVER_X1 = 52           -- fin (le gouffre)
M.RIVER_AMPLITUDE = 12
M.RIVER_SURFACE_Y = 0.45  -- dessus de la glace de la rivière
M.EGG_HALF_HEIGHT = 1.95  -- du centre de l'œuf jusqu'à sa base
M.SPEED = 4.2             -- studs / seconde
M.SPAWN_INTERVAL = 2.6
M.MAX_RIVER_EGGS = 12
M.HATCH_PROTECT_NEW = 30  -- protection débutant (secondes)
M.LOCK_DURATION = 30
M.LOCK_COOLDOWN = 60
M.CARRY_SPEED_MULT = 0.8

M.BaseColors = {
	Color3.fromRGB(90, 200, 255),  -- 1 bleu glacier
	Color3.fromRGB(255, 140, 200), -- 2 rose
	Color3.fromRGB(90, 230, 170),  -- 3 menthe
	Color3.fromRGB(170, 140, 255), -- 4 lavande
	Color3.fromRGB(255, 180, 110), -- 5 pêche
	Color3.fromRGB(255, 225, 100), -- 6 citron
	Color3.fromRGB(60, 220, 230),  -- 7 turquoise
	Color3.fromRGB(255, 120, 130), -- 8 corail
}

-- Forme en S avec des extrémités bien droites
local function zAt(u: number): number
	return M.RIVER_CENTER.Z + M.RIVER_AMPLITUDE * (math.sin(2 * math.pi * u) - 0.5 * math.sin(4 * math.pi * u))
end

local SAMPLES = 80
local points: { Vector3 } = {}
local cumul: { number } = {}
do
	local total = 0
	for i = 0, SAMPLES do
		local u = i / SAMPLES
		local x = M.RIVER_X0 + (M.RIVER_X1 - M.RIVER_X0) * u
		local p = Vector3.new(x, 0, zAt(u))
		if i > 0 then total += (p - points[i]).Magnitude end
		table.insert(points, p)
		table.insert(cumul, total)
	end
	M.RIVER_LENGTH = total
end
M.RiverPoints = points

-- Position (au sol, Y = 0) et direction le long de la rivière à une distance d
function M.RiverPoint(d: number): (Vector3, Vector3)
	d = math.clamp(d, 0, M.RIVER_LENGTH)
	local lo, hi = 1, #cumul
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if cumul[mid] <= d then lo = mid else hi = mid end
	end
	local a, b = points[lo], points[hi]
	local seg = cumul[hi] - cumul[lo]
	local t = if seg > 0 then (d - cumul[lo]) / seg else 0
	local dir = (b - a)
	dir = if dir.Magnitude > 0 then dir.Unit else Vector3.new(1, 0, 0)
	return a:Lerp(b, t), dir
end

-- CFrame d'un œuf sur la rivière après "elapsed" secondes. Renvoie aussi le facteur d'échelle (disparition dans le gouffre)
function M.RiverEggCFrame(elapsed: number): (CFrame, boolean)
	local d = elapsed * M.SPEED
	local pos, dir = M.RiverPoint(d)
	local y = M.RIVER_SURFACE_Y + M.EGG_HALF_HEIGHT + math.sin(elapsed * 2.2) * 0.18
	local sink = d - (M.RIVER_LENGTH - 5)
	if sink > 0 then y -= sink * 1.1 end
	local cf = CFrame.lookAt(Vector3.new(pos.X, y, pos.Z), Vector3.new(pos.X, y, pos.Z) + dir)
		* CFrame.Angles(0, elapsed * 0.6, math.sin(elapsed * 1.7) * 0.06)
	return cf, d >= M.RIVER_LENGTH + 2
end

-- Petit format "1 m 05 s"
function M.FormatTime(s: number): string
	s = math.max(0, math.ceil(s))
	if s >= 60 then
		return string.format("%d m %02d s", s // 60, s % 60)
	end
	return string.format("%d s", s)
end

function M.FormatMoney(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (out:gsub("^ ", ""))
end

return M
