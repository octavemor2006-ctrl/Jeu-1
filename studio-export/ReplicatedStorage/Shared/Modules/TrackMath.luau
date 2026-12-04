-- TrackMath : géométrie de l'axe d'une piste (polyligne de points).
-- Sert à mesurer la distance parcourue LE LONG de la piste (pas à vol d'oiseau),
-- le décalage latéral et la direction locale de la piste (caméra, direction).
-- Identique côté serveur (résultat officiel) et client (affichage, contrôles).
--
--   local axis = TrackMath.fromFolder(track.Path)   -- Parts triées par nom : P01, P02...
--   local distance, lateral, direction, closest = axis:Project(position)

local TrackMath = {}
TrackMath.__index = TrackMath

function TrackMath.new(points: { Vector3 })
	assert(#points >= 2, "Une piste a besoin d'au moins 2 points")
	local cumulative = { 0 }
	for i = 2, #points do
		cumulative[i] = cumulative[i - 1] + (points[i] - points[i - 1]).Magnitude
	end
	return setmetatable({ Points = points, Cumulative = cumulative, Length = cumulative[#points] }, TrackMath)
end

function TrackMath.fromFolder(folder: Instance)
	local parts = {}
	for _, child in folder:GetChildren() do
		if child:IsA("BasePart") then
			table.insert(parts, child)
		end
	end
	table.sort(parts, function(a, b)
		return a.Name < b.Name
	end)
	local points = {}
	for i, part in parts do
		points[i] = part.Position
	end
	return TrackMath.new(points)
end

-- Projette une position sur l'axe. Renvoie :
--   distance depuis le départ, décalage latéral signé (+ = droite),
--   direction du segment (unitaire), point le plus proche sur l'axe.
function TrackMath:Project(position: Vector3): (number, number, Vector3, Vector3)
	local bestGap = math.huge
	local bestDistance, bestLateral = 0, 0
	local bestDirection, bestPoint = -Vector3.zAxis, self.Points[1]
	for i = 1, #self.Points - 1 do
		local a, b = self.Points[i], self.Points[i + 1]
		local segment = b - a
		local length = segment.Magnitude
		local direction = segment / length
		local t = math.clamp((position - a):Dot(direction), 0, length)
		local closest = a + direction * t
		local gap = (position - closest).Magnitude
		if gap < bestGap then
			bestGap = gap
			bestDistance = self.Cumulative[i] + t
			bestDirection = direction
			bestPoint = closest
			bestLateral = (position - closest):Dot(TrackMath.RightOf(direction))
		end
	end
	return bestDistance, bestLateral, bestDirection, bestPoint
end

-- Vecteur "droite" (horizontal) pour une direction de piste.
function TrackMath.RightOf(direction: Vector3): Vector3
	return direction:Cross(Vector3.yAxis).Unit
end

-- Normale de la surface (vers le haut) pour une direction de piste.
function TrackMath.NormalOf(direction: Vector3): Vector3
	return TrackMath.RightOf(direction):Cross(direction)
end

-- Distance entre un point et la surface d'une Part (boîte, ou sphère si Shape = Ball).
-- 0 si le point est à l'intérieur. Utilisé par le client (bris d'obstacles) et le serveur (comptage).
function TrackMath.GapTo(part: BasePart, point: Vector3): number
	local localPoint = part.CFrame:PointToObjectSpace(point)
	if part:IsA("Part") and part.Shape == Enum.PartType.Ball then
		return math.max(0, localPoint.Magnitude - part.Size.X / 2)
	end
	local half = part.Size / 2
	local clamped = Vector3.new(
		math.clamp(localPoint.X, -half.X, half.X),
		math.clamp(localPoint.Y, -half.Y, half.Y),
		math.clamp(localPoint.Z, -half.Z, half.Z)
	)
	return (localPoint - clamped).Magnitude
end

-- Plus petite distance entre une Part et le segment [from, to] (échantillonné).
function TrackMath.SweepGap(part: BasePart, from: Vector3, to: Vector3, step: number): number
	local length = (to - from).Magnitude
	local samples = math.clamp(math.ceil(length / step), 1, 32)
	local best = math.huge
	for i = 0, samples do
		best = math.min(best, TrackMath.GapTo(part, from:Lerp(to, i / samples)))
	end
	return best
end

return TrackMath
