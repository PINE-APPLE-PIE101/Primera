/** Protect preference ordering and seat capacity without asserting a particular random winner. */
/datum/unit_test/pirate_crew/Run()
	var/datum/pirate_crew_selection/selection = allocate(/datum/pirate_crew_selection, list())
	var/mob/dead/observer/pilot = allocate(/mob/dead/observer)
	var/mob/dead/observer/captain = allocate(/mob/dead/observer)
	var/list/pilot_order = selection.mission.crew_jobs.Copy()
	pilot_order.Swap(1, 2)
	var/list/ballots = list()
	ballots[pilot] = pilot_order
	ballots[captain] = selection.mission.crew_jobs.Copy()
	var/list/assignments = selection.assign_roles(ballots)
	TEST_ASSERT_EQUAL(assignments[pilot], /datum/job/away_mission/mule/pilot, "The pilot's first choice must beat the other player's second choice")
	TEST_ASSERT_EQUAL(assignments[captain], /datum/job/away_mission/mule/captain, "A lower priority must not take the captain's seat before its first-choice candidate")
	ballots.Cut()
	for(var/index in 1 to 8)
		var/mob/dead/observer/contender = allocate(/mob/dead/observer)
		ballots[contender] = selection.mission.crew_jobs.Copy()
	assignments = selection.assign_roles(ballots)
	TEST_ASSERT_EQUAL(length(assignments), 8, "Eight identical ballots must all receive distinct seats")
	var/list/counts = list()
	for(var/mob/dead/observer/winner as anything in assignments)
		var/job_type = assignments[winner]
		counts[job_type]++
	TEST_ASSERT_EQUAL(counts[/datum/job/away_mission/mule/captain], 1, "A tied captain draw must award exactly one seat")
	TEST_ASSERT_EQUAL(counts[/datum/job/away_mission/mule/pilot], 1, "A tied pilot draw must award exactly one seat")
	TEST_ASSERT_EQUAL(counts[/datum/job/away_mission/mule/engineer], 1, "A tied engineer draw must award exactly one seat")
	TEST_ASSERT_EQUAL(counts[/datum/job/away_mission/mule/gunner], 1, "A tied gunner draw must award exactly one seat")
	TEST_ASSERT_EQUAL(counts[/datum/job/away_mission/mule/crew], 4, "Remaining pirates must fill the four boarding crew seats")

/** Existing off-station records must not leak into the station manifest's unassigned section. */
/datum/unit_test/pirate_manifest/Run()
	var/datum/record/crew/pirate = allocate(/datum/record/crew)
	pirate.name = "Manifest test pirate"
	pirate.trim = ROLE_SPACE_PIRATE
	var/datum/record/crew/mule = allocate(/datum/record/crew)
	mule.name = "Manifest test Mule"
	mule.trim = /datum/job/away_mission/mule/captain::title
	var/datum/record/crew/assistant = allocate(/datum/record/crew)
	assistant.name = "Manifest test assistant"
	assistant.trim = JOB_ASSISTANT
	var/datum/record/crew/custom = allocate(/datum/record/crew)
	custom.name = "Manifest test custom"
	custom.trim = "Manifest test custom rank"
	var/list/manifest = GLOB.manifest.get_manifest()
	var/list/names = list()
	for(var/department in manifest)
		for(var/list/entry as anything in manifest[department])
			names += entry["name"]
	TEST_ASSERT(!(pirate.name in names), "A pirate record must not appear as unassigned station crew")
	TEST_ASSERT(!(mule.name in names), "A Mule job must stay out of the station manifest")
	TEST_ASSERT(assistant.name in names, "The station crew must remain visible")
	TEST_ASSERT(custom.name in names, "Unrecognized custom ranks must retain their existing unassigned display")

/** Exercise the real mapped hull and the placement callback while its registration is still private. */
/datum/unit_test/pirate_mule_spawn
	/// Loaded map owned by this test until its yielding cleanup.
	var/datum/map_template/overmap/ship/template
	/// Full flight exterior adopted during native registration.
	var/area/space/overmap_flight/exterior
	/// Native port name counters restored after the temporary hull is discarded.
	var/list/original_mobile_ports
	/// Native stationary port counters, including the temporary flight berth.
	var/list/original_stationary_ports

/datum/unit_test/pirate_mule_spawn/Run()
	original_mobile_ports = SSshuttle.assoc_mobile.Copy()
	original_stationary_ports = SSshuttle.assoc_stationary.Copy()
	try
		check_hull()
	catch(var/exception/failure)
		discard_hull()
		throw failure
	discard_hull()

/datum/unit_test/pirate_mule_spawn/Destroy()
	SSshuttle.assoc_mobile = original_mobile_ports
	SSshuttle.assoc_stationary = original_stationary_ports
	original_mobile_ports = null
	original_stationary_ports = null
	return ..()

/// Verify arrival, usable job landmarks and the loot target on the actual Mule map.
/datum/unit_test/pirate_mule_spawn/proc/check_hull()
	var/datum/pirate_crew_selection/selection = allocate(/datum/pirate_crew_selection, list())
	template = allocate(/datum/map_template/overmap/ship, selection.mission.map_path, "Pirate Mule test")
	var/obj/docking_port/mobile/overmap_ship/vessel = template.load_ship()
	TEST_ASSERT_NOTNULL(vessel, "The pirate event must be able to load the actual Mule hull")
	var/upper_beds = 0
	for(var/turf/tile as anything in vessel.return_turfs())
		for(var/obj/structure/bed/bed in tile)
			if(bed.pixel_y < 10)
				continue
			upper_beds++
			var/covered = FALSE
			for(var/obj/item/bedsheet/sheet in tile)
				if(sheet.pixel_y == bed.pixel_y && sheet.layer > bed.layer)
					covered = TRUE
			TEST_ASSERT(covered, "Every upper mapped bed must retain its own elevated bedsheet.")
	TEST_ASSERT(upper_beds > 0, "The real Mule must exercise upper-tier bedding.")

	var/datum/overmap/sector/space/sector = allocate(/datum/overmap/sector/space)
	sector.id = "unit_test_pirate_mule"
	sector.ready = TRUE
	sector.chart_jump_points()
	TEST_ASSERT(SSovermap.register_ship(vessel, sector, defer_starting_dock = TRUE, place_ship = CALLBACK(selection, TYPE_PROC_REF(/datum/pirate_crew_selection, place_ship))), "The event's callback must place the hull before its registration is published")
	var/datum/overmap/navigation/space/navigation = vessel.get_navigation()
	exterior = navigation.exterior
	var/at_edge = FALSE
	for(var/datum/overmap/site/space/jump_point/entry as anything in sector.jump_points)
		if(navigation.motion.sector_x == entry.sector_x && navigation.motion.sector_y == entry.sector_y)
			at_edge = TRUE
	TEST_ASSERT(at_edge && !navigation.docked, "The Mule must arrive in flight at one of the outer jump points")
	TEST_ASSERT_EQUAL(navigation.encounter_x, navigation.motion.sector_x, "The physical encounter origin must follow the arrival point")
	TEST_ASSERT_EQUAL(navigation.encounter_y, navigation.motion.sector_y, "The physical encounter origin must follow the arrival point")
	var/list/spawns = selection.mission.find_crew_spawns(vessel)
	TEST_ASSERT_EQUAL(length(spawns), 5, "All five shipboard roles must have usable mapped spawn positions")
	for(var/job_type in selection.mission.crew_jobs)
		TEST_ASSERT_EQUAL(length(spawns[job_type]), job_type == /datum/job/away_mission/mule/crew ? 4 : 1, "The mapped spawn positions must fit the entire eight-person crew")
	var/datum/team/pirate/crew = allocate(/datum/team/pirate)
	crew.forge_objectives(vessel)
	allocated += crew.objectives
	var/datum/objective/loot/objective = locate() in crew.objectives
	TEST_ASSERT(objective?.cargo_hold && vessel.shuttle_areas[get_area(objective.cargo_hold)], "The team's loot objective must use this Mule's pirate pad")

/// Map cleanup yields, so finish it before the unit-test datum's synchronous Destroy.
/datum/unit_test/pirate_mule_spawn/proc/discard_hull()
	if(!template)
		return
	template.discard_loaded_ship()
	exterior?.release_flight_space()
	exterior = null
	template = null

/// Selling loot emits the same value physically, including a second sale without amplification.
/datum/unit_test/pirate_payout/Run()
	var/turf/tile = get_step(run_loc_floor_bottom_left, EAST)
	var/obj/machinery/piratepad/pad = allocate(/obj/machinery/piratepad, tile)
	var/obj/machinery/computer/piratepad_control/console = allocate(/obj/machinery/computer/piratepad_control, run_loc_floor_bottom_left)
	console.pad_ref = WEAKREF(pad)
	allocate(/obj/item/stack/sheet/mineral/diamond, tile, 1)
	var/datum/export_report/estimate = console.pirate_export_loop(pad)
	var/expected_value = 0
	for(var/datum/export/exported in estimate.total_value)
		expected_value += estimate.total_value[exported]
	TEST_ASSERT(expected_value > 0, "Diamond loot must have export value.")
	for(var/sale in 1 to 2)
		console.sending = TRUE
		console.send()
		var/value = 0
		for(var/obj/item/holochip/chip in tile)
			value += chip.credits
		TEST_ASSERT_EQUAL(value, expected_value, "A sale must leave exactly the exported value on the pad.")
	TEST_ASSERT_EQUAL(console.points, expected_value, "Reselling the payout must not increase loot points.")
