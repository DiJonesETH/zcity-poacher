--; Poacher in the suit becomes hard to see when he doesn't move.
--; Crouch walking doesn't break the camouflage, but can't start it
local Poacher = hg.Poacher

Poacher.CamoTime = 5
Poacher.CamoTransparency = 0.8
Poacher.CamoMaxSpeed = 5
Poacher.CamoAirTime = 0.25 -- stairs and small ledges don't break the camouflage

if SERVER then
	local function setCamo(ply, enable)
		if ply:GetNWBool("Poacher_Camo", false) ~= enable then ply:SetNWBool("Poacher_Camo", enable) end
	end

	local function canHide(ply)
		if not ply.PoacherSuit or not ply:Alive() or ply:InVehicle() or IsValid(ply.FakeRagdoll) then return false end

		if ply:OnGround() then ply.PoacherLastGround = CurTime() end

		return CurTime() - (ply.PoacherLastGround or 0) <= Poacher.CamoAirTime
	end

	local function isStanding(ply)
		if ply:GetVelocity():LengthSqr() < Poacher.CamoMaxSpeed ^ 2 then return true end

		return ply:GetNWBool("Poacher_Camo", false) and ply:Crouching()
	end

	hook.Add("PlayerPostThink", "Poacher_Camo", function(ply)
		if not ply.PoacherPerks then return end

		if not canHide(ply) or not isStanding(ply) then
			ply.PoacherStandingSince = nil
			setCamo(ply, false)

			return
		end

		ply.PoacherStandingSince = ply.PoacherStandingSince or CurTime()

		if CurTime() - ply.PoacherStandingSince >= Poacher.CamoTime then setCamo(ply, true) end
	end)

	local function clear(ply)
		ply.PoacherStandingSince = nil
		setCamo(ply, false)
	end

	hook.Add("DoPlayerDeath", "Poacher_Camo", clear)
	hook.Add("PlayerSpawn", "Poacher_Camo", function(ply)
		if not OverrideSpawn then clear(ply) end
	end)

	return
end

-- fades in slowly, fades out fast
local function getCamo(ply)
	local target = ply:GetNWBool("Poacher_Camo", false) and 1 or 0
	local camo = ply.PoacherCamo or 0

	if ply.PoacherCamoFrame ~= FrameNumber() then
		ply.PoacherCamoFrame = FrameNumber()
		camo = math.Approach(camo, target, FrameTime() * (target == 1 and 1 or 3))
		ply.PoacherCamo = camo
	end

	return camo
end

hook.Add("Initialize", "Poacher_Camo", function()
	local old = hg.renderOverride
	if not isfunction(old) or Poacher.CamoPatched then return end
	Poacher.CamoPatched = true

	-- draws player with armor, accessories and weapons
	function hg.renderOverride(ply, ...)
		local camo = IsValid(ply) and ply:IsPlayer() and getCamo(ply) or 0
		if camo <= 0 then return old(ply, ...) end

		render.SetBlend(1 - Poacher.CamoTransparency * camo)
		old(ply, ...)
		render.SetBlend(1)
	end
end)

local vignetteMat = Material("effects/shaders/zb_vignette")

hook.Add("RenderScreenspaceEffects", "Poacher_Camo", function()
	local ply = LocalPlayer()
	if not IsValid(ply) or not ply:Alive() or GetViewEntity() ~= ply then return end

	local camo = getCamo(ply)
	if camo <= 0 then return end

	-- same look as in the hide box
	render.UpdateScreenEffectTexture()

	vignetteMat:SetFloat("$c2_x", CurTime() + 10000)
	vignetteMat:SetFloat("$c0_z", camo * 8 / 3)
	vignetteMat:SetFloat("$c1_y", camo * 8 / 12)

	render.SetMaterial(vignetteMat)
	render.DrawScreenQuad()
end)
