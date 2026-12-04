--!strict
-- Parcelles : attribution au chargement du profil, libération au départ, rendu du jardin
-- (une plante par emplacement) et bulles « +N » de revenu au-dessus du panneau.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local World = require(Shared.Logic.World)
local PlantModels = require(Shared.Visuals.PlantModels)
local Validate = require(Shared.Logic.Validate)
local Season = require(Shared.Logic.Season)
local DataService = require(script.Parent.DataService)
local Clock = require(script.Parent.Clock)
local Entitlements = require(script.Parent.Entitlements)
local WorldBuilder = require(script.Parent.Parent.World.WorldBuilder)

local RENDER_DEBOUNCE = 0.5
local PAD_OPEN = Color3.fromRGB(85, 58, 38)
local PAD_LOCKED = Color3.fromRGB(60, 50, 45)

local PlotService = {}

local plots: { Model } = {}
local ownerOf: { [number]: Player } = {} -- index de parcelle -> joueur
local plotOf: { [Player]: number } = {}
local pendingRender: { [Player]: boolean } = {}
local signatures: { [Player]: string } = {}
local lastCoins: { [Player]: number } = {}
local lastSignText: { [Player]: string } = {}

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

function PlotService.getPlot(player: Player): Model?
	local index = plotOf[player]
	return if index then plots[index] else nil
end

local function setSignText(plot: Model, text: string)
	local sign = plot:FindFirstChild("OwnerSign")
	local gui = sign and sign:FindFirstChild("SignGui")
	local label = gui and gui:FindFirstChild("Label")
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
end

-- Texte du panneau du propriétaire, avec le titre de saison s'il est débloqué. Réécrit seulement s'il change.
local function refreshSign(player: Player)
	local index = plotOf[player]
	local plot = if index then plots[index] else nil
	local data = DataService.get(player)
	if plot == nil or data == nil then
		return
	end
	local titles = {}
	if data.rebirths > 0 then
		table.insert(titles, `Renaissance {data.rebirths}`)
	end
	if Season.hasTitle(data.season, Clock.now()) then
		table.insert(titles, Config.Season.TITLE)
	end
	local title = if #titles > 0 then table.concat(titles, " · ") else nil
	local text = World.ownerSignText(player.DisplayName, title)
	if lastSignText[player] ~= text then
		lastSignText[player] = text
		setSignText(plot, text)
	end
end

local function clearPlants(plot: Model)
	local folder = plot:FindFirstChild("Plants")
	if folder then
		folder:ClearAllChildren()
	end
end

local function setPads(plot: Model, unlocked: number)
	local pads = plot:FindFirstChild("Pads")
	if not pads then
		return
	end
	for _, pad in pads:GetChildren() do
		if pad:IsA("BasePart") then
			local slot = pad:GetAttribute("Slot")
			local open = type(slot) == "number" and slot <= unlocked
			pad.Color = if open then PAD_OPEN else PAD_LOCKED
			pad.Transparency = if open then 0 else 0.5
		end
	end
end

local function plantLabel(plant: { id: string, mutations: { string } }, ready: boolean): string
	local def = Config.Plants[plant.id]
	local text = if def then def.name else plant.id
	local names = {}
	for _, m in plant.mutations do
		local mutation = Config.Mutations[m]
		table.insert(names, if mutation then mutation.name else m)
	end
	if #names > 0 then
		text ..= "\n" .. table.concat(names, " · ")
	end
	if not ready then
		text ..= " (pousse)"
	end
	return text
end

local function buildPlant(parent: Instance, pad: BasePart, slot: number, plant: any, now: number)
	local def = Config.Plants[plant.id]
	local rarity = if def then def.rarity else "common"
	local visual = World.plantVisual(plant, now)
	local top = pad.Position + Vector3.new(0, pad.Size.Y / 2, 0)

	-- Plante procédurale (silhouette du biome, rareté, mutations). Jeune plante : bourgeon translucide.
	local model = PlantModels.build(plant.id, plant.mutations, {
		scale = visual.scale,
		transparency = visual.transparency,
		ready = visual.ready,
	})
	model.Name = "Plant" .. slot
	-- Orientation variée selon l'emplacement ; le pivot du modèle est au sol.
	model:PivotTo(CFrame.new(top) * CFrame.Angles(0, slot * 1.3, 0))
	local head = model.PrimaryPart :: BasePart

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "NameTag"
	billboard.Adornee = head
	billboard.Size = UDim2.fromOffset(150, 38)
	-- La plaque se pose au-dessus du sommet de la plante (grande ou petite), pas au centre de la tête.
	local headHeight = model:GetAttribute("HeadHeight")
	local topHeight = model:GetAttribute("TopHeight")
	local lift = if type(headHeight) == "number" and type(topHeight) == "number" then topHeight - headHeight else 0.6
	billboard.StudsOffset = Vector3.new(0, lift + 1, 0)
	billboard.MaxDistance = 45
	billboard.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = rgb(World.RarityColors[rarity] or World.RarityColors.common)
	label.TextStrokeTransparency = 0.2
	label.Text = plantLabel(plant, visual.ready)
	label.Parent = billboard
	billboard.Parent = head

	model:SetAttribute("PlantId", plant.id)
	model:SetAttribute("Slot", slot)
	model.Parent = parent
end

local function render(player: Player, force: boolean?)
	local plot = PlotService.getPlot(player)
	local data = DataService.get(player)
	if not plot or not data then
		return
	end
	local now = os.time()
	local slots = Validate.effectiveSlots(data.slots, Entitlements.slotBonus(player))
	local signature = World.gardenSignature(data.garden, slots, now)
	if not force and signatures[player] == signature then
		return
	end
	signatures[player] = signature

	clearPlants(plot)
	setPads(plot, slots)
	local folder = plot:FindFirstChild("Plants")
	local pads = plot:FindFirstChild("Pads")
	if not folder or not pads then
		return
	end
	for i, plant in data.garden do
		if i > Config.MAX_TOTAL_SLOTS then
			break
		end
		local pad = pads:FindFirstChild("Pad" .. i)
		if pad and pad:IsA("BasePart") then
			buildPlant(folder, pad, i, plant, now)
		end
	end
end

local function safeRender(player: Player, force: boolean?)
	local ok, err = pcall(render, player, force)
	if not ok then
		warn(`[PlotService] rendu de {player.Name} : {err}`)
	end
end

local function scheduleRender(player: Player)
	if pendingRender[player] or plotOf[player] == nil then
		return
	end
	pendingRender[player] = true
	task.delay(RENDER_DEBOUNCE, function()
		pendingRender[player] = nil
		if plotOf[player] ~= nil then
			safeRender(player)
		end
	end)
end

local function assign(player: Player)
	if plotOf[player] or player.Parent ~= Players then
		return
	end
	for index, plot in plots do
		if ownerOf[index] == nil then
			ownerOf[index] = player
			plotOf[player] = index
			plot:SetAttribute("OwnerUserId", player.UserId)
			setSignText(plot, World.ownerSignText(player.DisplayName))
			lastSignText[player] = nil
			refreshSign(player)
			player:SetAttribute("PlotIndex", index)
			local data = DataService.get(player)
			lastCoins[player] = if data then data.coins else 0
			safeRender(player, true)
			return
		end
	end
	warn(`[PlotService] aucune parcelle libre pour {player.Name} (régler MaxPlayers à {#plots})`)
end

local function free(player: Player)
	local index = plotOf[player]
	plotOf[player] = nil
	pendingRender[player] = nil
	signatures[player] = nil
	lastCoins[player] = nil
	lastSignText[player] = nil
	if index == nil then
		return
	end
	ownerOf[index] = nil
	local plot = plots[index]
	if plot then
		plot:SetAttribute("OwnerUserId", nil)
		clearPlants(plot)
		setPads(plot, Config.MAX_TOTAL_SLOTS)
		setSignText(plot, World.ownerSignText(nil))
	end
end

local function showCoinPopup(plot: Model, text: string)
	local anchor = plot:FindFirstChild("CoinAnchor")
	if not anchor or not anchor:IsA("BasePart") then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "CoinPopup"
	billboard.Adornee = anchor
	billboard.Size = UDim2.fromOffset(120, 40)
	billboard.StudsOffset = Vector3.zero
	billboard.MaxDistance = 90
	billboard.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 215, 60)
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = billboard
	billboard.Parent = anchor

	local info = TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(billboard, info, { StudsOffset = Vector3.new(0, 3, 0) }):Play()
	TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(billboard, 1.6)
end

-- Toutes les COIN_WINDOW secondes : bulle « +N » et détection des plantes devenues mûres.
local function tick()
	for player, index in plotOf do
		local data = DataService.get(player)
		local plot = plots[index]
		if data and plot then
			local previous = lastCoins[player] or data.coins
			lastCoins[player] = data.coins
			local text = World.coinPopupText(data.coins - previous)
			if text then
				showCoinPopup(plot, text)
			end
			local slots = Validate.effectiveSlots(data.slots, Entitlements.slotBonus(player))
			if World.gardenSignature(data.garden, slots, os.time()) ~= signatures[player] then
				scheduleRender(player)
			end
		end
	end
end

local started = false

function PlotService.start()
	if started then
		return
	end
	started = true

	plots = WorldBuilder.getPlots()
	if #plots == 0 then
		warn("[PlotService] aucune parcelle : WorldBuilder.build() doit être appelé avant")
	end

	DataService.onLoaded.Event:Connect(function(player: Player)
		assign(player)
	end)
	DataService.changed.Event:Connect(scheduleRender)
	DataService.changed.Event:Connect(refreshSign)
	Players.PlayerRemoving:Connect(free)

	-- Profils déjà chargés si le service démarre après DataService.
	for _, player in Players:GetPlayers() do
		if DataService.get(player) then
			assign(player)
		end
	end

	task.spawn(function()
		while true do
			task.wait(World.COIN_WINDOW)
			local ok, err = pcall(tick)
			if not ok then
				warn(`[PlotService] tick : {err}`)
			end
		end
	end)
end

return PlotService
