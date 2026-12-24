if SERVER then AddCSLuaFile() end
SWEP.Base = "weapon_hg_tonfa"
SWEP.PrintName = "Telescopic Baton"
SWEP.Instructions = "Heavy steel baton that folds and fits under the clothes, so nobody sees it until it is in your hands. Hits as hard as a lead pipe.\n\nLMB to attack.\nRMB to block."
SWEP.Category = "Weapons - Melee"
SWEP.Spawnable = true
SWEP.AdminOnly = false

-- BATON - SITE46 RP, workshop 2860779448
SWEP.WorldModel = "models/baston/w_haberdash_baton.mdl"
SWEP.WorldModelExchange = "models/baston/w_haberdash_baton.mdl"

-- origin of the model is far from the handle, so the numbers are big.
-- to move the baton along its axis change only the last number of weaponPos
SWEP.weaponPos = Vector(-20.68, 23.62, -10.42)
SWEP.weaponAng = Angle(-82.7, 138.5, -138.3)

-- same as lead pipe
SWEP.DamagePrimary = 25
SWEP.DamageSecondary = 9

-- can be hidden, never drawn on the player when it is not in hands
SWEP.NoHolster = false
SWEP.shouldntDrawHolstered = true

SWEP.AttackHit = "Canister.ImpactHard"
SWEP.Attack2Hit = "Canister.ImpactHard"
SWEP.DeploySnd = "weapons/crossbow/reload1.wav"

SWEP.PoacherNoStamina = true -- swings don't take stamina from Poacher

SWEP.PushMul = 0.3 -- how far the hit pushes the victim, other weapons have 1

if CLIENT then return end

-- called right before the hit, see patchPush in sh_poacher_integration.lua
function SWEP:BlockingLogic(ent, ...)
	hg.Poacher.WeakPush = {ent = ent, time = CurTime(), mul = self.PushMul}

	return self.BaseClass.BlockingLogic(self, ent, ...)
end

function SWEP:PunchPlayer(ent, attacktype, normal, dmg)
	self.LastPushDamage = dmg

	return self.BaseClass.PunchPlayer(self, ent, attacktype, normal, dmg * self.PushMul)
end

-- weapon_melee has just pushed the bone of the ragdoll, take the excess back
function SWEP:PrimaryAttackAdd(ent, trace)
	if not IsValid(ent) or not ent:IsRagdoll() then return end

	local phys = ent:GetPhysicsObjectNum(trace.PhysicsBone or 0)
	if not IsValid(phys) then return end

	local force = math.min(self.LastPushDamage or 0, 25) * 400
	phys:ApplyForceOffset(trace.Normal * -force * (1 - self.PushMul), trace.HitPos)
end
