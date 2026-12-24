if SERVER then AddCSLuaFile() end
SWEP.Base = "weapon_toz106"
SWEP.PrintName = "TOZ-106 (Poacher)"
SWEP.Instructions = "Bolt-action shotgun chambered in 20/70 with a homemade suppressor. The suppressor can't be removed. It is hidden under the clothes when not in hands."
SWEP.Category = "Weapons - Shotguns"
SWEP.Spawnable = true
SWEP.AdminOnly = false

-- not visible on the player when it is not in hands
SWEP.shouldntDrawHolstered = true

-- everything else is inherited from the original weapon
SWEP.StartAtt = {"supressor6"}
SWEP.availableAttachments = {
	barrel = {
		cannotremove = true,
	},
}
