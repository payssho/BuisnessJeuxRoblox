--!strict
-- Panneau Améliorations : Force (portée max actuelle, suivante, coût) et Cases (cases / maximum, coût).
-- Boutons grisés quand les pièces ne suffisent pas ; Cases désactivé au maximum.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local Economy = require(Shared.Logic.Economy)
local Format = require(Shared.Logic.Format)
local Throw = require(Shared.Logic.Throw)
local Rebirth = require(Shared.Logic.Rebirth)
local Remotes = require(Shared.Remotes)
local Theme = require(script.Parent.Theme)
local Panels = require(script.Parent.Panels)
local Store = require(script.Parent.Store)
local Nudge = require(script.Parent.Nudge)

local Upgrades = {}

local CARD_HEIGHT = 170
local BUY_COOLDOWN = 0.3 -- évite les doubles achats par double tap

type Card = { title: TextLabel, line1: TextLabel, line2: TextLabel, button: TextButton }

local panel: Panels.Panel
local coinsLabel: TextLabel
local strengthCard: Card
local slotsCard: Card
local lastBuy = -math.huge

local function buildCard(order: number, titleText: string, color: Color3, onBuy: () -> ()): Card
	local card = Panels.row(panel.content, CARD_HEIGHT, order)
	Theme.padding(card, 10)
	local title = Theme.label({
		name = "Title",
		text = titleText,
		size = UDim2.new(1, 0, 0, 30),
		font = Theme.Font,
		textSize = 24,
		parent = card,
	})
	local line1 = Theme.label({
		name = "Line1",
		position = UDim2.fromOffset(0, 32),
		size = UDim2.new(1, 0, 0, 24),
		textSize = 17,
		color = Theme.Colors.textDim,
		parent = card,
	})
	local line2 = Theme.label({
		name = "Line2",
		position = UDim2.fromOffset(0, 56),
		size = UDim2.new(1, 0, 0, 24),
		textSize = 17,
		color = Theme.Colors.textDim,
		parent = card,
	})
	local button = Theme.button({ name = "Buy", text = "", color = color, parent = card })
	button.AnchorPoint = Vector2.new(0, 1)
	button.Position = UDim2.fromScale(0, 1)
	Theme.onClick(button, function()
		if os.clock() - lastBuy < BUY_COOLDOWN then
			return
		end
		lastBuy = os.clock()
		onBuy()
	end)
	return { title = title, line1 = line1, line2 = line2, button = button }
end

local function render(state: Store.State)
	coinsLabel.Text = `Tes pièces : {Format.number(state.coins)}`

	local level = state.strengthLevel
	local cost = Economy.strengthCost(level)
	strengthCard.title.Text = `Force · niveau {level}`
	-- Même règle que ThrowService : le pass x2 Force double la portée.
	local rangeMult = (if state.passes.strength2x == true then 2 else 1) * Rebirth.strengthMult(state.rebirths)
	strengthCard.line1.Text = `Portée max : {Format.number(Throw.strengthAt(level) * rangeMult)} m · record {Format.number(
		state.maxDistance
	)} m`
	strengthCard.line2.Text = `Niveau suivant : {Format.number(Throw.strengthAt(level + 1) * rangeMult)} m`
	strengthCard.button.Text = `Améliorer · {Format.number(cost)} pièces`
	Theme.setEnabled(strengthCard.button, state.coins >= cost)
	Nudge.mark(strengthCard.button, state.coins >= cost)

	local slots = state.slots
	slotsCard.title.Text = "Cases du jardin"
	slotsCard.line1.Text = `Cases : {slots} / {Config.MAX_SLOTS}`
		.. (if state.slotBonus > 0 then ` · +{state.slotBonus} du pass` else "")
	if slots >= Config.MAX_SLOTS then
		slotsCard.line2.Text = "Toutes les cases sont débloquées"
		slotsCard.button.Text = "Maximum atteint"
		Theme.setEnabled(slotsCard.button, false)
		Nudge.mark(slotsCard.button, false)
	else
		local slotCost = Economy.slotCost(slots + 1)
		slotsCard.line2.Text = "Plus de cases = plus de plantes qui rapportent"
		slotsCard.button.Text = `Acheter · {Format.number(slotCost)} pièces`
		Theme.setEnabled(slotsCard.button, state.coins >= slotCost)
		Nudge.mark(slotsCard.button, state.coins >= slotCost)
	end
end

function Upgrades.build()
	panel = Panels.create("upgrades", "Améliorations")
	coinsLabel = Theme.label({
		name = "Coins",
		size = UDim2.new(1, 0, 0, 30),
		font = Theme.Font,
		textSize = 22,
		color = Theme.Colors.coin,
		parent = panel.content,
	})
	coinsLabel.LayoutOrder = 0
	strengthCard = buildCard(1, "Force", Theme.Colors.primary, function()
		Remotes.BuyStrength:FireServer()
	end)
	slotsCard = buildCard(2, "Cases du jardin", Theme.Colors.secondary, function()
		Remotes.BuySlot:FireServer()
	end)
	Store.subscribe(render)
end

return Upgrades
