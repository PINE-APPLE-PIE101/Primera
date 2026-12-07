/// Exercise native collision on the live map without damaging the station or another test's fixture.
/obj/projectile/bullet/overmap_kinetic/site_test
	damage = 0

/obj/projectile/bullet/overmap_kinetic/site_test/on_hit(atom/target, blocked = 0, pierce_hit)
	return ..(target, 100, pierce_hit)

/// Verify physical shell and capsule arrivals on the mapped station and its outposts.
/datum/unit_test/overmap_fixed_site_combat
	/// First contact reported by the test round on the native deck.
	var/turf/impact_turf

/datum/unit_test/overmap_fixed_site_combat/proc/record_hit(obj/source, atom/firer, atom/target)
	SIGNAL_HANDLER
	impact_turf ||= get_turf(target)

/datum/unit_test/overmap_fixed_site_combat/Run()
	if(SSmapping.current_map.overmap?["station_id"] != "cyberiad")
		return
	var/datum/overmap/sector/space/home/home = SSovermap.get_sector("epsilon_eridani")
	var/datum/overmap/navigation/space/source = home.get_ship_navigation("overmap_cargo_s")
	var/datum/overmap/site/space/docking_target/station = home.sites["traffic:station"]
	TEST_ASSERT_NOTNULL(source, "The mapped cargo shuttle must have a chart.")
	TEST_ASSERT_NOTNULL(station, "The main station must be present.")
	var/list/targets = list(station)
	for(var/level in home.trade_outpost_names)
		var/datum/overmap/site/space/docking_target/outpost = home.sites["traffic:outpost:[level]"]
		TEST_ASSERT_NOTNULL(outpost, "[home.trade_outpost_names[level]] must have a public chart contact.")
		targets += outpost
	TEST_ASSERT(length(targets) > 1, "At least one trade outpost must be present.")
	var/obj/machinery/computer/overmap_drop_pod_console/console = allocate(/obj/machinery/computer/overmap_drop_pod_console)
	RegisterSignal(console, COMSIG_PROJECTILE_ON_HIT, PROC_REF(record_hit))
	var/mob/living/carbon/human/consistent/operator = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/consistent/passenger = allocate(/mob/living/carbon/human/consistent)
	for(var/datum/overmap/site/space/docking_target/site as anything in targets)
		TEST_ASSERT(site in home.fixed_combat_sites, "[site.name] must appear as a sector target.")
		TEST_ASSERT(site.has_combat_territory(home), "[site.name] must have one published installation.")
		for(var/datum/overmap/site/space/berth as anything in site.docking_service.berths)
			TEST_ASSERT_EQUAL(berth.get_territory(), site.territory, "Every berth at [site.name] must resolve the same physical installation.")
		var/datum/overmap/kinetic_shot/shot = allocate(/datum/overmap/kinetic_shot)
		shot.sector_ref = WEAKREF(home)
		shot.weapon_ref = WEAKREF(console)
		shot.projectile_type = /obj/projectile/bullet/overmap_kinetic/site_test
		var/heading = 90 + (targets.Find(site) - 1) * 45
		shot.direction_x = sin(heading)
		shot.direction_y = cos(heading)
		shot.sector_x = site.sector_x - (site.radius + 2) * shot.direction_x
		shot.sector_y = site.sector_y - (site.radius + 2) * shot.direction_y
		shot.remaining = site.radius + 4
		impact_turf = null
		var/previous_impact = home.next_kinetic_impact
		shot.start_sector_travel(home)
		var/timeout = world.time + 12 SECONDS
		UNTIL(!isnull(shot.finished_at) || world.time >= timeout)
		TEST_ASSERT_NOTNULL(shot.finished_at, "The sector path must intersect [site.name].")
		timeout = world.time + 12 SECONDS
		UNTIL(impact_turf || world.time >= timeout)
		TEST_ASSERT_NOTNULL(impact_turf, "The physical firing source must report the tile hit on [site.name].")
		TEST_ASSERT(home.next_kinetic_impact > previous_impact, "The incoming round must collide on [site.name]'s physical map.")
		var/list/impact = home.kinetic_impacts[length(home.kinetic_impacts)]
		var/datum/overmap/site_projection/projection = site.get_combat_projection()
		var/list/bounds = projection.bounds
		var/mark_dx = (impact["x"] - site.sector_x) * projection.tiles_per_unit
		var/mark_dy = (impact["y"] - site.sector_y) * projection.tiles_per_unit
		var/mark_x = (bounds[MAP_MINX] + bounds[MAP_MAXX]) / 2 + mark_dx
		var/mark_y = (bounds[MAP_MINY] + bounds[MAP_MAXY]) / 2 + mark_dy
		TEST_ASSERT(abs(mark_x - impact_turf.x) <= 0.501 && abs(mark_y - impact_turf.y) <= 0.501, "The reported echo on [site.name] must lie on the tile actually struck.")
		TEST_ASSERT(abs(mark_dx * cos(heading) - mark_dy * sin(heading)) <= 0.71, "The impact tile on [site.name] must intersect the sector firing line.")

		var/obj/structure/closet/overmap_drop_pod/pod = allocate(/obj/structure/closet/overmap_drop_pod)
		var/obj/item/cargo = allocate(/obj/item, pod)
		if(site == station)
			passenger.forceMove(pod)
		pod.opened = FALSE
		var/original_x = source.motion.sector_x
		var/original_y = source.motion.sector_y
		home.place_ship(source, site.sector_x - 5, site.sector_y, source.motion.heading, source.motion.velocity_x, source.motion.velocity_y)
		var/launched = console.launch_pod(source, pod, site.id, "site", operator)
		home.place_ship(source, original_x, original_y, source.motion.heading, source.motion.velocity_x, source.motion.velocity_y)
		TEST_ASSERT(launched, "The console must launch a loaded capsule at [site.name].")
		var/datum/overmap/drop_flight/flight = pod.flight
		allocated += flight
		if(site == station)
			pod.get_remote_view_fullscreens(passenger)
			var/atom/movable/screen/fullscreen/cabin = passenger.screens["remote_view"]
			TEST_ASSERT_EQUAL(cabin?.icon_state, "flight1", "Entering the in-flight pod perspective must show the cruise loop.")
			passenger.forceMove(get_turf(operator))
			TEST_ASSERT_NULL(passenger.screens["remote_view"], "Forced egress must remove the flight view immediately.")
			passenger.forceMove(pod)
			flight.arrives_at = world.time + 1 SECONDS
			pod.get_remote_view_fullscreens(passenger)
			cabin = passenger.screens["remote_view"]
			TEST_ASSERT_EQUAL(cabin?.icon_state, "flight2", "Reacquiring the capsule view on final approach must show braking.")
		flight.arrive()
		TEST_ASSERT_EQUAL(flight.result, "landed", "The capsule must land on [site.name].")
		TEST_ASSERT_NULL(pod.flight, "Touchdown must unlock the hatch.")
		TEST_ASSERT_EQUAL(cargo.loc, pod, "The payload must arrive inside the capsule.")
		if(site == station)
			TEST_ASSERT(!istype(passenger.screens["remote_view"], /atom/movable/screen/fullscreen/overmap_drop_pod), "Landing must clear the flight view even if the passenger disconnected.")
			TEST_ASSERT(is_station_level(pod.z) && istype(get_area(pod), /area/station), "The capsule must land on a station deck.")
		else
			TEST_ASSERT_EQUAL(home.trade_outpost_names["[pod.z]"], site.name, "The capsule must arrive on the selected outpost map.")
			TEST_ASSERT(istype(get_area(pod), /area/overmap_trade_outpost) || istype(get_area(pod), /area/ruin), "The capsule must land on the authored installation.")

/// Parallel sector shots must reach different parts of a station and its occupied exterior berth.
/datum/unit_test/overmap_docking/site_fire_at_berth
	standalone_fixture_berth = TRUE
	/// First native collision reported by the incoming round's firing source.
	var/atom/struck
	/// Actual local projectile, so an empty line is checked after the round finishes.
	var/obj/projectile/incoming
	/// Tiles borrowed from the unit-test map for the installation's primary deck.
	var/list/original_turfs = list()

/datum/unit_test/overmap_docking/site_fire_at_berth/Destroy()
	struck = null
	incoming = null
	for(var/turf/tile as anything in original_turfs)
		var/list/original = original_turfs[tile]
		tile = tile.ChangeTurf(original[1], original[2])
		tile.change_area(get_area(tile), original[3])
	return ..()

/datum/unit_test/overmap_docking/site_fire_at_berth/Run()
	var/datum/overmap/sector/space/chart = navigation.sector
	var/area/overmap_site/unit_test_standard_dock/deck = new
	allocated += deck
	// Six tiles of station wall on the primary deck, with the guest moored just east on another deck.
	bay.setDir(NORTH)
	var/turf/west = locate(bay.x - 7, bay.y, run_loc_floor_bottom_left.z)
	var/turf/east = locate(bay.x - 2, bay.y, west.z)
	TEST_ASSERT_NOTEQUAL(west.z, bay.z, "The public berth must be on a different physical level from the primary deck.")
	for(var/turf/tile as anything in block(west, east))
		original_turfs[tile] = list(tile.type, tile.baseturfs, get_area(tile))
		tile = tile.ChangeTurf(/turf/closed/wall)
		tile.change_area(get_area(tile), deck)
	var/list/footprint = list(west.x, west.y - 1, min(west.z, bay.z), bay.x + 1, bay.y + 2, max(west.z, bay.z))
	var/datum/overmap/site_territory/installation = allocate(/datum/overmap/site_territory, west.z, footprint, list((deck) = TRUE))
	chart.outpost_territories = list("[bay.z]" = installation)
	TEST_ASSERT(chart.register_docking_berth(site, "traffic:test", "Test station"), "The station must publish its physical berth.")
	TEST_ASSERT(navigation.set_engines_running(TRUE) && navigation.dock(instant = TRUE, station_authorized = TRUE), "The guest must dock at the station: [navigation.status]")
	var/obj/structure/closet/cargo = allocate(__IMPLIED_TYPE__, get_step(ship, EAST))
	cargo.set_anchored(TRUE)
	TEST_ASSERT_EQUAL(get_area(cargo), hull_area, "The target must be aboard the docked guest.")
	RegisterSignal(bay, COMSIG_PROJECTILE_BEFORE_FIRE, PROC_REF(record_round))
	RegisterSignal(bay, COMSIG_PROJECTILE_ON_HIT, PROC_REF(record_hit))
	TEST_ASSERT_EQUAL(fire_north(chart, 0.85), cargo, "A shot along the eastern edge must hit the docked ship on its physical deck.")
	var/atom/centre_hit = fire_north(chart, 0)
	TEST_ASSERT_EQUAL(get_area(centre_hit), deck, "A parallel centre shot must still hit the station wall.")
	TEST_ASSERT(navigation.depart(instant = TRUE), "The guest must be able to leave the station after an impact.")
	chart.place_ship(navigation, site.sector_x + 300, site.sector_y, navigation.motion.heading)
	var/atom/empty_berth_hit = fire_north(chart, 0.85, expect_clear = TRUE)
	TEST_ASSERT_NULL(empty_berth_hit, "After departure the same edge shot must pass through the empty berth.")
	TEST_ASSERT_EQUAL(fire_north(chart, 0), centre_hit, "Departure must leave the centre shot on exactly the same station tile.")
	chart.place_ship(navigation, site.sector_x, site.sector_y, navigation.motion.heading)
	navigation.selected_site_id = site.id
	TEST_ASSERT(navigation.dock(instant = TRUE, station_authorized = TRUE), "The guest must be able to return to its berth.")
	check_guest_shield(chart, cargo, deck)

/** Intervening station cover must spare the guest's field, which intercepts the same shot in the open. */
/datum/unit_test/overmap_docking/site_fire_at_berth/proc/check_guest_shield(datum/overmap/sector/space/chart, obj/structure/closet/cargo, area/deck)
	var/turf/mount = get_turf(ship)
	hull_area.requires_power = TRUE
	var/obj/structure/cable/wire = allocate(/obj/structure/cable, mount)
	var/datum/powernet/grid = allocate(__IMPLIED_TYPE__)
	grid.add_cable(wire)
	// Keep the published RTG output stable while the physical projectile flight yields.
	SSmachines.powernets -= grid
	var/obj/machinery/power/rtg/abductor/generator = allocate(__IMPLIED_TYPE__, mount)
	var/obj/machinery/power/apc/apc = allocate(__IMPLIED_TYPE__, mount)
	allocate(/obj/machinery/power/terminal, mount)
	apc.make_terminal()
	apc.connect_to_network()
	apc.cell = allocate(/obj/item/stock_parts/power_store/battery/upgraded, apc)
	apc.set_machine_stat(apc.machine_stat & ~MAINT)
	apc.toggle_breaker()
	generator.process(2)
	grid.reset()
	apc.early_process()
	var/obj/machinery/overmap_combat_power/bus = allocate(__IMPLIED_TYPE__, mount)
	bus.connect_to_shuttle(FALSE, ship)
	bus.set_machine_stat(bus.machine_stat & ~NOPOWER)
	// Drive the power grant below so an incidental subsystem tick cannot recharge a measured hit.
	SSmachines.processing_late -= bus
	var/obj/machinery/overmap_ship_shield/shield = allocate(__IMPLIED_TYPE__, mount)
	shield.connect_to_shuttle(FALSE, ship)
	shield.set_machine_stat(shield.machine_stat & ~NOPOWER)
	var/charge_seconds = (2 MINUTES) / (1 SECONDS)
	shield.receive_power(shield.power_demand(ship, charge_seconds), charge_seconds)
	TEST_ASSERT(ship.combat_shield_active(), "The guest must have a powered field at the berth.")
	var/charge = shield.charge
	var/turf/cover = get_step(cargo, SOUTH).ChangeTurf(/turf/closed/wall)
	cover.change_area(get_area(cover), deck)
	TEST_ASSERT_EQUAL(fire_north(chart, 0.85), cover, "Plating ahead of the shielded guest must intercept the shot.")
	TEST_ASSERT_EQUAL(shield.charge, charge, "Station cover must not drain the guest field.")
	cover = cover.ChangeTurf(/turf/open/space, /turf/open/space)
	cover.change_area(deck, exterior)
	var/atom/shielded_hit = fire_north(chart, 0.85)
	TEST_ASSERT_NULL(shielded_hit, "A fully intercepted round must not hit cargo.")
	TEST_ASSERT_EQUAL(shield.charge, charge - /obj/projectile/bullet/overmap_kinetic/site_test::shield_impact, "The docked shield must pay for exactly one interception.")

/** Release a harmless round at the selected lateral fraction and observe the first native impact. */
/datum/unit_test/overmap_docking/site_fire_at_berth/proc/fire_north(datum/overmap/sector/space/chart, lateral, expect_clear = FALSE)
	var/datum/overmap/site/space/docking_target/target = site.docking_target
	var/datum/overmap/kinetic_shot/shot = allocate(__IMPLIED_TYPE__)
	shot.projectile_type = /obj/projectile/bullet/overmap_kinetic/site_test
	shot.sector_ref = WEAKREF(chart)
	shot.weapon_ref = WEAKREF(bay)
	shot.sector_x = target.sector_x + lateral * target.radius
	shot.sector_y = target.sector_y - 10
	shot.direction_x = 0
	shot.direction_y = 1
	shot.remaining = 20
	struck = null
	incoming = null
	shot.start_sector_travel(chart)
	chart.step_kinetics(shot.last_update, shot.last_update + 1 SECONDS, list((navigation) = list(navigation.motion.sector_x, navigation.motion.sector_y)))
	TEST_ASSERT_NOTNULL(shot.finished_at, "The sector shot must reach the public station contact.")
	if(expect_clear)
		TEST_ASSERT(abs(shot.sector_y - (target.sector_y + 10)) < 0.05, "A shot through the empty berth must travel its full sector range.")
	var/deadline = world.time + 5 SECONDS
	UNTIL(QDELETED(incoming) || world.time >= deadline)
	TEST_ASSERT(QDELETED(incoming), "The physical projectile must complete its flight.")
	return struck

/datum/unit_test/overmap_docking/site_fire_at_berth/proc/record_round(obj/source, obj/projectile/round)
	SIGNAL_HANDLER
	incoming = round

/datum/unit_test/overmap_docking/site_fire_at_berth/proc/record_hit(obj/source, atom/firer, atom/target)
	SIGNAL_HANDLER
	struck ||= target

/// The receiver outlives one berth. A capsule already in flight to its final withdrawn contact needs rescue.
/datum/unit_test/overmap_drop_pod_site_loss
	parent_type = /datum/unit_test/overmap_docking
	standalone_fixture_berth = TRUE
	var/obj/docking_port/stationary/overmap_berth/second_port
	var/datum/overmap/sector/space/test_sector

/datum/unit_test/overmap_drop_pod_site_loss/Destroy()
	qdel(second_port, force = TRUE)
	SSovermap.unregister_sector(test_sector)
	return ..()

/datum/unit_test/overmap_drop_pod_site_loss/Run()
	test_sector = navigation.sector
	test_sector.id = "unit_test_drop_pod_territory"
	test_sector.ready = TRUE
	TEST_ASSERT(SSovermap.register_sector(test_sector), "The rescue registry needs the test sector.")
	navigation.sites -= site.id
	var/turf/ground = get_step(bay, NORTH)
	ground = ground.ChangeTurf(/turf/open/floor/plating)
	var/area/overmap_site/unit_test_standard_dock/deck = new
	allocated += deck
	ground.change_area(get_area(ground), deck)
	var/turf/corner = space.bottom_left_turfs[1]
	var/turf/opposite = space.top_right_turfs[1]
	var/datum/overmap/site_territory/installation = allocate(/datum/overmap/site_territory, ground.z, list(corner.x, corner.y, corner.z, opposite.x, opposite.y, opposite.z), list((deck) = TRUE))
	test_sector.outpost_territories = list("[ground.z]" = installation)
	test_sector.sites[site.id] = site
	TEST_ASSERT(test_sector.register_docking_berth(site, "traffic:test", "Test outpost"), "The first berth must publish the installation.")
	var/datum/overmap/site/space/docking_target/target = site.docking_target
	second_port = allocate(__IMPLIED_TYPE__, get_step(bay, SOUTH))
	var/datum/overmap/site/space/second = allocate(__IMPLIED_TYPE__)
	second.id = "unit_test_second"
	second.physical_docking = TRUE
	second.berth = second_port
	test_sector.sites[second.id] = second
	TEST_ASSERT(test_sector.register_docking_berth(second, target.id, target.name), "A second physical berth must publish under the same contact.")
	TEST_ASSERT_EQUAL(length(test_sector.fixed_combat_sites), 1, "Two ports must produce one installation contact.")
	TEST_ASSERT(installation.contains(ground) && !installation.contains(get_turf(ship)), "A real guest hull inside the installation's rectangle must retain its deck.")
	var/obj/projectile/bullet/overmap_kinetic/round = allocate(/obj/projectile/bullet/overmap_kinetic, ground)
	round.target_site_ref = WEAKREF(target)
	TEST_ASSERT(!round.can_hit_target(ship, direct_target = TRUE, ignore_loc = TRUE, cross_failed = TRUE), "An installation shot cannot hit a guest on a different deck inside the same footprint.")
	var/obj/machinery/computer/overmap_drop_pod_console/console = allocate(__IMPLIED_TYPE__)
	var/mob/living/carbon/human/consistent/pilot = allocate(__IMPLIED_TYPE__, get_turf(ship))
	var/obj/structure/closet/overmap_drop_pod/first_pod = allocate(__IMPLIED_TYPE__, get_turf(ship))
	TEST_ASSERT(console.launch_pod(navigation, first_pod, target.id, "site", pilot), "Launch at the two-port installation.")
	var/datum/overmap/drop_flight/first_flight = first_pod.flight
	allocated += first_flight
	qdel(bay, force = TRUE)
	TEST_ASSERT(!QDELETED(target) && second.get_territory() == installation, "Losing one berth must preserve the same destination and territory.")
	first_flight.arrive()
	TEST_ASSERT(first_flight.result == "landed" && get_turf(first_pod) == ground, "The capsule must land on the same outpost after the first berth disappears.")
	TEST_ASSERT(first_flight in ship.drop_pod_reports, "The launch console must still have the outcome after touchdown.")
	TEST_ASSERT_NULL(first_flight.sector, "A completed report must release its flight sector.")
	var/obj/structure/closet/overmap_drop_pod/lost_pod = allocate(__IMPLIED_TYPE__, get_turf(ship))
	var/mob/living/carbon/human/consistent/passenger = allocate(__IMPLIED_TYPE__, lost_pod)
	ADD_TRAIT(passenger, TRAIT_GODMODE, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(console.launch_pod(navigation, lost_pod, target.id, "site", pilot), "Launch another capsule before the last berth is lost.")
	var/datum/overmap/drop_flight/lost_flight = lost_pod.flight
	allocated += lost_flight
	qdel(second_port, force = TRUE)
	TEST_ASSERT(QDELETED(target) && !length(test_sector.fixed_combat_sites), "Withdrawing the final berth must remove the contact.")
	lost_flight.arrive()
	var/datum/overmap/lost_space/incident = SSovermap.get_rescue_level(lost_pod.z)
	var/obj/item/overmap_distress_beacon/beacon = locate() in get_turf(lost_pod)
	if(beacon)
		allocated += beacon
	TEST_ASSERT(lost_flight.result == "rescue" && beacon?.active && incident?.has_casualty(passenger), "The missed capsule must retain its passenger and broadcast from the real rescue level.")
	var/datum/overmap/site/space/distress/casualty/rescue = incident.rescue_site(passenger)
	rescue.load_map()
	TEST_ASSERT(rescue.berth && rescue.entrance == get_turf(lost_pod), "The native rescue approach must lead to this capsule.")
	passenger.forceMove(get_turf(ship))
	TEST_ASSERT(!incident.has_casualty(passenger) && QDELETED(rescue), "Recovering the passenger must clear that person's rescue approach.")
