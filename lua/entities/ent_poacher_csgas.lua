if SERVER then AddCSLuaFile() end
ENT.Base = "ent_hg_grenade"
ENT.PrintName = "CS Gas Grenade"
ENT.Spawnable = false
ENT.Model = "models/poacher/cs_grenade.mdl"
ENT.spoon = "models/weapons/arc9/darsu_eft/skobas/m18_skoba.mdl"
ENT.timeToBoom = 2

if CLIENT then
	local offset = Vector(0, 0, 3)

	-- jet from the holes on the top, the rest of the gas is drawn by sh_poacher_gas_draw.lua
	function ENT:Think()
		if not self:GetNWBool("Poacher_Gassing", false) then return end

		local emitter = ParticleEmitter(self:GetPos())
		if not emitter then return end

		local particle = emitter:Add("particle/particle_smokegrenade", self:LocalToWorld(offset))

		if particle then
			particle:SetVelocity(self:GetUp() * math.Rand(60, 110) + VectorRand(-20, 20))
			particle:SetAirResistance(120)
			particle:SetGravity(Vector(0, 0, 15))
			particle:SetDieTime(math.Rand(0.8, 1.4))
			particle:SetStartAlpha(110)
			particle:SetEndAlpha(0)
			particle:SetStartSize(2)
			particle:SetEndSize(math.Rand(22, 34))
			particle:SetRoll(math.Rand(0, 360))
			particle:SetColor(222, 224, 210)
			particle:SetLighting(true)
		end

		emitter:Finish()
		self:SetNextClientThink(CurTime() + 0.04)

		return true
	end

	return
end

function ENT:InitAdd()
	self:SetBodygroup(1, 1) -- the lever has already flown away
end

function ENT:Explode()
	if self.Exploded then return end
	self.Exploded = true

	hg.Poacher.AddGasSource(self, self.owner)
	hg.EmitAISound(self:GetPos(), 512, 16, 8)

	self:SetNWBool("Poacher_Gassing", true)
	self:EmitSound("weapons/p99/slideback.wav", 65, 80)
	self.GasSound = self:StartLoopingSound("Weapon_FlareGun.Burn")

	timer.Simple(hg.Poacher.GasEmitTime, function()
		if IsValid(self) then self:StopGas() end
	end)
end

function ENT:StopGas()
	self:SetNWBool("Poacher_Gassing", false)

	if self.GasSound then
		self:StopLoopingSound(self.GasSound)
		self.GasSound = nil
	end
end

function ENT:OnRemove()
	self:StopGas()
end
