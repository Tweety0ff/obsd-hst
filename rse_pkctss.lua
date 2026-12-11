local env = getgenv and getgenv() or _G
if env.ResonancePacketsModule then
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {
			Title = "Resonance Packets",
			Text = "You can't execute the script two times! Unload if you want to restart the script.",
			Duration = 3,
			Icon = "rbxassetid://79685990879972",
		})
	end)
	return
end
env.ResonancePacketsModule = true

local ConsoleTheme = {
	Background = Color3.fromRGB(13, 15, 21),
	Header = Color3.fromRGB(19, 21, 29),
	Surface = Color3.fromRGB(17, 19, 27),
	Border = Color3.fromRGB(43, 47, 61),
	Text = Color3.fromRGB(231, 234, 243),
	Muted = Color3.fromRGB(124, 132, 150),
	Accent = Color3.fromRGB(157, 139, 255),
	Info = Color3.fromRGB(205, 213, 230),
	Warning = Color3.fromRGB(244, 194, 109),
	Error = Color3.fromRGB(255, 116, 128),
	Success = Color3.fromRGB(132, 218, 174),
}

local function getConsoleParent()
	local player = game:GetService("Players").LocalPlayer
	if typeof(gethui) == "function" then
		local ok, result = pcall(gethui)
		if ok and result then
			return result
		end
	end
	local ok, coreGui = pcall(function()
		return game:GetService("CoreGui")
	end)
	if ok and coreGui then
		return coreGui
	end
	return player:WaitForChild("PlayerGui")
end

local function createConsoleObject(className, properties, parent)
	local object = Instance.new(className)
	for property, value in pairs(properties or {}) do
		object[property] = value
	end
	object.Parent = parent
	return object
end

local function consoleCorner(object, radius)
	createConsoleObject("UICorner", {CornerRadius = UDim.new(0, radius)}, object)
end

local function consoleStroke(object, color, transparency)
	createConsoleObject("UIStroke", {
		Color = color,
		Thickness = 1,
		Transparency = transparency or 0,
	}, object)
end

local ConsoleGui
local ConsoleLogConnection
local ConsoleLogs = {}
local ConsoleFollowTail = true
local ConsoleLogList
local ConsoleLayout
local ConsoleClosed = false
local MaxConsoleLogs = 120
local ConsolePrintHook
local ConsoleWarnHook
local PreviousEnvironmentPrint
local PreviousEnvironmentWarn
local RoutedOutputMessages = {}

local function closeConsole()
	if ConsoleClosed then
		return
	end
	ConsoleClosed = true
	if ConsoleLogConnection then
		pcall(function()
			ConsoleLogConnection:Disconnect()
		end)
		ConsoleLogConnection = nil
	end
	if ConsolePrintHook and rawget(env, "print") == ConsolePrintHook then
		rawset(env, "print", PreviousEnvironmentPrint)
	end
	if ConsoleWarnHook and rawget(env, "warn") == ConsoleWarnHook then
		rawset(env, "warn", PreviousEnvironmentWarn)
	end
	ConsolePrintHook = nil
	ConsoleWarnHook = nil
	table.clear(RoutedOutputMessages)
	if ConsoleGui then
		pcall(function()
			ConsoleGui:Destroy()
		end)
		ConsoleGui = nil
	end
end

local function closeConsoleAfter(seconds)
	task.delay(seconds, closeConsole)
end

local function escapeConsoleText(value)
	return tostring(value or "")
		:gsub("&", "&amp;")
		:gsub("<", "&lt;")
		:gsub(">", "&gt;")
end

local function getConsoleColor(kind)
	if kind == "warning" then
		return ConsoleTheme.Warning
	elseif kind == "error" then
		return ConsoleTheme.Error
	elseif kind == "success" then
		return ConsoleTheme.Success
	elseif kind == "system" then
		return ConsoleTheme.Accent
	end
	return ConsoleTheme.Info
end

local function colorHex(color)
	return string.format("#%02X%02X%02X",
		math.floor(color.R * 255),
		math.floor(color.G * 255),
		math.floor(color.B * 255)
	)
end

local function getConsoleMessageKind(messageType)
	if messageType == Enum.MessageType.MessageWarning then
		return "warning"
	elseif messageType == Enum.MessageType.MessageError then
		return "error"
	end
	return "info"
end

local function styleConsoleMessage(message, kind)
	local baseColor = getConsoleColor(kind)
	local tokens = {
		{"Injection success", ConsoleTheme.Success},
		{"Injection failed", ConsoleTheme.Error},
		{"Injecting...", ConsoleTheme.Accent},
		{"Injecting in ", ConsoleTheme.Accent},
		{"Console closing in ", ConsoleTheme.Muted},
		{"Resonance detected", ConsoleTheme.Success},
		{"Native Packets tab found", ConsoleTheme.Success},
		{"Overlay active", ConsoleTheme.Accent},
		{"Building injected controls", ConsoleTheme.Accent},
		{"Packet Lag Detected", ConsoleTheme.Warning},
		{"Packet Size Changed", ConsoleTheme.Warning},
		{"Packet Lag Ended", ConsoleTheme.Muted},
		{"Unloaded", ConsoleTheme.Muted},
	}
	for _, token in ipairs(tokens) do
		local first, last = string.find(message, token[1], 1, true)
		if first then
			return escapeConsoleText(message:sub(1, first - 1))
				.. '<font color="' .. colorHex(token[2]) .. '">'
				.. escapeConsoleText(message:sub(first, last))
				.. "</font>"
				.. escapeConsoleText(message:sub(last + 1))
		end
	end
	return '<font color="' .. colorHex(baseColor) .. '">'
		.. escapeConsoleText(message)
		.. "</font>"
end

local function addConsoleLog(message, kind)
	if ConsoleClosed or not ConsoleLogList or not ConsoleLogList.Parent then
		return
	end
	message = tostring(message or "")
	kind = kind or "info"
	local label = kind == "warning" and "WARN"
		or kind == "error" and "ERROR"
		or kind == "success" and "INFO"
		or "INFO"
	local color = getConsoleColor(kind)
	local row = createConsoleObject("TextLabel", {
		Name = "LogLine",
		Size = UDim2.new(1, -2, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		RichText = true,
		Text = '<font color="' .. colorHex(ConsoleTheme.Muted) .. '">' .. os.date("%H:%M:%S") .. '</font> '
			.. '<font color="' .. colorHex(color) .. '">[' .. label .. ']</font> '
			.. styleConsoleMessage(message, kind),
		TextColor3 = color,
		TextSize = 10,
		Font = Enum.Font.Code,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		LayoutOrder = #ConsoleLogs + 1,
	}, ConsoleLogList)
	table.insert(ConsoleLogs, row)
	while #ConsoleLogs > MaxConsoleLogs do
		local oldest = table.remove(ConsoleLogs, 1)
		if oldest and oldest.Parent then
			oldest:Destroy()
		end
	end
	if ConsoleFollowTail then
		task.defer(function()
			if ConsoleLogList and ConsoleLogList.Parent then
				ConsoleLogList.CanvasPosition = Vector2.new(0,
					math.max(0, ConsoleLogList.AbsoluteCanvasSize.Y - ConsoleLogList.AbsoluteWindowSize.Y))
			end
		end)
	end
end

local function createInjectorConsole()
	local gui = createConsoleObject("ScreenGui", {
		Name = "ResonancePacketsInjectorConsole",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 10000,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, getConsoleParent())
	ConsoleGui = gui

	local main = createConsoleObject("Frame", {
		Name = "Window",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 16, 0.5, 0),
		Size = UDim2.fromOffset(356, 284),
		BackgroundColor3 = ConsoleTheme.Background,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, gui)
	consoleCorner(main, 15)
	consoleStroke(main, ConsoleTheme.Border, 0.12)

	local header = createConsoleObject("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundColor3 = ConsoleTheme.Header,
		BorderSizePixel = 0,
	}, main)
	consoleCorner(header, 15)
	createConsoleObject("Frame", {
		Position = UDim2.fromOffset(0, 15),
		Size = UDim2.new(1, 0, 1, -15),
		BackgroundColor3 = ConsoleTheme.Header,
		BorderSizePixel = 0,
	}, header)
	createConsoleObject("Frame", {
		Position = UDim2.new(0, 0, 1, -1),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = ConsoleTheme.Border,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
	}, header)

	local dot = createConsoleObject("Frame", {
		Position = UDim2.fromOffset(13, 15),
		Size = UDim2.fromOffset(9, 9),
		BackgroundColor3 = ConsoleTheme.Success,
		BorderSizePixel = 0,
	}, header)
	consoleCorner(dot, 99)
	createConsoleObject("TextLabel", {
		Position = UDim2.fromOffset(29, 0),
		Size = UDim2.fromOffset(260, 40),
		BackgroundTransparency = 1,
		Text = "Resonance Packets  /  Injector",
		TextColor3 = ConsoleTheme.Text,
		TextSize = 12,
		Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, header)

	local body = createConsoleObject("Frame", {
		Position = UDim2.fromOffset(0, 40),
		Size = UDim2.new(1, 0, 1, -40),
		BackgroundTransparency = 1,
	}, main)

	local logList = createConsoleObject("ScrollingFrame", {
		Name = "LogList",
		Position = UDim2.fromOffset(11, 8),
		Size = UDim2.new(1, -22, 1, -16),
		BackgroundColor3 = ConsoleTheme.Surface,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = ConsoleTheme.Accent,
		ScrollBarImageTransparency = 0.15,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollingEnabled = true,
		ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
		Active = true,
	}, body)
	ConsoleLogList = logList
	consoleCorner(logList, 9)
	consoleStroke(logList, ConsoleTheme.Border, 0.6)
	createConsoleObject("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 6),
	}, logList)
	ConsoleLayout = createConsoleObject("UIListLayout", {
		Padding = UDim.new(0, 5),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, logList)

	logList:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		local maximum = math.max(0, logList.AbsoluteCanvasSize.Y - logList.AbsoluteWindowSize.Y)
		ConsoleFollowTail = maximum - logList.CanvasPosition.Y <= 18
	end)
	ConsoleLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		if ConsoleFollowTail then
			task.defer(function()
				if logList.Parent then
					logList.CanvasPosition = Vector2.new(0,
						math.max(0, logList.AbsoluteCanvasSize.Y - logList.AbsoluteWindowSize.Y))
				end
			end)
		end
	end)

	local ok, connection = pcall(function()
		return game:GetService("LogService").MessageOut:Connect(function(message, messageType)
			local text = tostring(message or "")
			if string.find(string.lower(text), "orbit ui loaded successfully", 1, true) then
				return
			end
			local routedAt = RoutedOutputMessages[text]
			if routedAt and os.clock() - routedAt < 1 then
				RoutedOutputMessages[text] = nil
				return
			end
			addConsoleLog(text, getConsoleMessageKind(messageType))
		end)
	end)
	if ok then
		ConsoleLogConnection = connection
	else
		addConsoleLog("Could not connect to client LogService.MessageOut.", "warning")
	end
end

local consoleOk, consoleError = pcall(createInjectorConsole)
if not consoleOk then
	warn("[Resonance Packets] Console failed: " .. tostring(consoleError))
end

local OriginalConsolePrint = print
local OriginalConsoleWarn = warn
local function stringifyConsoleArguments(...)
	local parts = {}
	for index = 1, select("#", ...) do
		parts[index] = tostring(select(index, ...))
	end
	return table.concat(parts, "\t")
end

local function isFilteredConsoleMessage(message)
	return string.find(string.lower(tostring(message or "")), "orbit ui loaded successfully", 1, true) ~= nil
end

local function forwardConsoleMessage(message, kind)
	if isFilteredConsoleMessage(message) then
		return false
	end
	RoutedOutputMessages[message] = os.clock()
	addConsoleLog(message, kind)
	return true
end

if consoleOk then
	PreviousEnvironmentPrint = rawget(env, "print")
	PreviousEnvironmentWarn = rawget(env, "warn")
	ConsolePrintHook = function(...)
		local message = stringifyConsoleArguments(...)
		if not forwardConsoleMessage(message, "info") then
			return
		end
		return OriginalConsolePrint(...)
	end
	ConsoleWarnHook = function(...)
		local message = stringifyConsoleArguments(...)
		if not forwardConsoleMessage(message, "warning") then
			return
		end
		return OriginalConsoleWarn(...)
	end
	rawset(env, "print", ConsolePrintHook)
	rawset(env, "warn", ConsoleWarnHook)
end

local function runConsoleCountdown(label, duration)
	local remaining = duration
	while remaining >= 0 do
		local value = remaining == math.floor(remaining)
			and tostring(math.floor(remaining))
			or string.format("%.1f", remaining)
		print("[Resonance Packets] " .. label .. value)
		if remaining <= 0 then
			break
		end
		task.wait(0.5)
		remaining = math.max(0, remaining - 0.5)
	end
end

runConsoleCountdown("Injecting in ", 1.5)

local function isGuiObject(value)
	return typeof(value) == "Instance" and value:IsA("GuiObject") and value.Parent ~= nil
end

local function isScreenGui(value)
	return typeof(value) == "Instance" and value:IsA("ScreenGui") and value.Parent ~= nil
end

local function getResonanceMain(library)
	if type(library) ~= "table" then
		return nil
	end

	local window = library.Window
	local main = window and window.MainFrame
	if isGuiObject(main) then
		return main
	end

	main = library.MainFrame
	if isGuiObject(main) then
		return main
	end

	local gui = library.ScreenGui
	if isScreenGui(gui) then
		main = gui:FindFirstChild("Main", true) or gui:FindFirstChild("MainFrame", true)
		if isGuiObject(main) then
			return main
		end
	end

	return nil
end

local function isResonanceLibrary(library)
	return type(library) == "table"
		and isScreenGui(library.ScreenGui)
		and getResonanceMain(library) ~= nil
end

local hostLibrary = env.ResonancePacketsHostLibrary
if not isResonanceLibrary(hostLibrary) then
	hostLibrary = nil
	if isResonanceLibrary(env.Library) then
		hostLibrary = env.Library
	end
end

env.ResonancePacketsAddonRunning = false

local detectionDeadline = os.clock() + 1.5
while not isResonanceLibrary(hostLibrary) and os.clock() < detectionDeadline do
	if not isResonanceLibrary(hostLibrary) and isResonanceLibrary(env.Library) then
		hostLibrary = env.Library
	end
	task.wait(0.05)
end

if not isResonanceLibrary(hostLibrary) then
	env.ResonancePacketsAddonRunning = false
	env.ResonancePacketsModule = nil
	warn("[Resonance Packets] Injection failed: Resonance not loaded")
	closeConsoleAfter(5)
	return
end

local hostGui = hostLibrary.ScreenGui
local hostMainFrame = getResonanceMain(hostLibrary)
env.ResonancePacketsHostLibrary = hostLibrary
env.ResonancePacketsHostGui = hostGui
print("[Resonance Packets] Resonance detected")

env.ResonancePacketsAddonRunning = true

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local localPlayer = Players.LocalPlayer

if game.PlaceId ~= 6961824067 then
	env.ResonancePacketsAddonRunning = false
	env.ResonancePacketsModule = nil
	warn("[Resonance Packets] Injection failed: unsupported place")
	closeConsoleAfter(5)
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

local function Notify(text, duration, title)
	if hostLibrary and hostLibrary.Notify then
		hostLibrary:Notify({
			Title = title or "Resonance Packets",
			Description = tostring(text),
			Time = duration or 5,
			SoundId = 97643101798871,
			BigIcon = "rbxassetid://79685990879972",
			IconColor = Color3.new(1, 1, 1),
			Volume = 1,
		})
	end
end

local function PacketHandler(player, data, method)
	if isUnloading or player ~= localPlayer or not Config.PacketLagServer then
		return
	end
	if typeof(data) ~= "string" and typeof(data) ~= "number" then
		return
	end
	local str = tostring(data)
	if #str < 400 then
		return
	end

	local methodName = (method == "CGL") and "Silent" or "Normal"
	local state = PacketData[player]
	if not state then
		state = {
			IsLagging = false,
			SizeChanged = false,
			LastTime = 0,
			LastSize = nil,
			LagCheck = nil,
		}
		PacketData[player] = state
	end

	local lastSize = #str
	local preview = string.sub(str, 1, 15)
	local packetSize = string.format("%.2f", SizeInMB(str))
	local playerName = FormatPlayer(player)

	if not state.IsLagging then
		state.IsLagging = true
		state.SizeChanged = false
		Notify(
			"Player: " .. playerName
				.. "\nStatus: Started packet lagging"
				.. "\nMethod: " .. methodName
				.. "\nPacket Size: " .. packetSize .. " MB"
				.. "\nPreview: " .. preview,
			7,
			"Packet Lag Detected"
		)
	end

	if state.LastSize then
		local sizeDifference = math.abs(lastSize - state.LastSize)
		if sizeDifference >= 25000 and not state.SizeChanged then
			state.SizeChanged = true
			Notify(
				"Player: " .. playerName
					.. "\nStatus: Packet size changed"
					.. "\nMethod: " .. methodName
					.. "\nNew Packet Size: " .. packetSize .. " MB"
					.. "\nDifference: " .. math.floor(sizeDifference / 1024) .. " KB"
					.. "\nPreview: " .. preview,
				6,
				"Packet Size Changed"
			)
		end
	end

	state.LastTime = os.clock()
	state.LastSize = lastSize
	if state.LagCheck then
		pcall(task.cancel, state.LagCheck)
	end
	state.LagCheck = task.delay(8, function()
		if isUnloading or PacketData[player] ~= state then
			return
		end
		if os.clock() - state.LastTime >= 8 then
			state.IsLagging = false
			state.SizeChanged = false
			state.LagCheck = nil
			state.LastSize = nil
			Notify(
				"Player: " .. playerName
					.. "\nStatus: Stopped packet lagging"
					.. "\nMethod: " .. methodName,
				7,
				"Packet Lag Ended"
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

local function normalizeUiText(value)
	return string.lower((tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", "")))
end

local function findNativePacketsTab()
	local tabs = hostLibrary.Tabs
	if type(tabs) ~= "table" then
		return nil
	end

	for _, mainTab in pairs(tabs) do
		if type(mainTab) == "table" and type(mainTab.Tabboxes) == "table" then
			for _, tabbox in pairs(mainTab.Tabboxes) do
				if type(tabbox) == "table" and type(tabbox.Tabs) == "table" then
					for _, subTab in pairs(tabbox.Tabs) do
						if type(subTab) == "table" and type(subTab.Elements) == "table" then
							local name = normalizeUiText(subTab.Name)
							local labels = {}
							for _, element in ipairs(subTab.Elements) do
								local label = normalizeUiText(element and element.Text)
								if label ~= "" then
									labels[label] = true
								end
							end

							local hasPacketControls = labels["packet-lag server"] and labels["send one packet"]
							local isPacketCategory = name == "packets" or name == "packet lag" or name == "packetlag"
							if hasPacketControls and isPacketCategory then
								local target = tabbox.Holder or tabbox.TabboxHolder or tabbox.BoxHolder
								if isGuiObject(target) and isGuiObject(subTab.Container) then
									return subTab, tabbox, mainTab, target
								end
							end
						end
					end
				end
			end
		end
	end

	return nil
end

local nativePacketsTab
local nativePacketsTabbox
local nativeMainTab
local nativePacketsTarget
local originalPacketElements
local originalPacketSnapshots
local parkingFrame
local injectionOverlay
local overlayRenderConnection
local previousActiveMainTab
local previousMainActiveSubTab
local previousPacketsSubTab
local tabSelectionCaptured = false

local function restoreTabSelection()
	if not tabSelectionCaptured then
		return
	end
	if previousActiveMainTab and hostLibrary.ActiveTab ~= previousActiveMainTab
		and type(previousActiveMainTab.Show) == "function" then
		pcall(function()
			previousActiveMainTab:Show()
		end)
	end
	if previousMainActiveSubTab and nativeMainTab
		and nativeMainTab.ActiveSubTab ~= previousMainActiveSubTab
		and type(previousMainActiveSubTab.Show) == "function" then
		pcall(function()
			previousMainActiveSubTab:Show(true)
		end)
	end
	if previousPacketsSubTab and nativePacketsTabbox
		and nativePacketsTabbox.ActiveTab ~= previousPacketsSubTab
		and type(previousPacketsSubTab.Show) == "function" then
		pcall(function()
			previousPacketsSubTab:Show()
		end)
	end
	tabSelectionCaptured = false
end

local function removeInjectionOverlay()
	if overlayRenderConnection then
		pcall(function()
			overlayRenderConnection:Disconnect()
		end)
		overlayRenderConnection = nil
	end
	if injectionOverlay then
		pcall(function()
			injectionOverlay:Destroy()
		end)
		injectionOverlay = nil
	end
end

local function restoreNativePacketsTab()
	removeInjectionOverlay()

	if nativePacketsTab and originalPacketElements then
		local currentElements = nativePacketsTab.Elements
		if type(currentElements) == "table" and currentElements ~= originalPacketElements then
			for index = #currentElements, 1, -1 do
				local element = currentElements[index]
				if element and type(element.Destroy) == "function" then
					pcall(function()
						element:Destroy()
					end)
				end
			end
		end

		nativePacketsTab.Elements = originalPacketElements
		for _, snapshot in ipairs(originalPacketSnapshots or {}) do
			local element = snapshot.Element
			local holder = snapshot.Holder
			if holder and holder.Parent then
				pcall(function()
					holder.Parent = snapshot.Parent or nativePacketsTab.Container
					holder.LayoutOrder = snapshot.LayoutOrder
				end)
			end
			if element and type(element.SetDisabled) == "function" then
				pcall(function()
					element:SetDisabled(snapshot.Disabled == true)
				end)
			end
			if element and element.Type == "Toggle" and type(element.SetValue) == "function" then
				pcall(function()
					element:SetValue(snapshot.Value == true)
				end)
			end
		end

		if type(nativePacketsTab.Resize) == "function" then
			pcall(function()
				nativePacketsTab:Resize()
			end)
		end
	end

	if parkingFrame then
		pcall(function()
			parkingFrame:Destroy()
		end)
		parkingFrame = nil
	end

	originalPacketElements = nil
	originalPacketSnapshots = nil
end

local function createInjectionOverlay(target)
	local deadline = os.clock() + 1.5
	repeat
		task.wait()
	until (target.AbsoluteSize.X > 0 and target.AbsoluteSize.Y > 0) or os.clock() >= deadline

	assert(target.AbsoluteSize.X > 0 and target.AbsoluteSize.Y > 0, "Packets category has no visible size")
	assert(isGuiObject(hostMainFrame), "Resonance main frame is unavailable")

	local scheme = hostLibrary.Scheme or {}
	local backgroundColor = typeof(scheme.BackgroundColor) == "Color3" and scheme.BackgroundColor or Color3.fromRGB(42, 39, 58)
	local fontColor = typeof(scheme.FontColor) == "Color3" and scheme.FontColor or Color3.fromRGB(217, 224, 238)
	local outlineColor = typeof(scheme.OutlineColor) == "Color3" and scheme.OutlineColor or Color3.fromRGB(87, 82, 104)
	local maxZIndex = 100
	for _, descendant in ipairs(target:GetDescendants()) do
		if descendant:IsA("GuiObject") then
			maxZIndex = math.max(maxZIndex, descendant.ZIndex)
		end
	end

	local overlay = Instance.new("TextButton")
	overlay.Name = "ResonancePacketsInjectionOverlay"
	overlay.AnchorPoint = Vector2.zero
	overlay.BackgroundColor3 = backgroundColor
	overlay.BackgroundTransparency = 0.34
	overlay.BorderSizePixel = 0
	overlay.AutoButtonColor = false
	overlay.Active = true
	overlay.Modal = true
	overlay.Font = Enum.Font.Code
	overlay.Text = "Injecting, please wait..."
	overlay.TextColor3 = fontColor
	overlay.TextSize = 14
	overlay.TextTransparency = 0
	overlay.TextWrapped = true
	overlay.TextXAlignment = Enum.TextXAlignment.Center
	overlay.TextYAlignment = Enum.TextYAlignment.Center
	overlay.ZIndex = maxZIndex + 25
	overlay.Parent = hostMainFrame

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 9)
	corner.Parent = overlay

	local stroke = Instance.new("UIStroke")
	stroke.Color = outlineColor
	stroke.Transparency = 0.12
	stroke.Parent = overlay

	local minimumHeight = target.AbsoluteSize.Y
	local function updateOverlay()
		if not overlay.Parent or not target.Parent or not hostMainFrame.Parent then
			return
		end
		local relativePosition = target.AbsolutePosition - hostMainFrame.AbsolutePosition
		local mainScale = hostMainFrame:FindFirstChildOfClass("UIScale")
		local scale = math.max((mainScale and mainScale.Scale) or 1, 0.01)
		overlay.Position = UDim2.fromOffset(relativePosition.X / scale, relativePosition.Y / scale)
		overlay.Size = UDim2.fromOffset(
			target.AbsoluteSize.X / scale,
			math.max(minimumHeight, target.AbsoluteSize.Y) / scale
		)
	end

	updateOverlay()
	overlayRenderConnection = RunService.RenderStepped:Connect(updateOverlay)
	injectionOverlay = overlay
end

local function injectIntoNativePacketsTab()
	local deadline = os.clock() + 4
	repeat
		nativePacketsTab, nativePacketsTabbox, nativeMainTab, nativePacketsTarget = findNativePacketsTab()
		if nativePacketsTab then
			break
		end
		task.wait(0.1)
	until os.clock() >= deadline

	assert(nativePacketsTab, "Could not find Resonance's native Packets category")
	assert(type(nativePacketsTab.AddToggle) == "function", "Native Packets tab does not expose AddToggle")
	assert(type(nativePacketsTab.AddButton) == "function", "Native Packets tab does not expose AddButton")
	assert(type(nativePacketsTab.AddSlider) == "function", "Native Packets tab does not expose AddSlider")
	assert(type(nativePacketsTab.AddInput) == "function", "Native Packets tab does not expose AddInput")
	assert(type(nativePacketsTab.Elements) == "table" and #nativePacketsTab.Elements > 0, "Native Packets tab is empty")
	print("[Resonance Packets] Native Packets tab found")

	previousActiveMainTab = hostLibrary.ActiveTab
	previousMainActiveSubTab = nativeMainTab and nativeMainTab.ActiveSubTab
	previousPacketsSubTab = nativePacketsTabbox and nativePacketsTabbox.ActiveTab
	tabSelectionCaptured = true

	local snapshots = {}
	for index, element in ipairs(nativePacketsTab.Elements) do
		assert(type(element) == "table" and isGuiObject(element.Holder), "A native Packets control cannot be safely moved")
		snapshots[index] = {
			Element = element,
			Holder = element.Holder,
			Parent = element.Holder.Parent,
			LayoutOrder = element.Holder.LayoutOrder,
			Disabled = element.Disabled,
			Value = element.Value,
		}
	end

	originalPacketElements = nativePacketsTab.Elements
	originalPacketSnapshots = snapshots

	parkingFrame = Instance.new("Frame")
	parkingFrame.Name = "ResonancePacketsOriginalControls"
	parkingFrame.BackgroundTransparency = 1
	parkingFrame.Size = UDim2.fromOffset(0, 0)
	parkingFrame.Visible = false
	parkingFrame.Parent = hostMainFrame

	nativePacketsTab.Elements = {}
	for _, snapshot in ipairs(snapshots) do
		local element = snapshot.Element
		if element.Type == "Toggle" and element.Value == true and type(element.SetValue) == "function" then
			pcall(function()
				element:SetValue(false)
			end)
		end
		if type(element.SetDisabled) == "function" then
			pcall(function()
				element:SetDisabled(true)
			end)
		end
		snapshot.Holder.Parent = parkingFrame
		task.wait(0.045)
	end

	if type(nativePacketsTab.Resize) == "function" then
		pcall(function()
			nativePacketsTab:Resize()
		end)
	end
end

local injectionOk, injectionError = pcall(injectIntoNativePacketsTab)
if not injectionOk then
	pcall(restoreNativePacketsTab)
	pcall(restoreTabSelection)
	env.ResonancePacketsAddonRunning = false
	env.ResonancePacketsModule = nil
	for _, conn in ipairs(connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(connections)
	warn("[Resonance Packets] Injection failed: " .. tostring(injectionError))
	closeConsoleAfter(5)
	return
end

print("[Resonance Packets] Building injected controls")

local PacketsTab = nativePacketsTab
local PacketsBox = PacketsTab

local buildOk, buildError = pcall(function()
PacketsBox:AddToggle("RP_PacketLagToggle", {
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
			while Config.PacketLagServer and not isUnloading and env.ResonancePacketsAddonRunning do
				local n = #Config.PacketPrefix
				PacketRemote:FireServer(Config.PacketPrefix .. string.rep("0", math.floor(Config.Packets * 1000000) - n))
				task.wait(Config.PacketDelay)
			end
		end)
	end,
}):AddKeyPicker("RP_PacketLagKey", {
	Text = "Packet-Lag Server",
	Default = nil,
	Mode = "Toggle",
	NoUI = false,
	Risky = true,
	SyncToggleState = true,
})
	task.wait(0.06)

PacketsBox:AddButton({
	Text = "Send One Packet",
	Icon = "send",
	Risky = true,
	Tooltip = "Only use if you know what you're doing!",
	Func = function()
		SendOnePacket()
	end,
}):AddKeyPicker("RP_OnePacketKey", {
	Text = "Packet Once",
	Default = nil,
	Mode = "Press",
	NoUI = true,
})
	task.wait(0.06)

PacketsBox:AddDivider()
	task.wait(0.06)

PacketsBox:AddSlider("RP_PacketLagSlider", {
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
	task.wait(0.06)

PacketsBox:AddSlider("RP_PacketLagSlider2", {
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
	task.wait(0.06)

PacketsBox:AddInput("RP_CustomPacketPrefix", {
	Text = "Custom Prefix",
	Default = "RSC | ",
	Tooltip = "If exploiters have a packet detector, this prefix will show up for them if the detector shows the text",
	ClearTextOnFocus = false,
	Callback = function(arg)
		Config.PacketPrefix = tostring(arg)
	end,
})
	task.wait(0.1)

end)

removeInjectionOverlay()
if not buildOk then
	isUnloading = true
	Config.PacketLagServer = false
	env.ResonancePacketsAddonRunning = false
	for _, conn in ipairs(connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(connections)
	table.clear(PacketData)
	pcall(restoreNativePacketsTab)
	pcall(restoreTabSelection)
	env.ResonancePacketsModule = nil
	warn("[Resonance Packets] Injection failed: " .. tostring(buildError))
	closeConsoleAfter(5)
	return
end

restoreTabSelection()
print("[Resonance Packets] Injection success")

local function fullUnload()
	if isUnloading then
		return
	end

	isUnloading = true
	Config.PacketLagServer = false
	env.ResonancePacketsAddonRunning = false

	for _, conn in ipairs(connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(connections)
	table.clear(PacketData)

	pcall(restoreNativePacketsTab)
	print("[Resonance Packets] Unloaded")

	env.ResonancePacketsUnload = nil
	env.ResonancePacketsModule = nil
end

env.ResonancePacketsUnload = fullUnload

track(hostGui.AncestryChanged:Connect(function(_, parent)
	if parent == nil then
		fullUnload()
	end
end))

if type(hostLibrary.OnUnload) == "function" then
	pcall(function()
		hostLibrary:OnUnload(fullUnload)
	end)
end

runConsoleCountdown("Console closing in ", 2)
closeConsole()
