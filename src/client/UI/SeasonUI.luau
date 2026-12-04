--!strict
-- Panneau « Pass Saison » : en-tête (fin de saison, barème d'XP, bouton « Débloquer » de la piste premium),
-- 20 paliers en deux colonnes (Gratuit / Premium) avec un bouton Réclamer par case, barre d'XP en pied.
-- Le client ne calcule jamais une récompense : il affiche l'aperçu de Season.reward (même module que le serveur)
-- et envoie Remotes.ClaimSeason(palier, piste), que le serveur valide.
-- État lu dans Store : season = { id, xp, free, premium } (déjà remis à zéro par le serveur en nouvelle saison),
-- passes.seasonPass, serverTime.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local Format = require(Shared.Logic.Format)
local Season = require(Shared.Logic.Season)
local Remotes = require(Shared.Remotes)
local Theme = require(script.Parent.Theme)
local Labels = require(script.Parent.Labels)
local Panels = require(script.Parent.Panels)
local Shop = require(script.Parent.Shop)
local Store = require(script.Parent.Store)
local Nudge = require(script.Parent.Nudge)
local Toasts = require(script.Parent.Toasts)
local ToastBus = require(script.Parent.Parent.ToastBus)

local SeasonUI = {}

local L = Labels.Season
local S = Config.Season
local PANEL_ID = "season"
local TIER_WIDTH = 34
local GAP = 6
local ROW_HEIGHT = 112
local HEADER_HEIGHT = 130
local FOOTER_HEIGHT = 58
local BAR_HEIGHT = 18
local CLICK_COOLDOWN = 0.3
local TRACKS = { "free", "premium" }

type Cell = { label: TextLabel, button: TextButton }
type Row = { tier: number, cells: { [string]: Cell } }

local panel: Panels.Panel
local rows: { Row } = {}
local endsLabel: TextLabel
local unlockButton: TextButton
local unlockedLabel: TextLabel
local progressLabel: TextLabel
local barFill: Frame
local lastClick = -math.huge

-- Colonnes Gratuit / Premium : même géométrie pour l'en-tête de colonnes et les lignes.
local function columnGeometry(track: string, height: number): (UDim2, UDim2)
	-- Largeur utile W : [tier TIER_WIDTH][GAP][gratuit][GAP][premium]. Chaque colonne = (W - TIER_WIDTH - 2·GAP) / 2.
	local colOffset = -(TIER_WIDTH + 2 * GAP) / 2
	local size = UDim2.new(0.5, colOffset, 0, height)
	if track == "free" then
		return UDim2.new(0, TIER_WIDTH + GAP, 0, 0), size
	end
	return UDim2.new(0.5, (TIER_WIDTH + 2 * GAP) / 2 + 0, 0, 0), size
end

local function rewardText(reward: Season.Reward): string
	if reward.kind == "coins" then
		return string.format(L.rewardCoins, Format.duration(reward.seconds or 0), Format.number(reward.floor or 0))
	elseif reward.kind == "seed" then
		return string.format(L.rewardSeed, Labels.Rarity[reward.rarity or ""] or "")
	elseif reward.kind == "luck" then
		return string.format(L.rewardLuck, Format.duration(reward.seconds or S.LUCK_SECONDS))
	elseif reward.kind == "golden" then
		return L.rewardGolden
	end
	return string.format(L.rewardTitle, S.TITLE)
end

local function throttled(): boolean
	if os.clock() - lastClick < CLICK_COOLDOWN then
		return true
	end
	lastClick = os.clock()
	return false
end

local function buildCell(parent: Frame, tier: number, track: string): Cell
	local pos, size = columnGeometry(track, ROW_HEIGHT - 12)
	local cell = Instance.new("Frame")
	cell.Name = "Cell_" .. track
	cell.Position = pos
	cell.Size = UDim2.new(size.X.Scale, size.X.Offset, 1, 0)
	cell.BackgroundColor3 = if track == "premium" then Theme.Colors.panelLight else Theme.Colors.panel
	cell.BackgroundTransparency = 0.2
	Theme.corner(cell, UDim.new(0, 8))
	Theme.padding(cell, 4)
	cell.Parent = parent

	local label = Theme.label({
		name = "Reward",
		size = UDim2.new(1, 0, 0, 44),
		textSize = 14,
		color = if track == "premium" then Theme.Colors.coin else Theme.Colors.text,
		align = Enum.TextXAlignment.Center,
		parent = cell,
	})
	label.TextWrapped = true
	label.TextTruncate = Enum.TextTruncate.None
	local reward = Season.reward(tier, track)
	label.Text = if reward then rewardText(reward) else ""

	local button = Theme.button({
		name = "Claim",
		text = L.claim,
		textSize = 18,
		color = Theme.Colors.primary,
		parent = cell,
	})
	button.AnchorPoint = Vector2.new(0, 1)
	button.Position = UDim2.fromScale(0, 1)
	Theme.onClick(button, function()
		if throttled() then
			return
		end
		Remotes.ClaimSeason:FireServer(tier, track)
	end)
	return { label = label, button = button }
end

local function buildRow(tier: number): Row
	local frame = Panels.row(panel.content, ROW_HEIGHT, tier + 1)
	frame.Name = "Tier" .. tier
	Theme.padding(frame, 6)
	Theme.label({
		name = "Tier",
		text = tostring(tier),
		size = UDim2.fromOffset(TIER_WIDTH, 30),
		font = Theme.Font,
		textSize = 22,
		align = Enum.TextXAlignment.Center,
		parent = frame,
	})
	local cells = {}
	for _, track in TRACKS do
		cells[track] = buildCell(frame, tier, track)
	end
	return { tier = tier, cells = cells }
end

local function buildHeader()
	local header = Panels.row(panel.content, HEADER_HEIGHT, 0)
	header.Name = "Header"
	Theme.padding(header, 8)
	endsLabel = Theme.label({
		name = "Ends",
		size = UDim2.new(1, 0, 0, 24),
		font = Theme.Font,
		textSize = 20,
		parent = header,
	})
	Theme.label({
		name = "How",
		text = string.format(L.how, S.XP_THROW, S.XP_PLANT, S.XP_QUEST),
		position = UDim2.fromOffset(0, 26),
		size = UDim2.new(1, 0, 0, 20),
		textSize = 15,
		color = Theme.Colors.textDim,
		parent = header,
	})
	unlockButton = Theme.button({
		name = "Unlock",
		text = string.format(L.unlock, tostring(Config.Monetization.Prices.seasonPass)),
		textSize = 20,
		color = Theme.Colors.coin,
		parent = header,
	})
	unlockButton.AnchorPoint = Vector2.new(0, 1)
	unlockButton.Position = UDim2.fromScale(0, 1)
	Theme.onClick(unlockButton, function()
		Shop.buy("seasonPass")
	end)
	unlockedLabel = Theme.label({
		name = "Unlocked",
		text = L.unlocked,
		position = UDim2.new(0, 0, 1, -Theme.BUTTON_HEIGHT),
		size = UDim2.new(1, 0, 0, Theme.BUTTON_HEIGHT),
		font = Theme.Font,
		textSize = 22,
		color = Theme.Colors.coin,
		align = Enum.TextXAlignment.Center,
		parent = header,
	})
	unlockedLabel.Visible = false

	-- En-têtes de colonnes.
	local titles = Instance.new("Frame")
	titles.Name = "Columns"
	titles.BackgroundTransparency = 1
	titles.Size = UDim2.new(1, 0, 0, 26)
	titles.LayoutOrder = 1
	titles.Parent = panel.content
	for _, track in TRACKS do
		local pos, size = columnGeometry(track, 26)
		local title = Theme.label({
			name = "Col_" .. track,
			text = if track == "free" then L.free else L.premium,
			position = UDim2.new(pos.X.Scale, pos.X.Offset, 0, 0),
			size = size,
			font = Theme.Font,
			textSize = 20,
			color = if track == "premium" then Theme.Colors.coin else Theme.Colors.text,
			align = Enum.TextXAlignment.Center,
			parent = titles,
		})
		title.TextStrokeTransparency = 0.6
	end
end

local function buildFooter(footer: Frame)
	progressLabel = Theme.label({
		name = "Progress",
		size = UDim2.new(1, 0, 0, 26),
		font = Theme.Font,
		textSize = 20,
		align = Enum.TextXAlignment.Center,
		parent = footer,
	})
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.AnchorPoint = Vector2.new(0, 1)
	bar.Position = UDim2.fromScale(0, 1)
	bar.Size = UDim2.new(1, 0, 0, BAR_HEIGHT)
	bar.BackgroundColor3 = Theme.Colors.panel
	Theme.corner(bar, UDim.new(0.5, 0))
	bar.Parent = footer
	barFill = Instance.new("Frame")
	barFill.Name = "Fill"
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.BackgroundColor3 = Theme.Colors.income
	barFill.BorderSizePixel = 0
	Theme.corner(barFill, UDim.new(0.5, 0))
	barFill.Parent = bar
end

local function render(state: Store.State)
	local season = state.season
	local hasPass = state.passes.seasonPass == true
	local tier = Season.tierOf(season.xp)

	unlockButton.Visible = not hasPass
	unlockedLabel.Visible = hasPass
	local now = if type(state.serverTime) == "number" then state.serverTime else os.time()
	endsLabel.Text = string.format(L.endsIn, Format.duration(Season.endsAt(Season.currentId(now)) - now))

	if tier >= Season.TIERS then
		progressLabel.Text = L.maxed
		barFill.Size = UDim2.fromScale(1, 1)
	else
		local from = Season.xpForTier(tier)
		local to = Season.xpForTier(tier + 1)
		progressLabel.Text = string.format(L.progress, tier, Season.TIERS, Format.number(season.xp), Format.number(to))
		barFill.Size = UDim2.fromScale(math.clamp((season.xp - from) / (to - from), 0, 1), 1)
	end

	for _, row in rows do
		for _, track in TRACKS do
			local cell = row.cells[track]
			local claims = if track == "free" then season.free else season.premium
			local button = cell.button
			if claims[tostring(row.tier)] == true then
				button.Text = L.claimed
				Theme.setEnabled(button, false)
				Nudge.mark(button, false)
			elseif track == "premium" and not hasPass then
				button.Text = L.locked
				Theme.setEnabled(button, false)
				Nudge.mark(button, false)
			elseif tier < row.tier then
				button.Text = L.notReached
				Theme.setEnabled(button, false)
				Nudge.mark(button, false)
			else
				button.Text = L.claim
				Theme.setEnabled(button, true)
				Nudge.mark(button, true)
			end
		end
	end
end

local function onToast(payload: { [string]: any })
	local reward = payload.reward
	local text: string
	if type(payload.coins) == "number" and payload.bagFull == true then
		text = string.format(L.gotSeedCoins, Format.number(payload.coins))
	elseif type(payload.coins) == "number" then
		text = string.format(L.gotCoins, Format.number(payload.coins))
	elseif type(payload.plantId) == "string" then
		local def = Config.Plants[payload.plantId]
		text = string.format(L.gotSeed, if def then def.name else payload.plantId)
	elseif type(payload.luckSeconds) == "number" then
		text = string.format(L.gotLuck, Format.duration(payload.luckSeconds))
	elseif payload.golden == true then
		text = if type(payload.pending) == "number" and payload.pending > 1
			then string.format(L.gotGoldenMany, payload.pending)
			else L.gotGolden
	elseif typeof(reward) == "table" and reward.kind == "title" then
		text = string.format(L.gotTitle, S.TITLE)
	else
		return
	end
	Toasts.show(text, Theme.Colors.primary)
end

function SeasonUI.build()
	panel = Panels.create(PANEL_ID, L.title, FOOTER_HEIGHT)
	buildHeader()
	for tier = 1, Season.TIERS do
		table.insert(rows, buildRow(tier))
	end
	buildFooter(panel.footer :: Frame)

	ToastBus.subscribe("season", onToast)
	Store.subscribe(render)
end

return SeasonUI
