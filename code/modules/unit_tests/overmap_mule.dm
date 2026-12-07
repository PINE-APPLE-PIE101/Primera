/// Both pirate pools use one distant, boardable Mule on Cyberiad Overmap.
/datum/unit_test/overmap_mule/Run()
	if(SSmapping.current_map?.overmap?["station_id"] != "cyberiad")
		return
	var/list/templates = list()
	var/list/original_names = SSovermap.replace_test_ship_names()
	try
		check_mule_launch(templates)
	catch(var/exception/failure)
		SSovermap.rollback_ship_templates(templates)
		SSovermap.replace_test_ship_names(original_names)
		throw failure
	SSovermap.rollback_ship_templates(templates)
	SSovermap.replace_test_ship_names(original_names)

/// Exercise the actual midround admission callback on the production hull.
/datum/unit_test/overmap_mule/proc/check_mule_launch(list/templates)
	var/datum/dynamic_ruleset/midround/pirates/light = allocate(/datum/dynamic_ruleset/midround/pirates)
	var/datum/dynamic_ruleset/midround/pirates/heavy/heavy = allocate(/datum/dynamic_ruleset/midround/pirates/heavy)
	var/datum/roundstart_away_mission/mule/mission = locate() in roundstart_away_missions()
	TEST_ASSERT_EQUAL(light.get_weight(15), 3, "The light event retains its threshold.")
	TEST_ASSERT_EQUAL(heavy.get_weight(25), 3, "The heavy event retains its threshold.")
	TEST_ASSERT(mission.can_board(), "The pirate away mission must accept crew like the patrol.")
	var/datum/pirate_crew_selection/selection = allocate(/datum/pirate_crew_selection, list())
	var/obj/docking_port/mobile/overmap_ship/vessel = SSovermap.create_ship_from_template(mission.map_path, attach_to_sector = TRUE, place_ship = CALLBACK(selection, TYPE_PROC_REF(/datum/pirate_crew_selection, place_ship)), pending_templates = templates)
	TEST_ASSERT_NOTNULL(vessel, "The actual event hull must load at a jump point.")
	var/list/spawns = mission.find_crew_spawns(vessel)
	for(var/job_type in mission.crew_jobs)
		var/datum/job/away_mission/mule/job = SSjob.get_job_type(job_type)
		TEST_ASSERT_EQUAL(length(spawns[job_type]), job.spawn_positions, "Each available [job.title] seat needs its own ghost spawn.")
	check_laser_shutters(vessel)

/// Verify that the bridge switch clears the line of fire for each mapped laser.
/datum/unit_test/overmap_mule/proc/check_laser_shutters(obj/docking_port/mobile/overmap_ship/vessel)
	var/datum/overmap/navigation/space/navigation = vessel.get_navigation()
	var/obj/machinery/computer/overmap_weapon_console/controls = locate() in vessel.overmap_consoles
	TEST_ASSERT_NOTNULL(controls, "The Mule must have its bridge weapons console.")
	var/obj/machinery/button/door/shutter_switch
	for(var/turf/tile as anything in vessel.return_turfs())
		if(get_area(tile) != get_area(controls))
			continue
		var/obj/machinery/button/door/button = locate() in tile
		if(findtext(button?.id, "mule_guns"))
			shutter_switch = button
			break
	TEST_ASSERT_NOTNULL(shutter_switch, "The weapons console must share the bridge with its shutter switch.")
	var/list/shutters = list()
	for(var/obj/machinery/overmap_autocannon/laser/laser in vessel.ship_autocannons)
		var/obj/machinery/door/poddoor/shutter = locate() in get_step(laser, laser.dir)
		TEST_ASSERT(shutter?.id == shutter_switch.id && shutter.density, "Each laser must start behind a closed weapon shutter.")
		laser.capacitor_charge = laser.capacitor_capacity
		TEST_ASSERT_EQUAL(laser.readiness(navigation), "obstructed", "A closed weapon shutter must block a charged laser.")
		shutters[laser] = shutter
	TEST_ASSERT_EQUAL(length(shutters), 3, "The Mule must have three shuttered lasers.")
	var/mob/living/carbon/human/gunner = allocate(/mob/living/carbon/human/consistent, get_turf(shutter_switch))
	RegisterSignal(gunner, COMSIG_PROJECTILE_FIRER_BEFORE_FIRE, PROC_REF(limit_test_round))
	TEST_ASSERT(shutter_switch.attempt_press(gunner), "The bridge switch must accept an operator's input.")
	var/deadline = world.time + 5 SECONDS
	for(var/obj/machinery/overmap_autocannon/laser/laser as anything in shutters)
		var/obj/machinery/door/poddoor/shutter = shutters[laser]
		UNTIL((!shutter.density && !shutter.operating) || world.time >= deadline)
		TEST_ASSERT(!shutter.density && !shutter.operating, "The bridge switch must open each weapon shutter.")
		var/turf/muzzle = get_step(shutter, laser.dir)
		TEST_ASSERT(isspaceturf(muzzle), "Each weapon port must lead to open space.")
		TEST_ASSERT_EQUAL(laser.firing_muzzle(), muzzle, "An open weapon shutter must clear the laser's path to space.")
		TEST_ASSERT_EQUAL(laser.readiness(navigation), "ready", "An open weapon shutter must make a charged laser ready.")
		var/heading = laser.firing_heading(navigation)
		var/aim_x = navigation.motion.sector_x + 150 * sin(heading)
		var/aim_y = navigation.motion.sector_y + 150 * cos(heading)
		TEST_ASSERT(laser.fire_round(controls, gunner, navigation, aim_x, aim_y), "The laser must fire through the open shutter.")

/datum/unit_test/overmap_mule/proc/limit_test_round(mob/source, obj/projectile/round)
	SIGNAL_HANDLER
	round.range = 2
