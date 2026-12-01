/datum/unit_test/borg_tools
	priority = TEST_LONGER
	var/oldturftype
	var/turf/targetturf

/datum/unit_test/borg_tools/Run()
	var/mob/living/silicon/robot/ourborg = EASY_ALLOCATE()
	ourborg.model.transform_to(/obj/item/robot_model/engineering, TRUE, FALSE)
	targetturf = locate(ourborg.x + 1, ourborg.y, ourborg.z)
	oldturftype = targetturf.type
	var/obj/item/construction/rtd/borg/rtd = locate(/obj/item/construction/rtd/borg) in ourborg.model
	TEST_ASSERT_NOTNULL(rtd, "Engineering borg lacks an RTD module")
	targetturf.ChangeTurf(/turf/open/floor/plating)
	ourborg.activate_module(rtd)
	ourborg.select_module(1)
	TEST_ASSERT_NOTNULL(ourborg.module_active, "RTD module failed to activate")
	click_wrapper(ourborg, targetturf)
	rtd.selected_design.cost = 0.01
	sleep(0.02 SECONDS)
	TEST_ASSERT(!isplatingturf(targetturf), "Borg RTD was unable to place floor tiling")
	ourborg.deactivate_module(rtd)

	var/obj/item/construction/rcd/borg/rcd = locate(/obj/item/construction/rcd/borg) in ourborg.model
	TEST_ASSERT_NOTNULL(rcd, "Engineering borg lacks an RCD module")
	rcd.delay_mod = 0.01
	ourborg.activate_module(rcd)
	ourborg.select_module(1)
	TEST_ASSERT_NOTNULL(ourborg.module_active, "RCD module failed to activate")
	click_wrapper(ourborg, targetturf)
	sleep(0.02 SECONDS)
	TEST_ASSERT(iswallturf(targetturf), "Borg RCD was unable to create wall")
	ourborg.deactivate_module(rcd)

/datum/unit_test/borg_tools/Destroy()
	targetturf.ChangeTurf(oldturftype)
	return ..()

/datum/unit_test/borg_chassis_skins/Run()
	var/mob/living/silicon/robot/borg = allocate(__IMPLIED_TYPE__)
	borg.add_faction(ROLE_SYNDICATE)
	borg.model.transform_to(/obj/item/robot_model/saboteur, forced = TRUE, transform = FALSE)
	var/datum/action/choose_borg_skin/choice = locate() in borg.actions
	TEST_ASSERT_NOTNULL(choice, "A preset saboteur should be able to choose its chassis skin after spawning.")
	TEST_ASSERT(!choice.IsAvailable(), "An empty saboteur should not offer the NiKO choice yet.")
	TEST_ASSERT(!borg.model.apply_skin("Синдикат (мейл)"), "An unpiloted borg applied a subscription skin.")
	var/datum/client_interface/pilot = allocate(/datum/client_interface)
	borg.mock_client = pilot
	pilot.donator_level = DONATOR_TIER_2
	var/list/skins = borg.model.get_available_skins()
	TEST_ASSERT_EQUAL(length(skins), 1, "A T2 saboteur should have only its stock chassis.")
	TEST_ASSERT("Стандартный" in skins, "A T2 saboteur lost its stock chassis.")
	TEST_ASSERT(!choice.IsAvailable(), "A single stock chassis should not enable the skin action.")

	pilot.donator_level = DONATOR_TIER_3
	TEST_ASSERT(choice.IsAvailable(), "A T3 pilot entering a preset saboteur should be able to use its original skin action.")
	skins = borg.model.get_available_skins()
	TEST_ASSERT_EQUAL(length(skins), 2, "Syndicate borgs should choose between their stock and NiKO chassis.")
	TEST_ASSERT("Стандартный" in skins, "A Syndicate borg should retain its stock chassis.")
	var/list/syndicate_skin = skins["Синдикат (мейл)"]
	TEST_ASSERT_NOTNULL(syndicate_skin, "A Syndicate borg should be offered the Syndicate chassis.")
	TEST_ASSERT_EQUAL(syndicate_skin[SKIN_ICON_STATE], "syndicate_m", "The Syndicate choice should use its NiKO sprite.")
	borg.remove_faction(ROLE_SYNDICATE)
	TEST_ASSERT(!length(borg.model.get_available_skins()), "The saboteur module alone should not unlock a faction's chassis.")
	borg.add_faction(ROLE_NINJA)
	skins = borg.model.get_available_skins()
	TEST_ASSERT_EQUAL(length(skins), 2, "Hijacked borgs should choose between their stock and NiKO chassis.")
	TEST_ASSERT("Стандартный" in skins, "A hijacked borg should retain its stock chassis.")
	var/list/ninja_skin = skins["Ниндзя (мейл)"]
	TEST_ASSERT_NOTNULL(ninja_skin, "A ninja-controlled saboteur should be offered the ninja chassis.")
	TEST_ASSERT(!borg.model.apply_skin("Синдикат (мейл)"), "A T3 ninja should not be able to apply a Syndicate-only skin.")
	TEST_ASSERT(borg.model.apply_skin("Ниндзя (мейл)"), "A T3 ninja should be able to apply its NiKO skin.")

	var/obj/item/borg_chameleon/projector = locate() in borg.model.modules
	TEST_ASSERT_NOTNULL(projector, "The saboteur should have a chameleon projector.")
	TEST_ASSERT(choice.IsAvailable(), "The skin choice should be available before projection.")
	projector.activate(borg)
	borg.model.check_pilot_skin()
	TEST_ASSERT(!choice.IsAvailable(), "A disguised borg should not be able to change its chassis.")
	TEST_ASSERT_EQUAL(borg.icon_state, "engineer", "The projector should display the engineering disguise.")
	TEST_ASSERT_EQUAL(borg.icon, initial(borg.icon), "The disguise should use the standard engineering sprites.")
	TEST_ASSERT_EQUAL(borg.hat_offset["north"][2], -4, "The disguised borg should wear hats at the standard engineer's head height.")
	projector.deactivate(borg)
	TEST_ASSERT_EQUAL(borg.icon_state, "ninja_m", "Removing the disguise should restore the selected ninja chassis.")
	TEST_ASSERT_EQUAL(borg.icon, ninja_skin[SKIN_ICON], "Removing the disguise should restore the selected sprite file.")
	TEST_ASSERT(deep_compare_list(borg.hat_offset, ninja_skin[SKIN_HAT_OFFSET]), "Removing the disguise should restore the selected hat position.")

	projector.activate(borg)
	borg.mock_client = allocate(/datum/client_interface)
	borg.model.check_pilot_skin()
	TEST_ASSERT(projector.active && borg.icon_state == "engineer", "Changing pilots should preserve the active engineering disguise.")
	projector.deactivate(borg)
	TEST_ASSERT_EQUAL(borg.icon_state, initial(borg.model.cyborg_base_icon), "A new unsubscribed pilot inherited the previous pilot's NiKO under camouflage.")
	TEST_ASSERT_EQUAL(borg.icon, initial(borg.icon), "The new pilot should see the stock sprite file after camouflage ends.")

	borg.model.transform_to(/obj/item/robot_model/security, forced = TRUE, transform = FALSE)
	TEST_ASSERT(QDELETED(choice), "Removing a chassis should remove its outstanding skin choice.")
	TEST_ASSERT_EQUAL(borg.icon, initial(borg.icon), "Installing a stock chassis should reset the sprite file.")
	choice = locate() in borg.actions
	TEST_ASSERT_NOTNULL(choice, "A preset security borg should still be able to select a security skin.")

/datum/unit_test/station_borg_chassis_skins/Run()
	var/mob/living/silicon/robot/borg = allocate(__IMPLIED_TYPE__)
	var/datum/client_interface/pilot = allocate(/datum/client_interface)
	borg.mock_client = pilot
	var/list/station_models = list(
		/obj/item/robot_model/engineering = list("engineering_m"),
		/obj/item/robot_model/janitor = list(),
		/obj/item/robot_model/medical = list("medical_m"),
		/obj/item/robot_model/peacekeeper = list("peacekeeper_m"),
		/obj/item/robot_model/security = list("security_m"),
		/obj/item/robot_model/service = list("service_m"),
		/obj/item/robot_model/miner = list("miner_m", "cargo_m"),
	)
	for(var/model_type in station_models)
		borg.model.transform_to(model_type, forced = TRUE, transform = FALSE)
		var/datum/action/choose_borg_skin/choice = locate() in borg.actions
		TEST_ASSERT_NOTNULL(choice, "A preset [model_type] should offer the same chassis choices as a player-selected model.")
		pilot.donator_level = DONATOR_TIER_2
		var/list/free_skins = borg.model.get_available_skins()
		if(model_type == /obj/item/robot_model/service)
			TEST_ASSERT(borg.model.apply_skin("Waitress"), "The stock waitress should remain available below T3.")
			TEST_ASSERT_EQUAL(borg.model.cyborg_base_icon, "service_f", "The waitress should use the stock service_f state.")
			TEST_ASSERT(borg.model.apply_skin("Butler"), "The stock butler should remain available below T3.")
			TEST_ASSERT_EQUAL(borg.model.cyborg_base_icon, "service_m", "The butler should use the stock service_m state.")
			TEST_ASSERT_EQUAL(borg.model.cyborg_icon, 'modular_bandastation/borgs/icons/robots.dmi', "The butler and NiKO share a state name but use different sprite files.")
			pilot.donator_level = DONATOR_TIER_3
			TEST_ASSERT(borg.model.apply_skin("Сервис (мейл)"), "The T3 pilot should be able to equip the service NiKO.")
			pilot.donator_level = DONATOR_TIER_2
			borg.model.check_pilot_skin()
			borg.regenerate_icons()
			TEST_ASSERT_EQUAL(borg.icon, 'modular_bandastation/borgs/icons/robots.dmi', "Revoking service NiKO should restore the Butler sprite file.")
			TEST_ASSERT_EQUAL(borg.icon_state, "service_m", "Revoking service NiKO should restore the Butler chassis.")
			TEST_ASSERT_EQUAL(borg.model.special_light_key, "service", "The stock Butler uses the shared service light states.")
			for(var/suffix in list("_e", "_l", "_e_r"))
				var/light_state = "[borg.model.special_light_key][suffix]"
				TEST_ASSERT(light_state in icon_states(borg.icon), "The restored Butler is missing the [light_state] layer.")
		pilot.donator_level = DONATOR_TIER_3
		var/list/skins = borg.model.get_available_skins()
		var/list/humanoid_states = list()
		for(var/label in skins)
			var/list/details = skins[label]
			if(details[SKIN_ICON] == 'modular_bandastation/borgs/icons/humanoid_borgs.dmi')
				humanoid_states += details[SKIN_ICON_STATE]
				TEST_ASSERT(!(label in free_skins), "[model_type] offers the NiKO skin [label] below T3.")
			else
				TEST_ASSERT(label in free_skins, "[model_type] hides the stock skin [label] below T3.")
		TEST_ASSERT_EQUAL(length(humanoid_states), length(station_models[model_type]), "[model_type] offers the wrong number of humanoid chassis.")
		TEST_ASSERT(!length(station_models[model_type] - humanoid_states), "[model_type] lacks an expected humanoid chassis.")

	var/obj/item/robot_model/miner/miner = borg.model
	TEST_ASSERT(miner.apply_skin("Lavaland"), "The stock mining skin should apply.")
	pilot.donator_level = DONATOR_TIER_2
	TEST_ASSERT(!miner.apply_skin("Карго (мейл)"), "A cargo choice seen at T3 still applied after the pilot dropped to T2.")
	TEST_ASSERT_EQUAL(miner.cyborg_base_icon, "miner", "A rejected cargo skin changed the active chassis.")
	TEST_ASSERT_EQUAL(miner.special_light_key, "miner", "A rejected cargo skin changed the stock eye lights.")
	pilot.donator_level = DONATOR_TIER_4
	TEST_ASSERT(miner.apply_skin("Карго (мейл)"), "A higher subscription tier should be able to apply the NiKO cargo skin.")
	TEST_ASSERT_EQUAL(miner.cyborg_base_icon, "cargo_m", "The cargo choice applied the wrong NiKO chassis.")
	TEST_ASSERT_NULL(miner.special_light_key, "The cargo chassis should use its own eye and lamp states after switching from a Lavaland skin.")
	pilot.donator_level = DONATOR_TIER_2
	miner.check_pilot_skin()
	TEST_ASSERT_EQUAL(miner.cyborg_base_icon, initial(miner.cyborg_base_icon), "Pilot validation should reset an unsubscribed pilot's installed NiKO.")
	TEST_ASSERT_EQUAL(borg.icon, 'modular_bandastation/borgs/icons/robots.dmi', "Pilot validation should restore the Lavaland sprite file.")
	TEST_ASSERT_EQUAL(miner.special_light_key, "miner", "Pilot validation should restore the Lavaland light states.")
	TEST_ASSERT(miner.apply_skin("Lavaland"), "The stock mining skin should remain available below T3.")
	TEST_ASSERT(islist(miner.hat_offset) && islist(miner.hat_offset["north"]), "The stock miner hat position must contain directional coordinates.")
	TEST_ASSERT_EQUAL(miner.hat_offset["north"][2], 0, "Switching back to the standard miner should restore its original hat height.")

