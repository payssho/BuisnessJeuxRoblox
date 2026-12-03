--!strict
-- Panneau Jardin : cases utilisées / total, revenu total, et chaque plante plantée
-- (nom couleur rareté, revenu/s, mutations, « mûrit dans … » tant que readyAt est dans le futur).
-- Bouton « Retirer » par plante : Remotes.Uproot(index) (retour au sac, ou vente si le sac est plein).
-- Après un clic, les boutons attendent le nouvel état (les index se décalent côté serveur).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local Economy = require(Shared.Logic.Economy)
local Format = require(Shared.Logic.Format)
local Remotes = require(Shared.Remotes)
local Theme = require(script.Parent.Theme)
local Labels = require(script.Parent.Labels)
local Panels = require(script.Parent.Panels)
local Store = require(script.Parent.Store)

local GardenUI = {}

local ROW_HEIGHT = 92
local PANEL_ID = "garden"
local UPROOT_WIDTH = 120
local AWAIT_TIMEOUT = 2

local panel: Panels.Panel
local summary: TextLabel
local shownGarden = ""
-- Libellés d'état à rafraîchir chaque seconde pendant que le panneau est ouvert.
local timers: { { label: TextLabel, readyAt: number, prefix: string } } = {}
local uprootButtons: { TextButton } = {}
local awaiting = false
local awaitToken = 0

local function setAwaiting(value: boolean)
	awaiting = value
	awaitToken += 1
	for _, button in uprootButtons do
		Theme.setEnabled(button, not value)
	end
	if value then
		local token = awaitToken
		task.delay(AWAIT_TIMEOUT, function()
			if awaiting and awaitToken == token then
				setAwaiting(false)
			end
		end)
	end
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function statusText(readyAt: number, prefix: string): (string, Color3)
	local remaining = readyAt - serverNow()
	if remaining > 0 then
		return `{prefix}mûrit dans {Format.duration(remaining)}`, Theme.Colors.coin
	end
	return `{prefix}produit`, Theme.Colors.income
end

local function updateTimers()
	for _, timer in timers do
		local text, color = statusText(timer.readyAt, timer.prefix)
		timer.label.Text = text
		timer.label.TextColor3 = color
	end
end

local function gardenKey(garden: { Store.PlantState }): string
	local parts = {}
	for _, plant in garden do
		table.insert(parts, `{plant.id}:{table.concat(plant.mutations, "+")}:{plant.readyAt}`)
	end
	return table.concat(parts, ",")
end

local function mutationNames(mutations: { string }): string
	local names = {}
	for _, id in mutations do
		local mutation = Config.Mutations[id]
		table.insert(names, if mutation then mutation.name else id)
	end
	return table.concat(names, ", ")
end

local function buildRow(index: number, plant: Store.PlantState)
	local def = Config.Plants[plant.id]
	local color = if def then Theme.Rarity[def.rarity] else nil
	local row = Panels.row(panel.content, ROW_HEIGHT, index + 1)

	local bar = Instance.new("Frame")
	bar.Name = "RarityBar"
	bar.Size = UDim2.new(0, 8, 1, -16)
	bar.Position = UDim2.fromOffset(8, 8)
	bar.BackgroundColor3 = color or Theme.Colors.disabled
	bar.BorderSizePixel = 0
	Theme.corner(bar, UDim.new(0, 4))
	bar.Parent = row

	Theme.label({
		name = "Name",
		text = if def then def.name else plant.id,
		position = UDim2.fromOffset(24, 4),
		size = UDim2.new(1, -(UPROOT_WIDTH + 38), 0, 30),
		font = Theme.Font,
		textSize = 22,
		color = color,
		parent = row,
	})
	local rarity = if def then Labels.Rarity[def.rarity] or def.rarity else "?"
	Theme.label({
		name = "Income",
		text = `{rarity} · +{Format.number(Economy.plantIncome(plant))}/s`,
		position = UDim2.fromOffset(24, 34),
		size = UDim2.new(1, -(UPROOT_WIDTH + 38), 0, 26),
		textSize = 17,
		color = Theme.Colors.textDim,
		parent = row,
	})
	local mutations = mutationNames(plant.mutations)
	local prefix = if mutations ~= "" then mutations .. " · " else ""
	local status = Theme.label({
		name = "Status",
		position = UDim2.fromOffset(24, 60),
		size = UDim2.new(1, -(UPROOT_WIDTH + 38), 0, 26),
		textSize = 17,
		parent = row,
	})
	table.insert(timers, { label = status, readyAt = plant.readyAt, prefix = prefix })

	local uproot = Theme.button({
		name = "Uproot",
		text = Labels.Garden.uproot,
		width = UPROOT_WIDTH,
		textSize = 20,
		color = Theme.Colors.danger,
		parent = row,
	})
	uproot.AnchorPoint = Vector2.new(1, 0.5)
	uproot.Position = UDim2.new(1, -6, 0.5, 0)
	Theme.setEnabled(uproot, not awaiting)
	Theme.onClick(uproot, function()
		if awaiting then
			return
		end
		Remotes.Uproot:FireServer(index)
		setAwaiting(true)
	end)
	table.insert(uprootButtons, uproot)
end

local function render(state: Store.State)
	if awaiting then
		setAwaiting(false)
	end
	local used, total = #state.garden, Store.totalSlots(state)
	panel.title.Text = `Jardin ({used}/{total})`
	local free = math.max(0, total - used)
	summary.Text = `Revenu : +{Format.number(state.incomePerSecond)}/s · `
		.. (if free == 0 then "jardin plein" elseif free == 1 then "1 case libre" else `{free} cases libres`)

	local key = gardenKey(state.garden)
	if key == shownGarden then
		return
	end
	shownGarden = key
	for _, child in panel.content:GetChildren() do
		if child:IsA("GuiObject") and child ~= summary then
			child:Destroy()
		end
	end
	table.clear(timers)
	table.clear(uprootButtons)
	if #state.garden == 0 then
		local empty = Theme.label({
			name = "Empty",
			text = "Aucune plante : ouvre ton sac et plante tes récoltes.",
			size = UDim2.new(1, 0, 0, 60),
			textSize = 18,
			color = Theme.Colors.textDim,
			align = Enum.TextXAlignment.Center,
			parent = panel.content,
		})
		empty.TextWrapped = true
		empty.LayoutOrder = 1
	else
		for index, plant in state.garden do
			buildRow(index, plant)
		end
	end
	updateTimers()
end

function GardenUI.build()
	panel = Panels.create(PANEL_ID, "Jardin")
	summary = Theme.label({
		name = "Summary",
		size = UDim2.new(1, 0, 0, 30),
		textSize = 19,
		color = Theme.Colors.income,
		parent = panel.content,
	})
	summary.LayoutOrder = 0

	Store.subscribe(render)

	-- Compte à rebours : seulement quand le panneau est visible.
	task.spawn(function()
		while true do
			task.wait(1)
			if Panels.isOpen(PANEL_ID) then
				updateTimers()
			end
		end
	end)
end

return GardenUI
