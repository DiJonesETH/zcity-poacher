--; Own round start music of Poacher, nobody else hears it.
--; Without the file the usual music of the round is played
local Poacher = hg.Poacher

Poacher.IntroSound = "poacher/intro.mp3"
Poacher.IntroForAllTraitors = false -- true - for every traitor, not only for Poacher

if SERVER then
	local path = "sound/" .. Poacher.IntroSound
	if file.Exists(path, "GAME") then resource.AddSingleFile(path) end

	return
end

local function isPoacher(ply)
	return string.StartsWith(ply.SubRole or "", "traitor_poacher")
end

function Poacher.HasIntro(ply)
	if not IsValid(ply) or not ply.isTraitor then return false end
	if not Poacher.IntroForAllTraitors and not isPoacher(ply) then return false end

	return file.Exists("sound/" .. Poacher.IntroSound, "GAME")
end

hook.Add("Initialize", "Poacher_Intro", function()
	if Poacher.IntroPatched then return end

	local old = net.Receivers["hmcd_roundstart"]

	if not isfunction(old) then
		ErrorNoHalt("[Poacher] Can't find HMCD_RoundStart, is Z-City updated? Intro sound will not work.\n")

		return
	end

	Poacher.IntroPatched = true

	-- the only sound there is the music, it is played after the role was read
	net.Receive("HMCD_RoundStart", function(...)
		local play, args = surface.PlaySound, {...}

		surface.PlaySound = function(snd)
			play(Poacher.HasIntro(LocalPlayer()) and Poacher.IntroSound or snd)
		end

		ProtectedCall(function() old(unpack(args)) end)
		surface.PlaySound = play
	end)
end)

-- hides "Occupation: ..." in the intro of Poacher, the ability to see footprints still needs it
hook.Add("Initialize", "Poacher_HideOccupation", function()
	if Poacher.OccupationPatched then return end

	for name, hooks in pairs(zb and zb.modesHooks or {}) do
		local mode, old = zb.modes[name], hooks.HUDPaint
		if not mode or not mode.SubRoles or not isfunction(old) then continue end

		Poacher.OccupationPatched = true

		hooks.HUDPaint = function(...)
			local ply = LocalPlayer()
			if not IsValid(ply) or not ply.Profession or not isPoacher(ply) then return old(...) end

			local profession, args = ply.Profession, {...}
			ply.Profession = nil
			ProtectedCall(function() old(unpack(args)) end)
			ply.Profession = profession
		end
	end

	if not Poacher.OccupationPatched then
		ErrorNoHalt("[Poacher] Can't find homicide HUD, is Z-City updated? Occupation will be visible in the intro.\n")
	end
end)
