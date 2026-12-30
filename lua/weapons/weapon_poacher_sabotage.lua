if SERVER then AddCSLuaFile() end
SWEP.Base = "weapon_poacher_trap_base"
SWEP.PrintName = "Sabotage Round"
SWEP.Category = "ZCity Other"
SWEP.Instructions = "Cartridge filled with explosives. Load it into any firearm that lies on the floor. The gun will explode after the first shot and tear off both hands of the shooter.\n\nAim at the firearm.\nHold LMB to load the round."
SWEP.Spawnable = true

if CLIENT then
	SWEP.WepSelectIcon = Material("vgui/poacher/sabotage_round.png")
	SWEP.IconOverride = "vgui/poacher/sabotage_round.png"
	SWEP.BounceWeaponIcon = false
end

SWEP.WorldModel = "models/poacher/sabotage_round.mdl"
SWEP.ModelScale = 0.8
SWEP.offsetVec = Vector(3.5, -1.4, -1)
SWEP.offsetAng = Angle(0, 0, 0)

SWEP.TrapAmount = 8
SWEP.PlantTime = 2
SWEP.PlantReach = 90

function SWEP:FindPlacement(ply)
	local tr = hg.eyeTrace(ply, self.PlantReach)
	if not tr then return end

	local reason = "Aim at the firearm on the floor"
	local ok, why = hg.Poacher.CanSabotage(tr.Entity)
	if ok then return {pos = tr.Entity:WorldSpaceCenter(), ent = tr.Entity} end
	reason = why or reason

	-- guns are thin, it's hard to aim exactly at them
	local best, bestDist

	for _, ent in ipairs(ents.FindInSphere(tr.HitPos, 14)) do
		if not hg.Poacher.CanSabotage(ent) then continue end

		local dist = ent:WorldSpaceCenter():DistToSqr(tr.HitPos)
		if not bestDist or dist < bestDist then best, bestDist = ent, dist end
	end

	if not best then return nil, reason end

	return {pos = best:WorldSpaceCenter(), ent = best}
end

function SWEP:CreateTrap(ply, place)
	hg.Poacher.Sabotage(place.ent, ply)

	place.ent:EmitSound("weapons/p99/slideback.wav", 50)
end

if SERVER then return end

local color_preview = Color(200, 200, 200, 160)

function SWEP:DrawPlacement(place)
	local ent = place.ent

	render.SetColorMaterial()
	render.DrawWireframeBox(ent:GetPos(), ent:GetAngles(), ent:OBBMins(), ent:OBBMaxs(), color_preview, true)
end
