if SERVER then AddCSLuaFile() end
SWEP.Base = "weapon_poacher_trap_base"
SWEP.PrintName = "Decoy"
SWEP.Category = "ZCity Other"
SWEP.Instructions = "Hunter's call that makes strange sounds. Everyone in 10 meters will hear it.\n\nLMB to use."
SWEP.Spawnable = true

if CLIENT then
	SWEP.WepSelectIcon = Material("vgui/wep_jack_hmcd_ied")
	SWEP.IconOverride = "vgui/wep_jack_hmcd_ied"
	SWEP.BounceWeaponIcon = false
end

SWEP.WorldModel = "models/items/ar2_grenade.mdl"
SWEP.ModelScale = 0.5
SWEP.offsetVec = Vector(4, -1.6, 0)
SWEP.offsetAng = Angle(0, 0, 0)

SWEP.Radius = 525 -- 10 meters, 1 unit = 0.01905 m
SWEP.Cooldown = 2.2 -- the longest sound is 2 seconds
SWEP.Sounds = {
	"npc/advisor/advisorscreenvx01.wav",
	"npc/advisor/advisorscreenvx02.wav",
	"npc/advisor/advisorscreenvx03.wav",
	"npc/advisor/advisorscreenvx04.wav",
	"npc/advisor/advisorscreenvx05.wav",
	"npc/advisor/advisorscreenvx06.wav",
}

for _, snd in ipairs(SWEP.Sounds) do
	util.PrecacheSound(snd)
end

function SWEP:PrimaryAttack()
	self:SetNextPrimaryFire(CurTime() + self.Cooldown)
	if CLIENT then return end

	local ply = self:GetOwner()
	if not IsValid(ply) or IsValid(ply.FakeRagdoll) then return end

	-- sound level only fades the sound, so players that are further are filtered out
	local filter = RecipientFilter()
	local pos = ply:EyePos()

	for _, other in player.Iterator() do
		if other:EyePos():DistToSqr(pos) <= self.Radius ^ 2 then filter:AddPlayer(other) end
	end

	ply:EmitSound(self.Sounds[math.random(#self.Sounds)], 80, 100, 1, CHAN_STATIC, 0, 0, filter)
end

function SWEP:SecondaryAttack()
end

function SWEP:Think()
	self:SetHoldType(self.HoldType)
end

if CLIENT then
	function SWEP:DrawHUD()
		draw.SimpleText("LMB - use the decoy", "ZCity_Tiny", ScrW() * 0.5, ScrH() * 0.8, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
	end
end
