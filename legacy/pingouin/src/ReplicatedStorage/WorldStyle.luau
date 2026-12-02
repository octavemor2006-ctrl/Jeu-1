--!strict
-- WorldStyle : direction artistique « arctique féerique ».
-- Ambiances (lumière, post-effets, ciel, aurore, neige, sons) du hub et de chaque map.
-- Propriétaire : agent Beauté du monde. Lu par StarterPlayerScripts.WorldFXClient.
-- Les ciels sont rangés dans le dossier enfant « Skies » (Day, Aurora).

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

export type Preset = {
	Sky: string,
	Lighting: { [string]: any },
	Atmosphere: { [string]: any },
	ColorCorrection: { [string]: any },
	Bloom: { [string]: any },
	SunRays: { [string]: any },
	Aurora: { Enabled: boolean, Follow: boolean, Height: number, Brightness: number, Colors: { Color3 } },
	Snow: { Rate: number, Color: Color3, Size: number, Speed: number },
	Music: { Id: string, Volume: number },
	Wind: { Id: string, Volume: number },
}

local WorldStyle = {}

WorldStyle.TweenTime = 2.5 -- durée du fondu entre deux ambiances (secondes)

WorldStyle.Presets = {
	-- Hub : fin d'après-midi polaire, soleil bas et doré, neige pastel, aurore au-dessus de l'île
	Hub = {
		Sky = "Day",
		Lighting = {
			ClockTime = 17.3, GeographicLatitude = 58, Brightness = 2.6, ExposureCompensation = 0.1,
			Ambient = rgb(105, 118, 160), OutdoorAmbient = rgb(150, 165, 205),
			ColorShift_Top = rgb(255, 222, 196), ColorShift_Bottom = rgb(140, 170, 235),
			EnvironmentDiffuseScale = 0.55, EnvironmentSpecularScale = 0.9, ShadowSoftness = 0.35,
		},
		Atmosphere = { Density = 0.27, Offset = 0.18, Color = rgb(214, 228, 252), Decay = rgb(170, 160, 230), Glare = 0.35, Haze = 1.3 },
		ColorCorrection = { Saturation = 0.14, Contrast = 0.08, Brightness = 0.01, TintColor = rgb(250, 250, 255) },
		Bloom = { Intensity = 0.55, Size = 28, Threshold = 1.35 },
		SunRays = { Intensity = 0.06, Spread = 0.55 },
		Aurora = { Enabled = true, Follow = false, Height = 190, Brightness = 2.4,
			Colors = { rgb(60, 255, 170), rgb(70, 205, 255), rgb(190, 110, 255) } },
		Snow = { Rate = 55, Color = rgb(255, 255, 255), Size = 0.28, Speed = 7 },
		Music = { Id = "rbxassetid://9043447494", Volume = 0.28 }, -- « Snowfall » (APM Music)
		Wind = { Id = "rbxassetid://9118747853", Volume = 0.08 }, -- vent arctique (Pro Sound Effects)
	},

	-- Map « Plaine Neigeuse » : plein jour lumineux, brume douce qui cache le bout de la piste
	snow = {
		Sky = "Day",
		Lighting = {
			ClockTime = 14.2, GeographicLatitude = 50, Brightness = 2.8, ExposureCompensation = 0,
			Ambient = rgb(120, 132, 165), OutdoorAmbient = rgb(160, 175, 210),
			ColorShift_Top = rgb(255, 245, 230), ColorShift_Bottom = rgb(150, 180, 235),
			EnvironmentDiffuseScale = 0.5, EnvironmentSpecularScale = 1, ShadowSoftness = 0.3,
		},
		Atmosphere = { Density = 0.33, Offset = 0.1, Color = rgb(218, 232, 250), Decay = rgb(185, 205, 240), Glare = 0.25, Haze = 1.6 },
		ColorCorrection = { Saturation = 0.12, Contrast = 0.07, Brightness = 0.01, TintColor = rgb(252, 252, 255) },
		Bloom = { Intensity = 0.45, Size = 26, Threshold = 1.45 },
		SunRays = { Intensity = 0.04, Spread = 0.5 },
		Aurora = { Enabled = false, Follow = true, Height = 220, Brightness = 1.5,
			Colors = { rgb(90, 255, 190), rgb(80, 220, 255), rgb(170, 120, 255) } },
		Snow = { Rate = 80, Color = rgb(255, 255, 255), Size = 0.3, Speed = 9 },
		Music = { Id = "rbxassetid://9043446522", Volume = 0.26 }, -- « Snowfall - Remastered » (APM Music)
		Wind = { Id = "rbxassetid://9118747853", Volume = 0.12 },
	},

	-- Map « Grotte de Cristal » : nuit polaire stylisée (ciel aurore), cristaux néon.
	-- Note : le ciel est assombri par Roblox quand ClockTime est la nuit, d'où un « faux jour » très peu lumineux.
	crystal = {
		Sky = "Aurora",
		Lighting = {
			ClockTime = 12, GeographicLatitude = 60, Brightness = 0.8, ExposureCompensation = 0,
			Ambient = rgb(95, 80, 160), OutdoorAmbient = rgb(110, 95, 180),
			ColorShift_Top = rgb(150, 130, 255), ColorShift_Bottom = rgb(60, 40, 120),
			EnvironmentDiffuseScale = 0.4, EnvironmentSpecularScale = 1, ShadowSoftness = 0.5,
		},
		Atmosphere = { Density = 0.3, Offset = 0.1, Color = rgb(90, 75, 150), Decay = rgb(60, 45, 110), Glare = 0, Haze = 0 },
		ColorCorrection = { Saturation = 0.22, Contrast = 0.12, Brightness = 0.02, TintColor = rgb(225, 215, 255) },
		Bloom = { Intensity = 0.95, Size = 32, Threshold = 0.95 },
		SunRays = { Intensity = 0, Spread = 0.5 },
		Aurora = { Enabled = true, Follow = true, Height = 230, Brightness = 2.6,
			Colors = { rgb(255, 110, 220), rgb(150, 110, 255), rgb(90, 230, 255) } },
		Snow = { Rate = 45, Color = rgb(205, 190, 255), Size = 0.26, Speed = 6 },
		Music = { Id = "rbxassetid://1838560840", Volume = 0.3 }, -- « Childhood - Music Box » (APM Music)
		Wind = { Id = "rbxassetid://9118747853", Volume = 0.1 },
	},
}

-- Renvoie le preset à appliquer. zone = "Hub" | "Track" (nil = Hub), mapId = attribut Map du joueur.
function WorldStyle.Get(zone: string?, mapId: string?): Preset
	if zone == "Track" and mapId and WorldStyle.Presets[mapId] then
		return WorldStyle.Presets[mapId]
	end
	return WorldStyle.Presets.Hub
end

-- Renvoie la clé du preset (utile pour savoir si l'ambiance a changé)
function WorldStyle.Key(zone: string?, mapId: string?): string
	if zone == "Track" and mapId and WorldStyle.Presets[mapId] then
		return mapId
	end
	return "Hub"
end

return WorldStyle
