--!strict
-- Panneau « Quêtes du jour » : 3 quêtes (intitulé, barre de progression, récompense, bouton Réclamer)
-- et, en pied de panneau, la saisie d'un code cadeau (Remotes.RedeemCode).
-- État lu dans Store : quests = { { kind, target, progress, reward, claimed } }.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Logic.Format)
local Remotes = require(Shared.Remotes)
local Theme = require(script.Parent.Theme)
local Labels = require(script.Parent.Labels)
local Panels = require(script.Parent.Panels)
local Store = require(script.Parent.Store)
local Nudge = require(script.Parent.Nudge)
local Toasts = require(script.Parent.Toasts)
local ToastBus = require(script.Parent.Parent.ToastBus)

local QuestsUI = {}

local PANEL_ID = "quests"
local ROW_HEIGHT = 128
local CLAIM_WIDTH = 150
local BAR_HEIGHT = 18
local CODE_BUTTON_WIDTH = 140
local CODE_MAX_LENGTH = 20
local CLICK_COOLDOWN = 0.5

type Row = {
	frame: Frame,
	title: TextLabel,
	reward: TextLabel,
	fill: Frame,
	count: TextLabel,
	button: TextButton,
}

local panel: Panels.Panel
local rows: { Row } = {}
local emptyLabel: TextLabel
local codeBox: TextBox
local lastClick = -math.huge

local function throttled(): boolean
	if os.clock() - lastClick < CLICK_COOLDOWN then
		return true
	end
	lastClick = os.clock()
	return false
end

local function buildRow(index: number): Row
	local frame = Panels.row(panel.content, ROW_HEIGHT, index)
	Theme.padding(frame, 10)
	local title = Theme.label({
		name = "Title",
		size = UDim2.new(1, -(CLAIM_WIDTH + 10), 0, 30),
		font = Theme.Font,
		textSize = 22,
		parent = frame,
	})
	local reward = Theme.label({
		name = "Reward",
		position = UDim2.fromOffset(0, 32),
		size = UDim2.new(1, -(CLAIM_WIDTH + 10), 0, 22),
		textSize = 16,
		color = Theme.Colors.coin,
		parent = frame,
	})

	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.AnchorPoint = Vector2.new(0, 1)
	bar.Position = UDim2.new(0, 0, 1, -26)
	bar.Size = UDim2.new(1, -(CLAIM_WIDTH + 10), 0, BAR_HEIGHT)
	bar.BackgroundColor3 = Theme.Colors.panel
	Theme.corner(bar, UDim.new(0.5, 0))
	bar.Parent = frame
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Theme.Colors.income
	fill.BorderSizePixel = 0
	Theme.corner(fill, UDim.new(0.5, 0))
	fill.Parent = bar
	local count = Theme.label({
		name = "Count",
		position = UDim2.new(0, 0, 1, -24),
		size = UDim2.new(1, -(CLAIM_WIDTH + 10), 0, 22),
		textSize = 15,
		color = Theme.Colors.textDim,
		parent = frame,
	})

	local button = Theme.button({
		name = "Claim",
		text = Labels.Quests.claim,
		width = CLAIM_WIDTH,
		textSize = 20,
		color = Theme.Colors.primary,
		parent = frame,
	})
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.Position = UDim2.fromScale(1, 0.5)
	Theme.onClick(button, function()
		if throttled() then
			return
		end
		Remotes.ClaimQuest:FireServer(index)
	end)

	return { frame = frame, title = title, reward = reward, fill = fill, count = count, button = button }
end

local function render(state: Store.State)
	local quests = state.quests
	local list = if typeof(quests) == "table" then quests else {}
	emptyLabel.Visible = #list == 0
	for i, row in rows do
		local quest = list[i]
		if typeof(quest) ~= "table" or type(quest.target) ~= "number" or type(quest.progress) ~= "number" then
			row.frame.Visible = false
			Nudge.mark(row.button, false)
			continue
		end
		row.frame.Visible = true
		local template = Labels.Quest[quest.kind] or "%s"
		row.title.Text = string.format(template, Format.number(quest.target))
		row.reward.Text = string.format(Labels.Quests.reward, Format.number(quest.reward or 0))
		local ratio = if quest.target > 0 then math.clamp(quest.progress / quest.target, 0, 1) else 1
		row.fill.Size = UDim2.fromScale(ratio, 1)
		row.count.Text = `{Format.number(quest.progress)} / {Format.number(quest.target)}`
		local done = quest.progress >= quest.target
		if quest.claimed then
			row.button.Text = Labels.Quests.claimed
			Theme.setEnabled(row.button, false)
			Nudge.mark(row.button, false)
		else
			row.button.Text = if done then Labels.Quests.claim else Labels.Quests.inProgress
			Theme.setEnabled(row.button, done)
			Nudge.mark(row.button, done)
		end
	end
end

local function buildCodeEntry(footer: Frame)
	codeBox = Instance.new("TextBox")
	codeBox.Name = "CodeBox"
	codeBox.Size = UDim2.new(1, -(CODE_BUTTON_WIDTH + 8), 1, 0)
	codeBox.BackgroundColor3 = Theme.Colors.row
	codeBox.ClearTextOnFocus = false
	codeBox.Font = Theme.FontBody
	codeBox.PlaceholderText = Labels.Quests.codePlaceholder
	codeBox.PlaceholderColor3 = Theme.Colors.textDim
	codeBox.Text = ""
	codeBox.TextColor3 = Theme.Colors.text
	codeBox.TextSize = 20
	codeBox.TextXAlignment = Enum.TextXAlignment.Left
	Theme.corner(codeBox)
	Theme.stroke(codeBox, 2, 0.5)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = codeBox
	codeBox.Parent = footer
	codeBox:GetPropertyChangedSignal("Text"):Connect(function()
		if #codeBox.Text > CODE_MAX_LENGTH then
			codeBox.Text = string.sub(codeBox.Text, 1, CODE_MAX_LENGTH)
		end
	end)

	local submit = Theme.button({
		name = "Redeem",
		text = Labels.Quests.codeButton,
		width = CODE_BUTTON_WIDTH,
		color = Theme.Colors.secondary,
		parent = footer,
	})
	submit.AnchorPoint = Vector2.new(1, 0)
	submit.Position = UDim2.fromScale(1, 0)

	local function send()
		local code = codeBox.Text
		if string.match(code, "%S") == nil or throttled() then
			return
		end
		Remotes.RedeemCode:FireServer(code)
	end
	Theme.onClick(submit, send)
	codeBox.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			send()
		end
	end)
end

local function onToast(payload: any)
	if typeof(payload) ~= "table" or payload.kind ~= "code" then
		return
	end
	if payload.ok == true and type(payload.reward) == "number" then
		codeBox.Text = ""
		Toasts.show(string.format(Labels.Quests.codeOk, Format.number(payload.reward)), Theme.Colors.primary)
	else
		Toasts.show(Labels.Code[payload.reason] or Labels.Code.unknown)
	end
end

function QuestsUI.build()
	panel = Panels.create(PANEL_ID, Labels.Quests.title, Theme.BUTTON_HEIGHT)
	emptyLabel = Theme.label({
		name = "Empty",
		text = Labels.Quests.empty,
		size = UDim2.new(1, 0, 0, 30),
		textSize = 18,
		color = Theme.Colors.textDim,
		align = Enum.TextXAlignment.Center,
		parent = panel.content,
	})
	emptyLabel.LayoutOrder = 0
	for i = 1, 3 do
		table.insert(rows, buildRow(i))
	end
	buildCodeEntry(panel.footer :: Frame)

	ToastBus.subscribe("code", onToast)
	Store.subscribe(render)
end

return QuestsUI
