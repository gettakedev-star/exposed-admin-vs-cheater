-- Modern Roblox Audio API Helper (AudioPlayer + Wire + AudioDeviceOutput / AudioEmitter)
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local GameConfig = require(script.Parent:WaitForChild("GameConfig"))

local AudioHelper = {}
local deviceOutput2D: AudioDeviceOutput? = nil

local function getOutput2D(): AudioDeviceOutput
	if deviceOutput2D and deviceOutput2D.Parent then
		return deviceOutput2D
	end
	local existing = SoundService:FindFirstChild("GameAudioOutput2D")
	if existing and existing:IsA("AudioDeviceOutput") then
		deviceOutput2D = existing
		return existing
	end
	local out = Instance.new("AudioDeviceOutput")
	out.Name = "GameAudioOutput2D"
	out.Parent = SoundService
	deviceOutput2D = out
	return out
end

function AudioHelper.Play2D(sfxKey: string, volume: number?, playbackSpeed: number?)
	local asset = GameConfig.SFX[sfxKey]
	if not asset then return end

	local ok = pcall(function()
		local player = Instance.new("AudioPlayer")
		player.Asset = asset
		player.Volume = volume or 0.75
		player.PlaybackSpeed = playbackSpeed or 1.0
		player.AutoLoad = true
		player.Parent = SoundService

		local wire = Instance.new("Wire")
		wire.SourceInstance = player
		wire.TargetInstance = getOutput2D()
		wire.Parent = player

		player:Play()
		player.Ended:Connect(function()
			if player.Parent then player:Destroy() end
		end)
		Debris:AddItem(player, 6)
	end)
	return ok
end

function AudioHelper.Play3D(sfxKey: string, worldPos: Vector3, volume: number?, playbackSpeed: number?)
	local asset = GameConfig.SFX[sfxKey]
	if not asset then return end

	pcall(function()
		local anchor = Instance.new("Part")
		anchor.Name = "SFXAnchor"
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.CanTouch = false
		anchor.Transparency = 1
		anchor.Size = Vector3.new(0.5, 0.5, 0.5)
		anchor.Position = worldPos
		anchor.Parent = Workspace

		local player = Instance.new("AudioPlayer")
		player.Asset = asset
		player.Volume = volume or 0.8
		player.PlaybackSpeed = playbackSpeed or 1.0
		player.AutoLoad = true
		player.Parent = anchor

		local emitter = Instance.new("AudioEmitter")
		emitter.DistanceAttenuationMode = Enum.DistanceAttenuationMode.InverseTapered
		emitter.DistanceAttenuationBounds = NumberRange.new(10, 80)
		emitter.Parent = anchor

		local wire = Instance.new("Wire")
		wire.SourceInstance = player
		wire.TargetInstance = emitter
		wire.Parent = anchor

		player:Play()
		player.Ended:Connect(function()
			if anchor.Parent then anchor:Destroy() end
		end)
		Debris:AddItem(anchor, 5)
	end)
end

return AudioHelper
