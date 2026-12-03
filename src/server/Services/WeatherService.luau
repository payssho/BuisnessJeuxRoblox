--!strict
-- Météo serveur : changement toutes les Config.WEATHER_PERIOD secondes, effets appliqués à tous les jardins chargés.
-- Attributs ReplicatedStorage : "Weather" (id courant), "WeatherForcedBy" (DisplayName de l'acheteur, ou nil).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local Weather = require(Shared.Logic.Weather)
local DataService = require(script.Parent.DataService)

local INITIAL_WEATHER = "sunny"

local WeatherService = {}

local rng = Random.new()
local current = INITIAL_WEATHER
local nextChangeAt = 0 -- os.clock()

local function nextNumber(): number
	return rng:NextNumber()
end

local function isKnown(id: any): boolean
	for _, entry in Config.Weather do
		if entry.id == id then
			return true
		end
	end
	return false
end

local function setWeather(id: string, forcedBy: string?)
	current = id
	nextChangeAt = os.clock() + Config.WEATHER_PERIOD
	local now = os.time()
	-- Attributs posés d'abord : la météo change même si un jardin échoue.
	ReplicatedStorage:SetAttribute("Weather", id)
	ReplicatedStorage:SetAttribute("WeatherForcedBy", forcedBy)
	for _, player in Players:GetPlayers() do
		-- Chaque jardin à part : Weather.apply renvoie une copie, un échec laisse ce jardin intact.
		local ok, err = pcall(DataService.update, player, function(data)
			data.garden = Weather.apply(id, data.garden, now, nextNumber)
		end)
		if not ok then
			warn(`[WeatherService] météo pour {player.Name} : {err}`)
		end
	end
end

function WeatherService.current(): string
	return current
end

-- Météo forcée (produit) : appliquée tout de suite, et le minuteur de 600 s repart de zéro.
function WeatherService.force(id: string, byPlayer: Player?): boolean
	if not isKnown(id) then
		warn(`[WeatherService] météo inconnue : {id}`)
		return false
	end
	setWeather(id, if byPlayer then byPlayer.DisplayName else nil)
	return true
end

local started = false

function WeatherService.start()
	if started then
		return
	end
	started = true

	-- Météo initiale : soleil, sans effet sur les jardins.
	ReplicatedStorage:SetAttribute("Weather", INITIAL_WEATHER)
	ReplicatedStorage:SetAttribute("WeatherForcedBy", nil)
	nextChangeAt = os.clock() + Config.WEATHER_PERIOD

	task.spawn(function()
		while true do
			task.wait(1)
			if os.clock() >= nextChangeAt then
				local ok, err = pcall(setWeather, Weather.pick(nextNumber), nil)
				if not ok then
					nextChangeAt = os.clock() + Config.WEATHER_PERIOD
					warn(`[WeatherService] changement de météo : {err}`)
				end
			end
		end
	end)
end

return WeatherService
