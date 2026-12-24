--; Skinning of bodies and ragdolled players
local Poacher = hg.Poacher

local GRACE = 0.4 -- aim can be lost for this time

local function stop(ply)
	if not ply.PoacherSkin then return end

	ply.PoacherSkin = nil
	ply:SetNWFloat("Poacher_SkinStart", 0)
end

local function canSkin(ply, rag)
	-- "override" - player already got up, this ragdoll will be removed soon
	if not IsValid(rag) or rag.PoacherSkinned or rag.override then return false end

	return hg.RagdollOwner(rag) ~= ply
end

local function bloodEffect(rag, pos)
	rag:EmitSound("physics/flesh/flesh_squishy_impact_hard" .. math.random(1, 4) .. ".wav", 60, math.random(85, 100))

	local effect = EffectData()
	effect:SetOrigin(pos)
	util.Effect("BloodImpact", effect, true, true)
	util.Decal("Blood", pos, pos - Vector(0, 0, 80), rag)
end

local function getBodyPos(rag)
	local bone = rag:TranslateBoneToPhysBone(rag:LookupBone("ValveBiped.Bip01_Pelvis"))
	local phys = bone >= 0 and rag:GetPhysicsObjectNum(bone) or rag:GetPhysicsObject()

	return IsValid(phys) and phys:GetPos() or rag:GetPos()
end

-- lifts the body by the legs, it stays on the ground if there is no suitable ceiling
function Poacher.HangBody(ply, rag)
	if IsValid(rag.PoacherSnare) then return false end -- already hanging

	local pos = getBodyPos(rag)
	local ceiling = util.TraceLine({start = pos, endpos = pos + Vector(0, 0, 1000), mask = MASK_SOLID_BRUSHONLY})
	local floor = util.TraceLine({start = pos, endpos = pos - Vector(0, 0, 1000), mask = MASK_SOLID_BRUSHONLY})

	if ceiling.StartSolid or not Poacher.CheckSnare(ceiling, floor) then return false end

	local snare = ents.Create("ent_poacher_snare")
	snare:SetPos(ceiling.HitPos + ceiling.HitNormal * 0.5)
	snare:SetFloor(floor.HitPos)
	snare:SetNeck(false)
	snare:SetPlanter(ply)
	snare:Spawn()
	snare.DropIfStuck = true

	if snare:Catch(rag, rag.organism) then return true end

	snare:Remove()

	return false
end

function Poacher.SkinBody(ply, rag)
	rag.PoacherSkinned = true

	local victim = hg.RagdollOwner(rag)

	if victim and victim:Alive() then
		if zb then
			local dmgInfo = DamageInfo()
			dmgInfo:SetAttacker(ply)
			dmgInfo:SetInflictor(ply)
			hook.Run("HomigradDamage", victim, dmgInfo, HITGROUP_CHEST, rag, zb.MaximumHarm or 10)
		end

		victim:Kill()
	end

	if not IsValid(rag) then return end

	rag:SetNWBool("Poacher_Skinned", true)
	rag:SetNWString("PlayerName", Poacher.SkinName)
	rag:SetNetVar("Accessories", "")
	rag:SetSubMaterial()
	rag:SetMaterial(Poacher.SkinMaterial)
	rag:EmitSound("physics/flesh/flesh_bloody_break.wav", 65, 90)

	Poacher.HangBody(ply, rag)
end

hook.Add("PlayerPostThink", "Poacher_Skinning", function(ply)
	if not ply.PoacherPerks then return end

	local org = ply.organism

	if not ply:Alive() or IsValid(ply.FakeRagdoll) or not org or org.otrub or not org.canmove
	or not ply:KeyDown(IN_USE) or not ply:KeyDown(IN_RELOAD) then
		stop(ply)

		return
	end

	local target = Poacher.GetSkinTarget(ply)
	local skin = ply.PoacherSkin

	if not skin then
		if target and canSkin(ply, target) then
			ply.PoacherSkin = {rag = target, start = CurTime(), seen = CurTime(), sound = 0}
			ply:SetNWFloat("Poacher_SkinStart", CurTime())
		end

		return
	end

	if target == skin.rag then skin.seen = CurTime() end

	if not canSkin(ply, skin.rag) or not ply:Crouching() or CurTime() - skin.seen > GRACE then
		stop(ply)

		return
	end

	if skin.sound < CurTime() then
		skin.sound = CurTime() + 0.9
		bloodEffect(skin.rag, getBodyPos(skin.rag))
	end

	if CurTime() - skin.start < Poacher.SkinTime then return end

	stop(ply)
	Poacher.SkinBody(ply, skin.rag)
end)

hook.Add("DoPlayerDeath", "Poacher_Skinning", stop)
