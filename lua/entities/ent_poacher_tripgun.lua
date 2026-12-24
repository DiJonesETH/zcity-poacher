AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Tripwire Gun"
ENT.Spawnable = false
ENT.RenderGroup = RENDERGROUP_BOTH

ENT.ArmTime = 2
ENT.Pellets = 8
ENT.Spread = 1.5 -- degrees
ENT.ShotSound = "zcitysnd/sound/weapons/firearms/shtg_remington870/remington_fire_01.wav"

-- index is the selected mode
ENT.Modes = {
	{Name = "Head", Height = 62, Bone = "ValveBiped.Bip01_Head1"},
	{Name = "Body", Height = 44, Bone = "ValveBiped.Bip01_Spine2"},
	{Name = "Legs", Height = 14, Bone = "ValveBiped.Bip01_R_Calf"},
}

function ENT:SetupDataTables()
	self:NetworkVar("Bool", 0, "Fired")
	self:NetworkVar("Int", 0, "Mode")
	self:NetworkVar("Vector", 0, "WireEnd")
	self:NetworkVar("Entity", 0, "Planter")
end

function ENT:Initialize()
	if CLIENT then return end

	self:SetModel("models/props_pipes/pipe01_straight01_short.mdl")
	self:SetModelScale(0.4, 0)
	self:SetMoveType(MOVETYPE_NONE)
	self:SetSolid(SOLID_NONE)
	self:DrawShadow(false)

	self.ArmedAt = CurTime() + self.ArmTime
end

function ENT:GetWire()
	return self:GetPos(), self:GetWireEnd()
end

if CLIENT then
	local wire_color = Color(200, 200, 200)

	function ENT:Think()
		local from, to = self:GetWire()
		local mins, maxs = Vector(from), Vector(to)
		OrderVectors(mins, maxs)

		self:SetRenderBoundsWS(mins, maxs, Vector(10, 10, 10))
		self:SetNextClientThink(CurTime() + 1)

		return true
	end

	function ENT:Draw()
		self:DrawModel()
	end

	function ENT:DrawTranslucent()
		if self:GetFired() then return end

		local from, to = self:GetWire()
		wire_color.a = hg.Poacher.GetWireAlpha(self, from, to)
		if wire_color.a < 1 then return end

		render.SetColorMaterial()
		render.DrawBeam(from, to, 0.15, 0, 1, wire_color)
	end

	return
end

local hull = Vector(1.5, 1.5, 1.5)

function ENT:Think()
	self:NextThink(CurTime())

	if self:GetFired() or self.ArmedAt > CurTime() then return true end

	local planter = self:GetPlanter()
	local from, to = self:GetWire()

	local tr = util.TraceHull({
		start = from,
		endpos = to,
		mins = -hull,
		maxs = hull,
		mask = MASK_SHOT_HULL,
		filter = function(ent)
			if ent:IsPlayer() then return ent ~= planter and ent:Alive() and not IsValid(ent.FakeRagdoll) end
			if ent:IsNPC() or ent:IsNextBot() then return true end

			local owner = ent:IsRagdoll() and hg.RagdollOwner(ent)
			if owner and owner == planter then return false end

			-- thrown and pushed props pull the wire too
			return ent:GetMoveType() == MOVETYPE_VPHYSICS and ent:GetVelocity():LengthSqr() > 400
		end,
	})

	if IsValid(tr.Entity) then self:FireShell(tr.Entity) end

	return true
end

function ENT:GetShotDir(target)
	local from, to = self:GetWire()
	local dir = (to - from):GetNormalized()

	local char = target:IsPlayer() and hg.GetCurrentCharacter(target) or target
	local bone = char:LookupBone(self.Modes[self:GetMode()].Bone)
	local matrix = bone and char:GetBoneMatrix(bone)
	if not matrix then return dir end

	-- the wire touches player's hull, turn the shot a bit to hit the selected body part
	local aim = (matrix:GetTranslation() - from):GetNormalized()

	return aim:Dot(dir) > 0.7 and aim or dir
end

function ENT:FireShell(target)
	if self:GetFired() then return end
	self:SetFired(true)

	local planter = self:GetPlanter()
	local ang = self:GetShotDir(target):Angle()
	local src = self:GetPos() + ang:Forward() * 2

	local ammo = hg.ammotypes and hg.ammotypes["12/70gauge"] and hg.ammotypes["12/70gauge"].BulletSettings or {}

	for i = 1, self.Pellets do
		local dir = Angle(ang.p + math.Rand(-self.Spread, self.Spread), ang.y + math.Rand(-self.Spread, self.Spread), 0):Forward()

		self:FireLuaBullets({
			Src = src,
			Dir = dir,
			Num = 1,
			Spread = vector_origin,
			Damage = ammo.Damage or 16,
			Force = ammo.Force or 8,
			Penetration = ammo.Penetration or 7.5,
			Diameter = ammo.Diameter or 1.5,
			AmmoType = "12/70 gauge",
			Attacker = IsValid(planter) and planter or self,
			Inflictor = self,
			Distance = 56756,
			Tracer = 0,
			TracerName = "nil",
			Callback = hg.bulletHit,
			DisableLagComp = true,
			Filter = {self},
			penetrated = 0,
		})
	end

	sound.Play(self.ShotSound, src, 90, math.random(95, 105))

	local effect = EffectData()
	effect:SetOrigin(src)
	effect:SetAngles(ang)
	effect:SetScale(1)
	util.Effect("MuzzleEffect", effect, true, true)

	SafeRemoveEntityDelayed(self, 30)
end

function ENT:CanBeCut()
	return not self:GetFired()
end

function ENT:Cut()
	sound.Play("weapons/tripwire/ropeshoot.wav", self:GetPos(), 60, 160)
	self:SetFired(true)
	SafeRemoveEntityDelayed(self, 30)
end
