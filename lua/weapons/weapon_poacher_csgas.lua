if SERVER then AddCSLuaFile() end
SWEP.Base = "weapon_hg_flashbang_tpik"
SWEP.PrintName = "CS Gas Grenade"
SWEP.Instructions =
[[Tear gas grenade. The gas spreads through the rooms, makes people cough and burns their eyes. After two minutes in it they start to suffocate. A gas mask protects from it, holding breath helps for a while.

You are not immune to it.

LMB - High ready
While high ready:
RMB to remove spoon.

RMB - Low ready
While low ready:
LMB to remove spoon.
]]
SWEP.Category = "Weapons - Explosive"
SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.GrenadeCount = 3

SWEP.WorldModel = "models/poacher/cs_grenade.mdl"
SWEP.HandModel = "models/poacher/c_cs_grenade.mdl"
SWEP.WorldModelExchange = "models/poacher/c_cs_grenade.mdl"
SWEP.ENT = "ent_poacher_csgas"

-- the model replaces M84 in its animations, only the lever and the pin are left
SWEP.basebone = 58
SWEP.weaponPos = Vector(0, 0, 0.3)
SWEP.weaponAng = Angle(0, 0, 0)
SWEP.HideMeshBones = {"Weapon_M84"}
SWEP.HideMeshOnlyScale = {["Weapon_M84"] = true}

-- in the hand of the ragdoll
SWEP.lpos = Vector(4, -1.4, 0)
SWEP.lang = Angle(0, 0, 0)

SWEP.SpoonSounds = false
SWEP.spoon = "models/weapons/arc9/darsu_eft/skobas/m18_skoba.mdl"

if CLIENT then
	SWEP.WepSelectIcon = Material("vgui/poacher/cs_grenade.png")
	SWEP.IconOverride = "vgui/poacher/cs_grenade.png"
	SWEP.BounceWeaponIcon = false

	-- the world model is drawn as it is when it's not in the hands
	function SWEP:DrawPreWorldModel()
		local owner = self:GetOwner()
		local held = false

		if IsValid(owner) then
			held = not IsValid(owner.FakeRagdoll) or hg.KeyDown(owner, IN_USE) or owner:GetNetVar("lastFake", 0) > CurTime()
		end

		self.WorldModelExchange = held and self.HandModel or false
	end
end

function SWEP:InitAdd()
	self:PlayAnim("deploy")
	self.count = self.GrenadeCount
end
