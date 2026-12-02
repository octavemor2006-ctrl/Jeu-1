--!strict
-- MapConfig : maps de glisse (couleurs, lumière, obstacles). Propriétaire : agent Beauté du monde.
-- Config.Maps pointe sur ce module.
local Maps = {
	{
		Id = "snow", Name = "Plaine Neigeuse", Icon = "❄️", Price = 0,
		Desc = "La banquise tranquille pour débuter. Récompenses x1.",
		Length = 5000, Width = 44, Reward = 1,
		GapMin = 55, GapMax = 95, BoostChance = 0.10, BarrierChance = 0.12,
		Types = { { "rock", 3 }, { "snowman", 3 }, { "spike", 3 } },
		Scenery = "pine", SceneryGap = 110, Glow = false,
		Colors = {
			Ground = Color3.fromRGB(245, 249, 255), GroundMat = "Snow",
			Lane = Color3.fromRGB(170, 220, 250), LaneMat = "Ice",
			Wall = Color3.fromRGB(200, 232, 255), WallMat = "Ice",
			Trim = Color3.fromRGB(110, 190, 255),
			Rock = Color3.fromRGB(120, 125, 135),
			Spike = Color3.fromRGB(150, 215, 255), SpikeMat = "Glass",
			Boost = Color3.fromRGB(70, 200, 255),
			Barrier = Color3.fromRGB(150, 205, 240), BarrierMat = "Ice",
		},
		Lighting = {
			ClockTime = 14, Brightness = 2.2,
			Ambient = Color3.fromRGB(140, 150, 170), OutdoorAmbient = Color3.fromRGB(150, 165, 190),
			FogColor = Color3.fromRGB(215, 230, 245), FogStart = 250, FogEnd = 900, Bloom = false,
		},
	},
	{
		Id = "crystal", Name = "Grotte de Cristal", Icon = "💎", Price = 6000,
		Desc = "Nuit glaciale, cristaux dangereux, piste étroite. Récompenses x2.5.",
		Length = 6500, Width = 38, Reward = 2.5,
		GapMin = 48, GapMax = 80, BoostChance = 0.10, BarrierChance = 0.18,
		Types = { { "spike", 5 }, { "rock", 2 } },
		Scenery = "crystal", SceneryGap = 100, Glow = true,
		Colors = {
			Ground = Color3.fromRGB(25, 22, 45), GroundMat = "Slate",
			Lane = Color3.fromRGB(45, 70, 130), LaneMat = "Ice",
			Wall = Color3.fromRGB(55, 45, 100), WallMat = "Slate",
			Trim = Color3.fromRGB(180, 90, 255),
			Rock = Color3.fromRGB(60, 55, 80),
			Spike = Color3.fromRGB(130, 90, 255), SpikeMat = "Neon",
			Boost = Color3.fromRGB(255, 80, 200),
			Barrier = Color3.fromRGB(100, 80, 210), BarrierMat = "Glass",
		},
		Lighting = {
			ClockTime = 0, Brightness = 1,
			Ambient = Color3.fromRGB(70, 60, 125), OutdoorAmbient = Color3.fromRGB(55, 50, 110),
			FogColor = Color3.fromRGB(15, 10, 40), FogStart = 150, FogEnd = 700, Bloom = true,
		},
	},
}

return Maps
