--; Sabotage round: the gun explodes in hands after the next shot
hg.Poacher = hg.Poacher or {}
local Poacher = hg.Poacher

Poacher.SabotageRadius = 120
Poacher.SabotageDamage = 6 -- for others near the gun

-- based on homigrad_base, but don't shoot cartridges
local notFirearms = {
	["weapon_hg_crossbow"] = true,
	["weapon_hg_rpg"] = true,
	["weapon_hg_rebelrpg"] = true,
	["weapon_taser"] = true,
	["weapon_tranquilizer"] = true,
}

local limbHands = {
	["larm"] = "ValveBiped.Bip01_L_Hand",
	["rarm"] = "ValveBiped.Bip01_R_Hand",
}

function Poacher.CanSabotage(wep)
	if not IsValid(wep) or not wep:IsWeapon() or not wep.ishgwep or notFirearms[wep:GetClass()] then return false, "Aim at the firearm on the floor" end
	if IsValid(wep:GetOwner()) or IsValid(wep:GetParent()) or wep:GetNoDraw() then return false, "Aim at the firearm on the floor" end
	if wep:GetNWBool("Poacher_Sabotaged", false) then return false, "It's already sabotaged" end

	return true
end

if SERVER then
	function Poacher.Sabotage(wep, planter)
		wep.PoacherSabotage = planter
		wep:SetNWBool("Poacher_Sabotaged", true)
	end

	local function setNoHand(ent, limb, value)
		ent:SetNWBool("Poacher_NoHand_" .. limb, value)
	end

	-- limbs of Z-City are torn off at the elbow, here only the hand is gone.
	-- everything else (bleeding, tourniquets, not usable arms) works like with the whole forearm
	function Poacher.TearHand(ply, limb)
		local org = ply.organism
		if not org or org[limb .. "amputated"] then return end

		local hand = limbHands[limb]
		if not ply:LookupBone(hand) then return hg.organism.AmputateLimb(org, limb) end

		local old = {}
		for _, wound in pairs(org.wounds) do old[wound] = true end
		for _, wound in pairs(org.arterialwounds) do old[wound] = true end

		setNoHand(ply, limb, true)
		setNoHand(hg.GetCurrentCharacter(ply), limb, true)
		hg.organism.AmputateLimb(org, limb)

		-- move new wounds from the elbow to the wrist
		for _, wound in pairs(org.wounds) do
			if not old[wound] then wound[2], wound[4] = VectorRand(-1, 1), hand end
		end

		for _, wound in pairs(org.arterialwounds) do
			if not old[wound] then wound[2], wound[4] = Vector(0, 0, 0), hand end
		end

		ply:SetNetVar("wounds", org.wounds)
		ply:SetNetVar("arterialwounds", org.arterialwounds)
	end

	hook.Add("Ragdoll_Create", "Poacher_NoHands", function(ply, ragdoll)
		for limb in pairs(limbHands) do
			if ply:GetNWBool("Poacher_NoHand_" .. limb, false) then setNoHand(ragdoll, limb, true) end
		end
	end)

	hook.Add("PlayerSpawn", "Poacher_NoHands", function(ply)
		if OverrideSpawn then return end

		for limb in pairs(limbHands) do
			if ply:GetNWBool("Poacher_NoHand_" .. limb, false) then setNoHand(ply, limb, false) end
		end
	end)

	local sounds = {"m67/m67_detonate_01.wav", "m67/m67_detonate_02.wav", "m67/m67_detonate_03.wav"}

	local function hurtOthers(pos, victim, attacker, inflictor)
		for _, other in player.Iterator() do
			if other == victim or not other:Alive() or not other.organism then continue end

			local char = hg.GetCurrentCharacter(other)
			local target = char:WorldSpaceCenter()
			local dist = target:Distance(pos)
			if dist > Poacher.SabotageRadius then continue end
			if util.TraceLine({start = pos, endpos = target, mask = MASK_SOLID_BRUSHONLY}).Hit then continue end

			local dmgInfo = DamageInfo()
			dmgInfo:SetAttacker(attacker)
			dmgInfo:SetInflictor(inflictor)
			dmgInfo:SetDamage(Poacher.SabotageDamage * (1 - dist / Poacher.SabotageRadius))
			dmgInfo:SetDamageType(DMG_BLAST)
			dmgInfo:SetDamagePosition(pos)
			dmgInfo:SetDamageForce((target - pos):GetNormalized() * 500)
			char:TakeDamageInfo(dmgInfo)

			hg.ExplosionDisorientation(other, 3, 2)
		end
	end

	-- after the shot is finished, the weapon is still used in this call
	function Poacher.SabotageFired(wep)
		local planter = wep.PoacherSabotage
		if planter == nil then return end
		wep.PoacherSabotage = nil

		timer.Simple(0, function()
			if IsValid(wep) then Poacher.BlowUpWeapon(wep, planter) end
		end)
	end

	-- for weapons that shoot without PrimaryShoot of the base
	hook.Add("EntityFireBullets", "Poacher_Sabotage", function(ent)
		if ent.PoacherSabotage ~= nil then Poacher.SabotageFired(ent) end
	end)

	function Poacher.BlowUpWeapon(wep, planter)
		local ply = wep:GetOwner()
		ply = IsValid(ply) and ply:IsPlayer() and ply:Alive() and ply.organism and ply or nil

		local pos = wep:WorldSpaceCenter()

		if ply then
			local char = hg.GetCurrentCharacter(ply)
			local bone = char:LookupBone(limbHands.rarm)
			pos = bone and char:GetBonePosition(bone) or char:WorldSpaceCenter()
		end

		local attacker = IsValid(planter) and planter or IsValid(ply) and ply or game.GetWorld()

		ParticleEffect("pcf_jack_airsplode_small3", pos, -vector_up:Angle())
		EmitSound(sounds[math.random(#sounds)], pos, 0, CHAN_STATIC, 1, 95, 0, math.random(125, 140))
		util.ScreenShake(pos, 12, 100, 0.6, 400)
		hg.EmitAISound(pos, 512, 16, 8)

		hurtOthers(pos, ply, attacker, wep)

		if ply then
			if zb and attacker ~= ply and attacker:IsPlayer() then
				local dmgInfo = DamageInfo()
				dmgInfo:SetAttacker(attacker)
				dmgInfo:SetInflictor(wep)
				hook.Run("HomigradDamage", ply, dmgInfo, HITGROUP_RIGHTARM, hg.GetCurrentCharacter(ply), (zb.MaximumHarm or 10) * 0.5)
			end

			Poacher.TearHand(ply, "rarm")
			Poacher.TearHand(ply, "larm")
			hg.ExplosionDisorientation(ply, 5, 5)
			ply:SelectWeapon("weapon_hands_sh")
			hg.LightStunPlayer(ply, 2)
			ply:Notify("MY HANDS! WHERE ARE MY HANDS?!", 10, "poacher_sabotage", 0)
		end

		if IsValid(wep.fakeGun) and wep.RemoveFake then wep:RemoveFake() end
		wep:Remove()
	end
end

Poacher.OnReady("Poacher_Sabotage", function()
	if Poacher.SabotagePatched then return end
	Poacher.SabotagePatched = true

	if SERVER then
		local stored = weapons.GetStored("homigrad_base")
		local old = stored and stored.PrimaryShoot

		if not isfunction(old) then
			ErrorNoHalt("[Poacher] Can't find homigrad_base:PrimaryShoot, sabotage rounds will not work.\n")

			return
		end

		function stored:PrimaryShoot(...)
			old(self, ...)
			Poacher.SabotageFired(self)
		end

		return
	end

	local old = hg.GoreCalc

	if not isfunction(old) or not istable(hg.amputatedlimbs) then
		ErrorNoHalt("[Poacher] Can't find hg.GoreCalc, torn off hands will look like the whole forearm.\n")

		return
	end

	local stump

	local function drawStump(ent, hand)
		local bone = ent:LookupBone(hand)
		local matrix = bone and ent:GetBoneMatrix(bone)
		local arm = bone and ent:GetBoneMatrix(ent:GetBoneParent(bone))
		if not matrix or not arm then return end

		if not IsValid(stump) then
			stump = ClientsideModel("models/grub_nugget_small.mdl")
			if not IsValid(stump) then return end

			stump:SetNoDraw(true)
			stump:SetSubMaterial(0, "models/flesh")
			stump:SetModelScale(0.55)
		end

		local _, ang = LocalToWorld(vector_origin, Angle(0, 90, 0), vector_origin, arm:GetAngles())
		stump:SetRenderOrigin(matrix:GetTranslation())
		stump:SetRenderAngles(ang)
		stump:SetupBones()
		stump:DrawModel()
	end

	-- the function hides bones from this table, so for torn off hands it gets the hand instead of the forearm
	function hg.GoreCalc(ent, ply, ...)
		local limbs, saved = hg.amputatedlimbs

		for limb, hand in pairs(limbHands) do
			if ent:GetNWBool("Poacher_NoHand_" .. limb, false) and ent:LookupBone(hand) then
				saved = saved or {}
				saved[limb] = limbs[limb]
				limbs[limb] = hand
			end
		end

		if not saved then return old(ent, ply, ...) end

		local args = {...}
		ProtectedCall(function() old(ent, ply, unpack(args)) end)

		for limb, bone in pairs(saved) do limbs[limb] = bone end

		local org = ent.new_organism or ent.organism
		if not org then return end

		for limb in pairs(saved) do
			if org[limb .. "amputated"] then drawStump(ent, limbHands[limb]) end
		end
	end
end)
