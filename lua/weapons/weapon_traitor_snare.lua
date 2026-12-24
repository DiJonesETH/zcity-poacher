if SERVER then AddCSLuaFile() end
SWEP.Base = "weapon_poacher_trap_base"
SWEP.PrintName = "Snare"
SWEP.Category = "ZCity Other"
SWEP.Instructions = "Thin and strong fishing line. Attached to the ceiling (up to 5 meters), it lifts the victim by the legs. It can also be placed at head level, then the victim will be hanged.\n\nThe victim can't free itself, but others can cut the line with any melee weapon.\n\nAim at the ceiling or at the floor under it.\nHold LMB to place.\nRMB to change mode (legs / neck)."
SWEP.Spawnable = true

if CLIENT then
	SWEP.WepSelectIcon = Material("vgui/wep_jack_hmcd_grapl")
	SWEP.IconOverride = "vgui/wep_jack_hmcd_grapl"
	SWEP.BounceWeaponIcon = false
end

SWEP.TrapAmount = 8
SWEP.PlantTime = 2
SWEP.ModeNames = {"Legs", "Neck"}

SWEP.MaxHeight = 262 -- 5 meters, 1 unit = 0.01905 m
SWEP.MinHeight = 96

function SWEP:FindPlacement(ply)
	local start = ply:EyePos()
	local tr = util.TraceLine({
		start = start,
		endpos = start + ply:GetAimVector() * 300,
		mask = MASK_SOLID_BRUSHONLY,
	})

	if not tr.Hit or tr.HitSky then return nil, "Aim at the ceiling or at the floor" end

	local up = tr.HitNormal.z > 0.7
	if not up and tr.HitNormal.z > -0.7 then return nil, "Aim at the ceiling or at the floor" end
	if (tr.HitPos - start):Length2D() > self.PlantReach then return nil, "Too far" end

	local from = tr.HitPos + tr.HitNormal
	local tr2 = util.TraceLine({
		start = from,
		endpos = from + Vector(0, 0, up and 1000 or -1000),
		mask = MASK_SOLID_BRUSHONLY,
	})

	local ceiling, floor = up and tr2 or tr, up and tr or tr2

	if not tr2.Hit or tr2.StartSolid or ceiling.HitSky then return nil, "There is no ceiling" end
	if not ceiling.HitWorld or not floor.HitWorld then return nil, "Can't attach to this" end

	local height = ceiling.HitPos.z - floor.HitPos.z

	if height > self.MaxHeight then return nil, "The ceiling is too high (5 meters max)" end
	if height < self.MinHeight then return nil, "The ceiling is too low" end

	return {pos = ceiling.HitPos + ceiling.HitNormal * 0.5, floor = floor.HitPos}
end

function SWEP:CreateTrap(ply, place)
	local ent = ents.Create("ent_poacher_snare")
	ent:SetPos(place.pos)
	ent:SetFloor(place.floor)
	ent:SetNeck(self:GetMode() == 2)
	ent:SetPlanter(ply)
	ent:Spawn()

	ply:EmitSound("snds_jack_gmod/equip" .. math.random(1, 5) .. ".wav", 40)
end

if SERVER then return end

local color_preview = Color(200, 200, 200, 160)

function SWEP:DrawPlacement(place)
	local to = place.floor + Vector(0, 0, self:GetMode() == 2 and scripted_ents.GetStored("ent_poacher_snare").t.NeckHeight or 1)

	render.SetColorMaterial()
	render.DrawBeam(place.pos, to, 0.4, 0, 1, color_preview)
	render.DrawWireframeSphere(to, self:GetMode() == 2 and 8 or 11, 12, 2, color_preview, true)
end
