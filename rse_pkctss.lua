local env = getgenv and getgenv() or _G

if env.ResonanceUnload then
	pcall(env.ResonanceUnload)
	env.ResonanceUnload = nil
end

if env.ResonanceRunning then
	env.ResonanceRunning = false
	task.wait(0.15)
end

env.ResonanceRunning = true
env.ResonanceStarting = true

local repo = "https://raw.githubusercontent.com/Tweety0ff/obsd-hst/main/"

local function loadFromRepo(path)
	local source = game:HttpGet(repo .. path)
	local chunk, err = loadstring(source)
	assert(chunk, err or ("failed to load " .. path))
	return chunk()
end

local lib = loadFromRepo("Library.lua")
local lib2 = loadFromRepo("addons/ThemeManager.lua")

-- polyfill if repo Library is not updated yet
if type(lib.CreatePanel) ~= "function" then
	function lib:CreatePanel(PanelInfo)
		PanelInfo = PanelInfo or {}
		local Title = PanelInfo.Title or "Panel"
		local Size = PanelInfo.Size or UDim2.fromOffset(460, 340)
		local MinSize = PanelInfo.MinSize or Vector2.new(320, 220)
		local ToggleKey = PanelInfo.ToggleKeybind or Enum.KeyCode.N
		local CornerRadius = PanelInfo.CornerRadius or 15
		local Position = PanelInfo.Position

		lib.OriginalMinSize = MinSize
		lib.MinSize = MinSize

		local Window = lib:CreateWindow({
			Title = Title,
			Footer = PanelInfo.Footer or "",
			ToggleKeybind = ToggleKey,
			Center = Position == nil,
			Position = Position,
			Size = Size,
			AutoShow = false,
			EnableSidebarResize = false,
			UnlockMouseWhileOpen = PanelInfo.UnlockMouseWhileOpen ~= false,
			ShowCustomCursor = PanelInfo.ShowCustomCursor ~= false,
			Icon = PanelInfo.Icon,
			IconSize = PanelInfo.IconSize or UDim2.fromOffset(28, 28),
			CornerRadius = CornerRadius,
			Compact = true,
			GlobalSearch = false,
			Animations = PanelInfo.Animations or {
				ToggleWindow = false,
				TabSwitch = false,
				Dropdown = true,
				Groupbox = true,
				KeyPicker = true,
			},
		})

		if Window.SetCornerRadius then
			pcall(function()
				Window:SetCornerRadius(CornerRadius)
			end)
		end
		if Window.MainFrame then
			Window.MainFrame.Visible = false
		end

		local Panel = {
			Window = Window,
			MainFrame = Window.MainFrame,
			Box = nil,
			Float = nil,
			Open = true,
			MinSize = MinSize,
		}

		function Panel:AddTab(...)
			return Window:AddTab(...)
		end

		local function GetFloat()
			return Panel.Box and Panel.Box.PopOutFloat
		end

		function Panel:SetOpen(Visible)
			Panel.Open = Visible == true
			local Float = GetFloat()
			if Float then
				Float.Visible = Panel.Open
			end
			lib.Toggled = Panel.Open
		end

		function Panel:Toggle()
			Panel:SetOpen(not Panel.Open)
		end

		function Panel:Commit(Box, FloatPosition)
			assert(Box, "Panel:Commit requires a groupbox")
			Panel.Box = Box
			if Box.SetPoppedOut then
				Box:SetPoppedOut(true, FloatPosition or Position)
			end
			task.wait()
			local Float = GetFloat()
			Panel.Float = Float

			if Window.MainFrame then
				pcall(function()
					Window.MainFrame:Destroy()
				end)
				Window.MainFrame = nil
				Panel.MainFrame = nil
			end
			pcall(function()
				local Sg = lib.ScreenGui
				if not Sg then
					return
				end
				for _, Child in ipairs(Sg:GetChildren()) do
					if Child:IsA("GuiObject") and (Child.Name == "Main" or Child.Name == "KeybindFrame") then
						Child:Destroy()
					end
				end
			end)

			if Float then
				Float.Visible = true
				lib.MinSize = Panel.MinSize
				lib.OriginalMinSize = Panel.MinSize

				-- fixed size + edge resize (grab edges like original window)
				local w = math.max(Panel.MinSize.X, (Size and Size.X.Offset) or 460)
				local h = math.max(Panel.MinSize.Y, (Size and Size.Y.Offset) or 340)
				Float.AutomaticSize = Enum.AutomaticSize.None
				Float.Size = UDim2.fromOffset(w, h)
				Float.Active = true
				Float.ClipsDescendants = false

				if Box.Holder then
					pcall(function()
						Box.Holder.Size = UDim2.new(1, 0, 1, 0)
					end)
				end
				if Box.BoxHolder then
					pcall(function()
						Box.BoxHolder.Size = UDim2.new(1, 0, 1, 0)
					end)
				end
				if Box.Resize then
					pcall(function()
						Box:Resize(true)
					end)
				end

				local UIS = game:GetService("UserInputService")
				local EDGE = 8
				local resizing = false
				local edges = { R = false, B = false, L = false, T = false }
				local startMouse, startSize, startPos

				local function hitEdges(mouse)
					local absPos = Float.AbsolutePosition
					local absSize = Float.AbsoluteSize
					local x, y = mouse.X, mouse.Y
					return {
						L = x >= absPos.X and x <= absPos.X + EDGE,
						R = x >= absPos.X + absSize.X - EDGE and x <= absPos.X + absSize.X,
						T = y >= absPos.Y and y <= absPos.Y + EDGE,
						B = y >= absPos.Y + absSize.Y - EDGE and y <= absPos.Y + absSize.Y,
					}
				end

				local function overPanel(mouse)
					local absPos = Float.AbsolutePosition
					local absSize = Float.AbsoluteSize
					return mouse.X >= absPos.X - 2
						and mouse.X <= absPos.X + absSize.X + 2
						and mouse.Y >= absPos.Y - 2
						and mouse.Y <= absPos.Y + absSize.Y + 2
				end

				local function applyResize(mouse)
					local dx = mouse.X - startMouse.X
					local dy = mouse.Y - startMouse.Y
					local nx = startSize.X.Offset
					local ny = startSize.Y.Offset
					local px = startPos.X.Offset
					local py = startPos.Y.Offset

					if edges.R then
						nx = math.max(Panel.MinSize.X, startSize.X.Offset + dx)
					end
					if edges.B then
						ny = math.max(Panel.MinSize.Y, startSize.Y.Offset + dy)
					end
					if edges.L then
						nx = math.max(Panel.MinSize.X, startSize.X.Offset - dx)
						px = startPos.X.Offset + (startSize.X.Offset - nx)
					end
					if edges.T then
						ny = math.max(Panel.MinSize.Y, startSize.Y.Offset - dy)
						py = startPos.Y.Offset + (startSize.Y.Offset - ny)
					end

					Float.Size = UDim2.new(startSize.X.Scale, nx, startSize.Y.Scale, ny)
					if edges.L or edges.T then
						Float.Position = UDim2.new(startPos.X.Scale, px, startPos.Y.Scale, py)
					end
					if Box.Holder then
						pcall(function()
							Box.Holder.Size = UDim2.new(1, 0, 1, 0)
						end)
					end
					if Box.Resize then
						pcall(function()
							Box:Resize(true)
						end)
					end
				end

				lib:GiveSignal(UIS.InputBegan:Connect(function(input, gp)
					if gp or not Float.Visible then
						return
					end
					if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
						return
					end
					local mouse = input.Position
					if not overPanel(mouse) then
						return
					end
					local e = hitEdges(mouse)
					if not (e.L or e.R or e.T or e.B) then
						return
					end
					resizing = true
					edges = e
					startMouse = mouse
					startSize = Float.Size
					startPos = Float.Position
				end))

				lib:GiveSignal(UIS.InputEnded:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
						resizing = false
					end
				end))

				lib:GiveSignal(UIS.InputChanged:Connect(function(input)
					if not resizing then
						return
					end
					if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
						applyResize(input.Position)
					end
				end))
			end
			Panel:SetOpen(true)

			lib:GiveSignal(game:GetService("UserInputService").InputBegan:Connect(function(Input, Gp)
				if Gp or lib.Unloaded then
					return
				end
				if Input.KeyCode == ToggleKey then
					Panel:Toggle()
				end
			end))

			return Panel
		end

		return Panel
	end
end

local options = lib.Options
local toggles = lib.Toggles

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local localPlayer = Players.LocalPlayer

local flag11 = false
local connections = {}
local PacketData = {}

local Config = {
	PacketLagServer = false,
	Packets = 0.35,
	PacketPrefix = "RSC | ",
	PacketDelay = 0.1,
}

local function track(conn)
	if conn then
		table.insert(connections, conn)
	end
	return conn
end

local function FindRemote(folder, name, isFunction)
	local suffix = isFunction and "" or "Events"
	local parent = ReplicatedStorage:FindFirstChild(folder .. suffix)
	if not parent then
		parent = ReplicatedStorage:WaitForChild(folder .. suffix, 2)
	end
	if not parent then
		return nil
	end
	return parent:FindFirstChild(name) or parent:WaitForChild(name, 2)
end

local PacketRemote = FindRemote("Grab", "ExtendGrabLine")
local CreateGrabLine = FindRemote("Grab", "CreateGrabLine")

local function FormatPlayer(player)
	if not player then
		return "Unknown"
	end
	return string.format("%s (@%s)", player.DisplayName or player.Name, player.Name)
end

local function SizeInMB(str)
	return #tostring(str) / (1024 * 1024)
end

local function Notify(text, duration)
	if lib and lib.Notify then
		lib:Notify(tostring(text), duration or 5)
	end
end

local function PacketHandler(player, data, method)
	if flag11 or player == localPlayer then
		return
	end
	if typeof(data) ~= "string" and typeof(data) ~= "number" then
		return
	end
	local str = tostring(data)
	if #str < 400 then
		return
	end

	local info = PacketData[player]
	if not info then
		info = {}
		PacketData[player] = info
	end

	local now = tick()
	local size = #str
	local preview = string.sub(str, 1, 15)
	local sizeMB = string.format("%.2f", SizeInMB(str))
	local methodName = (method == "CGL") and "Silent" or "Normal"
	local name = FormatPlayer(player)

	if not info.IsLagging then
		info.IsLagging = true
		info.SizeChanged = false
		Notify(
			"Player: " .. name .. "\nStatus: Started packet lagging\nMethod: " .. methodName .. "\nPacket Size: " .. sizeMB .. " MB\nPreview: " .. preview,
			7
		)
	end

	if info.LastSize then
		local diff = math.abs(size - info.LastSize)
		if diff >= 25000 and not info.SizeChanged then
			info.SizeChanged = true
			Notify(
				"Player: " .. name .. "\nStatus: Packet size changed\nMethod: " .. methodName .. "\nNew Packet Size: " .. sizeMB .. " MB\nDifference: " .. math.floor(diff / 1024) .. " KB\nPreview: " .. preview,
				6
			)
		end
	end

	info.LastTime = now
	info.LastSize = size

	if info.LagCheck then
		task.cancel(info.LagCheck)
	end

	info.LagCheck = task.delay(8, function()
		if flag11 or not PacketData[player] then
			return
		end
		if tick() - (info.LastTime or 0) >= 8 then
			info.IsLagging = false
			info.SizeChanged = false
			info.LagCheck = nil
			info.LastSize = nil
			Notify(
				"Player: " .. name .. "\nStatus: Stopped packet lagging\nMethod: " .. methodName,
				5
			)
		end
	end)
end

if PacketRemote then
	track(PacketRemote.OnClientEvent:Connect(function(player, data)
		PacketHandler(player, data, "EGL")
	end))
end

if CreateGrabLine then
	track(CreateGrabLine.OnClientEvent:Connect(function(player, a, b)
		PacketHandler(player, a, "CGL")
		PacketHandler(player, b, "CGL")
	end))
end

track(Players.PlayerRemoving:Connect(function(player)
	PacketData[player] = nil
end))

local function SendOnePacket()
	if not PacketRemote then
		return
	end
	local prefix = Config.PacketPrefix
	local size = math.floor(Config.Packets * 1000000) - #prefix
	if size < 1 then
		size = 1
	end
	PacketRemote:FireServer(prefix .. string.rep("0", size))
end

lib.ForceCheckbox = true
lib.CornerRadius = 15
lib.ToggleKeybind = Enum.KeyCode.N

local POS_FOLDER = "ResonancePackets"
local POS_FILE = POS_FOLDER .. "/window_pos.json"

local function ensurePosFolder()
	if isfolder and makefolder and not isfolder(POS_FOLDER) then
		makefolder(POS_FOLDER)
	end
end

local function loadWindowPos()
	if env.ResonanceWindowPos and typeof(env.ResonanceWindowPos) == "UDim2" then
		return env.ResonanceWindowPos
	end
	if not (readfile and isfile and isfile(POS_FILE)) then
		return nil
	end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(readfile(POS_FILE))
	end)
	if not ok or typeof(data) ~= "table" or typeof(data.X) ~= "number" or typeof(data.Y) ~= "number" then
		return nil
	end
	return UDim2.new(data.XS or 0, data.X, data.YS or 0, data.Y)
end

local function saveWindowPos(pos)
	if typeof(pos) ~= "UDim2" then
		return
	end
	env.ResonanceWindowPos = pos
	if not writefile then
		return
	end
	ensurePosFolder()
	pcall(function()
		writefile(POS_FILE, HttpService:JSONEncode({
			X = pos.X.Offset,
			Y = pos.Y.Offset,
			XS = pos.X.Scale,
			YS = pos.Y.Scale,
		}))
	end)
end

local savedPos = loadWindowPos()
local cam = workspace.CurrentCamera
local defaultPos = UDim2.fromOffset(
	math.floor(cam.ViewportSize.X * 0.5 - 180),
	math.floor(cam.ViewportSize.Y * 0.5 - 140)
)

lib2:SetLibrary(lib)
lib2:SetFolder("ResonancePackets")
pcall(function()
	lib2:SetDefaultTheme({
		FontColor = Color3.fromRGB(217, 224, 238),
		MainColor = Color3.fromRGB(48, 45, 65),
		AccentColor = Color3.fromRGB(245, 194, 231),
		BackgroundColor = Color3.fromRGB(30, 30, 46),
		OutlineColor = Color3.fromRGB(87, 82, 104),
		FontFace = "Code",
	})
end)
pcall(function()
	lib2:ApplyTheme("Catppuccin")
end)

local Panel = lib:CreatePanel({
	Title = "Packets",
	ToggleKeybind = Enum.KeyCode.N,
	CornerRadius = 15,
	Size = UDim2.fromOffset(460, 340),
	MinSize = Vector2.new(320, 220),
	Position = savedPos or defaultPos,
	UnlockMouseWhileOpen = true,
	ShowCustomCursor = true,
	Icon = 79685990879972,
})

local PacketsTab = Panel:AddTab("<b>Packets</b>", "package", "Packet lag tools")

local PacketsBox = PacketsTab:AddGroupbox({
	Side = 1,
	Name = "Packets",
	IconName = "package",
	PopOut = true,
})

PacketsBox:AddToggle("PacketLagToggle", {
	Text = "Packet-Lag Server",
	Default = false,
	Risky = true,
	Tooltip = "Only use if you know what you're doing!",
	Callback = function(enabled)
		Config.PacketLagServer = enabled
		if not enabled or not PacketRemote then
			return
		end
		task.spawn(function()
			while Config.PacketLagServer and not flag11 and env.ResonanceRunning do
				local n = #Config.PacketPrefix
				PacketRemote:FireServer(Config.PacketPrefix .. string.rep("0", math.floor(Config.Packets * 1000000) - n))
				task.wait(Config.PacketDelay)
			end
		end)
	end,
}):AddKeyPicker("PacketLagKey", {
	Text = "Packet-Lag Server",
	Default = nil,
	Mode = "Toggle",
	NoUI = false,
	Risky = true,
	SyncToggleState = true,
})

PacketsBox:AddButton({
	Text = "Send One Packet",
	Risky = true,
	Tooltip = "Only use if you know what you're doing!",
	Func = function()
		SendOnePacket()
	end,
}):AddKeyPicker("OnePacketKey", {
	Text = "Packet Once",
	Default = nil,
	Mode = "Press",
	NoUI = true,
})

PacketsBox:AddDivider()

PacketsBox:AddSlider("PacketLagSlider", {
	Text = "Packet Size",
	Default = 0.35,
	Min = 0.05,
	Max = 9.8,
	Rounding = 2,
	Compact = true,
	Suffix = " MB",
	Callback = function(v)
		Config.Packets = v
	end,
})

PacketsBox:AddSlider("PacketLagSlider2", {
	Text = "Sending Delay",
	Default = 0.1,
	Min = 0,
	Max = 5,
	Rounding = 2,
	Compact = true,
	Suffix = " seconds",
	Callback = function(v)
		Config.PacketDelay = v
	end,
})

PacketsBox:AddInput("CustomPacketPrefix", {
	Text = "Custom Prefix",
	Default = "RSC | ",
	Tooltip = "If exploiters have a packet detector, this prefix will show up for them if the detector shows the text",
	ClearTextOnFocus = false,
	Callback = function(arg)
		Config.PacketPrefix = tostring(arg)
	end,
})

task.defer(function()
	task.wait(0.05)
	Panel:Commit(PacketsBox, savedPos or defaultPos)

	local float = Panel.Float
	if float then
		local saveToken = 0
		track(float:GetPropertyChangedSignal("Position"):Connect(function()
			if flag11 then
				return
			end
			saveToken += 1
			local token = saveToken
			task.delay(0.3, function()
				if flag11 or token ~= saveToken then
					return
				end
				saveWindowPos(float.Position)
			end)
		end))
	end
end)

local function fullUnload()
	if flag11 then
		return
	end
	flag11 = true
	Config.PacketLagServer = false
	env.ResonanceRunning = false

	for _, conn in ipairs(connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(connections)
	table.clear(PacketData)

	pcall(function()
		UserInputService.MouseIconEnabled = true
	end)

	pcall(function()
		if lib and lib.Unload then
			lib:Unload()
		end
	end)

	env.ResonanceUnload = nil
end

env.ResonanceUnload = fullUnload

lib:OnUnload(function()
	fullUnload()
end)

env.ResonanceStarting = false
