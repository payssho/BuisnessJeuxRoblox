--!strict
-- Panneau « Cadeau du jour » : 7 cartes (pièces les jours 1 à 6, graine légendaire le 7e), jour actuel en
-- évidence, bouton Récupérer. S'ouvre tout seul (une fois par session) quand le cadeau est disponible,
-- mais jamais avant le premier lancer d'un nouveau joueur (stats.throws == 0) : il s'ouvre alors après
-- le premier Toast « landed » (une fois la caméra revenue) ou au premier état avec throws > 0.
-- État lu dans Store : dailyStatus = { canClaim, day } et daily = { streak, lastClaimDay }.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local Daily = require(Shared.Logic.Daily)
local Format = require(Shared.Logic.Format)
local Remotes = require(Shared.Remotes)
local Theme = require(script.Parent.Theme)
local Labels = require(script.Parent.Labels)
local Panels = require(script.Parent.Panels)
local Store = require(script.Parent.Store)
local Nudge = require(script.Parent.Nudge)
local Toasts = require(script.Parent.Toasts)
local ToastBus = require(script.Parent.Parent.ToastBus)

local DailyUI = {}

local PANEL_ID = "daily"
local CARD_SIZE = Vector2.new(118, 104)
local CLAIM_COOLDOWN = 1
local AUTO_OPEN_DELAY = 1.5 -- laisse la carte et le HUD apparaître avant d'ouvrir
local AFTER_LANDED_DELAY = 4.1 -- laisse la caméra du premier lancer revenir (3,6 s)

type Card = { frame: Frame, dayLabel: TextLabel, rewardLabel: TextLabel, stateLabel: TextLabel }

local panel: Panels.Panel
local cards: { Card } = {}
local claimButton: TextButton
local lastClaim = -math.huge
local autoOpened = false
local hasThrown = false -- premier « landed » reçu pendant cette session
local firstThrows: number? = nil -- lancers au premier état reçu : 0 = le panneau s'ouvrira à cause du premier lancer

local function throwsOf(state: Store.State): number
	local stats = state.stats
	if typeof(stats) == "table" and type(stats.throws) == "number" then
		return stats.throws
	end
	return 1 -- état sans statistiques : pas un nouveau joueur
end

-- Jour courant de la série et s'il peut être retiré. Après retrait, Daily.status renvoie « jour 1 »
-- (prochain jour non consécutif) : le jour affiché est alors la série enregistrée.
local function currentDay(state: Store.State): (number, boolean)
	local status = state.dailyStatus
	local canClaim = typeof(status) == "table" and status.canClaim == true
	if canClaim then
		return (if type(status.day) == "number" then status.day else 1), true
	end
	local daily = state.daily
	local streak = if typeof(daily) == "table" and type(daily.streak) == "number" then daily.streak else 0
	return math.clamp(streak, 1, 7), false
end

local function rewardText(day: number, income: number): string
	if day == 7 then
		return Labels.Daily.legendary
	end
	local coins = math.max(Daily.MIN_COINS, income * Daily.SECONDS_BY_DAY[day])
	return `{Format.number(coins)} pièces`
end

local function render(state: Store.State)
	local day, canClaim = currentDay(state)
	for i, card in cards do
		card.rewardLabel.Text = rewardText(i, state.incomePerSecond)
		local done = i < day or (i == day and not canClaim)
		local isToday = i == day
		card.frame.BackgroundColor3 = if isToday
			then Theme.Colors.primary
			elseif done then Theme.Colors.panelLight
			else Theme.Colors.row
		card.stateLabel.Text = if done then Labels.Daily.done elseif isToday then Labels.Daily.today else ""
		card.dayLabel.TextColor3 = if i == 7 then Theme.Rarity.legendary else Theme.Colors.text
	end
	claimButton.Text = if canClaim then Labels.Daily.claim else Labels.Daily.claimed
	Theme.setEnabled(claimButton, canClaim)
	Nudge.mark(claimButton, canClaim)

	if firstThrows == nil then
		firstThrows = throwsOf(state)
	end
	if canClaim and not autoOpened and (hasThrown or throwsOf(state) > 0) then
		autoOpened = true
		-- L'état (throws = 1) arrive avant le toast « landed » : on se fie au premier état vu.
		local afterFirstThrow = hasThrown or firstThrows == 0
		task.delay(if afterFirstThrow then AFTER_LANDED_DELAY else AUTO_OPEN_DELAY, function()
			local latest = Store.get()
			if latest then
				local _, stillClaimable = currentDay(latest)
				if stillClaimable then
					Panels.open(PANEL_ID)
				end
			end
		end)
	end
end

local function buildCard(parent: Instance, day: number): Card
	local frame = Instance.new("Frame")
	frame.Name = "Day" .. day
	frame.LayoutOrder = day
	frame.BackgroundColor3 = Theme.Colors.row
	Theme.corner(frame, UDim.new(0, 10))
	Theme.stroke(frame, 2, 0.6)
	frame.Parent = parent
	local dayLabel = Theme.label({
		name = "Day",
		text = string.format(Labels.Daily.day, day),
		position = UDim2.fromOffset(0, 6),
		size = UDim2.new(1, 0, 0, 28),
		font = Theme.Font,
		textSize = 22,
		align = Enum.TextXAlignment.Center,
		parent = frame,
	})
	local rewardLabel = Theme.label({
		name = "Reward",
		position = UDim2.fromOffset(4, 36),
		size = UDim2.new(1, -8, 0, 36),
		textSize = 15,
		color = Theme.Colors.coin,
		align = Enum.TextXAlignment.Center,
		parent = frame,
	})
	rewardLabel.TextWrapped = true
	rewardLabel.TextTruncate = Enum.TextTruncate.None
	local stateLabel = Theme.label({
		name = "State",
		position = UDim2.new(0, 0, 1, -28),
		size = UDim2.new(1, 0, 0, 24),
		textSize = 14,
		color = Theme.Colors.textDim,
		align = Enum.TextXAlignment.Center,
		parent = frame,
	})
	return { frame = frame, dayLabel = dayLabel, rewardLabel = rewardLabel, stateLabel = stateLabel }
end

local function onToast(payload: any)
	if typeof(payload) ~= "table" or payload.kind ~= "daily" then
		return
	end
	local day = if type(payload.day) == "number" then payload.day else 1
	if type(payload.plantId) == "string" then
		local def = Config.Plants[payload.plantId]
		local name = if def then def.name else Labels.Daily.legendary
		Toasts.show(string.format(Labels.Daily.rewardPlant, day, name), Theme.Colors.primary)
	elseif type(payload.coins) == "number" then
		-- Sac plein le 7e jour : le bandeau bag_full_daily arrive juste après et prend la place.
		Toasts.show(string.format(Labels.Daily.rewardCoins, day, Format.number(payload.coins)), Theme.Colors.primary)
	end
end

function DailyUI.build()
	panel = Panels.create(PANEL_ID, Labels.Daily.title, Theme.BUTTON_HEIGHT)

	local hint = Theme.label({
		name = "Hint",
		text = Labels.Daily.hint,
		size = UDim2.new(1, 0, 0, 44),
		textSize = 16,
		color = Theme.Colors.textDim,
		parent = panel.content,
	})
	hint.TextWrapped = true
	hint.TextTruncate = Enum.TextTruncate.None
	hint.LayoutOrder = 0

	local grid = Instance.new("Frame")
	grid.Name = "Days"
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.new(1, 0, 0, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.LayoutOrder = 1
	grid.Parent = panel.content
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y)
	layout.CellPadding = UDim2.fromOffset(8, 8)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	for day = 1, 7 do
		table.insert(cards, buildCard(grid, day))
	end

	claimButton = Theme.button({ name = "Claim", text = Labels.Daily.claim, parent = panel.footer })
	Theme.onClick(claimButton, function()
		if os.clock() - lastClaim < CLAIM_COOLDOWN then
			return
		end
		lastClaim = os.clock()
		Remotes.ClaimDaily:FireServer()
	end)

	ToastBus.subscribe("daily", onToast)
	ToastBus.subscribe("landed", function()
		if hasThrown then
			return
		end
		hasThrown = true
		local state = Store.get()
		if state then
			render(state)
		end
	end)
	Store.subscribe(render)
end

return DailyUI
