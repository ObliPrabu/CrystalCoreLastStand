-- TeamPlay: revive downed teammates, kill streaks, and the per-player stats the TEAM panel shows.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shop = ReplicatedStorage:WaitForChild("ShopEvent")
local core = Workspace:WaitForChild("Core")

local REVIVE_WINDOW = 15   -- seconds a downed player waits for a teammate (2+ players, Co-op only)
local SOLO_RESPAWN = 5     -- normal respawn time otherwise
local STREAK_GAP = 6       -- seconds between kills to keep a streak alive
local STREAK_STEP = 5      -- a bonus every 5 kills in a row
local STREAK_COINS = 25    -- coins for the first bonus, then 50, 75... (max 200)

local function inRound() return (core:GetAttribute("Health") or 0) > 0 end
local function toast(pl, text) shop:FireClient(pl, "Toast", text) end
local function toastAll(text) shop:FireAllClients("Toast", text) end

------------------------------------------------------------
-- Revive
------------------------------------------------------------
local function teamMode()
	return #Players:GetPlayers() >= (Workspace:GetAttribute("DebugReviveMin") or 2) and Workspace:GetAttribute("Mode") ~= "Versus"
end

local function updateRespawn()
	Players.RespawnTime = teamMode() and REVIVE_WINDOW or SOLO_RESPAWN
end

local function spawnMarker(player, pos)
	local marker = Instance.new("Part")
	marker.Name = "DownedMarker"
	marker.Shape = Enum.PartType.Cylinder
	marker.Size = Vector3.new(0.4, 6, 6)
	marker.CFrame = CFrame.new(pos.X, 1.3, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	marker.Anchored, marker.CanCollide, marker.CanQuery, marker.CanTouch = true, false, false, false
	marker.Material = Enum.Material.Neon
	marker.Color = Color3.fromRGB(90, 230, 120)
	marker.Transparency = 0.35
	marker.Parent = Workspace

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(220, 40)
	bb.StudsOffset = Vector3.new(0, 4, 0)
	bb.AlwaysOnTop = true
	bb.Parent = marker
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBold
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(150, 255, 170)
	text.TextStrokeTransparency = 0.3
	text.Text = player.DisplayName .. " is down!"
	text.Parent = bb

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Revive " .. player.DisplayName
	prompt.ObjectText = "Downed teammate"
	prompt.HoldDuration = 2
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = marker

	local done = false
	local function cleanup()
		if done then return end
		done = true
		marker:Destroy()
	end
	prompt.Triggered:Connect(function(rescuer)
		if done or rescuer == player or not player.Parent then return end
		local rh = rescuer.Character and rescuer.Character:FindFirstChildOfClass("Humanoid")
		if not rh or rh.Health <= 0 then return end
		cleanup()
		rescuer:SetAttribute("Revives", (rescuer:GetAttribute("Revives") or 0) + 1)
		player.CharacterAdded:Once(function(c)
			c:PivotTo(CFrame.new(pos + Vector3.new(0, 3, 0)))
		end)
		player:LoadCharacter()
		toastAll(rescuer.DisplayName .. " revived " .. player.DisplayName .. "!")
	end)
	player.CharacterAdded:Once(cleanup) -- they respawned on their own
	task.delay(REVIVE_WINDOW + 1, cleanup)
end

local function watchCharacter(player, char)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum then return end
	hum.Died:Connect(function()
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if hrp and inRound() and teamMode() then spawnMarker(player, hrp.Position) end
	end)
end

------------------------------------------------------------
-- Kill streaks
------------------------------------------------------------
local streaks = {}

local function onKill(player)
	local s = streaks[player]
	if not s then s = { n = 0, last = 0 }; streaks[player] = s end
	local now = os.clock()
	s.n = (now - s.last <= STREAK_GAP) and (s.n + 1) or 1
	s.last = now
	player:SetAttribute("Streak", s.n)
	if s.n > (player:GetAttribute("BestStreak") or 0) then player:SetAttribute("BestStreak", s.n) end
	if s.n % STREAK_STEP == 0 then
		local bonus = math.min(STREAK_COINS * (s.n // STREAK_STEP), 200)
		local st = player:FindFirstChild("PlayerData")
		local coins = st and st:FindFirstChild("Coins")
		if coins then coins.Value += bonus end
		toast(player, ("%d KILL STREAK! +%d coins"):format(s.n, bonus))
		if s.n >= 10 then toastAll(player.DisplayName .. " is on a " .. s.n .. " kill streak!") end
	end
end

task.spawn(function()
	while true do
		task.wait(1)
		local now = os.clock()
		for pl, s in pairs(streaks) do
			if s.n > 0 and now - s.last > STREAK_GAP then
				s.n = 0
				if pl.Parent then pl:SetAttribute("Streak", 0) end
			end
		end
	end
end)

local function track(player)
	task.spawn(function()
		local board = player:WaitForChild("leaderstats", 30)
		local kills = board and board:WaitForChild("Kills", 30)
		if not kills then return end
		local last = kills.Value
		kills.Changed:Connect(function(v)
			if v > last and inRound() then onKill(player) end
			last = v
		end)
	end)
	if player.Character then task.spawn(watchCharacter, player, player.Character) end
	player.CharacterAdded:Connect(function(c) watchCharacter(player, c) end)
end

for _, pl in ipairs(Players:GetPlayers()) do track(pl) end
Players.PlayerAdded:Connect(function(pl) track(pl); updateRespawn() end)
Players.PlayerRemoving:Connect(function(pl)
	streaks[pl] = nil
	task.defer(updateRespawn)
end)
Workspace:GetAttributeChangedSignal("Mode"):Connect(updateRespawn)
updateRespawn()

------------------------------------------------------------
-- New round: clear the stats. Round end: announce the team's best.
------------------------------------------------------------
local lastHp = core:GetAttribute("Health") or 0
core:GetAttributeChangedSignal("Health"):Connect(function()
	local hp = core:GetAttribute("Health") or 0
	if lastHp <= 0 and hp > 0 then
		table.clear(streaks)
		for _, pl in ipairs(Players:GetPlayers()) do
			pl:SetAttribute("Revives", 0)
			pl:SetAttribute("Streak", 0)
			pl:SetAttribute("BestStreak", 0)
		end
	elseif lastHp > 0 and hp <= 0 and Workspace:GetAttribute("Mode") ~= "Versus" then
		task.delay(3, function()
			local topKill, topKillN, topRev, topRevN
			for _, pl in ipairs(Players:GetPlayers()) do
				local k = pl:FindFirstChild("leaderstats") and pl.leaderstats:FindFirstChild("Kills")
				local kv = k and k.Value or 0
				if kv > (topKillN or 0) then topKill, topKillN = pl, kv end
				local rv = pl:GetAttribute("Revives") or 0
				if rv > (topRevN or 0) then topRev, topRevN = pl, rv end
			end
			if topKill then
				local msg = ("Team stats - most kills: %s (%d)"):format(topKill.DisplayName, topKillN)
				if topRev then msg ..= (" | most revives: %s (%d)"):format(topRev.DisplayName, topRevN) end
				toastAll(msg)
			end
		end)
	end
	lastHp = hp
end)
