--!strict
-- Flèches rouges qui rebondissent au-dessus d'un bouton quand une action utile est possible.
--  - Nudge.attach(button, key) : flèche pilotée par la clé (touches du HUD, voir Nudges.compute).
--  - Nudge.set(key, on)        : allume/éteint toutes les flèches de la clé.
--  - Nudge.mark(button, on)    : flèche propre à un bouton (boutons Acheter/Réclamer des panneaux).
-- La flèche est un « ▼ » rouge à contour blanc, enfant du bouton (jamais rognée : les boutons n'ont pas
-- de ClipsDescendants), ZIndex élevé, Active = false (ne bloque aucun clic). Un seul Heartbeat anime
-- toutes les flèches visibles et s'arrête quand plus aucune ne l'est.
-- Nudge.start() recalcule les clés du HUD à chaque instantané Store (Nudges.compute).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local Nudges = require(Shared.Logic.Nudges)
local Rewards = require(Shared.Logic.Rewards)
local Store = require(script.Parent.Store)
local ToastBus = require(script.Parent.Parent.ToastBus)

local Nudge = {}

local ARROW_COLOR = Color3.fromRGB(235, 40, 40)
local ARROW_Z = 100
local BOB_HEIGHT = 10
local BOB_SPEED = 5
local ARROW_SIZE = Vector2.new(30, 28)

local arrows: { [GuiObject]: TextLabel } = setmetatable({}, { __mode = "k" }) :: any
local byKey: { [string]: { GuiObject } } = {}
local keyState: { [string]: boolean } = {}
local visible: { [TextLabel]: boolean } = {}
local visibleCount = 0
local loop: RBXScriptConnection? = nil
local lastRareAt: number? = nil
local started = false

local function stopLoopIfIdle()
	if visibleCount == 0 and loop then
		loop:Disconnect()
		loop = nil
	end
end

-- Le bouton et tous ses parents GuiObject sont visibles (panneau ouvert).
local function isShown(button: GuiObject): boolean
	local node: Instance? = button
	while node and not node:IsA("LayerCollector") do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return node ~= nil
end

local function startLoop()
	if loop then
		return
	end
	loop = RunService.Heartbeat:Connect(function()
		local bob = math.abs(math.sin(os.clock() * BOB_SPEED)) * BOB_HEIGHT
		for arrow in visible do
			if arrow.Parent == nil then
				visible[arrow] = nil
				visibleCount -= 1
			elseif arrow.Visible then
				-- Bouton caché (panneau fermé) : pas d'écriture inutile, la flèche reste en place.
				local button = arrow.Parent :: GuiObject
				if button.Visible and isShown(button) then
					arrow.Position = UDim2.new(0.5, 0, 0, -2 - bob)
				end
			end
		end
		stopLoopIfIdle()
	end)
end

local function setArrowVisible(arrow: TextLabel, on: boolean)
	arrow.Visible = on
	if on and not visible[arrow] then
		visible[arrow] = true
		visibleCount += 1
		startLoop()
	elseif not on and visible[arrow] then
		visible[arrow] = nil
		visibleCount -= 1
		stopLoopIfIdle()
	end
end

local function ensureArrow(button: GuiObject): TextLabel
	local existing = arrows[button]
	if existing and existing.Parent then
		return existing
	end
	local arrow = Instance.new("TextLabel")
	arrow.Name = "NudgeArrow"
	arrow.AnchorPoint = Vector2.new(0.5, 1)
	arrow.Position = UDim2.new(0.5, 0, 0, -2)
	arrow.Size = UDim2.fromOffset(ARROW_SIZE.X, ARROW_SIZE.Y)
	arrow.BackgroundTransparency = 1
	arrow.Text = "▼"
	arrow.Font = Enum.Font.GothamBlack
	arrow.TextSize = 30
	arrow.TextColor3 = ARROW_COLOR
	arrow.TextStrokeColor3 = Color3.new(1, 1, 1)
	arrow.TextStrokeTransparency = 0
	arrow.Active = false
	arrow.Selectable = false
	arrow.ZIndex = ARROW_Z
	arrow.Visible = false
	arrow.Parent = button
	arrow.AncestryChanged:Connect(function()
		if arrow.Parent == nil and visible[arrow] then
			visible[arrow] = nil
			visibleCount -= 1
			stopLoopIfIdle()
		end
	end)
	arrows[button] = arrow
	return arrow
end

function Nudge.attach(button: GuiObject, key: string)
	local arrow = ensureArrow(button)
	local list = byKey[key]
	if list == nil then
		list = {}
		byKey[key] = list
	end
	table.insert(list, button)
	setArrowVisible(arrow, keyState[key] == true)
end

function Nudge.set(key: string, on: boolean)
	keyState[key] = on
	local list = byKey[key]
	if not list then
		return
	end
	for i = #list, 1, -1 do
		local button = list[i]
		local arrow = arrows[button]
		if button.Parent == nil or arrow == nil then
			table.remove(list, i)
		else
			setArrowVisible(arrow, on)
		end
	end
end

function Nudge.isOn(key: string): boolean
	return keyState[key] == true
end

-- Flèche propre à un bouton (créée à la demande). Rapide quand rien ne change : pas d'écriture inutile.
function Nudge.mark(button: GuiObject, on: boolean)
	local arrow = arrows[button]
	if arrow == nil then
		if not on then
			return
		end
		arrow = ensureArrow(button)
	end
	if arrow.Visible ~= on then
		setArrowVisible(arrow, on)
	end
end

-- La boutique est-elle à signaler à cause d'un lancer Épique+ récent (sans boost actif) ?
-- Sert aux fiches Chance / Pièces x3 de la boutique.
function Nudge.boostHint(state: { [string]: any }): boolean
	local copy = table.clone(state)
	copy.starterOffer = false
	return Nudges.compute(copy, { now = os.time(), lastRareAt = lastRareAt }).shop == true
end

local function refresh()
	local state = Store.get()
	if not state then
		return
	end
	local result = Nudges.compute(state, { now = os.time(), lastRareAt = lastRareAt })
	for key, on in result do
		Nudge.set(key, on)
	end
end

function Nudge.start()
	if started then
		return
	end
	started = true
	ToastBus.subscribe("landed", function(payload)
		local def = if type(payload.plantId) == "string" then Config.Plants[payload.plantId] else nil
		if def and Rewards.rarityRank(def.rarity, Config.Rarities) >= Rewards.EPIC_RANK then
			lastRareAt = os.time()
			refresh()
			-- La fenêtre se referme toute seule : on recalcule juste après.
			task.delay(Nudges.RARE_WINDOW + 1, refresh)
		end
	end)
	Store.subscribe(refresh)
end

return Nudge
