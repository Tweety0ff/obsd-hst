--[[
	Trimmed ThemeManager — Catppuccin only, no UI editors
]]

local ThemeManager = {
	Library = nil,
	Folder = "ResonancePackets",
	BuiltInThemes = {
		["Catppuccin"] = {
			1,
			{
				FontColor = Color3.fromRGB(217, 224, 238),
				MainColor = Color3.fromRGB(48, 45, 65),
				AccentColor = Color3.fromRGB(245, 194, 231),
				BackgroundColor = Color3.fromRGB(30, 30, 46),
				OutlineColor = Color3.fromRGB(87, 82, 104),
			},
		},
	},
}

function ThemeManager:SetLibrary(lib)
	ThemeManager.Library = lib
end

function ThemeManager:SetFolder(folder)
	ThemeManager.Folder = folder
end

function ThemeManager:SetDefaultTheme(data)
	if not ThemeManager.Library or typeof(data) ~= "table" then return end
	for k, v in pairs(data) do
		if typeof(v) == "Color3" then
			ThemeManager.Library.Scheme[k] = v
		end
	end
	ThemeManager.Library:UpdateColorsUsingRegistry()
end

function ThemeManager:ApplyTheme(name)
	local pack = ThemeManager.BuiltInThemes[name]
	if not pack or not ThemeManager.Library then return false end
	local data = pack[2]
	for k, v in pairs(data) do
		ThemeManager.Library.Scheme[k] = v
	end
	ThemeManager.Library:UpdateColorsUsingRegistry()
	return true
end

function ThemeManager:ApplyToTab() end
function ThemeManager:ApplyToGroupbox() end

return ThemeManager
