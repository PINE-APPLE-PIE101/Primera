/// Equip a skin through its playable catalogue entry using the sprite the test will inspect.
/datum/unit_test/proc/equip_test_niko(mob/living/silicon/robot/borg, chassis_state)
	var/list/skins = borg.model.get_available_skins()
	for(var/label in skins)
		var/list/details = skins[label]
		if(details[SKIN_ICON] != 'modular_bandastation/borgs/icons/humanoid_borgs.dmi' || details[SKIN_ICON_STATE] != chassis_state)
			continue
		if(borg.model.apply_skin(label))
			borg.icon = borg.model.cyborg_icon
			borg.update_icons()
			return TRUE
	return FALSE

/// NiKO's coloured visor follows its body transform, and its lighting mask follows the current floor.
/datum/unit_test/niko_optics
	priority = TEST_LONGER
	test_flags = UNIT_TEST_MAP_TEST

/datum/unit_test/niko_optics/proc/check_optics(mob/living/silicon/robot/borg, expected_state, stage)
	var/visible_count = 0
	var/emissive_count = 0
	for(var/mutable_appearance/overlay as anything in borg.overlays)
		if(!endswith(overlay.icon_state, "_e") && !endswith(overlay.icon_state, "_l"))
			continue
		TEST_ASSERT_EQUAL(overlay.icon_state, expected_state, "Unexpected optics on [borg.icon_state] at Z [borg.z].")
		TEST_ASSERT(!(overlay.appearance_flags & RESET_TRANSFORM), "The optics ignore the chassis transform.")
		if(overlay.plane == FLOAT_PLANE)
			visible_count++
		else
			TEST_ASSERT_EQUAL(overlay.plane, MUTATE_PLANE(EMISSIVE_PLANE, borg), "The mask is on the wrong Z plane.")
			emissive_count++
	TEST_ASSERT_EQUAL(visible_count, isnull(expected_state) ? 0 : 1, "Incorrect number of coloured visor overlays [stage]. Expected [expected_state] on [borg.icon_state] at Z [borg.z].")
	TEST_ASSERT_EQUAL(emissive_count, visible_count, "The installed light masks and visible overlays do not match [stage].")

	// South-facing left eye in the 32x64 medical sprite, in BYOND's bottom-up coordinates.
	var/eye_y = 31 - borg.niko_standby_step
	var/pixel_source = (borg.niko_standby_step || isnull(expected_state)) ? borg.icon_state : expected_state
	var/icon/reference = icon(borg.icon, pixel_source, SOUTH, 1)
	var/icon/rendered = getFlatIcon(borg, defdir = SOUTH, no_anim = TRUE)
	TEST_ASSERT_EQUAL(rendered.GetPixel(15, eye_y), reference.GetPixel(15, eye_y), "The flattened chassis shows the wrong visor pixel.")

/datum/unit_test/niko_optics/Run()
	var/check_station_decks = (SSmapping.current_map.map_name == "Cyberiad Overmap" || SSmapping.current_map.map_name == "MultiZ Debug")
	if(!check_station_decks && !SSmapping.current_map.is_unit_test_map)
		return
	var/mob/living/silicon/robot/borg = allocate(__IMPLIED_TYPE__)
	var/datum/client_interface/pilot = allocate(/datum/client_interface)
	borg.mock_client = pilot
	borg.model.transform_to(/obj/item/robot_model/medical, forced = TRUE, transform = FALSE)
	pilot.donator_level = DONATOR_TIER_3
	TEST_ASSERT(equip_test_niko(borg, "medical_m"), "Could not equip medical NiKO on [borg.model.type].")
	borg.setDir(SOUTH)
	check_optics(borg, "medical_m_e", "when the skin is equipped")

	var/mob/living/carbon/human/consistent/technician = allocate(__IMPLIED_TYPE__)
	var/obj/item/borg/upgrade/expand/expander = allocate(__IMPLIED_TYPE__)
	technician.put_in_hands(expander)
	var/original_size = borg.current_size
	borg.apply_upgrade(expander, technician)
	TEST_ASSERT((expander in borg.upgrades) && borg.current_size > original_size, "The expander did not enlarge the medical NiKO.")
	check_optics(borg, "medical_m_e", "after installing the expander")

	// Use station flooring so neither landing sends the borg falling through an open shaft.
	var/turf/upper = run_loc_floor_bottom_left
	var/turf/lower
	var/list/station_levels = SSmapping.levels_by_trait(ZTRAIT_STATION)
	if(check_station_decks)
		for(var/level in station_levels)
			if(GET_Z_PLANE_OFFSET(level) != 0 || !SSmapping.level_trait(level, ZTRAIT_DOWN))
				continue
			for(var/turf/open/floor/tile in Z_TURFS(level))
				var/turf/below = get_step_multiz(tile, DOWN)
				if(!istype(below, /turf/open/floor) || !istype(tile.loc, /area/station) || !istype(below.loc, /area/station))
					continue
				if(tile.is_transition_turf() || below.is_transition_turf())
					continue
				upper = tile
				lower = below
				break
			if(lower)
				break
		TEST_ASSERT_NOTNULL(lower, "Could not find solid flooring on both connected station decks.")
		TEST_ASSERT(GET_TURF_PLANE_OFFSET(lower) > GET_TURF_PLANE_OFFSET(upper), "Connected decks should exercise two different rendering planes.")
	else
		// Minimal Runtime Station consists entirely of space turfs on a single unlinked level.
		lower = locate(upper.x, upper.y, station_levels[1])
	TEST_ASSERT_NOTNULL(lower, "Could not find a station turf for the descent.")
	TEST_ASSERT(upper.z > lower.z, "The test needs two distinct Z levels.")
	borg.forceMove(upper)
	TEST_ASSERT_EQUAL(get_turf(borg), upper, "The borg did not reach the upper floor.")
	borg.forceMove(lower)
	TEST_ASSERT_EQUAL(get_turf(borg), lower, "The borg did not arrive on the lower floor.")
	check_optics(borg, "medical_m_e", "after descending")
	borg.toggle_headlamp()
	check_optics(borg, "medical_m_l", "when the headlamp is switched on downstairs")
	borg.forceMove(upper)
	TEST_ASSERT_EQUAL(get_turf(borg), upper, "The borg did not return to the upper floor.")
	check_optics(borg, "medical_m_l", "after ascending with the headlamp")
	borg.forceMove(run_loc_floor_bottom_left)
	expander.forceMove(run_loc_floor_bottom_left)
	TEST_ASSERT(!borg.hasExpanded && !(expander in borg.upgrades), "Removing the expander did not restore the chassis.")
	check_optics(borg, "medical_m_l", "after removing the expander")
	borg.toggle_headlamp(TRUE)

	TEST_ASSERT(borg.set_niko_standby(TRUE), "Could not start medical NiKO standby.")
	var/deadline = world.time + 5 SECONDS
	UNTIL(!borg.niko_standby_timer || world.time >= deadline)
	TEST_ASSERT_EQUAL(borg.niko_standby_step, 10, "The medical borg never reached the final standby pose.")
	borg.forceMove(lower)
	TEST_ASSERT_EQUAL(get_turf(borg), lower, "The seated borg did not reach the lower floor.")
	check_optics(borg, "medical_m_standby_e", "after descending in standby")
	borg.cell.use(borg.cell.charge)
	borg.handle_robot_cell(SSMOBS_DT)
	borg.forceMove(upper)
	TEST_ASSERT_EQUAL(get_turf(borg), upper, "The unpowered borg did not return to the upper floor.")
	TEST_ASSERT_EQUAL(borg.icon_state, "medical_m_kneel10", "Moving an unpowered borg changed the seated chassis.")
	check_optics(borg, null, "after ascending without power")
	borg.forceMove(run_loc_floor_bottom_left)
