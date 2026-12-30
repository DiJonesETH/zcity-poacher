if SERVER then AddCSLuaFile() end
SWEP.Base = "weapon_base"
SWEP.PrintName = "Trap Base"
SWEP.Category = "ZCity Other"
SWEP.Spawnable = false
SWEP.AdminOnly = false
SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "none"
SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"
SWEP.HoldType = "slam"
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false
SWEP.Slot = 4
SWEP.SlotPos = 5
SWEP.ViewModel = ""
SWEP.WorldModel = "models/props_c17/tools_pliers01a.mdl"
SWEP.DrawAmmo = false
SWEP.DrawCrosshair = false
SWEP.WorkWithFake = false

SWEP.ModelScale = 0.6
SWEP.offsetVec = Vector(4, -1.6, 0)
SWEP.offsetAng = Angle(0, 90, 0)

SWEP.TrapAmount = 1
SWEP.PlantTime = 1.5
SWEP.PlantReach = 90
SWEP.ModeNames = {"Default"}

-- shared, returns placement table or nil and the reason
function SWEP:FindPlacement(ply)
	return nil, "Can't place here"
end

function SWEP:CreateTrap(ply, place)
end

function SWEP:DrawPlacement(place)
end

function SWEP:SetupDataTables()
	self:NetworkVar("Int", 0, "Uses")
	self:NetworkVar("Int", 1, "Mode")
	self:NetworkVar("Float", 0, "PlantStart")
end

function SWEP:Initialize()
	self:SetHoldType(self.HoldType)

	if SERVER then
		self:SetUses(self.TrapAmount)
		self:SetMode(1)
	end
end

function SWEP:PrimaryAttack()
end

function SWEP:SecondaryAttack()
	if CLIENT or #self.ModeNames < 2 or self:GetPlantStart() > 0 then return end

	self:SetMode(self:GetMode() % #self.ModeNames + 1)
end

function SWEP:Reload()
end

function SWEP:Holster()
	if SERVER then self:SetPlantStart(0) end

	return true
end

function SWEP:OnDrop()
	self:SetPlantStart(0)
end

function SWEP:Think()
	self:SetHoldType(self.HoldType)

	if SERVER then self:PlantThink() end
end

-- can't be used in ragdoll and while getting up
function SWEP:CanPlant(ply)
	local org = ply.organism

	return ply:Alive() and not ply:InVehicle() and not hg.Poacher.IsRagdolled(ply) and org and org.canmove and not org.otrub
end

function SWEP:PlantThink()
	local ply = self:GetOwner()
	local place

	if ply:KeyDown(IN_ATTACK) and self:CanPlant(ply) and (self.NextPlant or 0) < CurTime() then
		place = self:FindPlacement(ply)
	end

	if not place then
		if self:GetPlantStart() > 0 then self:SetPlantStart(0) end

		return
	end

	-- aimed at the other place, start again
	if self:GetPlantStart() == 0 or not self.PlantPos or self.PlantPos:DistToSqr(place.pos) > 400 then
		self.PlantPos = place.pos
		self:SetPlantStart(CurTime())

		return
	end

	if CurTime() - self:GetPlantStart() < self.PlantTime then return end

	self:SetPlantStart(0)
	self.NextPlant = CurTime() + 0.5
	self:CreateTrap(ply, place)
	self:SetUses(self:GetUses() - 1)

	if self:GetUses() <= 0 then
		ply:SelectWeapon("weapon_hands_sh")
		self:Remove()
	end
end

if SERVER then return end

function SWEP:DrawWorldModel()
	self.model = IsValid(self.model) and self.model or ClientsideModel(self.WorldModel)

	local model, owner = self.model, self:GetOwner()
	if not IsValid(model) then return end

	model:SetNoDraw(true)
	model:SetModelScale(self.ModelScale)

	if IsValid(owner) then
		local bone = owner:LookupBone("ValveBiped.Bip01_R_Hand")
		local matrix = bone and owner:GetBoneMatrix(bone)
		if not matrix then return end

		local pos, ang = LocalToWorld(self.offsetVec, self.offsetAng, matrix:GetTranslation(), matrix:GetAngles())
		model:SetPos(pos)
		model:SetAngles(ang)
		model:SetupBones()
	else
		model:SetPos(self:GetPos())
		model:SetAngles(self:GetAngles())
	end

	model:DrawModel()
end

function SWEP:OnRemove()
	if IsValid(self.model) then self.model:Remove() end
end

local color_hint, color_bad = Color(190, 190, 190), Color(200, 60, 60)

function SWEP:DrawHUD()
	local ply = self:GetOwner()
	if not IsValid(ply) or hg.Poacher.IsRagdolled(ply) then return end

	local x, y = ScrW() * 0.5, ScrH() * 0.8
	local place, reason = self:FindPlacement(ply)

	draw.SimpleText(self.PrintName .. " x" .. self:GetUses(), "ZCity_Tiny", x, y, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)

	if #self.ModeNames > 1 then
		draw.SimpleText("RMB - mode: " .. (self.ModeNames[self:GetMode()] or ""), "ZCity_Tiny", x, y + 4, color_hint, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
	end

	if not place then
		draw.SimpleText(reason or "", "ZCity_Tiny", x, ScrH() * 0.6, color_bad, TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)

		return
	end

	cam.Start3D()
		self:DrawPlacement(place)
	cam.End3D()

	local start = self:GetPlantStart()

	if start > 0 then
		hg.Poacher.DrawProgress("Placing...", (CurTime() - start) / self.PlantTime)
	else
		draw.SimpleText("Hold LMB to place", "ZCity_Tiny", x, ScrH() * 0.6, color_hint, TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
	end
end
