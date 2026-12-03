--!strict
-- Panneaux modaux (Sac, Jardin, Améliorations, Quêtes, Cadeau, Boutique) : un seul ouvert à la fois, bouton de fermeture.

local Theme = require(script.Parent.Theme)

local Panels = {}

local HEADER = Theme.BUTTON_HEIGHT
local MAX_SIZE = Vector2.new(560, 470)

export type Panel = {
	frame: Frame,
	content: ScrollingFrame,
	footer: Frame?,
	title: TextLabel,
}

local root: Instance? = nil
local panels: { [string]: Panel } = {}
local openId: string? = nil
local listeners: { (string?) -> () } = {}

function Panels.init(parent: Instance)
	root = parent
end

local function notify()
	for _, fn in listeners do
		task.spawn(fn, openId)
	end
end

-- fn(id) à chaque ouverture ou fermeture (id = nil quand tout est fermé).
function Panels.onChanged(fn: (string?) -> ())
	table.insert(listeners, fn)
end

function Panels.openId(): string?
	return openId
end

function Panels.isOpen(id: string): boolean
	return openId == id
end

function Panels.close()
	if openId == nil then
		return
	end
	panels[openId].frame.Visible = false
	openId = nil
	notify()
end

function Panels.open(id: string)
	local panel = panels[id]
	if not panel or openId == id then
		return
	end
	if openId then
		panels[openId].frame.Visible = false
	end
	openId = id
	panel.frame.Visible = true
	notify()
end

function Panels.toggle(id: string)
	if openId == id then
		Panels.close()
	else
		Panels.open(id)
	end
end

-- footerHeight : zone fixe sous la liste (ex. bouton « Planter le meilleur »), nil = pas de pied.
function Panels.create(id: string, titleText: string, footerHeight: number?): Panel
	assert(root, "Panels.init d'abord")

	local frame = Instance.new("Frame")
	frame.Name = "Panel_" .. id
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(0.92, 0.9)
	frame.BackgroundColor3 = Theme.Colors.panel
	frame.BackgroundTransparency = 0.05
	frame.Active = true -- absorbe les clics : pas de lancer à travers le panneau
	frame.Visible = false
	frame.ZIndex = 10
	Theme.corner(frame)
	Theme.stroke(frame, 3, 0.2)
	Theme.padding(frame)

	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = MAX_SIZE
	limit.Parent = frame

	local title = Theme.label({
		name = "Title",
		text = titleText,
		size = UDim2.new(1, -(HEADER + 8), 0, HEADER),
		font = Theme.Font,
		textSize = 30,
		parent = frame,
	})

	local close = Theme.button({
		name = "Close",
		text = "X",
		width = HEADER,
		height = HEADER,
		color = Theme.Colors.danger,
		textSize = 28,
		parent = frame,
	})
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.fromScale(1, 0)
	Theme.onClick(close, Panels.close)

	local footer: Frame? = nil
	local footerSpace = 0
	if footerHeight then
		footerSpace = footerHeight + 8
		local f = Instance.new("Frame")
		f.Name = "Footer"
		f.BackgroundTransparency = 1
		f.AnchorPoint = Vector2.new(0, 1)
		f.Position = UDim2.fromScale(0, 1)
		f.Size = UDim2.new(1, 0, 0, footerHeight)
		f.Parent = frame
		footer = f
	end

	local content = Instance.new("ScrollingFrame")
	content.Name = "Content"
	content.Position = UDim2.fromOffset(0, HEADER + 8)
	content.Size = UDim2.new(1, 0, 1, -(HEADER + 8 + footerSpace))
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.CanvasSize = UDim2.new()
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.ScrollingDirection = Enum.ScrollingDirection.Y
	content.ScrollBarThickness = 8
	content.Parent = frame
	local layout = Theme.list(content, Enum.FillDirection.Vertical, 8)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	-- Place pour la barre de défilement à droite.
	local pad = Instance.new("UIPadding")
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = content

	frame.Parent = root

	local panel: Panel = { frame = frame, content = content, footer = footer, title = title }
	panels[id] = panel
	return panel
end

-- Vide la liste d'un panneau (garde le UIListLayout et le UIPadding).
function Panels.clear(content: ScrollingFrame)
	for _, child in content:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

-- Ligne de liste : cadre arrondi de hauteur fixe.
function Panels.row(content: Instance, height: number, order: number): Frame
	local row = Instance.new("Frame")
	row.Name = "Row"
	row.Size = UDim2.new(1, 0, 0, height)
	row.BackgroundColor3 = Theme.Colors.row
	row.LayoutOrder = order
	Theme.corner(row, UDim.new(0, 10))
	row.Parent = content
	return row
end

return Panels
