--!strict
-- Thème de l'interface : couleurs, polices, arrondis et petites fabriques d'instances.
-- Les tailles sont en unités « virtuelles » : App applique ensuite un UIScale entre 0,75 et 1,25.
-- BUTTON_HEIGHT = 60 garantit 45 px réels au plus petit facteur (60 × 0,75), au-dessus des 44 px tactiles.

local Theme = {}

Theme.MIN_SCALE = 0.75
Theme.MAX_SCALE = 1.25
Theme.REFERENCE_HEIGHT = 900
Theme.BUTTON_HEIGHT = 60
Theme.SMALL_BUTTON_HEIGHT = 60
Theme.CORNER = UDim.new(0, 14)
Theme.PADDING = 10

Theme.Font = Enum.Font.FredokaOne
Theme.FontBody = Enum.Font.GothamBold

Theme.Colors = {
	panel = Color3.fromRGB(34, 44, 36),
	panelLight = Color3.fromRGB(52, 66, 54),
	row = Color3.fromRGB(44, 56, 46),
	stroke = Color3.fromRGB(255, 255, 255),
	text = Color3.fromRGB(255, 255, 255),
	textDim = Color3.fromRGB(190, 205, 190),
	coin = Color3.fromRGB(255, 210, 60),
	income = Color3.fromRGB(120, 230, 120),
	primary = Color3.fromRGB(80, 190, 90),
	secondary = Color3.fromRGB(70, 140, 220),
	danger = Color3.fromRGB(220, 75, 65),
	disabled = Color3.fromRGB(105, 110, 105),
	disabledText = Color3.fromRGB(170, 175, 170),
	toast = Color3.fromRGB(200, 60, 55),
}

-- Mêmes teintes que les effets de lancer (Controllers/Effects).
Theme.Rarity = {
	common = Color3.fromRGB(150, 185, 135),
	rare = Color3.fromRGB(70, 140, 255),
	epic = Color3.fromRGB(170, 80, 230),
	legendary = Color3.fromRGB(255, 200, 40),
	mythic = Color3.fromRGB(255, 90, 200),
} :: { [string]: Color3 }

Theme.Weather = {
	sunny = Color3.fromRGB(255, 205, 60),
	rain = Color3.fromRGB(80, 150, 230),
	snow = Color3.fromRGB(235, 245, 255),
	storm = Color3.fromRGB(120, 100, 170),
	aurora = Color3.fromRGB(90, 235, 180),
} :: { [string]: Color3 }

function Theme.corner(parent: Instance, radius: UDim?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius or Theme.CORNER
	corner.Parent = parent
end

function Theme.stroke(parent: Instance, thickness: number?, transparency: number?)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.Colors.stroke
	stroke.Thickness = thickness or 2
	stroke.Transparency = transparency or 0.6
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
end

function Theme.padding(parent: Instance, px: number?)
	local p = px or Theme.PADDING
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, p)
	padding.PaddingBottom = UDim.new(0, p)
	padding.PaddingLeft = UDim.new(0, p)
	padding.PaddingRight = UDim.new(0, p)
	padding.Parent = parent
end

function Theme.list(parent: Instance, direction: Enum.FillDirection?, gap: number?): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = direction or Enum.FillDirection.Vertical
	layout.Padding = UDim.new(0, gap or 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = parent
	return layout
end

export type LabelProps = {
	text: string?,
	size: UDim2?,
	position: UDim2?,
	color: Color3?,
	font: Enum.Font?,
	textSize: number?,
	align: Enum.TextXAlignment?,
	name: string?,
	parent: Instance?,
}

function Theme.label(props: LabelProps): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = props.name or "Label"
	label.BackgroundTransparency = 1
	label.Size = props.size or UDim2.new(1, 0, 0, 24)
	label.Position = props.position or UDim2.new()
	label.Font = props.font or Theme.FontBody
	label.Text = props.text or ""
	label.TextColor3 = props.color or Theme.Colors.text
	label.TextSize = props.textSize or 18
	label.TextXAlignment = props.align or Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.TextStrokeTransparency = 0.6
	label.Parent = props.parent
	return label
end

export type ButtonProps = {
	text: string,
	width: number?, -- largeur en unités virtuelles ; nil = toute la largeur
	height: number?,
	color: Color3?,
	textSize: number?,
	name: string?,
	parent: Instance?,
}

-- Bouton arrondi d'au moins BUTTON_HEIGHT de haut. La couleur d'origine est gardée pour setEnabled.
function Theme.button(props: ButtonProps): TextButton
	local height = math.max(props.height or Theme.BUTTON_HEIGHT, Theme.BUTTON_HEIGHT)
	local button = Instance.new("TextButton")
	button.Name = props.name or "Button"
	button.Size = if props.width then UDim2.fromOffset(props.width, height) else UDim2.new(1, 0, 0, height)
	button.AutoButtonColor = true
	button.BackgroundColor3 = props.color or Theme.Colors.primary
	button.Font = Theme.Font
	button.Text = props.text
	button.TextColor3 = Theme.Colors.text
	button.TextSize = props.textSize or 22
	button.TextWrapped = true
	button.TextStrokeTransparency = 0.5
	button:SetAttribute("BaseColor", button.BackgroundColor3)
	Theme.corner(button)
	Theme.stroke(button, 2, 0.4)
	button.Parent = props.parent
	return button
end

-- Grise et désactive (Active = false + attribut lu par les gestionnaires de clic).
function Theme.setEnabled(button: TextButton, enabled: boolean)
	local base = button:GetAttribute("BaseColor")
	button:SetAttribute("Enabled", enabled)
	button.Active = enabled
	button.AutoButtonColor = enabled
	button.BackgroundColor3 = if enabled and typeof(base) == "Color3" then base else Theme.Colors.disabled
	button.TextColor3 = if enabled then Theme.Colors.text else Theme.Colors.disabledText
end

-- Branche un clic qui ne fait rien quand le bouton est désactivé.
function Theme.onClick(button: TextButton, fn: () -> ())
	button.Activated:Connect(function()
		if button:GetAttribute("Enabled") == false then
			return
		end
		fn()
	end)
end

-- Pastille de couleur (remplace les icônes : pas d'emoji ni d'image externe).
function Theme.dot(color: Color3, size: number, parent: Instance?): Frame
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.Size = UDim2.fromOffset(size, size)
	dot.BackgroundColor3 = color
	dot.BorderSizePixel = 0
	Theme.corner(dot, UDim.new(0.5, 0))
	Theme.stroke(dot, 2, 0.3)
	dot.Parent = parent
	return dot
end

return Theme
