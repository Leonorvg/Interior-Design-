--[[
	The Bonk Bat: knocks players back and makes thieves drop what they're
	carrying (the item flies back to its owner's base).
]]

local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Plots = require(script.Parent.Plots)
local Data = require(script.Parent.Data)

local Combat = {}

local notify: (Player?, string, Color3?) -> () = function() end
local fx: (Player, string, any, any) -> () = function() end
local lastSwing: { [Player]: number } = {}

local BASE_GRIP = CFrame.new(0, -1.6, 0)
local SWING_GRIP = BASE_GRIP * CFrame.Angles(math.rad(-80), 0, 0)

local function knockback(root: BasePart, direction: Vector3)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, 1)
	end
	local bv = Instance.new("BodyVelocity")
	bv.MaxForce = Vector3.new(1e6, 1e6, 1e6)
	bv.Velocity = flat.Unit * 55 + Vector3.new(0, 28, 0)
	bv.Parent = root
	Debris:AddItem(bv, 0.2)
end

local function swing(tool: Tool)
	local char = tool.Parent
	local player = char and Players:GetPlayerFromCharacter(char)
	if not player then
		return
	end
	local t = os.clock()
	if t - (lastSwing[player] or 0) < Config.BONK_COOLDOWN then
		return
	end
	lastSwing[player] = t

	tool.Grip = SWING_GRIP
	task.delay(0.18, function()
		tool.Grip = BASE_GRIP
	end)

	local root = (char :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	for _, other in Players:GetPlayers() do
		if other ~= player and other.Character then
			local oroot = other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local ohum = other.Character:FindFirstChildOfClass("Humanoid")
			if oroot and ohum and ohum.Health > 0 then
				local offset = oroot.Position - root.Position
				if offset.Magnitude <= Data.bonkRange(player) and offset.Magnitude > 0
					and root.CFrame.LookVector:Dot(offset.Unit) > 0.2 then
					knockback(oroot, offset)
					fx(player, "bonk", oroot.Position, nil)
					fx(other, "bonk", oroot.Position, nil)
					if Plots.isCarrying(other) then
						Plots.dropCarry(other, "bonk")
						notify(player, "BONK! You stopped " .. other.DisplayName .. "'s heist!", Color3.fromRGB(110, 255, 130))
					end
				end
			end
		end
	end
end

local function makeBat(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "Bonk Bat"
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.Grip = BASE_GRIP

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.5, 4, 0.5)
	handle.Color = Color3.fromRGB(170, 120, 70)
	handle.Material = Enum.Material.Wood
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Shape = Enum.PartType.Ball
	head.Size = Vector3.new(1.6, 1.6, 1.6)
	head.Color = Color3.fromRGB(255, 90, 150)
	head.Material = Enum.Material.SmoothPlastic
	head.CanCollide = false
	head.Massless = true
	head.CFrame = handle.CFrame * CFrame.new(0, 2, 0)
	head.Parent = tool

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = head
	weld.Parent = head

	tool.Activated:Connect(function()
		swing(tool)
	end)
	return tool
end

function Combat.giveBat(player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack and not backpack:FindFirstChild("Bonk Bat") then
		makeBat().Parent = backpack
	end
end

function Combat.init(notifyFn, fxFn)
	notify = notifyFn
	fx = fxFn
	Players.PlayerRemoving:Connect(function(player)
		lastSwing[player] = nil
	end)
end

return Combat
