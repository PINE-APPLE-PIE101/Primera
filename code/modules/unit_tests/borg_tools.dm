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

/// Inspect the rendered visor and emissive mask, including their multiz offsets.
/datum/unit_test/borg_eye_lights/proc/check_layers(mob/living/silicon/robot/borg, light_key, expected_suffix)
	var/list/planes = list()
	for(var/mutable_appearance/overlay as anything in borg.overlays)
		if(overlay.icon_state != "[light_key]_e" && overlay.icon_state != "[light_key]_l" && overlay.icon_state != "[light_key]_e_r")
			continue
		TEST_ASSERT_EQUAL(overlay.icon_state, "[light_key][expected_suffix]", "Unexpected visor state on [borg.icon_state].")
		TEST_ASSERT_EQUAL(overlay.icon, borg.icon, "The visor uses another chassis's sprites.")
		planes += overlay.plane
	if(isnull(expected_suffix))
		TEST_ASSERT_EQUAL(length(planes), 0, "Hidden eyes left a visor or an emissive mask.")
		return
	var/eye_plane = FLOAT_PLANE
	if(!borg.has_niko_chassis() || expected_suffix == "_e_r")
		eye_plane = MUTATE_PLANE(expected_suffix == "_l" ? ABOVE_LIGHTING_PLANE : ABOVE_GAME_PLANE, borg)
	TEST_ASSERT(eye_plane in planes, "The visor is on the wrong plane.")
	if(expected_suffix != "_e_r")
		TEST_ASSERT_EQUAL(length(planes), 2, "Expected both a visor and an emissive mask for [light_key][expected_suffix].")
		TEST_ASSERT(MUTATE_PLANE(EMISSIVE_PLANE, borg) in planes, "The emissive mask is on the wrong plane.")

/datum/unit_test/borg_eye_lights/Run()
	var/mob/living/silicon/robot/borg = allocate(__IMPLIED_TYPE__)
	var/datum/computer_file/program/robotact/program = borg.modularInterface.get_robotact()
	var/datum/tgui/ui = allocate(/datum/tgui, borg, borg.modularInterface, "NtosRobotact")
	ui.status = UI_INTERACTIVE
	var/light_key = borg.model.special_light_key || borg.model.cyborg_base_icon
	check_layers(borg, light_key, "_e")
	var/datum/client_interface/pilot = allocate(/datum/client_interface)
	borg.mock_client = pilot
	borg.model.transform_to(/obj/item/robot_model/service, forced = TRUE, transform = FALSE)
	pilot.donator_level = DONATOR_TIER_3
	TEST_ASSERT(borg.model.apply_skin("Сервис (мейл)"), "The NiKO service skin could not be selected on [borg.model.type].")
	borg.icon = borg.model.cyborg_icon
	borg.update_icons()
	light_key = borg.model.cyborg_base_icon
	check_layers(borg, light_key, "_e")
	ui.status = UI_DISABLED
	program.ui_act("toggleEyeLights", list(), ui, ui.state)
	TEST_ASSERT(borg.eye_lights_enabled, "An inactive RoboTact window toggled the eyes.")
	ui.status = UI_INTERACTIVE
	program.ui_act("toggleEyeLights", list(), ui, ui.state)
	var/list/data = program.ui_data(borg)
	TEST_ASSERT_EQUAL(data["eyeLights"], FALSE, "RoboTact did not report the hidden eyes.")
	check_layers(borg, light_key, null)

	var/turf/start = get_turf(borg)
	var/turf/destination
	for(var/other_z in 1 to world.maxz)
		if(other_z != start.z)
			destination = locate(start.x, start.y, other_z)
			if(GET_TURF_PLANE_OFFSET(start) != GET_TURF_PLANE_OFFSET(destination))
				break
	TEST_ASSERT_NOTNULL(destination, "Expected another z level for the visor test.")
	borg.forceMove(destination)
	check_layers(borg, light_key, null)
	borg.modularInterface.toggle_flashlight(borg)
	TEST_ASSERT(borg.eye_lights_enabled && borg.lamp_enabled && borg.light_on, "The tablet headlamp did not restore the eyes.")
	check_layers(borg, light_key, "_l")
	borg.forceMove(start)
	check_layers(borg, light_key, "_l")

	COOLDOWN_START(borg, disabled_time, 10 SECONDS)
	program.ui_act("toggleEyeLights", list(), ui, ui.state)
	TEST_ASSERT(borg.eye_lights_enabled && borg.lamp_enabled && borg.light_on, "Disrupted controls switched the working lamp off.")
	COOLDOWN_RESET(borg, disabled_time)
	program.ui_act("toggleEyeLights", list(), ui, ui.state)
	TEST_ASSERT(!borg.lamp_enabled && !borg.light_on, "Hiding the eyes left the headlamp on.")
	check_layers(borg, light_key, null)
	borg.lamp_doom = TRUE
	borg.toggle_headlamp(update_color = TRUE)
	program.ui_act("toggleEyeLights", list(), ui, ui.state)
	TEST_ASSERT(borg.eye_lights_enabled && borg.light_on && borg.light_color == COLOR_RED, "Doomsday should force red lighting even when the eyes had been disabled.")
	check_layers(borg, light_key, "_l")

	borg.lamp_doom = FALSE
	borg.toggle_headlamp(turn_off = TRUE)
	borg.cell.use(borg.cell.charge, force = TRUE)
	borg.handle_robot_cell(1)
	check_layers(borg, light_key, null)
	borg.cell.give(borg.cell.maxcharge)
	borg.handle_robot_cell(1)
	check_layers(borg, light_key, "_e")
	borg.SetParalyzed(2 SECONDS, ignore_canstun = TRUE)
	check_layers(borg, light_key, null)
	borg.death()
	if(borg.eye_lights)
		borg.flash_headlamp()
	borg.flash_headlamp()
	check_layers(borg, light_key, "_e_r")
	borg.forceMove(destination)
	check_layers(borg, light_key, "_e_r")
	borg.flash_headlamp()
	borg.forceMove(start)
	check_layers(borg, light_key, null)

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

/datum/unit_test/niko_standby
	priority = TEST_LONGER

/// Wait for a range so the assertion does not depend on running in the same tick as the timer.
/datum/unit_test/niko_standby/proc/wait_for_step(mob/living/silicon/robot/borg, minimum, maximum)
	var/deadline = world.time + 5 SECONDS
	while(world.time < deadline && (borg.niko_standby_step < minimum || borg.niko_standby_step > maximum))
		sleep(world.tick_lag)
	return borg.niko_standby_step >= minimum && borg.niko_standby_step <= maximum

/// Check the same signal that handles the pilot's directional input before a step or thruster pulse.
/datum/unit_test/niko_standby/proc/pilot_step_blocked(mob/living/silicon/robot/borg)
	return SEND_SIGNAL(borg, COMSIG_MOB_CLIENT_PRE_LIVING_MOVE, get_step(borg, NORTH), NORTH) & COMSIG_MOB_CLIENT_BLOCK_PRE_LIVING_MOVE

/// An unpowered borg can still have a cached eye appearance. Only its installed overlays are visible.
/datum/unit_test/niko_standby/proc/visible_optics(mob/living/silicon/robot/borg)
	for(var/mutable_appearance/overlay as anything in borg.overlays)
		if(findtext(overlay.icon_state, "ninja_m") == 1)
			return overlay.icon_state
	return null

/datum/unit_test/niko_standby/Run()
	var/mob/living/silicon/robot/borg = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/client_interface/pilot = allocate(/datum/client_interface)
	borg.mock_client = pilot
	borg.add_faction(ROLE_NINJA)
	borg.model.transform_to(/obj/item/robot_model/saboteur, forced = TRUE, transform = FALSE)
	pilot.donator_level = DONATOR_TIER_2
	TEST_ASSERT(!borg.model.apply_skin("Ниндзя (мейл)"), "The T2 pilot equipped the NiKO skin.")
	borg.update_icons()
	TEST_ASSERT_NULL(borg.niko_standby_action, "A stock borg received the NiKO action.")

	pilot.donator_level = DONATOR_TIER_3
	TEST_ASSERT(borg.model.apply_skin("Ниндзя (мейл)"), "The T3 pilot could not equip the ninja NiKO skin.")
	borg.icon = borg.model.cyborg_icon
	borg.hat_offset = borg.model.hat_offset
	borg.update_icons()
	var/datum/action/niko_standby/action = borg.niko_standby_action
	TEST_ASSERT_NOTNULL(action, "Equipping NiKO did not grant the standby action.")
	TEST_ASSERT(action in borg.actions, "The standby action was not granted to the borg.")
	borg.place_on_head(allocate(/obj/item/clothing/head/beret))
	TEST_ASSERT(action.Trigger(borg), "The standby button failed to start the descent.")
	TEST_ASSERT(!(borg.mobility_flags & MOBILITY_MOVE), "The resting borg still has voluntary mobility.")
	TEST_ASSERT(pilot_step_blocked(borg), "A pilot could move before the first kneeling frame.")
	TEST_ASSERT(wait_for_step(borg, 2, 9), "The descent never reached an intermediate pose.")
	var/step_before_turn = borg.niko_standby_step
	borg.opened = TRUE
	borg.wiresexposed = TRUE
	borg.setDir(EAST)
	borg.update_icons()
	TEST_ASSERT_EQUAL(borg.niko_standby_step, step_before_turn, "Turning or redrawing restarted the descent.")
	TEST_ASSERT_EQUAL(borg.icon_state, "ninja_m_kneel[step_before_turn]", "A redraw replaced the moving chassis with its standing state.")
	TEST_ASSERT_EQUAL(borg.eye_lights?.icon_state, "ninja_m_kneel[step_before_turn]_e", "The visor did not follow the lowering head.")
	TEST_ASSERT_EQUAL(borg.hat_overlay?.pixel_z, borg.model.hat_offset["east"][2] - step_before_turn, "The hat did not follow the turned and lowered head.")
	TEST_ASSERT_EQUAL(borg.niko_standby_action, action, "A redraw replaced the player's standby action.")
	var/panel_offset
	for(var/mutable_appearance/overlay as anything in borg.overlays)
		if(overlay.icon_state == "ov-opencover +w")
			panel_offset = overlay.pixel_z
			break
	TEST_ASSERT_EQUAL(panel_offset, -step_before_turn, "The exposed wires did not follow the lowering torso.")
	borg.opened = FALSE
	borg.wiresexposed = FALSE

	var/deadline = world.time + 5 SECONDS
	UNTIL(borg.eye_lights?.icon_state == "ninja_m_standby_e" || world.time >= deadline)
	TEST_ASSERT_EQUAL(borg.niko_standby_step, 10, "The visor went dark before the borg reached the ground.")
	TEST_ASSERT_EQUAL(borg.eye_lights?.icon_state, "ninja_m_standby_e", "The visor did not go dark after landing.")
	TEST_ASSERT(pilot_step_blocked(borg), "A seated pilot could take a step.")
	TEST_ASSERT(SEND_SIGNAL(borg, COMSIG_LADDER_TRAVEL) & LADDER_TRAVEL_BLOCK, "A seated pilot could climb a ladder.")
	TEST_ASSERT(SEND_SIGNAL(borg, COMSIG_KB_MOVEMENT_ZLEVEL_MOVEUP_DOWN) & COMSIG_KB_ACTIVATED, "A seated pilot could move up a level.")
	TEST_ASSERT(SEND_SIGNAL(borg, COMSIG_KB_MOVEMENT_ZLEVEL_MOVEDOWN_DOWN) & COMSIG_KB_ACTIVATED, "A seated pilot could move down a level.")
	var/turf/destination = get_step(run_loc_floor_bottom_left, NORTH)
	borg.forceMove(destination)
	TEST_ASSERT_EQUAL(borg.loc, destination, "External movement could not relocate the seated borg.")
	TEST_ASSERT(borg.niko_standby_requested && borg.niko_standby_step == 10, "External movement woke the seated borg.")
	borg.toggle_eye_lights(FALSE)
	borg.toggle_headlamp()
	TEST_ASSERT(borg.eye_lights_enabled && borg.niko_standby_step == 10, "Restoring the headlamp woke the kneeling NiKO.")
	TEST_ASSERT_EQUAL(borg.eye_lights?.icon_state, "ninja_m_standby_l", "The lamp on the kneeling borg used the wrong pose.")
	borg.toggle_headlamp(TRUE)
	TEST_ASSERT_EQUAL(borg.eye_lights?.icon_state, "ninja_m_standby_e", "Turning off the lamp lit the visor or woke the borg.")

	var/mob/living/carbon/human/consistent/technician = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/stock_parts/power_store/cell = borg.cell
	borg.opened = TRUE
	borg.attack_hand(technician, list())
	TEST_ASSERT_NULL(borg.cell, "The technician did not remove the cell through the open cover.")
	TEST_ASSERT_EQUAL(technician.get_active_held_item(), cell, "The removed cell did not reach the technician's hand.")
	TEST_ASSERT(borg.niko_standby_requested && borg.icon_state == "ninja_m_kneel10", "Removing the cell woke the seated borg.")
	TEST_ASSERT_NULL(visible_optics(borg), "Removing the cell left the eye overlay visible.")
	borg.handle_robot_cell(SSMOBS_DT)
	TEST_ASSERT_EQUAL(borg.item_interaction(technician, cell, list()), ITEM_INTERACT_SUCCESS, "The technician could not reinstall the cell.")
	TEST_ASSERT_EQUAL(borg.cell, cell, "The reinstalled cell was not connected.")
	borg.handle_robot_cell(SSMOBS_DT)
	TEST_ASSERT(borg.niko_standby_requested && borg.icon_state == "ninja_m_kneel10", "Reinstalling a charged cell woke the seated borg.")
	TEST_ASSERT_EQUAL(visible_optics(borg), "ninja_m_standby_e", "Restoring power did not restore the seated optics with their visor dark.")
	borg.opened = FALSE

	cell.use(cell.charge, force = TRUE)
	borg.handle_robot_cell(SSMOBS_DT)
	TEST_ASSERT(borg.low_power_mode && borg.niko_standby_requested && borg.icon_state == "ninja_m_kneel10", "A depleted cell cleared the standby request or pose.")
	TEST_ASSERT_NULL(visible_optics(borg), "A depleted cell left the eye overlay visible.")
	borg.toggle_resting()
	TEST_ASSERT(!borg.niko_standby_requested, "The REST key could not leave standby without power.")
	TEST_ASSERT(wait_for_step(borg, 2, 9), "Waking from standby skipped the rise.")
	TEST_ASSERT(pilot_step_blocked(borg), "A pilot could walk during the rise.")
	TEST_ASSERT(wait_for_step(borg, 0, 0), "The wake animation did not finish.")
	TEST_ASSERT(!pilot_step_blocked(borg), "The pilot's movement stayed blocked after the rise.")
	TEST_ASSERT(borg.mobility_flags & MOBILITY_MOVE, "Completing the rise did not restore voluntary mobility.")
	TEST_ASSERT_EQUAL(borg.icon_state, "ninja_m", "Waking on the spot did not restore the standing chassis.")
	TEST_ASSERT_NULL(visible_optics(borg), "Waking without power relit the working visor.")
	TEST_ASSERT(!action.Trigger(borg), "An unpowered borg could start another descent.")
	cell.give(cell.maxcharge)
	borg.handle_robot_cell(SSMOBS_DT)
	TEST_ASSERT_EQUAL(visible_optics(borg), "ninja_m_e", "Recharging the standing borg did not relight its working visor.")
	TEST_ASSERT_EQUAL(borg.hat_overlay?.pixel_z, borg.model.hat_offset["east"][2], "The standing borg's hat retained a kneeling offset.")

	borg.toggle_resting()
	TEST_ASSERT(borg.niko_standby_requested, "The REST key could not start standby after recharging.")
	TEST_ASSERT(wait_for_step(borg, 3, 8), "The repeated descent skipped its intermediate poses.")
	var/step_before_reversal = borg.niko_standby_step
	TEST_ASSERT(action.Trigger(borg), "The action could not reverse a descent in progress.")
	TEST_ASSERT(!borg.niko_standby_requested && borg.niko_standby_step > 0 && borg.niko_standby_step <= step_before_reversal, "Reversing the descent jumped to an endpoint.")
	TEST_ASSERT(wait_for_step(borg, 0, 0), "Reversing the descent did not finish the rise.")

	TEST_ASSERT(action.Trigger(borg), "Completing a reversed descent prevented another standby request.")
	TEST_ASSERT(wait_for_step(borg, 2, 9), "The second descent did not start.")
	var/obj/item/borg_chameleon/projector = locate() in borg.model.modules
	TEST_ASSERT_NOTNULL(projector, "The saboteur has no chameleon projector.")
	projector.activate(borg)
	TEST_ASSERT_NULL(borg.niko_standby_action, "The disguised borg retained the standby action.")
	TEST_ASSERT(!borg.niko_standby_requested && !borg.niko_standby_step, "The projector left the old NiKO animation running.")
	sleep(0.3 SECONDS)
	TEST_ASSERT_EQUAL(borg.icon_state, projector.disguise, "A pending standby tick overwrote the disguise.")
	projector.deactivate(borg)
	action = borg.niko_standby_action
	TEST_ASSERT_NOTNULL(action, "Removing camouflage failed to restore the NiKO action.")
	TEST_ASSERT_EQUAL(borg.icon_state, "ninja_m", "Removing camouflage restored an interrupted kneel.")

	TEST_ASSERT(action.Trigger(borg), "The restored action failed to start standby.")
	TEST_ASSERT(wait_for_step(borg, 2, 9), "Replacing the chassis could not be exercised during descent.")
	borg.model.transform_to(/obj/item/robot_model/security, forced = TRUE, transform = FALSE)
	borg.update_icons()
	sleep(0.3 SECONDS)
	TEST_ASSERT_NULL(borg.niko_standby_action, "The replacement stock chassis inherited the NiKO button.")
	TEST_ASSERT(!borg.niko_standby_requested && !borg.niko_standby_step, "A pending standby tick affected the new chassis.")
	TEST_ASSERT_EQUAL(borg.icon_state, borg.model.cyborg_base_icon, "The replacement chassis kept a NiKO pose.")
