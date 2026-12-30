--; Connects Poacher to Z-City without editing its files.
--; This folder is loaded by lua/autorun/loader.lua of Z-City itself
local Poacher = hg.Poacher

-- models are included in this addon, but clients can't get them from the server's folder.
-- if the addon is published in the workshop, replace these ids with its own id
if SERVER then
	local hg_loadcontent = GetConVar("hg_loadcontent")

	if not hg_loadcontent or hg_loadcontent:GetBool() then
		resource.AddWorkshop("1720614156") -- monster boys, suit
		resource.AddWorkshop("864512618") -- bf4 knife pack, boot knife
		resource.AddWorkshop("2860779448") -- telescopic baton
	end

	-- own models of this addon are not in the workshop
	for _, name in ipairs({"cs_grenade", "c_cs_grenade", "sabotage_round"}) do
		for _, ext in ipairs({"mdl", "vvd", "phy", "dx90.vtx"}) do
			resource.AddSingleFile("models/poacher/" .. name .. "." .. ext)
		end
	end

	resource.AddSingleFile("materials/models/poacher/poacher_cs_grenade.vmt")
	resource.AddSingleFile("materials/models/poacher/poacher_cs_grenade.vtf")
	resource.AddSingleFile("materials/vgui/poacher/cs_grenade.png")
	resource.AddSingleFile("materials/vgui/poacher/sabotage_round.png")
end

local function warn(what)
	ErrorNoHalt("[Poacher] Can't find " .. what .. ", is Z-City updated? Some features will not work.\n")
end

--\\ Role
	local description = [[Hunts with traps, stamina and strong punches.
Can't use any firearms.
Has a boot knife and a telescopic baton.
Has 8 snares: they lift victims by the legs or hang them by the neck.
Has 8 tripwire guns with 12 gauge shells and a decoy that makes strange sounds.
Has 3 grenades with CS gas and is immune to it.
Has a suitcase with a combat suit: silent movement, fast attacks with bladed weapons, fast crouch walking, hidden identity, body armor and thermal goggles with night vision.
Always has the huntsman occupation: sees footprints.
Can skin bodies and ragdolled players: crouch and hold E + R.
In the suit becomes almost invisible after 5 seconds without movement, crouch walking doesn't break it.
For people who like to wait.]]

	local descriptionSoe = string.Replace(description, "Can't use any firearms.", "Can't use any firearms except his suppressed TOZ-106.")
	descriptionSoe = string.Replace(descriptionSoe, "Has 3 grenades with CS gas and is immune to it.", "Has 3 grenades with CS gas and is immune to it.\nHas 8 sabotage rounds: a gun loaded with it explodes and tears off both hands of the shooter.")

	local objective = "Hunt"

	local rolesByType = {
		["standard"] = "traitor_poacher",
		["soe"] = "traitor_poacher_soe",
	}

	function Poacher.AddRoles()
		local found = false

		for _, mode in pairs(zb and zb.modes or {}) do
			if not istable(mode.SubRoles) or not istable(mode.RoleChooseRoundTypes) then continue end

			for roundType, id in pairs(rolesByType) do
				local data = mode.RoleChooseRoundTypes[roundType]
				if not data or not data.Traitor then continue end

				found = true
				if data.Traitor[id] and mode.SubRoles[id] then continue end

				mode.SubRoles[id] = {
					Name = "Poacher",
					Description = roundType == "soe" and descriptionSoe or description,
					Objective = objective,
					SpawnFunction = function(ply) Poacher.Equip(ply, roundType) end,
				}
				data.Traitor[id] = true
			end
		end

		return found
	end
--//

--\\ Weapons
	-- wraps a method of the registered weapon, derived weapons get it too
	local function wrap(class, method, wrapper)
		local stored = weapons.GetStored(class)
		local old = stored and stored[method]

		if not isfunction(old) then
			warn(class .. ":" .. method)

			return
		end

		stored[method] = wrapper(old)
	end

	local attackTimes = {
		"AnimTime1", "WaitTime1", "AttackTime", "AttackTimeLength",
		"AnimTime2", "WaitTime2", "Attack2Time", "Attack2TimeLength",
	}

	-- attack reads all its timings at the start, so they are shortened only for that call
	local function fastAttack(old)
		return function(self, ...)
			local mul = Poacher.GetMeleeSpeedMul(self:GetOwner(), self)
			if mul == 1 or self.PoacherFastAttack then return old(self, ...) end

			local saved, args = {}, {...}
			self.PoacherFastAttack = true

			for _, key in ipairs(attackTimes) do
				saved[key] = self[key]
				if saved[key] then self[key] = saved[key] / mul end
			end

			ProtectedCall(function() old(self, unpack(args)) end)

			for key, value in pairs(saved) do self[key] = value end
			self.PoacherFastAttack = nil
		end
	end

	local function patchWeapons()
		wrap("weapon_melee", "PrimaryAttack", fastAttack)
		wrap("weapon_melee", "SecondaryAttack", fastAttack)

		if SERVER then
			wrap("weapon_melee", "Attack", function(old)
				return function(self, owner, ...)
					if not self.FirstAttackTick then
						hook.Run("HG_MeleeSwing", owner, self, self:GetAttackLength())
					end

					if not self.PoacherNoStamina or not owner.PoacherPerks or not owner.organism then return old(self, owner, ...) end

					-- swings of his own weapons are free for Poacher
					local stamina = owner.organism.stamina
					local subadd = stamina.subadd
					local trace = old(self, owner, ...)
					stamina.subadd = subadd

					return trace
				end
			end)
		end

		wrap("homigrad_base", "CanUse", function(old)
			return function(self, ...)
				local owner = self:GetOwner()
				if IsValid(owner) and owner:IsPlayer() and not Poacher.CanUseWeapon(owner, self) then return false end

				return old(self, ...)
			end
		end)

		-- picking up props in the suit is silent
		wrap("weapon_hands_sh", "SecondaryAttack", function(old)
			return function(self, ...)
				local owner = self:GetOwner()
				if not IsValid(owner) or not owner:GetNWBool("Poacher_Suit", false) then return old(self, ...) end

				local play, args = sound.Play, {...}

				sound.Play = function(name, ...)
					if name ~= "Flesh.ImpactSoft" then return play(name, ...) end
				end

				ProtectedCall(function() old(self, unpack(args)) end)
				sound.Play = play
			end
		end)
	end
--//

--\\ Boot knife can be poisoned, the list of allowed weapons is local
	local function findWhitelist(func, depth)
		if not isfunction(func) or not debug.getupvalue then return end

		for i = 1, 60 do
			local name, value = debug.getupvalue(func, i)
			if not name then return end
			if name == "whitelist" and istable(value) then return value end

			if depth > 0 and isfunction(value) then
				local found = findWhitelist(value, depth - 1)
				if found then return found end
			end
		end
	end

	local function patchPoison()
		local list

		if SERVER then
			list = findWhitelist(net.Receivers["choose_poison"], 0)
		else
			for _, func in pairs(weapons.GetStored("weapon_traitor_poison4") or {}) do
				list = findWhitelist(func, 1)
				if list then break end
			end
		end

		if list then
			list["weapon_traitor_bootknife"] = true
		else
			warn("poison whitelist")
		end
	end
--//

--\\ Silent footsteps
	local function patchFootsteps()
		local old = (hook.GetTable()["PlayerFootstep"] or {})["CustomFootstep2sad"]

		if not isfunction(old) then
			warn("footsteps hook")

			return
		end

		hook.Add("PlayerFootstep", "CustomFootstep2sad", function(ply, ...)
			if not ply:GetNWBool("Poacher_Suit", false) then return old(ply, ...) end
			if (ply.lastStepTime or 0) > CurTime() then return true end

			-- no sound, but other things like footprints still work
			ply.lastStepTime = CurTime() + 0.35
			hook.Run("HG_PlayerFootstep_Notify", ply, ...)

			return true
		end)
	end
--//

--\\ Weak push
	-- force that is applied to the player if he falls after the hit
	local function patchPush()
		local old = hg.AddForceRag

		if not isfunction(old) then
			warn("hg.AddForceRag")

			return
		end

		function hg.AddForceRag(ply, physbone, force, ...)
			local weak = Poacher.WeakPush
			if weak and weak.ent == ply and weak.time == CurTime() then force = force * weak.mul end

			return old(ply, physbone, force, ...)
		end
	end
--//

--\\ Armor of the suit can't be dropped or taken
	local function patchArmor()
		local old = hg.DropArmor

		if not isfunction(old) then
			warn("hg.DropArmor")

			return
		end

		function hg.DropArmor(ply, ...)
			if ply.PoacherSuit then return false end

			return old(ply, ...)
		end
	end

	if SERVER then
		-- called right after the armor was moved and before the sync, so just move it back
		hook.Add("ItemTransfer", "Poacher_Suit", function(ply, ent, placement, armor)
			if not ent.PoacherSuit or Poacher.SuitArmor[placement] ~= armor then return end

			ent.armors[placement] = armor
			ply.armors[placement] = nil
		end)
	end
--//

Poacher.OnReady("Poacher_Integration", function()
	if Poacher.Integrated then return end
	Poacher.Integrated = true

	if not Poacher.AddRoles() then warn("homicide roles") end

	MsgN("[Poacher] Version " .. Poacher.Version .. " started on the " .. (SERVER and "server" or "client"))

	patchWeapons()
	patchPoison()

	if SERVER then
		patchFootsteps()
		patchArmor()
		patchPush()
	end
end)
