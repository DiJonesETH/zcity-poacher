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
