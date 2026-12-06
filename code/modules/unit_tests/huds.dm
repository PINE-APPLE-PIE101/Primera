/// Tests huds are applied and removed correctly when relevant traits are added/removed
/datum/unit_test/huds

/datum/unit_test/huds/Run()
	var/datum/atom_hud/testhud = GLOB.huds[GLOB.trait_to_hud[TRAIT_SECURITY_HUD]]
	var/mob/living/carbon/human/consistent/dummy = allocate(__IMPLIED_TYPE__)

	ADD_TRAIT(dummy, TRAIT_SECURITY_HUD, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(!!testhud.hud_users_all_z_levels[dummy], "HUD not applied when trait of HUD was added")

	ADD_TRAIT(dummy, TRAIT_BLOCK_SECHUD, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(!testhud.hud_users_all_z_levels[dummy], "HUD not removed when trait blocking HUD was added")

	REMOVE_TRAIT(dummy, TRAIT_BLOCK_SECHUD, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(!!testhud.hud_users_all_z_levels[dummy], "HUD not reapplied when trait blocking HUD was removed")

	REMOVE_TRAIT(dummy, TRAIT_SECURITY_HUD, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(!testhud.hud_users_all_z_levels[dummy], "HUD not removed when trait of HUD was removed")

///We're gonna give every HUD type to a mob to see if they are missing action intent/health doll.
///This destroys the HUD of the mob we're using (but it doesn't matter cause it's a test)
/datum/unit_test/verify_basic_huds

/datum/unit_test/verify_basic_huds/Run()
	for(var/mob/living/basic/mobs as anything in subtypesof(/mob/living/basic))
		if(mobs::abstract_type == mobs)
			continue
		var/mob/living/basic/dummy = allocate(mobs)
		var/mob_hud_type = mobs::hud_type
		var/datum/hud/initialized_hud = new mob_hud_type(dummy)
		//mobs that don't use combat mode don't need it.
		var/atom/movable/screen/action_intent = initialized_hud.screen_objects[HUD_MOB_INTENTS]
		if(!HAS_TRAIT(dummy, TRAIT_COMBAT_MODE_LOCK) && isnull(action_intent))
			TEST_FAIL("[dummy] using [initialized_hud.type] does not have an Action Intent.")
		//Mobs that need a health indicator should have at least a healthdoll or healths.
		var/atom/movable/screen/healthdoll/healthdoll = initialized_hud.screen_objects[HUD_MOB_HEALTHDOLL]
		var/atom/movable/screen/healths/healths = initialized_hud.screen_objects[HUD_MOB_HEALTH]
		if(initialized_hud.needs_health_indicator && isnull(healthdoll) && isnull(healths))
			TEST_FAIL("[dummy] using [initialized_hud.type] does not have a Health Doll or Health HUD.")
		//Because we're not setting hud_used, the HUD doesn't delete with the mob, let's clear it here.
		qdel(initialized_hud)

/// Check the diagnostic images an observer sees when a NiKO changes pose, size, or skin.
/datum/unit_test/niko_diagnostic_hud/Run()
	var/mob/living/silicon/robot/borg = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/client_interface/pilot = allocate(/datum/client_interface)
	borg.mock_client = pilot
	borg.model.transform_to(/obj/item/robot_model/medical, forced = TRUE, transform = FALSE)
	pilot.donator_level = DONATOR_TIER_3
	TEST_ASSERT(equip_test_niko(borg, "medical_m"), "The medical NiKO was unavailable on [borg.model.type].")
	var/image/status = borg.hud_list[DIAG_STAT_HUD]
	var/image/health = borg.hud_list[DIAG_HUD]
	var/image/battery = borg.hud_list[DIAG_BATT_HUD]
	TEST_ASSERT_EQUAL(status.icon_state, "hudstat", "Expected the green diagnostic face on the medical borg.")
	TEST_ASSERT_EQUAL(status.pixel_z, 15, "The diagnostic face should clear the medical antenna.")
	TEST_ASSERT_EQUAL(health.pixel_z, status.pixel_z, "The diagnostic health bar separated from the status face.")
	TEST_ASSERT_EQUAL(battery.pixel_z, status.pixel_z, "The battery bar separated from the health bar.")
	var/image/unrelated = borg.hud_list[ANTAG_HUD]
	borg.adjust_hud_position(unrelated)
	TEST_ASSERT_EQUAL(unrelated.pixel_z, 32, "NiKO moved an unrelated HUD image.")

	borg.update_transform(1.25) // The borg expander uses this scale.
	sleep(UPDATE_TRANSFORM_ANIMATION_TIME + world.tick_lag)
	TEST_ASSERT_EQUAL(status.pixel_z, 19, "Resizing the chassis left the diagnostic face at standing scale.")
	TEST_ASSERT(borg.set_niko_standby(TRUE), "Could not lower the medical NiKO.")
	var/deadline = world.time + 5 SECONDS
	while(borg.niko_standby_step < 10 && world.time < deadline)
		sleep(world.tick_lag)
	TEST_ASSERT_EQUAL(borg.niko_standby_step, 10, "The medical NiKO did not reach its knees.")
	TEST_ASSERT_EQUAL(status.pixel_z, 6, "The expanded, kneeling medical borg kept an overhead gap.")
	borg.diag_hud_set_health()
	TEST_ASSERT_EQUAL(health.pixel_z, status.pixel_z, "Refreshing health on the kneeling borg changed its HUD height.")

	borg.update_transform(0.8)
	borg.model.transform_to(/obj/item/robot_model/service, forced = TRUE, transform = FALSE)
	TEST_ASSERT(equip_test_niko(borg, "service_m"), "The service NiKO was unavailable.")
	borg.setDir(SOUTH)
	TEST_ASSERT_EQUAL(status.pixel_z, 17, "The service borg's tall front silhouette needs its own HUD height.")
	borg.setDir(EAST)
	TEST_ASSERT_EQUAL(status.pixel_z, 16, "Turning the service borg should follow its shorter side silhouette immediately.")
	TEST_ASSERT(borg.model.apply_skin("Butler"), "The stock service skin was unavailable.")
	borg.icon = borg.model.cyborg_icon
	borg.update_icons()
	TEST_ASSERT_EQUAL(status.pixel_z, borg.get_cached_height() - ICON_SIZE_Y, "The stock service borg retained the NiKO HUD height.")
