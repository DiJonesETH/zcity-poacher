local Poacher = hg.Poacher

--\\ Perks
	function Poacher.Equip(ply, roundType)
		if not IsValid(ply) then return end

		ply.PoacherPerks = true
		ply:SetNWBool("Poacher_Perks", true)
		ply:SetNWBool("Poacher_NoFirearms", true)
		ply.MeleeDamageMul = Poacher.MeleeDamageMul
		ply.Profession = Poacher.Profession -- replaces the random one, sent to the client after that

		-- stamina.max is recalculated from range every organism tick
		local stamina = ply.organism.stamina
		stamina.range = Poacher.StaminaRange
		stamina.max = Poacher.StaminaRange
		stamina[1] = Poacher.StaminaRange

		ply:Give("weapon_traitor_bootknife")
		ply:Give("weapon_poacher_baton")
		ply:Give("weapon_traitor_poacher_suit")
		ply:Give("weapon_traitor_snare")
		ply:Give("weapon_traitor_tripgun")
		ply:Give("weapon_poacher_decoy")

		ply:Give("weapon_poacher_csgas")

		if roundType == "soe" then
			ply:Give("weapon_poacher_toz106")
			ply:Give("weapon_poacher_sabotage")
		end
	end

	function Poacher.Clear(ply)
		if ply.PoacherPerks then
			ply.PoacherPerks = nil
			ply:SetNWBool("Poacher_Perks", false)
			ply.MeleeDamageMul = nil
			ply:SetNWBool("Poacher_NoFirearms", false)
		end

		if ply.PoacherHidArmor then
			ply.PoacherHidArmor = nil
			ply:SetNetVar("HideArmorRender", false)
		end

		ply.PoacherSuit = nil
		ply:SetNWBool("Poacher_Suit", false)
	end

	hook.Add("PlayerSpawn", "Poacher_Clear", function(ply)
		if OverrideSpawn then return end -- getting up from ragdoll

		Poacher.Clear(ply)
	end)

	hook.Add("DoPlayerDeath", "Poacher_Clear", function(ply)
		-- armor stays hidden, this flag goes to the death ragdoll
		ply.PoacherSuit = nil
		ply:SetNWBool("Poacher_Suit", false)
	end)

	hook.Add("PlayerCanPickupWeapon", "Poacher_NoFirearms", function(ply, wep)
		if not Poacher.CanUseWeapon(ply, wep) then return false end
	end)
--//

--\\ Suit
	local function maskVoice(ply, armor, enable)
		local data = armor and hg.armor.face[armor]
		if not data or not data.voice_change then return end
		if not eightbit or not eightbit.EnableEffect then return end

		eightbit.EnableEffect(ply:UserID(), enable and eightbit.EFF_MASKVOICE or 0)
	end

	function Poacher.WearSuit(ply)
		if ply.PoacherSuit then return false end

		local armors = table.Copy(ply.armors or {})
		local stored = {
			Appearance = table.Copy(ply.CurAppearance or hg.Appearance.GetRandomAppearance()),
			PlayerName = ply:GetNWString("PlayerName", ""),
			HideArmor = ply:GetNetVar("HideArmorRender", false),
			Armors = armors,
		}

		local mdl = file.Exists(Poacher.SuitModel, "GAME") and Poacher.SuitModel or Poacher.SuitFallbackModel

		hg.Appearance.ForceApplyAppearance(ply, {
			AName = Poacher.SuitName,
			AModel = mdl,
			AColor = Poacher.SuitColor,
			AClothes = {},
			AAttachments = {},
		})

		for _, group in ipairs(ply:GetBodyGroups()) do
			local value = Poacher.SuitBodygroups[string.lower(group.name or "")]
			if value then ply:SetBodygroup(group.id, value) end
		end

		-- own armor goes to the suitcase with the clothes
		maskVoice(ply, armors["face"], false)
		ply.armors = table.Copy(Poacher.SuitArmor)
		ply.PoacherHidArmor = true
		ply:SetNetVar("HideArmorRender", true)
		ply:SyncArmor()

		ply.PoacherSuit = stored
		ply:SetNWBool("Poacher_Suit", true)

		return true
	end

	function Poacher.RemoveSuit(ply)
		local stored = ply.PoacherSuit
		if not stored then return false end

		ply.PoacherSuit = nil
		ply:SetNWBool("Poacher_Suit", false)

		hg.Appearance.ForceApplyAppearance(ply, stored.Appearance)
		ply:SetNWString("PlayerName", stored.PlayerName)

		ply:SetNWBool("NVG_Enabled", false)
		ply.armors = stored.Armors
		ply.PoacherHidArmor = nil
		ply:SetNetVar("HideArmorRender", stored.HideArmor)
		ply:SyncArmor()
		maskVoice(ply, stored.Armors["face"], true)

		return true
	end

	-- suit armor is a part of the suit
	hook.Add("CanEquipArmor", "Poacher_Suit", function(ply)
		if ply.PoacherSuit then return false end
	end)
--//

--\\ Silence
	local function setDoorSilent(door, time)
		door.PoacherSilentUntil = time
	end

	local function markDoor(ply, door)
		if not IsValid(door) or not hgIsDoor(door) then return end

		-- someone else uses the door - it makes noise again
		local time = ply.PoacherSuit and CurTime() + 8 or nil
		if not time and not door.PoacherSilentUntil then return end

		setDoorSilent(door, time)

		local master = door:GetInternalVariable("m_hMaster")
		if isentity(master) and IsValid(master) then setDoorSilent(master, time) end

		local slavename = door:GetInternalVariable("slavename")
		if isstring(slavename) and slavename ~= "" then
			for _, slave in ipairs(ents.FindByName(slavename)) do
				setDoorSilent(slave, time)
			end
		end

		for _, slave in ipairs(ents.FindByClass(door:GetClass())) do
			if slave:GetInternalVariable("m_hMaster") == door then setDoorSilent(slave, time) end
		end
	end

	hook.Add("KeyPress", "Poacher_SilentDoors", function(ply, key)
		if key ~= IN_USE or not ply:Alive() then return end

		local tr = hg.eyeTrace(ply, 100)
		if tr then markDoor(ply, tr.Entity) end
	end)

	hook.Add("PlayerUse", "Poacher_SilentDoors", function(ply, ent)
		if ply:KeyPressed(IN_USE) then markDoor(ply, ent) end
	end)

	hook.Add("PlayerPostThink", "Poacher_SilentProps", function(ply)
		if not ply.PoacherSuit then return end

		local ent, ent2 = ply:GetNetVar("carryent"), ply:GetNetVar("carryent2")
		if IsValid(ent) then ent.PoacherSilentUntil = CurTime() + 1.5 end
		if IsValid(ent2) then ent2.PoacherSilentUntil = CurTime() + 1.5 end
	end)

	hook.Add("EntityEmitSound", "Poacher_Silence", function(data)
		local ent = data.Entity
		if not IsValid(ent) then return end

		local silentUntil = ent.PoacherSilentUntil
		if silentUntil and silentUntil > CurTime() then
			-- carried bodies still can scream
			if hgIsDoor(ent) or string.find(string.lower(data.SoundName), "physics/", 1, true) then return false end
		end

		if ent:IsPlayer() and ent.PoacherSuit then
			local snd = string.lower(data.SoundName)
			if string.find(snd, "footstep", 1, true) or string.find(snd, "player/land", 1, true) then return false end
		end
	end)
--//

--\\ Traps
	Poacher.CutRadius = 12
	Poacher.CutReach = 75

	local cuttable = {"ent_poacher_snare", "ent_poacher_tripgun"}

	-- called from weapon_melee on every swing
	hook.Add("HG_MeleeSwing", "Poacher_CutWire", function(owner, wep, len)
		if not owner:IsPlayer() then return end

		local start = hg.eye(owner)
		if not isvector(start) then return end

		local endpos = start + owner:GetAimVector() * math.max(len, Poacher.CutReach)

		for _, class in ipairs(cuttable) do
			for _, ent in ipairs(ents.FindByClass(class)) do
				if not ent:CanBeCut(owner) then continue end

				local dist, _, point = Poacher.SegmentDistance(start, endpos, ent:GetWire())
				if dist > Poacher.CutRadius then continue end

				local tr = util.TraceLine({start = start, endpos = point, mask = MASK_SOLID_BRUSHONLY})
				if tr.Fraction < 0.9 then continue end

				ent:Cut(owner)

				return
			end
		end
	end)

	hook.Add("Should Fake Up", "Poacher_Snare", function(ply)
		local rag = ply.FakeRagdoll
		if IsValid(rag) and IsValid(rag.PoacherSnare) then return false end
	end)
--//
