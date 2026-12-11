local env = getgenv and getgenv() or _G
local LegacyPrefix = "Reso" .. "nance"
local wasPacketsRunning = env.ResonancePacketsRunning == true

-- Preserve the host Resonance library before this add-on loads its own library.
local function isScreenGui(value)
	return typeof(value) == "Instance" and value:IsA("ScreenGui") and value.Parent ~= nil
end

local function isGuiObject(value)
	return typeof(value) == "Instance" and value:IsA("GuiObject") and value.Parent ~= nil
end

local function getMainFrame(gui, library)
	local main = library and library.MainFrame
	if isGuiObject(main) then
		return main
	end
	if not isScreenGui(gui) then
		return nil
	end
	main = gui:FindFirstChild("Main", true) or gui:FindFirstChild("MainFrame", true)
	return isGuiObject(main) and main or nil
end

local function isResonanceLibrary(value)
	if type(value) ~= "table" then
		return false
	end
	local gui = value.ScreenGui
	if not isScreenGui(gui) or string.find(string.lower(gui.Name), "packet", 1, true) then
		return false
	end
	return isGuiObject(value.MainFrame) or getMainFrame(gui, value) ~= nil
end

local function findResonanceGui()
	local roots = {}
	local function addRoot(root)
		if typeof(root) == "Instance" and not table.find(roots, root) then
			table.insert(roots, root)
		end
	end

	pcall(function() addRoot(game:GetService("CoreGui")) end)
	pcall(function()
		local player = game:GetService("Players").LocalPlayer
		if player then addRoot(player:FindFirstChildOfClass("PlayerGui")) end
	end)
	if type(gethui) == "function" then
		pcall(function() addRoot(gethui()) end)
	end

	local names = {
		resonance = true,
		reso = true,
		resonancegui = true,
		resogui = true,
		resonanceui = true,
		resoui = true,
	}
	for _, root in ipairs(roots) do
		local objects = {root}
		for _, child in ipairs(root:GetDescendants()) do
			table.insert(objects, child)
		end
		for _, object in ipairs(objects) do
			if isScreenGui(object) then
				local name = string.lower(object.Name):gsub("[%s_%-]", "")
				local hasMain = getMainFrame(object, nil) ~= nil
				if not string.find(name, "packet", 1, true)
					and (names[name] or (name == "obsidian" and hasMain)) then
					return object
				end
			end
		end
	end
	return nil
end

local hostLibrary = env.ResonancePacketsHostLibrary
if not isResonanceLibrary(hostLibrary) then
	hostLibrary = nil
	-- On a first launch env.Library still belongs to the already-running host.
	-- On re-execute, do not mistake the previous add-on's library for Resonance.
	if not wasPacketsRunning and isResonanceLibrary(env.Library) then
		hostLibrary = env.Library
	end
end

local hostGui = hostLibrary and hostLibrary.ScreenGui or env.ResonancePacketsHostGui
if not isScreenGui(hostGui) then
	hostGui = findResonanceGui()
end

-- Stop only the previous Resonance Packets instance. Never call or reset
-- Resonance's own unload/running flags.
local previousUnload = env.ResonancePacketsUnload
if previousUnload then
	pcall(previousUnload)
end
env.ResonancePacketsUnload = nil
env.ResonancePacketsRunning = false
env.ResonancePacketsStarting = false
task.wait(0.15)

-- Allow auto-executors to start this add-on just before Resonance finishes loading.
for _ = 1, 40 do
	if isScreenGui(hostGui) or isResonanceLibrary(hostLibrary) then
		break
	end
	if not hostLibrary and not wasPacketsRunning and isResonanceLibrary(env.Library) then
		hostLibrary = env.Library
		hostGui = hostLibrary.ScreenGui
	else
		hostGui = findResonanceGui()
	end
	task.wait(0.25)
end

if not isScreenGui(hostGui) then
	warn("[Resonance Packets] Resonance not loaded")
	return
end

if hostLibrary and not isResonanceLibrary(hostLibrary) then
	hostLibrary = nil
end
env.ResonancePacketsHostLibrary = hostLibrary
env.ResonancePacketsHostGui = hostGui
print("[Resonance Packets] Resonance loaded")

env.ResonancePacketsRunning = true
env.ResonancePacketsStarting = true

local repo = "https://raw.githubusercontent.com/Tweety0ff/obsd-hst/main/"

local function loadFromRepo(path)
	local source = game:HttpGet(repo .. path)
	local chunk, err = loadstring(source)
	assert(chunk, err or ("failed to load " .. path))
	return chunk()
end

local lib = loadFromRepo("Library.lua")
env.ResonancePacketsLibrary = lib
env.ResonancePacketsScreenGui = lib.ScreenGui

-- Edit these values to customize the panel and its resize hitbox.
local UI_CONFIG = {
	ResizeHandleWidth = 22,
	ResizeHandleHeight = 22,
	ResizeHandleScale = 1,
	Scalable = false, -- set true to enable resizing from the bottom-right corner
	PanelScale = 1, -- 1 = normal size; 0.9 = 10% smaller; 1.1 = 10% larger
	DefaultPanelWidth = 335,
	DefaultPanelHeight = 208, -- original 340 px reduced by one eighth
	MinimumPanelWidth = 320,
	MinimumPanelHeight = 193,
}

lib.ResizeHandleSize = Vector2.new(UI_CONFIG.ResizeHandleWidth, UI_CONFIG.ResizeHandleHeight)
lib.ResizeHandleScale = UI_CONFIG.ResizeHandleScale
lib.Scalable = UI_CONFIG.Scalable
lib.PanelScale = UI_CONFIG.PanelScale

-- Resizing is implemented in the extracted panel inside Library.lua.
local lib2 = loadFromRepo("addons/ThemeManager.lua") or env.ObsidianThemeManager

-- polyfill if repo Library is not updated yet
if type(lib.CreatePanel) ~= "function" then
	function lib:CreatePanel(PanelInfo)
		PanelInfo = PanelInfo or {}
		local Title = PanelInfo.Title or "Panel"
		local Size = PanelInfo.Size or UDim2.fromOffset(460, 298)
		local MinSize = PanelInfo.MinSize or Vector2.new(320, 193)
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

				-- Fixed-size popout with invisible resize zones on the actual right/bottom edges.
				local w = math.max(Panel.MinSize.X, (Size and Size.X.Offset) or 460)
				local h = math.max(Panel.MinSize.Y, (Size and Size.Y.Offset) or 340)
				Float.AutomaticSize = Enum.AutomaticSize.None
				Float.Size = UDim2.fromOffset(w, h)
				Float.Active = true
				Float.ClipsDescendants = false

				if Box.Holder then
					pcall(function() Box.Holder.Size = UDim2.new(1, 0, 1, 0) end)
				end
				if Box.BoxHolder then
					pcall(function() Box.BoxHolder.Size = UDim2.new(1, 0, 1, 0) end)
				end

				local UIS = game:GetService("UserInputService")
				local resizing = false
				local resizeMode, startMouse, startSize
				local function makeEdge(name, position, edgeSize, mode, cursor)
					local edge = Instance.new("TextButton")
					edge.Name = name
					edge.Position = position
					edge.Size = edgeSize
					edge.BackgroundTransparency = 1
					edge.BorderSizePixel = 0
					edge.Text = ""
					edge.AutoButtonColor = false
					edge.Active = true
					edge.ZIndex = 200
					edge.Parent = Float
					edge.InputBegan:Connect(function(input)
						if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
						resizing = true
						resizeMode = mode
						startMouse = input.Position
						startSize = Float.AbsoluteSize
					end)
					return edge
				end
				-- Grab the window border itself; no detached resize dot/icon.
				makeEdge("ResizeRightEdge", UDim2.new(1, -7, 0, 8), UDim2.new(0, 7, 1, -16), "X")
				makeEdge("ResizeBottomEdge", UDim2.new(0, 8, 1, -7), UDim2.new(1, -16, 0, 7), "Y")
				makeEdge("ResizeCorner", UDim2.new(1, -14, 1, -14), UDim2.fromOffset(14, 14), "Both")

				lib:GiveSignal(UIS.InputEnded:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
						resizing = false
						resizeMode = nil
					end
				end))
				lib:GiveSignal(UIS.InputChanged:Connect(function(input)
					if not resizing or not Float.Visible then return end
					if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then return end
					local delta = input.Position - startMouse
					local width, height = startSize.X, startSize.Y
					if resizeMode == "X" or resizeMode == "Both" then width = math.max(Panel.MinSize.X, startSize.X + delta.X) end
					if resizeMode == "Y" or resizeMode == "Both" then height = math.max(Panel.MinSize.Y, startSize.Y + delta.Y) end
					Float.Size = UDim2.fromOffset(width, height)
					if Box.Holder then pcall(function() Box.Holder.Size = UDim2.new(1, 0, 1, 0) end) end
					if Box.BoxHolder then pcall(function() Box.BoxHolder.Size = UDim2.new(1, 0, 1, 0) end) end
					if Box.Resize then pcall(function() Box:Resize(true) end) end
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

if game.PlaceId ~= 6961824067 then
	env.ResonancePacketsRunning = false
	env.ResonancePacketsStarting = false
	return
end

local isUnloading = false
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
	return #tostring(str) / 1000000
end

local function Notify(text, duration)
	if lib and lib.Notify then
		lib:Notify({
			Title = "Resonance Packets",
			Description = tostring(text),
			Time = duration or 5,
			SoundId = 97643101798871,
			Volume = 1,
		})
	end
end

local function PacketHandler(player, data, method)
	if isUnloading or player ~= localPlayer then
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
		if isUnloading or not PacketData[player] then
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

local function loadWindowState()
	-- Load persisted position and dimensions. If the configured defaults changed,
	-- apply only those changed dimensions and keep the user's other dimension.
	local loadedPos = typeof(env.ResonancePacketsWindowPos) == "UDim2" and env.ResonancePacketsWindowPos
		or (typeof(env[LegacyPrefix .. "WindowPos"]) == "UDim2" and env[LegacyPrefix .. "WindowPos"] or nil)
	local loadedSize = typeof(env.ResonancePacketsWindowSize) == "Vector2" and env.ResonancePacketsWindowSize
		or (typeof(env[LegacyPrefix .. "WindowSize"]) == "Vector2" and env[LegacyPrefix .. "WindowSize"] or nil)
	local stateData = nil

	if readfile and isfile and isfile(POS_FILE) then
		local ok, data = pcall(function()
			return HttpService:JSONDecode(readfile(POS_FILE))
		end)
		if ok and typeof(data) == "table" then
			stateData = data
			if not loadedPos and typeof(data.X) == "number" and typeof(data.Y) == "number" then
				loadedPos = UDim2.new(data.XS or 0, data.X, data.YS or 0, data.Y)
			end
			if not loadedSize and typeof(data.W) == "number" and typeof(data.H) == "number" then
				loadedSize = Vector2.new(data.W, data.H)
			end
		end
	end

	local previousDefaultWidth = tonumber(env.ResonancePacketsWindowDefaultWidth)
		or tonumber(env[LegacyPrefix .. "WindowDefaultWidth"])
		or (stateData and tonumber(stateData.DefaultPanelWidth))
	local previousDefaultHeight = tonumber(env.ResonancePacketsWindowDefaultHeight)
		or tonumber(env[LegacyPrefix .. "WindowDefaultHeight"])
		or (stateData and tonumber(stateData.DefaultPanelHeight))
	local widthChanged = previousDefaultWidth == nil or previousDefaultWidth ~= UI_CONFIG.DefaultPanelWidth
	local heightChanged = previousDefaultHeight == nil or previousDefaultHeight ~= UI_CONFIG.DefaultPanelHeight

	if widthChanged or heightChanged then
		local currentSize = loadedSize or Vector2.new(UI_CONFIG.DefaultPanelWidth, UI_CONFIG.DefaultPanelHeight)
		loadedSize = Vector2.new(
			widthChanged and UI_CONFIG.DefaultPanelWidth or currentSize.X,
			heightChanged and UI_CONFIG.DefaultPanelHeight or currentSize.Y
		)
		env.ResonancePacketsWindowSize = loadedSize
	end

	env.ResonancePacketsWindowDefaultWidth = UI_CONFIG.DefaultPanelWidth
	env.ResonancePacketsWindowDefaultHeight = UI_CONFIG.DefaultPanelHeight

	if stateData and (widthChanged or heightChanged) then
		stateData.W = loadedSize and loadedSize.X or UI_CONFIG.DefaultPanelWidth
		stateData.H = loadedSize and loadedSize.Y or UI_CONFIG.DefaultPanelHeight
		stateData.DefaultPanelWidth = UI_CONFIG.DefaultPanelWidth
		stateData.DefaultPanelHeight = UI_CONFIG.DefaultPanelHeight
		if writefile then
			pcall(function()
				ensurePosFolder()
				writefile(POS_FILE, HttpService:JSONEncode(stateData))
			end)
		end
	end

	return loadedPos, loadedSize
end

local function saveWindowState(pos, size)
	if typeof(pos) == "UDim2" then env.ResonancePacketsWindowPos = pos end
	if typeof(size) == "Vector2" then env.ResonancePacketsWindowSize = size end
	if not writefile then return end
	ensurePosFolder()
	pcall(function()
		local old = {}
		if readfile and isfile and isfile(POS_FILE) then
			local ok, decoded = pcall(function() return HttpService:JSONDecode(readfile(POS_FILE)) end)
			if ok and typeof(decoded) == "table" then old = decoded end
		end
		if typeof(pos) == "UDim2" then
			old.X, old.Y, old.XS, old.YS = pos.X.Offset, pos.Y.Offset, pos.X.Scale, pos.Y.Scale
		end
		if typeof(size) == "Vector2" then old.W, old.H = size.X, size.Y end
		old.DefaultPanelWidth = UI_CONFIG.DefaultPanelWidth
		old.DefaultPanelHeight = UI_CONFIG.DefaultPanelHeight
		env.ResonancePacketsWindowDefaultWidth = UI_CONFIG.DefaultPanelWidth
		env.ResonancePacketsWindowDefaultHeight = UI_CONFIG.DefaultPanelHeight
		writefile(POS_FILE, HttpService:JSONEncode(old))
	end)
end
local savedPos, savedSize = loadWindowState()
local cam = workspace.CurrentCamera
local defaultPos = UDim2.fromOffset(
	math.floor(cam.ViewportSize.X * 0.5 - 180),
	math.floor(cam.ViewportSize.Y * 0.5 - 149)
)

if type(lib2) == "table" then
	local themeOk, themeErr = pcall(function()
		lib2:SetLibrary(lib)
		lib2:SetFolder("ResonancePackets")
		lib2:SetDefaultTheme({
			FontColor = Color3.fromRGB(217, 224, 238),
			MainColor = Color3.fromRGB(48, 45, 65),
			AccentColor = Color3.fromRGB(245, 194, 231),
			BackgroundColor = Color3.fromRGB(30, 30, 46),
			OutlineColor = Color3.fromRGB(87, 82, 104),
			FontFace = "Code",
		})
		lib2:ApplyTheme("Catppuccin")
	end)
	if not themeOk then
		warn("[Resonance Packets] ThemeManager setup skipped: " .. tostring(themeErr))
	end
else
	warn("[Resonance Packets] ThemeManager did not return a module; continuing with library defaults.")
end

local Panel = lib:CreatePanel({
	Title = "Packets",
	ToggleKeybind = Enum.KeyCode.N,
	CornerRadius = 15,
	Size = UDim2.fromOffset(savedSize and savedSize.X or UI_CONFIG.DefaultPanelWidth, savedSize and savedSize.Y or UI_CONFIG.DefaultPanelHeight),
	MinSize = Vector2.new(UI_CONFIG.MinimumPanelWidth, UI_CONFIG.MinimumPanelHeight),
	Position = savedPos or defaultPos,
	UnlockMouseWhileOpen = true,
	ShowCustomCursor = false,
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

		-- Immediate local feedback; server-side lag detection still depends on
		-- replicated events and cannot be treated as an instant confirmation.
		if enabled then
			Notify(
				PacketRemote and "Packet-Lag toggle enabled. Local sender is active." or "Packet-Lag toggle enabled, but the remote was not found.",
				4
			)
		else
			Notify("Packet-Lag toggle disabled. Local sender stopped.", 4)
		end

		if not enabled or not PacketRemote then
			return
		end
		task.spawn(function()
			while Config.PacketLagServer and not isUnloading and env.ResonancePacketsRunning do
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
	Icon = "send",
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
	Min = 0.01,
	Max = 19.9,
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

local activeFloat = nil

task.defer(function()
	task.wait(0.05)
	Panel:Commit(PacketsBox, savedPos or defaultPos)
	-- The add-on panel mirrors the host Resonance window from its first frame.
	Panel:SetOpen(false)

	local float = Panel.Float
	if float then
		activeFloat = float
		local saveToken = 0
		local function queueWindowSave()
			if isUnloading then return end
			saveToken += 1
			local token = saveToken
			task.delay(0.3, function()
				if isUnloading or token ~= saveToken or not float.Parent then return end
				saveWindowState(float.Position, Vector2.new(float.Size.X.Offset, float.Size.Y.Offset))
			end)
		end
		track(float:GetPropertyChangedSignal("Position"):Connect(queueWindowSave))
		track(float:GetPropertyChangedSignal("Size"):Connect(queueWindowSave))
		queueWindowSave()
	end
end)

local function fullUnload()
	if isUnloading then
		return
	end

	-- Flush the final position and size synchronously so an unload immediately
	-- after resizing cannot cancel the pending debounce save.
	if activeFloat and activeFloat.Parent then
		pcall(function()
			saveWindowState(
				activeFloat.Position,
				Vector2.new(activeFloat.Size.X.Offset, activeFloat.Size.Y.Offset)
			)
		end)
	end

	isUnloading = true
	Config.PacketLagServer = false
	env.ResonancePacketsRunning = false

	for _, conn in ipairs(connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(connections)
	table.clear(PacketData)

	pcall(function()
		if lib and lib.Unload then
			lib:Unload()
		end
	end)

	env.ResonancePacketsUnload = nil
end

env.ResonancePacketsUnload = fullUnload

-- Keep this add-on visible exactly while the host Resonance window is visible.
local function getResonanceVisible()
	if not isScreenGui(hostGui) then
		return false
	end
	if not hostGui.Enabled then
		return false
	end

	local mainFrame = getMainFrame(hostGui, hostLibrary)
	if mainFrame then
		return mainFrame.Visible
	end
	if hostLibrary and type(hostLibrary.Toggled) == "boolean" then
		return hostLibrary.Toggled
	end
	return true
end

task.spawn(function()
	local lastVisible = nil
	while not isUnloading and env.ResonancePacketsRunning do
		local hostExists = isScreenGui(hostGui)
		if not hostExists then
			if lastVisible ~= false then
				warn("[Resonance Packets] Resonance not loaded")
				Panel:SetOpen(false)
				lastVisible = false
			end
		else
			local visible = getResonanceVisible()
			if visible ~= lastVisible then
				Panel:SetOpen(visible)
				print("[Resonance Packets] Resonance " .. (visible and "visible" or "hidden") .. " - panel synchronized")
				lastVisible = visible
			end
		end
		task.wait(0.1)
	end
end)

lib:OnUnload(function()
	fullUnload()
end)

env.ResonancePacketsStarting = false
