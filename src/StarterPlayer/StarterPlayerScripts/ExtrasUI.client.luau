-- ExtrasUI: three buttons on the right edge: TEAM (live scoreboard), EXTRAS (pet + special turrets), SETTINGS.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local event = ReplicatedStorage:WaitForChild("ExtraEvent")
local camera = Workspace.CurrentCamera
local compact = UserInputService.TouchEnabled or (camera and camera.ViewportSize.X < 1000)

local old = playerGui:FindFirstChild("ExtrasUI")
if old then old:Destroy() end
local gui = Instance.new("ScreenGui")
gui.Name = "ExtrasUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 8
gui.Parent = playerGui

local BG = Color3.fromRGB(22, 22, 32)
local ROW = Color3.fromRGB(34, 34, 48)
local GOLD = Color3.fromRGB(255, 215, 80)

local function corner(o, r) Instance.new("UICorner", o).CornerRadius = UDim.new(0, r or 8) end

local function text(parent, str, size, color, font, xAlign)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = font or Enum.Font.Gotham
	l.TextSize = size
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextXAlignment = xAlign or Enum.TextXAlignment.Left
	l.Text = str
	l.Parent = parent
	return l
end

local function button(parent, str, color, size)
	local b = Instance.new("TextButton")
	b.Size = size
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	b.AutoButtonColor = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 15
	b.Text = str
	b.Parent = parent
	corner(b, 8)
	return b
end

------------------------------------------------------------
-- Panels
------------------------------------------------------------
local panels = {}
local function makePanel(name, w, h)
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = BG
	f.BorderSizePixel = 0
	f.Visible = false
	f.Parent = gui
	corner(f, 12)
	local t = text(f, name:upper(), 22, GOLD, Enum.Font.GothamBlack)
	t.Position = UDim2.fromOffset(16, 8)
	t.Size = UDim2.new(1, -70, 0, 30)
	local x = button(f, "X", Color3.fromRGB(190, 60, 60), UDim2.fromOffset(34, 30))
	x.Position = UDim2.new(1, -44, 0, 8)
	x.Activated:Connect(function() f.Visible = false end)
	panels[name] = f
	return f
end

local function toggle(name)
	for n, f in pairs(panels) do
		f.Visible = (n == name) and not f.Visible
	end
end

local menu = {
	{ "TEAM", Color3.fromRGB(40, 130, 200), "Team" },
	{ "EXTRAS", Color3.fromRGB(150, 70, 190), "Extras" },
	{ "SETTINGS", Color3.fromRGB(90, 90, 110), "Settings" },
}
for i, m in ipairs(menu) do
	local b = button(gui, m[1], m[2], UDim2.fromOffset(compact and 84 or 104, 34))
	b.AnchorPoint = Vector2.new(1, 0.5)
	b.Position = UDim2.new(1, -10, 0.5, (i - 2) * 40)
	b.Activated:Connect(function() toggle(m[3]) end)
end

------------------------------------------------------------
-- TEAM: live scoreboard
------------------------------------------------------------
local team = makePanel("Team", compact and 340 or 430, 300)
local list = Instance.new("Frame")
list.Position = UDim2.fromOffset(12, 48)
list.Size = UDim2.new(1, -24, 1, -60)
list.BackgroundTransparency = 1
list.Parent = team
Instance.new("UIListLayout", list).Padding = UDim.new(0, 4)

local COLS = { 0, 0.44, 0.60, 0.80 } -- name, kills, revives, best streak
local function teamRow(vals, color, bg)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 30)
	row.BackgroundColor3 = bg or ROW
	row.BackgroundTransparency = bg and 1 or 0
	row.BorderSizePixel = 0
	row.Parent = list
	corner(row, 6)
	for i, v in ipairs(vals) do
		local l = text(row, tostring(v), 14, color, i == 1 and Enum.Font.GothamBold or Enum.Font.Gotham)
		l.Position = UDim2.new(COLS[i], 8, 0, 0)
		l.Size = UDim2.new((COLS[i + 1] or 1) - COLS[i], -8, 1, 0)
		l.TextTruncate = Enum.TextTruncate.AtEnd
	end
end

local function refreshTeam()
	for _, c in ipairs(list:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end
	teamRow({ "Player", "Kills", "Revives", "Best streak" }, Color3.fromRGB(150, 150, 170), BG)
	local rows = {}
	for _, pl in ipairs(Players:GetPlayers()) do
		local k = pl:FindFirstChild("leaderstats") and pl.leaderstats:FindFirstChild("Kills")
		table.insert(rows, { pl = pl, kills = k and k.Value or 0 })
	end
	table.sort(rows, function(a, b) return a.kills > b.kills end)
	for i, r in ipairs(rows) do
		if i > 4 then break end
		teamRow({ r.pl.DisplayName, r.kills, r.pl:GetAttribute("Revives") or 0, r.pl:GetAttribute("BestStreak") or 0 },
			r.pl == player and GOLD or Color3.new(1, 1, 1))
	end
end
task.spawn(function()
	while true do
		if team.Visible then refreshTeam() end
		task.wait(0.5)
	end
end)

------------------------------------------------------------
-- EXTRAS: pet + special turrets
------------------------------------------------------------
local extras = makePanel("Extras", compact and 340 or 430, 300)
local exList = Instance.new("Frame")
exList.Position = UDim2.fromOffset(12, 48)
exList.Size = UDim2.new(1, -24, 1, -60)
exList.BackgroundTransparency = 1
exList.Parent = extras
Instance.new("UIListLayout", exList).Padding = UDim.new(0, 6)

local function extraRow(title, desc, btnText, onBuy)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 56)
	row.BackgroundColor3 = ROW
	row.BorderSizePixel = 0
	row.Parent = exList
	corner(row, 8)
	local t = text(row, title, 16, Color3.new(1, 1, 1), Enum.Font.GothamBold)
	t.Position = UDim2.fromOffset(10, 6)
	t.Size = UDim2.new(1, -110, 0, 20)
	local d = text(row, desc, 12, Color3.fromRGB(170, 170, 190))
	d.Position = UDim2.fromOffset(10, 28)
	d.Size = UDim2.new(1, -110, 0, 20)
	local b = button(row, btnText, Color3.fromRGB(60, 150, 90), UDim2.fromOffset(88, 34))
	b.Position = UDim2.new(1, -98, 0.5, -17)
	b.Activated:Connect(onBuy)
	return b
end

local petBtn
event.OnClientEvent:Connect(function(action, listData, petCost)
	if action ~= "Info" then return end
	for _, c in ipairs(exList:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end
	petBtn = extraRow("Pet", "Follows you and shoots enemies", "Buy " .. petCost, function() event:FireServer("Pet") end)
	for _, it in ipairs(listData) do
		extraRow(it.label, it.desc, "Buy " .. it.cost, function() event:FireServer("Turret", it.id) end)
	end
	local function showPet()
		if petBtn then
			local has = player:GetAttribute("HasPet") == true
			petBtn.Text = has and "Owned" or ("Buy " .. petCost)
			petBtn.BackgroundColor3 = has and Color3.fromRGB(70, 70, 85) or Color3.fromRGB(60, 150, 90)
		end
	end
	player:GetAttributeChangedSignal("HasPet"):Connect(showPet)
	showPet()
end)
event:FireServer("Sync")

------------------------------------------------------------
-- SETTINGS
------------------------------------------------------------
local settings = makePanel("Settings", compact and 340 or 430, 270)

local musicGroup = Instance.new("SoundGroup")
musicGroup.Name = "CCMusic"
musicGroup.Volume = 1
musicGroup.Parent = SoundService
local sfxGroup = Instance.new("SoundGroup")
sfxGroup.Name = "CCEffects"
sfxGroup.Volume = 1
sfxGroup.Parent = SoundService

local function assign(s)
	if not s:IsA("Sound") then return end
	if s.Parent == SoundService and s.Name:sub(1, 6) == "Music_" then
		s.SoundGroup = musicGroup
	elseif not s.SoundGroup then
		s.SoundGroup = sfxGroup
	end
end
for _, s in ipairs(SoundService:GetChildren()) do assign(s) end
for _, s in ipairs(Workspace:GetDescendants()) do assign(s) end
Workspace.DescendantAdded:Connect(assign)
SoundService.ChildAdded:Connect(assign)

local function settingRow(y, label)
	local row = Instance.new("Frame")
	row.Position = UDim2.fromOffset(12, y)
	row.Size = UDim2.new(1, -24, 0, 40)
	row.BackgroundColor3 = ROW
	row.BorderSizePixel = 0
	row.Parent = settings
	corner(row, 8)
	local t = text(row, label, 15, Color3.new(1, 1, 1), Enum.Font.GothamBold)
	t.Position = UDim2.fromOffset(10, 0)
	t.Size = UDim2.new(0.5, 0, 1, 0)
	return row
end

local function stepper(y, label, group)
	local row = settingRow(y, label)
	local level = 5 -- 0..5, each step is 20%
	local minus = button(row, "-", Color3.fromRGB(90, 90, 110), UDim2.fromOffset(34, 28))
	minus.Position = UDim2.new(1, -150, 0.5, -14)
	local val = text(row, "100%", 15, GOLD, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
	val.Position = UDim2.new(1, -112, 0, 0)
	val.Size = UDim2.fromOffset(60, 40)
	local plus = button(row, "+", Color3.fromRGB(90, 90, 110), UDim2.fromOffset(34, 28))
	plus.Position = UDim2.new(1, -44, 0.5, -14)
	local function set(n)
		level = math.clamp(n, 0, 5)
		group.Volume = level / 5
		val.Text = (level * 20) .. "%"
	end
	minus.Activated:Connect(function() set(level - 1) end)
	plus.Activated:Connect(function() set(level + 1) end)
end

local function switch(y, label, attr, onText, offText, invert)
	local row = settingRow(y, label)
	local b = button(row, "", Color3.fromRGB(90, 90, 110), UDim2.fromOffset(110, 28))
	b.Position = UDim2.new(1, -122, 0.5, -14)
	local function show()
		local on = (player:GetAttribute(attr) == true) ~= (invert == true)
		b.Text = on and onText or offText
		b.BackgroundColor3 = on and Color3.fromRGB(40, 140, 80) or Color3.fromRGB(90, 90, 110)
	end
	b.Activated:Connect(function() player:SetAttribute(attr, not (player:GetAttribute(attr) == true)) end)
	player:GetAttributeChangedSignal(attr):Connect(show)
	show()
end

stepper(52, "Music volume", musicGroup)
stepper(98, "Effects volume", sfxGroup)
switch(144, "Camera shake", "NoShake", "ON", "OFF", true)
switch(190, "Colorblind health bar", "Colorblind", "ON", "OFF")
local note = text(settings, "Settings reset when you rejoin.", 12, Color3.fromRGB(150, 150, 170))
note.Position = UDim2.fromOffset(16, 236)
note.Size = UDim2.new(1, -32, 0, 20)
