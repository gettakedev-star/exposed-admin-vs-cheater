-- Modern Roblox Audio API Helper (AudioPlayer + AudioFader + Wire + AudioDeviceOutput / AudioEmitter)
-- Includes Self-Ticking Dual-Deck Equal-Power Crossfading & Shuffle-Bag Randomized Music Engine!
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(script.Parent:WaitForChild("GameConfig"))

local AudioHelper = {}
local deviceOutput2D: AudioDeviceOutput? = nil
local sfxVolumeScale = 1.0
local musicVolumeScale = 1.0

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
	local finalVol = (volume or 0.75) * sfxVolumeScale
	if finalVol <= 0.001 then return true end

	local ok = pcall(function()
		local player = Instance.new("AudioPlayer")
		player.Asset = asset
		player.Volume = finalVol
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
	local finalVol = (volume or 0.8) * sfxVolumeScale
	if finalVol <= 0.001 then return end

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
		player.Volume = finalVol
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

-- ============================================================
-- DUAL-DECK RANDOMIZED CROSSFADING MUSIC ENGINE (Client-Only)
-- ============================================================
type MusicTrack = {
	Id: string,
	Name: string,
	Volume: number?,
}

type MusicDeck = {
	player: AudioPlayer,
	track: MusicTrack?,
	targetVol: number,
	startVol: number,
	curVol: number,
	startedAt: number,
	pendingPlay: boolean,
}

local musicInitialized = false
local musicFolder: Folder? = nil
local musicMasterFader: AudioFader? = nil
local musicStepConn: RBXScriptConnection? = nil
local decks: {MusicDeck} = {}
local activeDeckIdx = 0
local fadingOutDeckIdx = 0
local crossfadeElapsed = 0
local crossfadeDuration = 1.5
local isCrossfading = false
local currentPlaylistKey = ""
local musicMuted = false
local currentMasterGain = 1.0
local trackChangeCallbacks: {(string, string) -> ()} = {}

local shuffleRng = Random.new()
local shuffleBags: {[string]: {number}} = {}
local lastTrackIdByPlaylist: {[string]: string} = {}

local function mapGamePhaseToPlaylist(gamePhase: string?): string
	if gamePhase == "MINING" then
		return "MINING"
	elseif gamePhase == "TRIAL" then
		return "TRIAL"
	end
	return "LOBBY"
end

local function computeDesiredMasterGain(): number
	if musicMuted then return 0 end
	local base = (GameConfig.MUSIC and GameConfig.MUSIC.MASTER_VOLUME) or 1.0
	return math.clamp(musicVolumeScale, 0, 1) * base
end

local function syncMusicAttributes()
	if not musicFolder or not musicFolder.Parent then return end
	local deck = (activeDeckIdx > 0) and decks[activeDeckIdx] or nil
	local tr = deck and deck.track or nil
	musicFolder:SetAttribute("Playlist", currentPlaylistKey)
	musicFolder:SetAttribute("TrackName", tr and tr.Name or "")
	musicFolder:SetAttribute("TrackId", tr and tr.Id or "")
	musicFolder:SetAttribute("Muted", musicMuted)
	musicFolder:SetAttribute("MusicVolume", musicVolumeScale)
	musicFolder:SetAttribute("SfxVolume", sfxVolumeScale)
end

local function notifyTrackChanged(playlistKey: string, trackName: string)
	syncMusicAttributes()
	for _, cb in ipairs(trackChangeCallbacks) do
		task.spawn(cb, playlistKey, trackName)
	end
end

local function drawRandomTrack(playlistKey: string): MusicTrack?
	local musicCfg = GameConfig.MUSIC
	if not musicCfg then return nil end
	local list = musicCfg[playlistKey]
	if typeof(list) ~= "table" or #list == 0 then
		return nil
	end
	if #list == 1 then
		lastTrackIdByPlaylist[playlistKey] = list[1].Id
		return list[1]
	end

	local bag = shuffleBags[playlistKey]
	if not bag or #bag == 0 then
		bag = {}
		for i = 1, #list do
			table.insert(bag, i)
		end
		-- Fisher-Yates shuffle
		for i = #bag, 2, -1 do
			local j = shuffleRng:NextInteger(1, i)
			bag[i], bag[j] = bag[j], bag[i]
		end
		-- Prevent immediate repeat across shuffle-bag boundary
		local lastId = lastTrackIdByPlaylist[playlistKey]
		if lastId and list[bag[#bag]].Id == lastId then
			bag[#bag], bag[1] = bag[1], bag[#bag]
		end
		shuffleBags[playlistKey] = bag
	end

	local pickedIdx = table.remove(bag)
	local picked = list[pickedIdx :: number]
	if picked then
		lastTrackIdByPlaylist[playlistKey] = picked.Id
	end
	return picked
end

local startNextTrack: (playlistKey: string, fadeDuration: number?) -> ()
local stepMusic: (dt: number) -> ()

local function ensureMusicRig(): boolean
	if not RunService:IsClient() then return false end
	if musicInitialized and musicFolder and musicFolder.Parent and #decks == 2 then
		return true
	end

	if musicStepConn then
		musicStepConn:Disconnect()
		musicStepConn = nil
	end

	local old = SoundService:FindFirstChild("GameMusicSystem")
	if old then old:Destroy() end

	local folder = Instance.new("Folder")
	folder.Name = "GameMusicSystem"
	folder.Parent = SoundService
	musicFolder = folder

	local masterFader = Instance.new("AudioFader")
	masterFader.Name = "MusicMasterFader"
	local targetMaster = computeDesiredMasterGain()
	currentMasterGain = targetMaster
	masterFader.Volume = targetMaster
	masterFader.Parent = folder
	musicMasterFader = masterFader

	local masterWire = Instance.new("Wire")
	masterWire.Name = "MusicMasterOutWire"
	masterWire.SourceInstance = masterFader
	masterWire.TargetInstance = getOutput2D()
	masterWire.Parent = masterFader

	table.clear(decks)
	for i = 1, 2 do
		local p = Instance.new("AudioPlayer")
		p.Name = (i == 1) and "MusicDeckA" or "MusicDeckB"
		p.AutoLoad = true
		p.Looping = false
		p.Volume = 0
		p.Parent = folder

		local w = Instance.new("Wire")
		w.Name = "DeckWire_" .. tostring(i)
		w.SourceInstance = p
		w.TargetInstance = masterFader
		w.Parent = p

		local deckIndex = i
		p.Ended:Connect(function()
			-- Safety net: if the active deck ends naturally before our lead-time trigger, queue next random track!
			if activeDeckIdx == deckIndex and currentPlaylistKey ~= "" and not isCrossfading then
				startNextTrack(currentPlaylistKey, 0.8)
			end
		end)

		decks[i] = {
			player = p,
			track = nil,
			targetVol = 0,
			startVol = 0,
			curVol = 0,
			startedAt = 0,
			pendingPlay = false,
		}
	end

	musicInitialized = true
	syncMusicAttributes()
	musicStepConn = RunService.Heartbeat:Connect(stepMusic)

	return true
end

startNextTrack = function(playlistKey: string, fadeDuration: number?)
	if not ensureMusicRig() then return end

	local track = drawRandomTrack(playlistKey)
	if not track then return end

	local prevIdx = activeDeckIdx
	local nextIdx = (prevIdx == 1) and 2 or 1

	local nextDeck = decks[nextIdx]
	local prevDeck = (prevIdx > 0) and decks[prevIdx] or nil

	local nextPlayer = nextDeck.player
	pcall(function()
		nextPlayer:Stop()
		nextPlayer.TimePosition = 0
		nextPlayer.Asset = track.Id
		nextPlayer.Volume = 0
		nextPlayer:Play()
	end)

	nextDeck.track = track
	nextDeck.targetVol = track.Volume or 0.26
	nextDeck.startVol = 0
	nextDeck.curVol = 0
	nextDeck.startedAt = os.clock()
	nextDeck.pendingPlay = true

	if prevDeck then
		prevDeck.startVol = prevDeck.curVol
		prevDeck.targetVol = 0
		fadingOutDeckIdx = prevIdx
	else
		fadingOutDeckIdx = 0
	end

	activeDeckIdx = nextIdx
	crossfadeElapsed = 0
	crossfadeDuration = math.max(0.25, fadeDuration or ((GameConfig.MUSIC and GameConfig.MUSIC.CROSSFADE_TIME) or 1.5))
	isCrossfading = true

	notifyTrackChanged(playlistKey, track.Name)
end

stepMusic = function(dt: number)
	if not musicInitialized or activeDeckIdx == 0 then return end
	if not musicFolder or not musicFolder.Parent then return end
	local stepDt = math.clamp(dt, 0, 0.2)

	-- 1. Keep master gain synced cleanly with mute toggle & music volume slider
	if musicMasterFader and musicMasterFader.Parent then
		local desiredMaster = computeDesiredMasterGain()
		if math.abs(currentMasterGain - desiredMaster) > 0.002 then
			local alpha = math.clamp(stepDt * 10.0, 0, 1)
			currentMasterGain = currentMasterGain + (desiredMaster - currentMasterGain) * alpha
			musicMasterFader.Volume = currentMasterGain
		elseif currentMasterGain ~= desiredMaster then
			currentMasterGain = desiredMaster
			musicMasterFader.Volume = desiredMaster
		end
	end

	local inDeck = decks[activeDeckIdx]
	if not inDeck then return end

	-- Retry Play once Ready if the asset took a moment to buffer on first load
	if inDeck.pendingPlay and inDeck.player.IsReady then
		inDeck.pendingPlay = false
		if not inDeck.player.IsPlaying then
			pcall(function()
				inDeck.player:Play()
			end)
		end
	end

	-- 2. Equal-power crossfade between outgoing & incoming decks
	if isCrossfading then
		crossfadeElapsed += stepDt
		local u = math.clamp(crossfadeElapsed / crossfadeDuration, 0, 1)
		local inGain = math.sin(u * math.pi * 0.5)
		local outGain = math.cos(u * math.pi * 0.5)

		inDeck.curVol = inDeck.targetVol * inGain
		inDeck.player.Volume = inDeck.curVol

		if fadingOutDeckIdx > 0 and fadingOutDeckIdx ~= activeDeckIdx then
			local outDeck = decks[fadingOutDeckIdx]
			if outDeck then
				outDeck.curVol = outDeck.startVol * outGain
				outDeck.player.Volume = outDeck.curVol
				if u >= 1 then
					outDeck.curVol = 0
					outDeck.player.Volume = 0
					pcall(function()
						outDeck.player:Stop()
					end)
				end
			end
		end

		if u >= 1 then
			inDeck.curVol = inDeck.targetVol
			inDeck.player.Volume = inDeck.curVol
			isCrossfading = false
			fadingOutDeckIdx = 0
		end
	else
		-- 3. Seamlessly crossfade into the next random track shortly before the active track finishes!
		local p = inDeck.player
		local age = os.clock() - inDeck.startedAt
		if p.IsReady and age > 6 then
			local len = p.TimeLength
			local lead = (GameConfig.MUSIC and GameConfig.MUSIC.END_CROSSFADE_LEAD) or 2.6
			if len > 8 and p.TimePosition >= (len - lead) then
				startNextTrack(currentPlaylistKey, math.min(lead, 2.0))
			elseif not p.IsPlaying then
				startNextTrack(currentPlaylistKey, 1.0)
			end
		end
	end
end

function AudioHelper.SetMusicPhase(gamePhase: string?)
	if not RunService:IsClient() then return end
	local playlistKey = mapGamePhaseToPlaylist(gamePhase)
	if playlistKey == currentPlaylistKey and activeDeckIdx > 0 then
		return
	end

	local prevPlaylist = currentPlaylistKey
	currentPlaylistKey = playlistKey

	local cfg = GameConfig.MUSIC
	local fadeTime = (cfg and cfg.CROSSFADE_TIME) or 1.5
	if playlistKey == "TRIAL" then
		fadeTime = (cfg and cfg.TRIAL_CROSSFADE_TIME) or 0.9
	elseif prevPlaylist == "" then
		fadeTime = 1.1 -- Gentle fade-in right on join
	end

	startNextTrack(playlistKey, fadeTime)
end

function AudioHelper.SkipMusicTrack()
	if not RunService:IsClient() then return end
	if currentPlaylistKey == "" then
		currentPlaylistKey = "LOBBY"
	end
	startNextTrack(currentPlaylistKey, 1.0)
end

function AudioHelper.SetMusicMuted(muted: boolean)
	musicMuted = (muted == true)
	syncMusicAttributes()
	if musicMasterFader and musicMasterFader.Parent then
		local goal = computeDesiredMasterGain()
		currentMasterGain = goal
		musicMasterFader.Volume = goal
	end
end

function AudioHelper.SetMusicVolume(vol: number)
	musicVolumeScale = math.clamp(vol, 0, 1)
	if musicVolumeScale > 0.001 and musicMuted then
		musicMuted = false
	elseif musicVolumeScale <= 0.001 then
		musicMuted = true
	end
	syncMusicAttributes()
	if musicMasterFader and musicMasterFader.Parent then
		local goal = computeDesiredMasterGain()
		currentMasterGain = goal
		musicMasterFader.Volume = goal
	end
end

function AudioHelper.GetMusicVolume(): number
	return musicVolumeScale
end

function AudioHelper.SetSfxVolume(vol: number)
	sfxVolumeScale = math.clamp(vol, 0, 1)
	syncMusicAttributes()
end

function AudioHelper.GetSfxVolume(): number
	return sfxVolumeScale
end

function AudioHelper.ToggleMusicMuted(): boolean
	if musicMuted and musicVolumeScale <= 0.001 then
		musicVolumeScale = 0.75
	end
	AudioHelper.SetMusicMuted(not musicMuted)
	return musicMuted
end

function AudioHelper.IsMusicMuted(): boolean
	return musicMuted
end

function AudioHelper.OnMusicTrackChanged(callback: (playlistKey: string, trackName: string) -> ())
	table.insert(trackChangeCallbacks, callback)
end

function AudioHelper.GetMusicStatus()
	local deck = (activeDeckIdx > 0) and decks[activeDeckIdx] or nil
	local p = deck and deck.player or nil
	local tr = deck and deck.track or nil
	return {
		playlist = currentPlaylistKey,
		trackName = tr and tr.Name or "",
		trackId = tr and tr.Id or "",
		muted = musicMuted,
		musicVolume = musicVolumeScale,
		sfxVolume = sfxVolumeScale,
		isPlaying = (p ~= nil and p.IsPlaying) or false,
		isReady = (p ~= nil and p.IsReady) or false,
		timePosition = (p ~= nil) and p.TimePosition or 0,
		timeLength = (p ~= nil) and p.TimeLength or 0,
		volume = (deck ~= nil) and deck.curVol or 0,
		masterVolume = (musicMasterFader ~= nil) and musicMasterFader.Volume or 0,
	}
end

function AudioHelper.UpdateMusic(dt: number)
	-- Backwards-compatible hook: self-ticking Heartbeat drives stepMusic automatically!
	if not musicStepConn then
		stepMusic(dt)
	end
end

return AudioHelper
