--; Poacher - traitor sub role for homicide. Balance values are here
hg.Poacher = hg.Poacher or {}
local Poacher = hg.Poacher

--\\ Start
	-- one broken "Initialize" hook of any addon stops all hooks after it, and their order is random.
	-- so everything here has several chances to start and every function is called separately
	local waiting = {}

	function Poacher.OnReady(name, func)
		waiting[name] = func
	end

	local function start()
		for name, func in pairs(waiting) do
			waiting[name] = nil
			ProtectedCall(func)
		end
	end

	hook.Add("Initialize", "Poacher_Start", start)
	hook.Add("InitPostEntity", "Poacher_Start", start)
	timer.Create("Poacher_Start", 1, 0, function()
		start()

		-- roles disappear if the gamemode was reloaded
		if Poacher.AddRoles then Poacher.AddRoles() end
	end)
--//

Poacher.Version = "2026-12-31.2" -- printed to the console, to check that the update was installed

--\\ Perks
	Poacher.StaminaRange = 300 -- default player has 180
	Poacher.MeleeDamageMul = 1.5
	Poacher.Profession = "huntsman" -- sees footprints of other players
--//

--\\ Suit
	Poacher.BladeSpeedMul = 2.5
	Poacher.CrouchSpeedMul = 1.8 -- crouch walking in the suit, 60 by default. Usual walking is 85
	Poacher.SuitChangeTime = 5
	Poacher.SuitName = "Unknown"
	Poacher.SuitColor = Color(40, 40, 40)
	Poacher.SuitModel = "models/bala/monsterboys_pm.mdl"
	Poacher.SuitFallbackModel = "models/distac/player/ghostface.mdl" -- if the workshop content is missing
	player_manager.AddValidModel("Monster Boy", Poacher.SuitModel)
	player_manager.AddValidHands("Monster Boy", "models/bala/monsterboy_arms.mdl", 0, "00000000")

	Poacher.SuitBodygroups = {
		["feet"] = 1,
		["plate carrier"] = 1,
	}
	Poacher.SuitArmor = {
		["torso"] = "vest1",
		["face"] = "thermal1",
	}
--//

--\\ Fast crouch walking
	hook.Add("HG_MovementCalc_2", "Poacher_Suit", function(mul, ply)
		if ply:GetNWBool("Poacher_Suit", false) and ply:Crouching() then mul[1] = mul[1] * Poacher.CrouchSpeedMul end
	end)
--//

--\\ Ragdolled player
	-- the old ragdoll exists for some time while the player is getting up
	function Poacher.IsRagdolled(ply)
		return IsValid(ply.FakeRagdoll) or IsValid(ply:GetNWEntity("FakeRagdoll")) or IsValid(ply:GetNWEntity("FakeRagdollOld"))
	end

	-- his body, ragdoll or things in its hands
	function Poacher.IsPartOf(ent, ply)
		if not IsValid(ply) then return false end
		if ent == ply or ent.ply == ply or ent:GetNWEntity("ply") == ply then return true end

		local rag = IsValid(ply.FakeRagdoll) and ply.FakeRagdoll or ply:GetNWEntity("FakeRagdollOld")
		local owner, parent = ent:GetOwner(), ent:GetParent()

		if IsValid(owner) and (owner == ply or owner == rag) then return true end
		if IsValid(parent) and (parent == ply or parent == rag) then return true end

		return IsValid(rag) and (ent == rag or ent == rag.fakeGun)
	end
--//

--\\ Snare
	Poacher.SnareMaxHeight = 262 -- 5 meters, 1 unit = 0.01905 m
	Poacher.SnareMinHeight = 96

	-- checks that the snare can hang between these two surfaces
	function Poacher.CheckSnare(ceiling, floor)
		if not ceiling.Hit or not floor.Hit or ceiling.HitSky then return false, "There is no ceiling" end
		if not ceiling.HitWorld or not floor.HitWorld then return false, "Can't attach to this" end

		local height = ceiling.HitPos.z - floor.HitPos.z

		if height > Poacher.SnareMaxHeight then return false, "The ceiling is too high (5 meters max)" end
		if height < Poacher.SnareMinHeight then return false, "The ceiling is too low" end

		return true
	end
--//

--\\ Skinning
	Poacher.SkinTime = 5
	Poacher.SkinReach = 85
	Poacher.SkinName = "Unidentified"
	Poacher.SkinMaterial = "models/flesh"

	-- ragdoll the player is looking at
	function Poacher.GetSkinTarget(ply)
		if not ply:Alive() or not ply:Crouching() or ply:InVehicle() then return end

		local tr = hg.eyeTrace(ply, Poacher.SkinReach)
		local rag = tr and tr.Entity

		if not IsValid(rag) or not rag:IsRagdoll() or rag:GetNWBool("Poacher_Skinned", false) then return end
		if not rag:LookupBone("ValveBiped.Bip01_Pelvis") then return end

		return rag
	end
--//

--\\ Firearms
	-- weapons based on homigrad_base that Poacher still can use
	local allowed = {
		["weapon_hg_crossbow"] = true,
		["weapon_taser"] = true,
		["weapon_poacher_toz106"] = true, -- the only firearm, given in SOE
	}

	function Poacher.IsFirearm(wep)
		if not IsValid(wep) or allowed[wep:GetClass()] then return false end

		return (wep.ishgwep or wep.ishgweapon) and true or false
	end

	function Poacher.CanUseWeapon(ply, wep)
		return not (ply:GetNWBool("Poacher_NoFirearms", false) and Poacher.IsFirearm(wep))
	end

	hook.Add("PlayerSwitchWeapon", "Poacher_NoFirearms", function(ply, oldWep, newWep)
		if not Poacher.CanUseWeapon(ply, newWep) then return true end
	end)
--//

-- has no own damage type, so it inherits slash from weapon_melee
local notBlades = {
	["weapon_hg_sledgehammer"] = true,
}

function Poacher.GetMeleeSpeedMul(ply, wep)
	if wep.DamageType ~= DMG_SLASH or notBlades[wep:GetClass()] then return 1 end
	if not IsValid(ply) or not ply:GetNWBool("Poacher_Suit", false) then return 1 end

	return Poacher.BladeSpeedMul
end

-- shortest distance between two segments, also returns the closest point of each
function Poacher.SegmentDistance(a1, a2, b1, b2)
	local d1, d2, r = a2 - a1, b2 - b1, a1 - b1
	local a, e, f = d1:Dot(d1), d2:Dot(d2), d2:Dot(r)
	local s, t = 0, 0

	if a <= 0.0001 then
		t = e > 0.0001 and math.Clamp(f / e, 0, 1) or 0
	else
		local c = d1:Dot(r)

		if e <= 0.0001 then
			s = math.Clamp(-c / a, 0, 1)
		else
			local b = d1:Dot(d2)
			local denom = a * e - b * b

			if denom > 0.0001 then
				s = math.Clamp((b * f - c * e) / denom, 0, 1)
			end

			t = (b * s + f) / e

			if t < 0 then
				t = 0
				s = math.Clamp(-c / a, 0, 1)
			elseif t > 1 then
				t = 1
				s = math.Clamp((b - c) / a, 0, 1)
			end
		end
	end

	local p1, p2 = a1 + d1 * s, b1 + d2 * t

	return (p1 - p2):Length(), p1, p2
end

if CLIENT then
	-- the wire is almost invisible for everyone except the one who placed it
	function Poacher.GetWireAlpha(ent, from, to)
		if ent:GetPlanter() == LocalPlayer() then return 110 end

		local dist = util.DistanceToLine(from, to, EyePos())

		return 14 * (1 - math.Clamp(dist / 130, 0, 1))
	end

	function Poacher.DrawProgress(text, frac)
		local w, h = ScrW() * 0.16, ScrH() * 0.012
		local x, y = ScrW() * 0.5 - w * 0.5, ScrH() * 0.62

		surface.SetDrawColor(0, 0, 0, 180)
		surface.DrawRect(x, y, w, h)
		surface.SetDrawColor(155, 0, 0, 255)
		surface.DrawRect(x + 2, y + 2, (w - 4) * math.Clamp(frac, 0, 1), h - 4)

		draw.SimpleText(text, "ZCity_Tiny", ScrW() * 0.5, y - 4, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
	end

	hook.Add("HUDPaint", "Poacher_Skinning", function()
		local ply = LocalPlayer()
		if not IsValid(ply) or not ply:GetNWBool("Poacher_Perks", false) then return end
		if IsValid(ply:GetNWEntity("FakeRagdoll")) then return end

		local start = ply:GetNWFloat("Poacher_SkinStart", 0)

		if start > 0 then
			Poacher.DrawProgress("Skinning...", (CurTime() - start) / Poacher.SkinTime)
		elseif Poacher.GetSkinTarget(ply) then
			draw.SimpleText("Hold [E + R] to skin", "ZCity_Tiny", ScrW() * 0.5, ScrH() * 0.62, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
		end
	end)
end
