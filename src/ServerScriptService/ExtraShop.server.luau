-- ExtraShop: a follower Pet that shoots, and three special turret types (Frost, Flame, Heal).
-- Special turrets live in Workspace.Turrets next to the normal ones (same 8 slots) but have no "Head"/"Barrel",
-- so ShopManager's turret loop ignores them; they are driven from here.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local shop = ReplicatedStorage:WaitForChild("ShopEvent")
local core = Workspace:WaitForChild("Core")
local enemies = Workspace:WaitForChild("Enemies")
local turretFolder = Workspace:WaitForChild("Turrets")

local event = Instance.new("RemoteEvent")
event.Name = "ExtraEvent"
event.Parent = ReplicatedStorage

local FLOOR_TOP = 1
local MAX_TURRETS = 8
local PET_COST = 150
local PET_RANGE = 32
local PET_DAMAGE = 8
local PET_INTERVAL = 1.2

local ORDER = { "Frost", "Flame", "Heal" }
local TYPES = {
	Frost = { label = "Frost Turret", desc = "Slows every enemy near it", cost = 90, color = Color3.fromRGB(120, 200, 255), range = 40, interval = 1 },
	Flame = { label = "Flame Turret", desc = "Burns all enemies close to it", cost = 130, color = Color3.fromRGB(255, 120, 40), range = 26, interval = 0.5 },
	Heal = { label = "Heal Turret", desc = "Heals the Core and nearby players", cost = 110, color = Color3.fromRGB(90, 230, 120), range = 26, interval = 3 },
}

local function inRound() return (core:GetAttribute("Health") or 0) > 0 end
local function toast(pl, text) shop:FireClient(pl, "Toast", text) end
local function coinsOf(pl)
	local st = pl:FindFirstChild("PlayerData")
	return st and st:FindFirstChild("Coins")
end
local function powerOf(pl) return 1 + 0.25 * ((pl and pl:GetAttribute("DmgLevel")) or 0) end

local function pulse(pos, radius, color)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(2, 2, 2)
	p.Position = pos
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.55
	p.Parent = Workspace
	TweenService:Create(p, TweenInfo.new(0.3), { Size = Vector3.new(radius * 2, radius * 2, radius * 2), Transparency = 1 }):Play()
	Debris:AddItem(p, 0.35)
end

local function beam(origin, target, color)
	local dist = (target - origin).Magnitude
	local b = Instance.new("Part")
	b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch = true, false, false, false
	b.Material = Enum.Material.Neon
	b.Color = color
	b.Size = Vector3.new(0.2, 0.2, dist)
	b.CFrame = CFrame.lookAt(origin, target) * CFrame.new(0, 0, -dist / 2)
	b.Parent = Workspace
	Debris:AddItem(b, 0.07)
end

local function liveEnemiesNear(pos, range)
	local list = {}
	for _, e in ipairs(enemies:GetChildren()) do
		local r = e:FindFirstChild("HumanoidRootPart")
		local h = e:FindFirstChildOfClass("Humanoid")
		if r and h and h.Health > 0 and (r.Position - pos).Magnitude <= range then
			table.insert(list, h)
		end
	end
	return list
end

------------------------------------------------------------
-- Special turrets
------------------------------------------------------------
local function freeSlot()
	local used = {}
	for _, t in ipairs(turretFolder:GetChildren()) do used[t:GetAttribute("Slot")] = true end
	for i = 1, MAX_TURRETS do
		if not used[i] then return i end
	end
end

local function buildTurret(kind, slot, ownerId)
	local def = TYPES[kind]
	local angle = math.rad((slot - 1) * 45)
	local center = core.Position + Vector3.new(math.cos(angle) * 18, 0, math.sin(angle) * 18)
	local model = Instance.new("Model")
	model.Name = "Turret"
	model:SetAttribute("Slot", slot)
	model:SetAttribute("OwnerId", ownerId)
	model:SetAttribute("Type", kind)

	local base = Instance.new("Part")
	base.Name = "Base"
	base.Anchored = true
	base.Size = Vector3.new(3.5, 2, 3.5)
	base.Position = Vector3.new(center.X, FLOOR_TOP + 1, center.Z)
	base.Color = Color3.fromRGB(60, 60, 70)
	base.Material = Enum.Material.Metal
	base.Parent = model

	local top = Instance.new("Part")
	top.Name = "Top"
	top.Shape = Enum.PartType.Ball
	top.Anchored, top.CanCollide = true, false
	top.Size = Vector3.new(2.6, 2.6, 2.6)
	top.Position = Vector3.new(center.X, FLOOR_TOP + 3.2, center.Z)
	top.Color = def.color
	top.Material = Enum.Material.Neon
	top.Parent = model
	local light = Instance.new("PointLight")
	light.Color = def.color
	light.Range = 14
	light.Parent = top

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(120, 24)
	bb.StudsOffset = Vector3.new(0, 3, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 90
	bb.Parent = top
	local lab = Instance.new("TextLabel")
	lab.Size = UDim2.fromScale(1, 1)
	lab.BackgroundTransparency = 1
	lab.Font = Enum.Font.GothamBold
	lab.TextScaled = true
	lab.TextColor3 = def.color
	lab.TextStrokeTransparency = 0.3
	lab.Text = kind:upper()
	lab.Parent = bb

	model.PrimaryPart = base
	model.Parent = turretFolder
end

local function tick(dt)
	local now = os.clock()
	-- slow wears off
	for _, e in ipairs(enemies:GetChildren()) do
		local h = e:FindFirstChildOfClass("Humanoid")
		local until_ = h and h:GetAttribute("SlowUntil")
		if until_ and now > until_ then
			h.WalkSpeed = h:GetAttribute("BaseSpeed") or h.WalkSpeed
			h:SetAttribute("SlowUntil", nil)
		end
	end
	for _, t in ipairs(turretFolder:GetChildren()) do
		local kind = t:GetAttribute("Type")
		local top = kind and t:FindFirstChild("Top")
		local def = kind and TYPES[kind]
		if top and def and (t:GetAttribute("Next") or 0) <= now then
			t:SetAttribute("Next", now + def.interval)
			local owner = Players:GetPlayerByUserId(t:GetAttribute("OwnerId") or 0)
			local near = liveEnemiesNear(top.Position, def.range)
			if kind == "Frost" then
				if #near > 0 then
					pulse(top.Position, def.range, def.color)
					for _, h in ipairs(near) do
						if not h:GetAttribute("BaseSpeed") then h:SetAttribute("BaseSpeed", h.WalkSpeed) end
						h.WalkSpeed = h:GetAttribute("BaseSpeed") * 0.5
						h:SetAttribute("SlowUntil", now + 2)
						h:SetAttribute("LastAttacker", t:GetAttribute("OwnerId"))
						h:TakeDamage(3 * powerOf(owner))
					end
				end
			elseif kind == "Flame" then
				if #near > 0 then
					pulse(top.Position, def.range, def.color)
					for _, h in ipairs(near) do
						h:SetAttribute("LastAttacker", t:GetAttribute("OwnerId"))
						h:TakeDamage(6 * powerOf(owner))
					end
				end
			elseif kind == "Heal" then
				local hp, maxHp = core:GetAttribute("Health") or 0, core:GetAttribute("MaxHealth") or 0
				local did = false
				if hp > 0 and hp < maxHp then
					core:SetAttribute("Health", math.min(maxHp, hp + 4))
					did = true
				end
				for _, pl in ipairs(Players:GetPlayers()) do
					local hum = pl.Character and pl.Character:FindFirstChildOfClass("Humanoid")
					local hrp = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
					if hum and hrp and hum.Health > 0 and hum.Health < hum.MaxHealth and (hrp.Position - top.Position).Magnitude <= def.range then
						hum.Health = math.min(hum.MaxHealth, hum.Health + 10)
						did = true
					end
				end
				if did then pulse(top.Position, def.range, def.color) end
			end
		end
	end
end

------------------------------------------------------------
-- Pets
------------------------------------------------------------
local petFolder = Instance.new("Folder")
petFolder.Name = "Pets"
petFolder.Parent = Workspace
local pets = {} -- [player] = { part, nextShot }

local function clearPets()
	for pl, p in pairs(pets) do
		p.part:Destroy()
		if pl.Parent then pl:SetAttribute("HasPet", nil) end
	end
	table.clear(pets)
end

local function givePet(pl)
	local part = Instance.new("Part")
	part.Name = "Pet"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(1.7, 1.7, 1.7)
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(255, 220, 90)
	local light = Instance.new("PointLight")
	light.Color = part.Color
	light.Range = 10
	light.Parent = part
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(110, 20)
	bb.StudsOffset = Vector3.new(0, 1.8, 0)
	bb.MaxDistance = 70
	bb.Parent = part
	local lab = Instance.new("TextLabel")
	lab.Size = UDim2.fromScale(1, 1)
	lab.BackgroundTransparency = 1
	lab.Font = Enum.Font.GothamBold
	lab.TextScaled = true
	lab.TextColor3 = Color3.fromRGB(255, 235, 140)
	lab.TextStrokeTransparency = 0.3
	lab.Text = pl.DisplayName .. "'s Pet"
	lab.Parent = bb
	local hrp = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
	part.Position = hrp and hrp.Position + Vector3.new(0, 4, 0) or core.Position + Vector3.new(0, 6, 0)
	part.Parent = petFolder
	pets[pl] = { part = part, nextShot = 0 }
	pl:SetAttribute("HasPet", true)
end

RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	for pl, p in pairs(pets) do
		local hrp = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			local target = (hrp.CFrame * CFrame.new(3, 3.2 + math.sin(now * 3) * 0.4, 2)).Position
			if (p.part.Position - target).Magnitude > 60 then
				p.part.Position = target
			else
				p.part.Position = p.part.Position:Lerp(target, math.min(1, dt * 8))
			end
			if now >= p.nextShot then
				local best, bestDist = nil, PET_RANGE
				for _, h in ipairs(liveEnemiesNear(p.part.Position, PET_RANGE)) do
					local d = (h.Parent.HumanoidRootPart.Position - p.part.Position).Magnitude
					if d < bestDist then best, bestDist = h, d end
				end
				if best then
					p.nextShot = now + PET_INTERVAL
					best:SetAttribute("LastAttacker", pl.UserId)
					best:TakeDamage(PET_DAMAGE * powerOf(pl))
					beam(p.part.Position, best.Parent.HumanoidRootPart.Position, Color3.fromRGB(255, 220, 90))
				end
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(pl)
	local p = pets[pl]
	if p then p.part:Destroy(); pets[pl] = nil end
end)

task.spawn(function()
	while true do
		task.wait(0.25)
		tick()
	end
end)

core:GetAttributeChangedSignal("Health"):Connect(function()
	if (core:GetAttribute("Health") or 0) <= 0 then clearPets() end
end)

------------------------------------------------------------
-- Buying
------------------------------------------------------------
event.OnServerEvent:Connect(function(player, action, arg)
	if action == "Sync" then
		local list = {}
		for _, id in ipairs(ORDER) do
			local d = TYPES[id]
			table.insert(list, { id = id, label = d.label, desc = d.desc, cost = d.cost })
		end
		event:FireClient(player, "Info", list, PET_COST)
		return
	end
	if not inRound() then toast(player, "No round is running right now") return end
	local coins = coinsOf(player)
	if not coins then return end
	if action == "Pet" then
		if pets[player] then toast(player, "You already have a pet this round") return end
		if coins.Value < PET_COST then toast(player, "Need " .. PET_COST .. " coins for a pet") return end
		coins.Value -= PET_COST
		givePet(player)
		toast(player, "Pet bought! It follows you and shoots enemies")
	elseif action == "Turret" and type(arg) == "string" and TYPES[arg] then
		local def = TYPES[arg]
		local slot = freeSlot()
		if not slot then toast(player, "Max turrets built!") return end
		if coins.Value < def.cost then toast(player, "Need " .. def.cost .. " coins for a " .. def.label) return end
		coins.Value -= def.cost
		buildTurret(arg, slot, player.UserId)
		toast(player, def.label .. " built!")
	end
end)
