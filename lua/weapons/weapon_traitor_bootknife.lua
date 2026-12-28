if SERVER then AddCSLuaFile() end
SWEP.Base = "weapon_pocketknife"
SWEP.PrintName = "Boot Knife"
SWEP.Instructions = "A small double-edged dagger that is carried in the boot. Poacher's favorite.\n\nLMB to attack.\nR + LMB to change attack mode.\nRMB to block."
SWEP.Category = "Weapons - Melee"
SWEP.Spawnable = true
SWEP.AdminOnly = false

-- Battlefield 4 - Knife pack, workshop 864512618
SWEP.WorldModel = "models/auditor/bf4/knife_boot.mdl"
-- animations are from the pocket knife, only the visible model is replaced
SWEP.WorldModelExchange = "models/auditor/bf4/knife_boot.mdl"

SWEP.basebone = 39 -- Knife_Root, handle of the pocket knife
SWEP.weaponPos = Vector(0, 1.3, 0) -- Y moves the knife along the blade
SWEP.weaponAng = Angle(90, 0, 90)
SWEP.modelscale = 1

SWEP.PoacherNoStamina = true -- swings don't take stamina from Poacher

-- swings and cuts are silent, hits on walls are not
SWEP.AttackSwing = "common/null.wav"
SWEP.AttackHitFlesh = "common/null.wav"
SWEP.Attack2HitFlesh = "common/null.wav"
