--!strict
-- Panneau Sac : plantes récoltées, boutons « Planter » et « Vendre N » par ligne, et « Planter le meilleur ».
-- Jardin plein : « Planter » remplace la plante la plus faible si la nouvelle rapporte plus (sinon grisé).
-- « Planter le meilleur » envoie Remotes.Plant(index) au plus une fois toutes les 0,15 s, au plus #sac fois,
-- en suivant Planting.queue (cases libres puis remplacements utiles) ; une erreur serveur arrête la série.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local Economy = require(Shared.Logic.Economy)
local Format = require(Shared.Logic.Format)
local Planting = require(Shared.Logic.Planting)
local Rebirth = require(Shared.Logic.Rebirth)
local Validate = require(Shared.Logic.Validate)
local Remotes = require(Shared.Remotes)
local Theme = require(script.Parent.Theme)
local Labels = require(script.Parent.Labels)
local Panels = require(script.Parent.Panels)
local Store = require(script.Parent.Store)
local Nudge = require(script.Parent.Nudge)
local ToastBus = require(script.Parent.Parent.ToastBus)

local Bag = {}

local PLANT_INTERVAL = 0.15
local ROW_HEIGHT = 72
local PLANT_BUTTON_WIDTH = 120
local SELL_BUTTON_WIDTH = 130
local STOP_REASONS = { garden_full = true, server_full = true, no_item = true }

local biomeNames: { [string]: string } = {}
for _, biome in Config.Biomes do
	biomeNames[biome.id] = biome.name
end

local panel: Panels.Panel
local bestButton: TextButton
type RowButtons = { plant: TextButton, sell: TextButton, plantId: string }
local rowButtons: { RowButtons } = {}
local shownBag = "" -- contenu affiché, pour ne reconstruire que si le sac change
local planting = false
local stopToken = 0
-- Après un « Planter » de ligne, on attend le nouvel état avant d'accepter un autre clic :
-- sinon les index affichés seraient décalés par le retrait côté serveur.
local awaitingState = false
local awaitToken = 0
local AWAIT_TIMEOUT = 2

local function freeSlots(state: Store.State): number
	return Store.totalSlots(state) - #state.garden
end

local function refreshButtons(state: Store.State)
	local hasFree = freeSlots(state) > 0
	local idle = not planting and not awaitingState
	for _, row in rowButtons do
		-- Jardin plein : planter n'a de sens que si la plante remplace une plus faible.
		local canPlant = hasFree or Planting.replacementIndex(state.garden, row.plantId) ~= nil
		Theme.setEnabled(row.plant, canPlant and idle)
		Nudge.mark(row.plant, canPlant and idle)
		Theme.setEnabled(row.sell, idle)
	end
	local canBest = #Planting.queue(state.bag, freeSlots(state), state.garden) > 0
	Theme.setEnabled(bestButton, canBest and idle)
	Nudge.mark(bestButton, canBest and idle)
	bestButton.Text = if planting
		then "Plantation…"
		elseif not canBest and not hasFree and #state.bag > 0 then "Jardin plein"
		else "Planter le meilleur"
end

local function setAwaiting(value: boolean)
	awaitingState = value
	awaitToken += 1
	local state = Store.get()
	if state then
		refreshButtons(state)
	end
	if value then
		local token = awaitToken
		task.delay(AWAIT_TIMEOUT, function()
			if awaitingState and awaitToken == token then
				setAwaiting(false)
			end
		end)
	end
end

local function plantOne(index: number)
	if planting or awaitingState then
		return
	end
	Remotes.Plant:FireServer(index)
	setAwaiting(true)
end

local function sellOne(index: number)
	if planting or awaitingState then
		return
	end
	Remotes.Sell:FireServer(index)
	setAwaiting(true)
end

local function plantBest()
	local state = Store.get()
	if planting or awaitingState or not state then
		return
	end
	local queue = Planting.queue(state.bag, freeSlots(state), state.garden)
	if #queue == 0 then
		return
	end
	planting = true
	refreshButtons(state)
	local token = stopToken
	task.spawn(function()
		for i, index in queue do
			if stopToken ~= token then
				break
			end
			Remotes.Plant:FireServer(index)
			if i < #queue then
				task.wait(PLANT_INTERVAL)
			end
		end
		planting = false
		local latest = Store.get()
		if latest then
			refreshButtons(latest)
		end
	end)
end

local function buildRow(index: number, plantId: string, incomeMult: number)
	local def = Config.Plants[plantId]
	local row = Panels.row(panel.content, ROW_HEIGHT, index)
	local color = if def then Theme.Rarity[def.rarity] else nil

	local bar = Instance.new("Frame")
	bar.Name = "RarityBar"
	bar.Size = UDim2.new(0, 8, 1, -16)
	bar.Position = UDim2.fromOffset(8, 8)
	bar.BackgroundColor3 = color or Theme.Colors.disabled
	bar.BorderSizePixel = 0
	Theme.corner(bar, UDim.new(0, 4))
	bar.Parent = row

	local textWidth = -(PLANT_BUTTON_WIDTH + SELL_BUTTON_WIDTH + 42)
	Theme.label({
		name = "Name",
		text = if def then def.name else plantId,
		position = UDim2.fromOffset(24, 6),
		size = UDim2.new(1, textWidth, 0, 30),
		font = Theme.Font,
		textSize = 22,
		color = color,
		parent = row,
	})
	local details = if def
		then `{Labels.Rarity[def.rarity] or def.rarity} · {biomeNames[def.biome] or def.biome} · +{Format.number(
			Planting.freshIncome(plantId)
		)}/s`
		else "?"
	Theme.label({
		name = "Details",
		text = details,
		position = UDim2.fromOffset(24, 38),
		size = UDim2.new(1, textWidth, 0, 26),
		textSize = 16,
		color = Theme.Colors.textDim,
		parent = row,
	})

	local button = Theme.button({
		name = "Plant",
		text = "Planter",
		width = PLANT_BUTTON_WIDTH,
		textSize = 20,
		parent = row,
	})
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.Position = UDim2.new(1, -6, 0.5, 0)
	-- L'index est relu au clic : la ligne est reconstruite dès que le sac change.
	Theme.onClick(button, function()
		plantOne(index)
	end)

	local sell = Theme.button({
		name = "Sell",
		text = string.format(Labels.Garden.sell, Format.number(Economy.sellValue(plantId, incomeMult))),
		width = SELL_BUTTON_WIDTH,
		textSize = 18,
		color = Theme.Colors.secondary,
		parent = row,
	})
	sell.AnchorPoint = Vector2.new(1, 0.5)
	sell.Position = UDim2.new(1, -(PLANT_BUTTON_WIDTH + 12), 0.5, 0)
	Theme.onClick(sell, function()
		sellOne(index)
	end)
	table.insert(rowButtons, { plant = button, sell = sell, plantId = plantId })
end

local function render(state: Store.State)
	awaitingState = false
	panel.title.Text = `Sac ({#state.bag}/{Validate.BAG_MAX})`
	local incomeMult = Rebirth.incomeMult(state.rebirths)
	local key = table.concat(state.bag, ",") .. "|" .. incomeMult
	if key ~= shownBag then
		shownBag = key
		Panels.clear(panel.content)
		table.clear(rowButtons)
		if #state.bag == 0 then
			Theme.label({
				name = "Empty",
				text = "Ton sac est vide : lance des graines pour récolter des plantes !",
				size = UDim2.new(1, 0, 0, 60),
				textSize = 18,
				color = Theme.Colors.textDim,
				align = Enum.TextXAlignment.Center,
				parent = panel.content,
			}).TextWrapped = true
		else
			for index, plantId in state.bag do
				buildRow(index, plantId, incomeMult)
			end
		end
	end
	refreshButtons(state)
end

function Bag.build()
	panel = Panels.create("bag", "Sac", Theme.BUTTON_HEIGHT)
	bestButton = Theme.button({
		name = "PlantBest",
		text = "Planter le meilleur",
		color = Theme.Colors.primary,
		parent = panel.footer,
	})
	Theme.onClick(bestButton, plantBest)

	ToastBus.subscribe("error", function(payload)
		if STOP_REASONS[payload.reason] then
			stopToken += 1
		end
		if awaitingState then
			setAwaiting(false)
		end
	end)

	Store.subscribe(render)
end

return Bag
