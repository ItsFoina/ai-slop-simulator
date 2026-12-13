--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PCPartCatalog = require(Shared:WaitForChild("PCPartCatalog"))

export type NameModalCallbacks = {
	OnSubmit: (customName: string) -> { [string]: any },
	OnCancel: (() -> ())?,
}

local PCNameModal = {}

local MAX_NAME_LEN = 24

local modalScrim: Frame
local cardFrame: Frame
local statsPreviewLabel: TextLabel
local nameInput: TextBox
local nameInputStroke: UIStroke
local errorLabel: TextLabel
local cancelButton: TextButton
local confirmButton: TextButton

local callbacks: NameModalCallbacks? = nil
local busy = false

local function addCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function addStroke(parent: Instance, colorHex: string, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromHex(colorHex)
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function addTextConstraint(label: GuiObject, minSize: number, maxSize: number)
	local tc = Instance.new("UITextSizeConstraint")
	tc.MinTextSize = minSize
	tc.MaxTextSize = maxSize
	tc.Parent = label
end

local function cleanInput(raw: string): string
	local noCtrl = string.gsub(raw, "[%c]", "")
	local trimmed = string.gsub(noCtrl, "^%s*(.-)%s*$", "%1")
	trimmed = string.gsub(trimmed, "%s+", " ")
	return string.sub(trimmed, 1, MAX_NAME_LEN)
end

local function showError(msg: string)
	if errorLabel then
		errorLabel.Text = msg
		errorLabel.Visible = true
	end
	if nameInputStroke then
		nameInputStroke.Color = Color3.fromHex("#FF5A5F")
	end
end

local function clearError()
	if errorLabel then
		errorLabel.Text = ""
		errorLabel.Visible = false
	end
	if nameInputStroke then
		nameInputStroke.Color = Color3.fromHex("#38E8FF")
	end
end

local function submitCurrent()
	if busy or not callbacks or not modalScrim or not modalScrim.Visible then
		return
	end
	local cleaned = cleanInput(nameInput.Text)
	if #cleaned == 0 then
		showError("Please enter a name for your PC!")
		nameInput:CaptureFocus()
		return
	end

	clearError()
	busy = true
	confirmButton.Text = "SAVING..."
	local res = callbacks.OnSubmit(cleaned)
	busy = false
	confirmButton.Text = "SAVE PC"

	if res and res.Success then
		PCNameModal.Close()
	else
		local msg = if res and res.Message then tostring(res.Message) else "Could not save PC"
		showError(msg)
	end
end

function PCNameModal.IsOpen(): boolean
	return modalScrim ~= nil and modalScrim.Visible
end

function PCNameModal.Open(statsSummary: string)
	if not modalScrim then
		return
	end
	busy = false
	nameInput.Text = ""
	statsPreviewLabel.Text = statsSummary
	confirmButton.Text = "SAVE PC"
	clearError()
	modalScrim.Visible = true
	task.defer(function()
		if modalScrim and modalScrim.Visible and nameInput then
			nameInput:CaptureFocus()
		end
	end)
end

function PCNameModal.Close()
	if modalScrim then
		modalScrim.Visible = false
	end
	if nameInput and nameInput:IsFocused() then
		nameInput:ReleaseFocus()
	end
	clearError()
end

function PCNameModal.Init(parentGui: ScreenGui, cbs: NameModalCallbacks)
	callbacks = cbs
	local existing = parentGui:FindFirstChild("NamePCModal")
	if existing then
		existing:Destroy()
	end

	modalScrim = Instance.new("Frame")
	modalScrim.Name = "NamePCModal"
	modalScrim.Size = UDim2.fromScale(1, 1)
	modalScrim.BackgroundColor3 = Color3.fromHex("#090C12")
	modalScrim.BackgroundTransparency = 0.42
	modalScrim.ZIndex = 30
	modalScrim.Active = true
	modalScrim.Visible = false
	modalScrim.Parent = parentGui

	cardFrame = Instance.new("Frame")
	cardFrame.Name = "Card"
	cardFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	cardFrame.Position = UDim2.fromScale(0.5, 0.5)
	cardFrame.Size = UDim2.fromOffset(340, 224)
	cardFrame.BackgroundColor3 = Color3.fromHex("#141923")
	cardFrame.ZIndex = 31
	cardFrame.Active = true
	addCorner(cardFrame, 12)
	addStroke(cardFrame, "#38E8FF", 2)
	cardFrame.Parent = modalScrim

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 14)
	pad.PaddingBottom = UDim.new(0, 14)
	pad.PaddingLeft = UDim.new(0, 16)
	pad.PaddingRight = UDim.new(0, 16)
	pad.Parent = cardFrame

	local title = Instance.new("TextLabel")
	title.Name = "TitleLabel"
	title.Size = UDim2.new(1, 0, 0, 26)
	title.BackgroundTransparency = 1
	title.ZIndex = 32
	title.Font = Enum.Font.GothamBlack
	title.Text = "NAME YOUR CUSTOM PC"
	title.TextColor3 = Color3.fromHex("#FFFFFF")
	title.TextScaled = true
	addTextConstraint(title, 14, 20)
	title.Parent = cardFrame

	statsPreviewLabel = Instance.new("TextLabel")
	statsPreviewLabel.Name = "StatsPreviewLabel"
	statsPreviewLabel.Position = UDim2.fromOffset(0, 30)
	statsPreviewLabel.Size = UDim2.new(1, 0, 0, 20)
	statsPreviewLabel.BackgroundTransparency = 1
	statsPreviewLabel.ZIndex = 32
	statsPreviewLabel.Font = Enum.Font.GothamBold
	statsPreviewLabel.Text = "+0 /clk • 0 Auto/s"
	statsPreviewLabel.TextColor3 = Color3.fromHex("#38E8FF")
	statsPreviewLabel.TextScaled = true
	addTextConstraint(statsPreviewLabel, 11, 14)
	statsPreviewLabel.Parent = cardFrame

	nameInput = Instance.new("TextBox")
	nameInput.Name = "PCNameInput"
	nameInput.Position = UDim2.fromOffset(0, 62)
	nameInput.Size = UDim2.new(1, 0, 0, 44)
	nameInput.BackgroundColor3 = Color3.fromHex("#1E2636")
	nameInput.ZIndex = 32
	nameInput.Font = Enum.Font.GothamBold
	nameInput.Text = ""
	nameInput.PlaceholderText = "e.g. Slop Rig 9000"
	nameInput.PlaceholderColor3 = Color3.fromHex("#64748B")
	nameInput.TextColor3 = Color3.fromHex("#FFFFFF")
	nameInput.TextScaled = true
	nameInput.ClearTextOnFocus = false
	nameInput.MaxVisibleGraphemes = MAX_NAME_LEN
	addCorner(nameInput, 8)
	nameInputStroke = addStroke(nameInput, "#38E8FF", 1.8)
	addTextConstraint(nameInput, 13, 18)
	nameInput.Parent = cardFrame

	errorLabel = Instance.new("TextLabel")
	errorLabel.Name = "NameErrorLabel"
	errorLabel.Position = UDim2.fromOffset(0, 112)
	errorLabel.Size = UDim2.new(1, 0, 0, 20)
	errorLabel.BackgroundTransparency = 1
	errorLabel.ZIndex = 32
	errorLabel.Font = Enum.Font.GothamBold
	errorLabel.Text = ""
	errorLabel.TextColor3 = Color3.fromHex("#FF5A5F")
	errorLabel.TextScaled = true
	errorLabel.Visible = false
	addTextConstraint(errorLabel, 10, 13)
	errorLabel.Parent = cardFrame

	local btnRow = Instance.new("Frame")
	btnRow.Name = "ButtonRow"
	btnRow.AnchorPoint = Vector2.new(0, 1)
	btnRow.Position = UDim2.new(0, 0, 1, 0)
	btnRow.Size = UDim2.new(1, 0, 0, 44)
	btnRow.BackgroundTransparency = 1
	btnRow.ZIndex = 32
	btnRow.Parent = cardFrame

	cancelButton = Instance.new("TextButton")
	cancelButton.Name = "CancelNameButton"
	cancelButton.Size = UDim2.new(0.42, -5, 1, 0)
	cancelButton.BackgroundColor3 = Color3.fromHex("#1E2636")
	cancelButton.ZIndex = 33
	cancelButton.Font = Enum.Font.GothamBold
	cancelButton.Text = "CANCEL"
	cancelButton.TextColor3 = Color3.fromHex("#A9B4C7")
	cancelButton.TextScaled = true
	addCorner(cancelButton, 9)
	addStroke(cancelButton, "#2B364C", 1.5)
	addTextConstraint(cancelButton, 12, 16)
	cancelButton.Parent = btnRow

	confirmButton = Instance.new("TextButton")
	confirmButton.Name = "ConfirmSavePCButton"
	confirmButton.Position = UDim2.new(0.42, 5, 0, 0)
	confirmButton.Size = UDim2.new(0.58, -5, 1, 0)
	confirmButton.BackgroundColor3 = Color3.fromHex("#39FF88")
	confirmButton.ZIndex = 33
	confirmButton.Font = Enum.Font.GothamBlack
	confirmButton.Text = "SAVE PC"
	confirmButton.TextColor3 = Color3.fromHex("#0F172A")
	confirmButton.TextScaled = true
	addCorner(confirmButton, 9)
	addStroke(confirmButton, "#FFFFFF", 1.5)
	addTextConstraint(confirmButton, 12, 16)
	confirmButton.Parent = btnRow

	nameInput:GetPropertyChangedSignal("Text"):Connect(function()
		if #nameInput.Text > MAX_NAME_LEN then
			nameInput.Text = string.sub(nameInput.Text, 1, MAX_NAME_LEN)
		end
		if errorLabel.Visible and #cleanInput(nameInput.Text) > 0 then
			clearError()
		end
	end)

	nameInput.FocusLost:Connect(function(enterPressed: boolean)
		if enterPressed then
			submitCurrent()
		end
	end)

	cancelButton.Activated:Connect(function()
		if busy then
			return
		end
		PCNameModal.Close()
		if callbacks and callbacks.OnCancel then
			callbacks.OnCancel()
		end
	end)

	confirmButton.Activated:Connect(submitCurrent)
end

return PCNameModal
