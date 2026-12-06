--[[
	ResonancePackets UI (trimmed Obsidian-compatible)
	Only: Window, Tab, Groupbox, Toggle, KeyPicker, Button, Slider, Input, Notify, Theme
]]

local cloneref = cloneref or clonereference or function(x) return x end
local CoreGui = cloneref(game:GetService("CoreGui"))
local Players = cloneref(game:GetService("Players"))
local UserInputService = cloneref(game:GetService("UserInputService"))
local TweenService = cloneref(game:GetService("TweenService"))
local RunService = cloneref(game:GetService("RunService"))
local TextService = cloneref(game:GetService("TextService"))
local GuiService = cloneref(game:GetService("GuiService"))
local HttpService = cloneref(game:GetService("HttpService"))

local LocalPlayer = Players.LocalPlayer

local Library = {
	Options = {},
	Toggles = {},
	Tabs = {},
	Signals = {},
	UnloadSignals = {},
	Unloaded = false,
	Toggled = false,
	ToggleKeybind = Enum.KeyCode.N,
	ForceCheckbox = true,
	CornerRadius = 15,
	ShowCustomCursor = false,
	DPIScale = 1,
	Scheme = {
		FontColor = Color3.fromRGB(217, 224, 238),
		MainColor = Color3.fromRGB(48, 45, 65),
		AccentColor = Color3.fromRGB(245, 194, 231),
		BackgroundColor = Color3.fromRGB(30, 30, 46),
		OutlineColor = Color3.fromRGB(87, 82, 104),
		FontFace = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Medium, Enum.FontStyle.Normal),
		WhiteColor = Color3.fromRGB(255, 255, 255),
		RiskColor = Color3.fromRGB(255, 50, 50),
	},
	Registry = {},
	Window = nil,
	ScreenGui = nil,
}

local function SafeParent(gui)
	local ok, hui = pcall(function()
		return (gethui or get_hidden_gui)()
	end)
	if ok and hui then
		gui.Parent = hui
		return
	end
	pcall(function()
		gui.Parent = CoreGui
	end)
	if not gui.Parent then
		gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
	end
end

function Library:GiveSignal(conn)
	table.insert(Library.Signals, conn)
	return conn
end

function Library:OnUnload(cb)
	table.insert(Library.UnloadSignals, cb)
end

function Library:Notify(text, duration)
	duration = duration or 5
	local gui = Library.ScreenGui
	if not gui then return end
	local holder = gui:FindFirstChild("NotifyHolder")
	if not holder then
		holder = Instance.new("Frame")
		holder.Name = "NotifyHolder"
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.new(0, 280, 1, 0)
		holder.Position = UDim2.new(1, -290, 0, 10)
		holder.Parent = gui
		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, 6)
		layout.Parent = holder
	end
	local card = Instance.new("Frame")
	card.BackgroundColor3 = Library.Scheme.MainColor
	card.Size = UDim2.new(1, 0, 0, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.Parent = holder
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = Library.Scheme.OutlineColor
	stroke.Parent = card
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = card
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 0, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.FontFace = Library.Scheme.FontFace
	label.TextSize = 13
	label.TextColor3 = Library.Scheme.FontColor
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextWrapped = true
	label.Text = tostring(text)
	label.Parent = card
	task.delay(duration, function()
		if card then card:Destroy() end
	end)
end

local function AddOutline(frame)
	local s = Instance.new("UIStroke")
	s.Color = Library.Scheme.OutlineColor
	s.Thickness = 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = frame
	table.insert(Library.Registry, {s, "Color", "OutlineColor"})
	return s
end

local function ApplyCorner(frame, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or Library.CornerRadius)
	c.Parent = frame
	return c
end

local function MakeLabel(parent, text, size, color)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size or UDim2.new(1, 0, 0, 18)
	l.FontFace = Library.Scheme.FontFace
	l.TextSize = 13
	l.TextColor3 = color or Library.Scheme.FontColor
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = text
	l.Parent = parent
	return l
end

function Library:MakeDraggable(frame, handle)
	handle = handle or frame
	local dragging, startPos, startInput
	Library:GiveSignal(handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			startInput = input.Position
			startPos = frame.Position
			local ended
			ended = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
					if ended then ended:Disconnect() end
				end
			end)
		end
	end))
	Library:GiveSignal(UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - startInput
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end))
end

-- KeyPicker
local function CreateKeyPicker(parentRow, opts)
	opts = opts or {}
	local picker = {
		Text = opts.Text or "Key",
		Value = opts.Default or "None",
		Mode = opts.Mode or "Toggle",
		Toggled = false,
		Type = "KeyPicker",
		SyncToggleState = opts.SyncToggleState,
	}
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, 52, 0, 22)
	btn.BackgroundColor3 = Library.Scheme.BackgroundColor
	btn.Text = tostring(picker.Value)
	btn.FontFace = Library.Scheme.FontFace
	btn.TextSize = 12
	btn.TextColor3 = Library.Scheme.FontColor
	btn.AutoButtonColor = false
	btn.Parent = parentRow
	ApplyCorner(btn, 6)
	AddOutline(btn)

	local listening = false
	Library:GiveSignal(btn.MouseButton1Click:Connect(function()
		listening = true
		btn.Text = "..."
	end))
	Library:GiveSignal(UserInputService.InputBegan:Connect(function(input, gp)
		if not listening then
			if picker.Value == "None" then return end
			local key = picker.Value
			local match = false
			if typeof(key) == "EnumItem" and input.KeyCode == key then match = true end
			if typeof(key) == "string" then
				local ok, enumKey = pcall(function() return Enum.KeyCode[key] end)
				if ok and enumKey and input.KeyCode == enumKey then match = true end
			end
			if match and not gp then
				if picker.Mode == "Toggle" then
					picker.Toggled = not picker.Toggled
					if picker.OnClick then picker.OnClick(picker.Toggled) end
				elseif picker.Mode == "Press" then
					if picker.OnClick then picker.OnClick(true) end
				end
			end
			return
		end
		if input.UserInputType == Enum.UserInputType.Keyboard then
			if input.KeyCode == Enum.KeyCode.Escape then
				picker.Value = "None"
				btn.Text = "None"
			else
				picker.Value = input.KeyCode.Name
				btn.Text = input.KeyCode.Name
			end
			listening = false
		end
	end))

	function picker:SetValue(v)
		if typeof(v) == "table" then
			picker.Value = v[1] or "None"
		else
			picker.Value = v or "None"
		end
		btn.Text = tostring(picker.Value)
	end
	function picker:OnClick(cb) picker.OnClick = cb end

	Library.Options[opts.Idx or ("Key_" .. tostring(math.random(1,1e9)))] = picker
	return picker
end

local function CreateToggle(container, idx, opts)
	opts = opts or {}
	local toggle = {
		Type = "Toggle",
		Value = opts.Default and true or false,
		Text = opts.Text or idx,
	}
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 26)
	row.Parent = container

	local box = Instance.new("TextButton")
	box.Size = UDim2.new(0, 18, 0, 18)
	box.Position = UDim2.new(0, 0, 0.5, -9)
	box.BackgroundColor3 = toggle.Value and Library.Scheme.AccentColor or Library.Scheme.BackgroundColor
	box.Text = ""
	box.AutoButtonColor = false
	box.Parent = row
	ApplyCorner(box, 4)
	AddOutline(box)

	local label = MakeLabel(row, opts.Text or idx, UDim2.new(1, -80, 1, 0))
	label.Position = UDim2.new(0, 26, 0, 0)
	if opts.Risky then
		label.TextColor3 = Library.Scheme.RiskColor
	end

	local keySlot = Instance.new("Frame")
	keySlot.BackgroundTransparency = 1
	keySlot.Size = UDim2.new(0, 56, 1, 0)
	keySlot.Position = UDim2.new(1, -56, 0, 0)
	keySlot.Parent = row

	local function setVisual(v)
		box.BackgroundColor3 = v and Library.Scheme.AccentColor or Library.Scheme.BackgroundColor
	end

	function toggle:SetValue(v, skip)
		toggle.Value = v and true or false
		setVisual(toggle.Value)
		if not skip and opts.Callback then
			opts.Callback(toggle.Value)
		end
	end
	function toggle:OnChanged(cb)
		local old = opts.Callback
		opts.Callback = function(v)
			if old then old(v) end
			cb(v)
		end
	end
	function toggle:AddKeyPicker(kidx, kopts)
		kopts = kopts or {}
		kopts.Idx = kidx
		local kp = CreateKeyPicker(keySlot, kopts)
		if kopts.SyncToggleState then
			kp:OnClick(function(state)
				toggle:SetValue(state)
			end)
		end
		return kp
	end

	Library:GiveSignal(box.MouseButton1Click:Connect(function()
		toggle:SetValue(not toggle.Value)
	end))
	Library:GiveSignal(label.InputBegan:Connect(function() end))

	Library.Toggles[idx] = toggle
	Library.Options[idx] = toggle
	return toggle
end

local function CreateButton(container, opts)
	opts = opts or {}
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 28)
	row.Parent = container

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -60, 1, 0)
	btn.BackgroundColor3 = Library.Scheme.MainColor
	btn.Text = opts.Text or "Button"
	btn.FontFace = Library.Scheme.FontFace
	btn.TextSize = 13
	btn.TextColor3 = opts.Risky and Library.Scheme.RiskColor or Library.Scheme.FontColor
	btn.AutoButtonColor = false
	btn.Parent = row
	ApplyCorner(btn, 6)
	AddOutline(btn)

	local keySlot = Instance.new("Frame")
	keySlot.BackgroundTransparency = 1
	keySlot.Size = UDim2.new(0, 56, 1, 0)
	keySlot.Position = UDim2.new(1, -56, 0, 0)
	keySlot.Parent = row

	Library:GiveSignal(btn.MouseButton1Click:Connect(function()
		if opts.Func then opts.Func() end
	end))

	local api = {}
	function api:AddKeyPicker(kidx, kopts)
		kopts = kopts or {}
		kopts.Idx = kidx
		local kp = CreateKeyPicker(keySlot, kopts)
		if kopts.Mode == "Press" then
			kp:OnClick(function()
				if opts.Func then opts.Func() end
			end)
		end
		return kp
	end
	return api
end

local function CreateSlider(container, idx, opts)
	opts = opts or {}
	local min, max = opts.Min or 0, opts.Max or 1
	local value = opts.Default or min
	local rounding = opts.Rounding or 1

	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, 0, 0, 36)
	holder.Parent = container

	local title = MakeLabel(holder, (opts.Text or idx) .. ": " .. tostring(value) .. (opts.Suffix or ""), UDim2.new(1, 0, 0, 16))

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(1, 0, 0, 8)
	bar.Position = UDim2.new(0, 0, 0, 22)
	bar.BackgroundColor3 = Library.Scheme.BackgroundColor
	bar.Parent = holder
	ApplyCorner(bar, 4)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(math.clamp((value - min) / (max - min), 0, 1), 0, 1, 0)
	fill.BackgroundColor3 = Library.Scheme.AccentColor
	fill.Parent = bar
	ApplyCorner(fill, 4)

	local function round(v)
		local m = 10 ^ rounding
		return math.floor(v * m + 0.5) / m
	end

	local function set(v, skip)
		v = round(math.clamp(v, min, max))
		value = v
		fill.Size = UDim2.new((v - min) / (max - min), 0, 1, 0)
		title.Text = (opts.Text or idx) .. ": " .. tostring(v) .. (opts.Suffix or "")
		if not skip and opts.Callback then opts.Callback(v) end
	end

	local sliding = false
	Library:GiveSignal(bar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sliding = true
		end
	end))
	Library:GiveSignal(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sliding = false
		end
	end))
	Library:GiveSignal(UserInputService.InputChanged:Connect(function(input)
		if not sliding then return end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local rel = (input.Position.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X
			set(min + (max - min) * math.clamp(rel, 0, 1))
		end
	end))
	Library:GiveSignal(bar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local rel = (input.Position.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X
			set(min + (max - min) * math.clamp(rel, 0, 1))
		end
	end))

	local api = { Type = "Slider", Value = value }
	function api:SetValue(v) set(v) end
	Library.Options[idx] = api
	return api
end

local function CreateInput(container, idx, opts)
	opts = opts or {}
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, 0, 0, 48)
	holder.Parent = container
	MakeLabel(holder, opts.Text or idx, UDim2.new(1, 0, 0, 16))
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, 0, 0, 26)
	box.Position = UDim2.new(0, 0, 0, 20)
	box.BackgroundColor3 = Library.Scheme.BackgroundColor
	box.Text = opts.Default or ""
	box.ClearTextOnFocus = opts.ClearTextOnFocus and true or false
	box.FontFace = Library.Scheme.FontFace
	box.TextSize = 13
	box.TextColor3 = Library.Scheme.FontColor
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.Parent = holder
	ApplyCorner(box, 6)
	AddOutline(box)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.Parent = box
	Library:GiveSignal(box.FocusLost:Connect(function()
		if opts.Callback then opts.Callback(box.Text) end
	end))
	local api = { Type = "Input", Value = box.Text }
	function api:SetValue(v) box.Text = tostring(v); api.Value = box.Text end
	Library.Options[idx] = api
	return api
end

local function CreateGroupbox(sideParent, info)
	info = info or {}
	local holder = Instance.new("Frame")
	holder.BackgroundColor3 = Library.Scheme.BackgroundColor
	holder.Size = UDim2.new(1, 0, 0, 0)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	holder.Parent = sideParent
	ApplyCorner(holder, Library.CornerRadius)
	AddOutline(holder)

	local header = Instance.new("Frame")
	header.BackgroundTransparency = 1
	header.Size = UDim2.new(1, 0, 0, 30)
	header.Parent = holder
	local hpad = Instance.new("UIPadding")
	hpad.PaddingLeft = UDim.new(0, 10)
	hpad.PaddingRight = UDim.new(0, 10)
	hpad.Parent = header
	MakeLabel(header, info.Name or "Group", UDim2.new(1, 0, 1, 0)).TextSize = 14

	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Size = UDim2.new(1, 0, 0, 0)
	body.AutomaticSize = Enum.AutomaticSize.Y
	body.Position = UDim2.new(0, 0, 0, 30)
	body.Parent = holder
	local bpad = Instance.new("UIPadding")
	bpad.PaddingLeft = UDim.new(0, 10)
	bpad.PaddingRight = UDim.new(0, 10)
	bpad.PaddingBottom = UDim.new(0, 10)
	bpad.Parent = body
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = body

	local gb = { Elements = {} }
	function gb:AddToggle(idx, o) return CreateToggle(body, idx, o) end
	function gb:AddButton(o) return CreateButton(body, o) end
	function gb:AddSlider(idx, o) return CreateSlider(body, idx, o) end
	function gb:AddInput(idx, o) return CreateInput(body, idx, o) end
	function gb:AddDivider()
		local d = Instance.new("Frame")
		d.BackgroundColor3 = Library.Scheme.OutlineColor
		d.Size = UDim2.new(1, 0, 0, 1)
		d.BorderSizePixel = 0
		d.Parent = body
	end
	function gb:AddLabel(o)
		if typeof(o) == "string" then o = { Text = o } end
		local l = MakeLabel(body, o.Text or "", UDim2.new(1, 0, 0, 18))
		l.TextWrapped = o.DoesWrap and true or false
		if o.DoesWrap then l.AutomaticSize = Enum.AutomaticSize.Y end
		return l
	end
	function gb:Resize() end
	return gb
end

function Library:CreateWindow(info)
	info = info or {}
	Library.ToggleKeybind = info.ToggleKeybind or Library.ToggleKeybind
	Library.CornerRadius = info.CornerRadius or Library.CornerRadius
	Library.ShowCustomCursor = info.ShowCustomCursor

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "ResonancePacketsUI"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.DisplayOrder = 999
	SafeParent(screenGui)
	Library.ScreenGui = screenGui

	local modal = Instance.new("TextButton")
	modal.BackgroundTransparency = 1
	modal.Size = UDim2.fromScale(0, 0)
	modal.Text = ""
	modal.Modal = false
	modal.Parent = screenGui

	local size = info.Size or UDim2.fromOffset(480, 380)
	local main = Instance.new("Frame")
	main.Name = "Main"
	main.Size = size
	main.BackgroundColor3 = Library.Scheme.BackgroundColor
	main.Visible = info.AutoShow ~= false
	main.Parent = screenGui
	ApplyCorner(main, Library.CornerRadius)
	AddOutline(main)

	if info.Center or not info.Position then
		main.Position = UDim2.new(0.5, -size.X.Offset / 2, 0.5, -size.Y.Offset / 2)
	else
		main.Position = info.Position
	end

	local top = Instance.new("Frame")
	top.BackgroundTransparency = 1
	top.Size = UDim2.new(1, 0, 0, 44)
	top.Parent = main
	Library:MakeDraggable(main, top)

	local title = MakeLabel(top, (info.Title or "Window"):gsub("<.->", ""), UDim2.new(1, -20, 1, 0))
	title.Position = UDim2.new(0, 14, 0, 0)
	title.TextSize = 15
	title.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)

	local line = Instance.new("Frame")
	line.BackgroundColor3 = Library.Scheme.OutlineColor
	line.Size = UDim2.new(1, 0, 0, 1)
	line.Position = UDim2.new(0, 0, 0, 44)
	line.BorderSizePixel = 0
	line.Parent = main

	local content = Instance.new("ScrollingFrame")
	content.BackgroundTransparency = 1
	content.Position = UDim2.new(0, 10, 0, 52)
	content.Size = UDim2.new(1, -20, 1, -78)
	content.ScrollBarThickness = 3
	content.ScrollBarImageColor3 = Library.Scheme.AccentColor
	content.BorderSizePixel = 0
	content.CanvasSize = UDim2.new(0, 0, 0, 0)
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.Parent = main

	local contentList = Instance.new("UIListLayout")
	contentList.Padding = UDim.new(0, 8)
	contentList.Parent = content

	local footer = Instance.new("TextLabel")
	footer.BackgroundTransparency = 1
	footer.Size = UDim2.new(1, -16, 0, 20)
	footer.Position = UDim2.new(0, 8, 1, -22)
	footer.FontFace = Library.Scheme.FontFace
	footer.TextSize = 11
	footer.TextColor3 = Library.Scheme.FontColor
	footer.TextTransparency = 0.3
	footer.TextXAlignment = Enum.TextXAlignment.Left
	footer.Text = (info.Footer or ""):gsub("<.->", "")
	footer.Parent = main

	Library.Toggled = main.Visible
	if info.UnlockMouseWhileOpen then
		modal.Modal = Library.Toggled
	end

	local Window = {
		MainFrame = main,
		Tabs = {},
	}

	function Window:SetCornerRadius(r)
		Library.CornerRadius = r
		for _, ch in ipairs(main:GetDescendants()) do
			if ch:IsA("UICorner") then
				ch.CornerRadius = UDim.new(0, r)
			end
		end
	end

	function Window:AddTab(name, icon, desc)
		name = (name or "Tab"):gsub("<.->", "")
		local tabFrame = Instance.new("Frame")
		tabFrame.BackgroundTransparency = 1
		tabFrame.Size = UDim2.new(1, 0, 0, 0)
		tabFrame.AutomaticSize = Enum.AutomaticSize.Y
		tabFrame.Parent = content
		local left = Instance.new("Frame")
		left.BackgroundTransparency = 1
		left.Size = UDim2.new(1, 0, 0, 0)
		left.AutomaticSize = Enum.AutomaticSize.Y
		left.Parent = tabFrame
		local leftList = Instance.new("UIListLayout")
		leftList.Padding = UDim.new(0, 8)
		leftList.Parent = left

		local tab = { Groupboxes = {} }
		function tab:AddGroupbox(ginfo)
			ginfo = ginfo or {}
			local gb = CreateGroupbox(left, ginfo)
			table.insert(tab.Groupboxes, gb)
			return gb
		end
		function tab:AddLeftGroupbox(n, iconName)
			return tab:AddGroupbox({ Name = n, IconName = iconName, Side = 1 })
		end
		function tab:AddRightGroupbox(n, iconName)
			return tab:AddGroupbox({ Name = n, IconName = iconName, Side = 2 })
		end
		table.insert(Window.Tabs, tab)
		table.insert(Library.Tabs, tab)
		return tab
	end

	local function setOpen(open)
		Library.Toggled = open
		main.Visible = open
		if info.UnlockMouseWhileOpen then
			modal.Modal = open
			pcall(function()
				UserInputService.MouseIconEnabled = open or UserInputService.MouseIconEnabled
			end)
			if not open then
				pcall(function()
					UserInputService.MouseIconEnabled = true
				end)
			end
		end
	end

	Library:GiveSignal(UserInputService.InputBegan:Connect(function(input, gp)
		if gp or Library.Unloaded then return end
		local kb = Library.ToggleKeybind
		if typeof(kb) == "table" and kb.Value then
			local v = kb.Value
			if typeof(v) == "string" and Enum.KeyCode[v] then
				kb = Enum.KeyCode[v]
			elseif typeof(v) == "EnumItem" then
				kb = v
			end
		end
		if input.KeyCode == kb then
			setOpen(not Library.Toggled)
		end
	end))

	Library.Window = Window
	return Window
end

function Library:Unload()
	if Library.Unloaded then return end
	Library.Unloaded = true
	for _, cb in ipairs(Library.UnloadSignals) do
		pcall(cb)
	end
	for _, conn in ipairs(Library.Signals) do
		pcall(function() conn:Disconnect() end)
	end
	if Library.ScreenGui then
		Library.ScreenGui:Destroy()
	end
	table.clear(Library.Options)
	table.clear(Library.Toggles)
end

function Library:UpdateColorsUsingRegistry()
	for _, entry in ipairs(Library.Registry) do
		local inst, prop, key = entry[1], entry[2], entry[3]
		if inst and inst.Parent and Library.Scheme[key] then
			pcall(function() inst[prop] = Library.Scheme[key] end)
		end
	end
end

return Library
