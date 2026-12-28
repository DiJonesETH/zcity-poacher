if SERVER then AddCSLuaFile() end
SWEP.Base = "weapon_traitor_suit"
SWEP.PrintName = "Poacher Suit"
SWEP.Instructions = "Small suitcase with a combat suit. Hides your identity, makes you silent, speeds up attacks with bladed weapons, has built-in body armor and thermal goggles with night vision. Stand still for 5 seconds to become almost invisible, crouch walking keeps the effect.\nYour clothes will stay in the suitcase, you can put them back on.\n\nLMB to change clothes (5 seconds).\nRMB to cancel.\nGoggles and their mode are toggled in the radial menu."
SWEP.Category = "ZCity Other"
SWEP.Spawnable = true
SWEP.ModelScale = 0.6

function SWEP:SetupDataTables()
	self:NetworkVar("Float", 0, "ChangeEnd")
	self:NetworkVar("Bool", 0, "SuitTaken") -- there are clothes in the suitcase instead of the suit
end

function SWEP:CanChange(ply)
	if not IsValid(ply) or not ply:Alive() then return false end
	if IsValid(ply.FakeRagdoll) or ply:InVehicle() then return false end

	return ply.organism and ply.organism.canmove and not ply.organism.otrub
end

function SWEP:PrimaryAttack()
	if CLIENT or self:GetChangeEnd() > 0 then return end

	local ply = self:GetOwner()
	if not self:CanChange(ply) then return end

	-- the suit has to match the suitcase
	if self:GetSuitTaken() ~= (ply.PoacherSuit ~= nil) then
		ply:Notify(ply.PoacherSuit and "I'm already wearing a suit." or "There is no suit inside.", 3, "poacher_suit", 0)

		return
	end

	self:SetChangeEnd(CurTime() + hg.Poacher.SuitChangeTime)
	self:EmitSound("snds_jack_gmod/equip" .. math.random(1, 5) .. ".wav", 50)
end

function SWEP:SecondaryAttack()
	if SERVER then self:SetChangeEnd(0) end
end

function SWEP:Holster()
	if SERVER then self:SetChangeEnd(0) end

	return true
end

function SWEP:OnDrop()
	self:SetChangeEnd(0)
end

function SWEP:Think()
	self:SetHold(self.HoldType)

	if CLIENT or self:GetChangeEnd() <= 0 then return end

	local ply = self:GetOwner()

	if not self:CanChange(ply) then
		self:SetChangeEnd(0)

		return
	end

	if self:GetChangeEnd() > CurTime() then return end
	self:SetChangeEnd(0)

	if self:GetSuitTaken() then
		if hg.Poacher.RemoveSuit(ply) then self:SetSuitTaken(false) end
	elseif hg.Poacher.WearSuit(ply) then
		self:SetSuitTaken(true)
	end

	self:EmitSound("snds_jack_gmod/equip" .. math.random(1, 5) .. ".wav", 50)
end

if CLIENT then
	function SWEP:DrawHUD()
		local changeEnd = self:GetChangeEnd()

		if changeEnd > 0 then
			local time = hg.Poacher.SuitChangeTime
			hg.Poacher.DrawProgress("Changing clothes...", 1 - (changeEnd - CurTime()) / time)

			return
		end

		draw.SimpleText(self:GetSuitTaken() and "LMB - take off the suit" or "LMB - put on the suit", "ZCity_Tiny", ScrW() * 0.5, ScrH() * 0.8, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
	end
end
