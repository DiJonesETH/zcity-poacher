if SERVER then AddCSLuaFile() end
SWEP.Base = "weapon_poacher_trap_base"
SWEP.PrintName = "Tripwire Gun"
SWEP.Category = "ZCity Other"
SWEP.Instructions = "Small pipe loaded with a 12 gauge shell and a fishing line. Shoots buckshot at the one who touches the line.\n\nAim at the wall, the line goes to the opposite one.\nHold LMB to place.\nRMB to change height (head / body / legs)."
SWEP.Spawnable = true

if CLIENT then
	SWEP.WepSelectIcon = Material("vgui/wep_jack_hmcd_slam")
	SWEP.IconOverride = "vgui/wep_jack_hmcd_slam"
	SWEP.BounceWeaponIcon = false
end

SWEP.WorldModel = "models/props_pipes/pipe01_straight01_short.mdl"
SWEP.ModelScale = 0.4
SWEP.offsetVec = Vector(4, -1.6, 0)
SWEP.offsetAng = Angle(0, -90, 0)

SWEP.TrapAmount = 1
SWEP.PlantTime = 2
SWEP.ModeNames = {"Head", "Body", "Legs"} -- same order as in ent_poacher_tripgun
SWEP.MaxWire = 400
SWEP.MinWire = 30

function SWEP:FindPlacement(ply)
	local start = ply:EyePos()
	local tr = util.TraceLine({
		start = start,
		endpos = start + ply:GetAimVector() * self.PlantReach,
		mask = MASK_SOLID_BRUSHONLY,
	})

	if not tr.Hit or tr.HitSky or math.abs(tr.HitNormal.z) > 0.3 then return nil, "Aim at the wall" end
	if not tr.HitWorld then return nil, "Can't attach to this" end

	-- height is counted from the floor near the wall
	local normal = Vector(tr.HitNormal.x, tr.HitNormal.y, 0):GetNormalized()
	local near = tr.HitPos + normal * 4
	local floor = util.TraceLine({start = near, endpos = near - Vector(0, 0, 150), mask = MASK_SOLID_BRUSHONLY})
	if not floor.Hit or floor.StartSolid then return nil, "There is no floor" end

	local mode = scripted_ents.GetStored("ent_poacher_tripgun").t.Modes[self:GetMode()]
	if not mode then return end

	local from = floor.HitPos + Vector(0, 0, mode.Height)
	local rise = util.TraceLine({start = floor.HitPos + vector_up, endpos = from, mask = MASK_SOLID_BRUSHONLY})
	local wall = util.TraceLine({start = from, endpos = from - normal * 16, mask = MASK_SOLID_BRUSHONLY})
	if rise.Hit or not wall.HitWorld or wall.StartSolid then return nil, "There is no wall at this height" end

	local pos = wall.HitPos + normal * 5
	local wire = util.TraceLine({start = pos, endpos = pos + normal * self.MaxWire, mask = MASK_SOLID_BRUSHONLY})

	if not wire.Hit or wire.HitSky then return nil, "The opposite wall is too far" end
	if wire.StartSolid or wire.HitPos:Distance(pos) < self.MinWire then return nil, "The opposite wall is too close" end

	return {pos = pos, wire = wire.HitPos, normal = normal}
end

-- pipe model lies along its Y axis
local function getPipeAngle(normal)
	local ang = normal:Angle()
	ang:RotateAroundAxis(ang:Up(), -90)

	return ang
end

function SWEP:CreateTrap(ply, place)
	local ent = ents.Create("ent_poacher_tripgun")
	ent:SetPos(place.pos)
	ent:SetAngles(getPipeAngle(place.normal))
	ent:SetWireEnd(place.wire)
	ent:SetMode(self:GetMode())
	ent:SetPlanter(ply)
	ent:Spawn()

	ply:EmitSound("snds_jack_gmod/equip" .. math.random(1, 5) .. ".wav", 40)
end

if SERVER then return end

local color_preview = Color(200, 200, 200, 160)

function SWEP:DrawPlacement(place)
	render.SetColorMaterial()
	render.DrawBeam(place.pos, place.wire, 0.4, 0, 1, color_preview)
	render.DrawWireframeBox(place.pos, getPipeAngle(place.normal), Vector(-1, -5, -1), Vector(1, 5, 1), color_preview, true)
end
