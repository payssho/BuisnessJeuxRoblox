--!strict
-- Éclairage et ciel selon l'attribut "Weather" de ReplicatedStorage (Lighting est répliqué aux clients).
-- Ensoleillé lumineux, pluie sombre et brumeuse, neige teinte froide, orage sombre avec éclairs,
-- aurore teinte violet/vert.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local World = require(Shared.Logic.World)

local TRANSITION = 3 -- secondes
local FLASH_MIN, FLASH_MAX = 5, 12 -- secondes entre deux éclairs

local WeatherVisuals = {}

local atmosphere: Atmosphere
local tint: ColorCorrectionEffect
local generation = 0
local rng = Random.new()

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function ensureEffects()
	local existingAtmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if existingAtmosphere then
		atmosphere = existingAtmosphere
	else
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Offset = 0.25
		atmosphere.Parent = Lighting
	end

	local existingTint = Lighting:FindFirstChild("WeatherTint")
	if existingTint and existingTint:IsA("ColorCorrectionEffect") then
		tint = existingTint
	else
		tint = Instance.new("ColorCorrectionEffect")
		tint.Name = "WeatherTint"
		tint.Parent = Lighting
	end

	if not Lighting:FindFirstChildOfClass("Sky") then
		Instance.new("Sky").Parent = Lighting -- ciel par défaut
	end
end

local function flash()
	tint.Brightness = 0.6
	TweenService:Create(tint, TweenInfo.new(0.25), { Brightness = 0 }):Play()
end

local function lightningLoop(myGeneration: number)
	while generation == myGeneration do
		task.wait(rng:NextNumber(FLASH_MIN, FLASH_MAX))
		if generation ~= myGeneration then
			return
		end
		flash()
		if rng:NextNumber() < 0.4 then
			task.wait(0.35)
			if generation == myGeneration then
				flash()
			end
		end
	end
end

local function apply(weather: any, instant: boolean)
	generation += 1
	local preset = World.lightingFor(weather)
	local info = TweenInfo.new(if instant then 0 else TRANSITION, Enum.EasingStyle.Sine)

	TweenService:Create(Lighting, info, {
		Brightness = preset.brightness,
		ClockTime = preset.clockTime,
		Ambient = rgb(preset.ambient),
		OutdoorAmbient = rgb(preset.outdoorAmbient),
	}):Play()
	TweenService:Create(atmosphere, info, {
		Density = preset.atmosphereDensity,
		Haze = preset.atmosphereHaze,
		Color = rgb(preset.atmosphereColor),
	}):Play()
	tint.Brightness = 0
	TweenService:Create(tint, info, {
		TintColor = rgb(preset.tint),
		Saturation = preset.saturation,
		Contrast = preset.contrast,
	}):Play()

	if preset.lightning then
		task.spawn(lightningLoop, generation)
	end
end

local started = false

function WeatherVisuals.start()
	if started then
		return
	end
	started = true
	ensureEffects()
	apply(ReplicatedStorage:GetAttribute("Weather"), true)
	ReplicatedStorage:GetAttributeChangedSignal("Weather"):Connect(function()
		apply(ReplicatedStorage:GetAttribute("Weather"), false)
	end)
end

return WeatherVisuals
