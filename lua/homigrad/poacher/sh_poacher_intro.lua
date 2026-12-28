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

function Poacher.HasIntro(ply)
	if not IsValid(ply) or not ply.isTraitor then return false end
	if not Poacher.IntroForAllTraitors and not string.StartsWith(ply.SubRole or "", "traitor_poacher") then return false end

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
