/** A moving hull can cross the shot between processing steps even when both sampled endpoints miss. */
/datum/unit_test/overmap_kinetic_crossing/Run()
	var/datum/overmap/kinetic_shot/shot = allocate(/datum/overmap/kinetic_shot)
	shot.sector_x = 0
	shot.sector_y = 0
	var/fraction = shot.contact_fraction(10, 0, 5, 5, 0, -10, 2)
	TEST_ASSERT_NOTNULL(fraction, "The swept path missed a moving hull crossing the middle of the shot.")
	TEST_ASSERT(abs(fraction - 0.3586) < 0.001, "The contact must be the entry, before the paths cross in the middle.")
	TEST_ASSERT_NULL(shot.contact_fraction(10, 0, 5, 5, 0, 0, 2), "A stationary hull clear of the trajectory must not be hit.")

/// A shot that runs out of range between processing ticks must publish its terminal echo on that tick.
/datum/unit_test/overmap_kinetic_range/Run()
	var/datum/overmap/sector/space/sector = allocate(__IMPLIED_TYPE__)
	var/datum/overmap/kinetic_shot/shot = allocate(__IMPLIED_TYPE__)
	shot.sector_ref = WEAKREF(sector)
	shot.direction_x = 1
	shot.direction_y = 0
	shot.sector_x = 0
	shot.sector_y = 0
	shot.remaining = 1
	shot.start_sector_travel(sector, world.time - 0.2 SECONDS)
	sector.step_kinetics(shot.last_update, world.time, list())
	TEST_ASSERT_NOTNULL(shot.finished_at, "The final partial step must end the shot without leaving a rounding residual.")
	TEST_ASSERT_EQUAL(shot.sector_x, 1, "The terminal echo must stop exactly at maximum range.")

/// A station behind a hull must let a shot reach it across multiple processing steps.
/datum/unit_test/overmap_kinetic_station_cover
	parent_type = /datum/unit_test/overmap_docking
	standalone_fixture_berth = TRUE

/datum/unit_test/overmap_kinetic_station_cover/Run()
	navigation.sites.Cut()
	navigation.selected_site_id = null
	navigation.prepared_site = null
	var/datum/overmap/sector/space/sector = navigation.sector
	sector.ready = TRUE
	TEST_ASSERT(navigation.kinetic_exposed(), "The target ship must be exposed to sector fire.")
	site.sector_x = 200
	site.sector_y = 0
	var/area/overmap_site/unit_test_standard_dock/deck = new
	allocated += deck
	var/turf/bottom = locate(bay.x, bay.y - 3, bay.z)
	var/turf/top = locate(bay.x, bay.y + 3, bay.z)
	for(var/turf/tile as anything in block(bottom, top))
		if(tile.y == bay.y + 1)
			continue
		tile = tile.ChangeTurf(/turf/closed/wall)
		tile.change_area(get_area(tile), deck)
	var/list/footprint = list(bottom.x, bottom.y, bottom.z, top.x, top.y, top.z)
	sector.outpost_territories = list("[bay.z]" = allocate(/datum/overmap/site_territory, bay.z, footprint, list((deck) = TRUE)))
	sector.sites[site.id] = site
	sector.register_docking_berth(site, "traffic:unit_test", "Test station")

	sector.place_ship(navigation, 170, 0, navigation.motion.heading)
	var/datum/overmap/kinetic_shot/shot = launch_test_shot(sector)
	TEST_ASSERT_NULL(shot.finished_at, "Entering the station's approach radius must leave the shot in flight.")
	step_shot(sector, shot, 1 SECONDS)
	TEST_ASSERT_NOTNULL(shot.finished_at, "The shot must contact the ship in front of the station.")
	TEST_ASSERT(abs(shot.sector_x - (navigation.motion.sector_x - navigation.radius)) < 0.05, "The contact must be with the near edge of the ship.")

	sector.place_ship(navigation, 230, navigation.motion.sector_y, navigation.motion.heading)
	shot = launch_test_shot(sector)
	step_shot(sector, shot, 2 SECONDS)
	TEST_ASSERT_NOTNULL(shot.finished_at, "The station must intercept a shot at a ship behind it.")
	TEST_ASSERT(abs(shot.sector_x - site.sector_x) < 0.05, "The shot must stop at the station before reaching the hull.")

	// The station still has width on the chart, and a shot beyond it can reach a ship behind it.
	sector.place_ship(navigation, navigation.motion.sector_x, 40, navigation.motion.heading)
	shot = launch_test_shot(sector, navigation.motion.sector_y)
	step_shot(sector, shot, 2 SECONDS)
	TEST_ASSERT(abs(shot.sector_x - site.sector_x) < 0.05, "A shot within the station's lateral extent must still hit it.")

	sector.place_ship(navigation, navigation.motion.sector_x, 20, navigation.motion.heading)
	shot = launch_test_shot(sector, navigation.motion.sector_y)
	step_shot(sector, shot, 2 SECONDS)
	TEST_ASSERT(abs(shot.sector_x - (navigation.motion.sector_x - navigation.radius)) < 0.05, "An empty gap inside the station outline must leave the shot in flight to the hull behind it.")

	sector.place_ship(navigation, navigation.motion.sector_x, 90, navigation.motion.heading)
	shot = launch_test_shot(sector, navigation.motion.sector_y)
	step_shot(sector, shot, 2 SECONDS)
	TEST_ASSERT(abs(shot.sector_x - (navigation.motion.sector_x - navigation.radius)) < 0.05, "A shot outside that extent must reach the ship behind the station.")

/datum/unit_test/overmap_kinetic_station_cover/proc/launch_test_shot(datum/overmap/sector/space/sector, shot_y = 0)
	var/datum/overmap/kinetic_shot/shot = allocate(__IMPLIED_TYPE__)
	shot.sector_ref = WEAKREF(sector)
	shot.projectile_type = /obj/projectile/bullet/overmap_kinetic/site_test
	shot.sector_x = 110
	shot.sector_y = shot_y
	shot.direction_x = 1
	shot.direction_y = 0
	shot.remaining = 160
	shot.start_sector_travel(sector)
	step_shot(sector, shot, 0.4 SECONDS)
	return shot

/datum/unit_test/overmap_kinetic_station_cover/proc/step_shot(datum/overmap/sector/space/sector, datum/overmap/kinetic_shot/shot, duration)
	sector.step_kinetics(shot.last_update, shot.last_update + duration, list((navigation) = list(navigation.motion.sector_x, navigation.motion.sector_y)))

/// A hull that stopped at the end of a crossing still intersects the shot during that interval.
/datum/overmap/kinetic_shot/unit_test_crossing
	var/datum/weakref/hit_ref
	/// Sequence of physical deliveries to the same hull within a single sector step.
	var/list/deliveries

/// Record the contacted hull; fixed site and worm tests exercise physical delivery separately.
/datum/overmap/kinetic_shot/unit_test_crossing/project_into_hull(datum/overmap/navigation/space/target, offset_x, offset_y, strength, approach_angle)
	hit_ref = WEAKREF(target)
	deliveries += src

/datum/unit_test/overmap_docking/kinetic_step_order
	parent_type = /datum/unit_test/overmap_docking/ship_pair

/datum/unit_test/overmap_docking/kinetic_step_order/Run()
	var/acceleration = navigation.get_drive_acceleration()
	TEST_ASSERT(acceleration > 0, "The real crossing hull must have working engines to brake.")
	// A full stop carries the hull 80 m. Start far enough north to cross the shot line halfway through the tick.
	var/initial_speed = sqrt(160 * acceleration)
	var/duration = ceil(initial_speed / acceleration + 1) * (1 SECONDS)
	var/crossing_time = duration / (2 SECONDS)
	var/start_y = initial_speed * crossing_time - acceleration * crossing_time ** 2 / 2
	var/shot_range = /obj/projectile/bullet/overmap_kinetic::sector_speed * duration / (1 SECONDS)
	var/crossing_x = shot_range / 2
	var/glob_x = crossing_x - 1.5 * /obj/projectile/bullet/overmap_kinetic/worm_acid::sector_speed
	var/first_contact
	for(var/reverse in list(FALSE, TRUE))
		if(reverse)
			// Reinsert the first hull last through the production registry.
			TEST_ASSERT(ship_sector.unregister(navigation) && ship_sector.register(ship.shuttle_id, navigation), "Reversing registration must keep both hulls in the sector.")
		var/from_time = max(ship_sector.simulated_until, world.time)
		ship_sector.advance_to(from_time)
		ship_sector.place_ship_at_boundary(navigation, crossing_x, start_y, 0, 0, -initial_speed, from_time)
		navigation.request_brake()
		ship_sector.start_motion_interval(navigation, from_time)
		ship_sector.place_ship_at_boundary(host_navigation, crossing_x + 40, 0, host_navigation.motion.heading, timestamp = from_time)
		var/datum/overmap/kinetic_shot/unit_test_crossing/hit = make_shot(0, 0, shot_range)
		var/datum/overmap/kinetic_shot/miss = make_shot(0, 70, shot_range)
		var/datum/overmap/kinetic_shot/short = make_shot(crossing_x - 10, 0, 20)
		var/datum/overmap/kinetic_shot/late = make_shot(crossing_x - 10, 0, 15)
		var/datum/overmap/kinetic_shot/unit_test_crossing/glob_hit = make_shot(glob_x, 0, 80)
		var/datum/overmap/kinetic_shot/unit_test_crossing/glob_miss = make_shot(glob_x, 70, 80)
		glob_hit.projectile_type = glob_miss.projectile_type = /obj/projectile/bullet/overmap_kinetic/worm_acid
		var/list/rounds = reverse ? list(glob_miss, glob_hit, late, short, miss, hit) : list(hit, miss, short, late, glob_hit, glob_miss)
		var/list/deliveries = list()
		for(var/datum/overmap/kinetic_shot/unit_test_crossing/shot as anything in rounds)
			shot.deliveries = deliveries
			var/released_at = from_time
			if(shot == late)
				released_at += duration * 0.85
			else if(shot == glob_hit || shot == glob_miss)
				released_at += duration / 2 - 1.5 SECONDS
			shot.start_sector_travel(ship_sector, released_at)
		ship_sector.advance_to(from_time + duration)
		TEST_ASSERT(abs(navigation.motion.sector_y - (start_y - 80)) < 0.05 && navigation.motion.speed == 0, "The crossing must use the native movement and finish at rest.")
		TEST_ASSERT_NOTNULL(hit.finished_at, "The crossing hull must intercept the shot before the distant stationary hull.")
		TEST_ASSERT_EQUAL(hit.hit_ref?.resolve(), navigation, "The nearer moving ship must receive the physical hit.")
		TEST_ASSERT(hit.sector_x >= crossing_x - navigation.radius - 0.05 && hit.sector_x < crossing_x, "The shot must reach the near side of the crossing hull.")
		if(reverse)
			TEST_ASSERT_EQUAL(hit.sector_x, first_contact, "Reversing both hulls and shots must preserve the contact point.")
		first_contact = hit.sector_x
		TEST_ASSERT(abs(miss.sector_x - shot_range) < 0.05, "A shot clear of both hulls must reach the end of its range.")
		TEST_ASSERT(abs(short.sector_x - (crossing_x + 10)) < 0.05, "A hull crossing after the shot ran out of range must survive the pass.")
		TEST_ASSERT(abs(late.sector_x - (crossing_x + 5)) < 0.05, "A hull that crossed before muzzle release must not intercept the shot.")
		TEST_ASSERT_EQUAL(glob_hit.hit_ref?.resolve(), navigation, "A worm glob arriving midway through the same interval must hit the crossing hull.")
		TEST_ASSERT(!glob_miss.hit_ref && abs(glob_miss.sector_x - (glob_x + 80)) < 0.05, "A worm glob off the crossing line must exhaust its range.")
		TEST_ASSERT(length(deliveries) == 2 && deliveries[1] == glob_hit && deliveries[2] == hit, "The slower glob reaches the hull's near edge first; both impact effects must follow contact time.")
		deliveries.Cut()
		for(var/datum/overmap/kinetic_shot/shot as anything in rounds)
			qdel(shot)

/datum/unit_test/overmap_docking/kinetic_step_order/proc/make_shot(x, y, distance)
	var/datum/overmap/kinetic_shot/unit_test_crossing/shot = allocate(__IMPLIED_TYPE__)
	shot.sector_ref = WEAKREF(ship_sector)
	shot.projectile_type = /obj/projectile/bullet/overmap_kinetic/site_test
	shot.sector_x = x
	shot.sector_y = y
	shot.direction_x = 1
	shot.direction_y = 0
	shot.remaining = distance
	return shot

/datum/unit_test/overmap_kinetic_sprite/Run()
	var/obj/projectile/bullet/overmap_kinetic/round = allocate(/obj/projectile/bullet/overmap_kinetic)
	TEST_ASSERT(round.icon_state in icon_states(round.icon), "The native projectile's actual icon resource must contain its sprite.")

/datum/unit_test/overmap_kinetic_projection/Run()
	var/datum/overmap/kinetic_shot/shot = allocate(/datum/overmap/kinetic_shot)
	var/x = round(world.maxx / 2)
	var/y = round(world.maxy / 2)
	var/z = run_loc_floor_bottom_left.z
	var/list/bounds = list(x - 4, y - 10, z, x + 4, y + 10, z)
	TEST_ASSERT_EQUAL(shot.deck_entry(bounds, 0, 0), locate(x, y - 12, z), "A head-on round must enter along the centre line.")
	TEST_ASSERT_EQUAL(shot.deck_entry(bounds, 0, -2), locate(x - 2, y - 12, z), "A port offset must be preserved on the narrow face.")
	TEST_ASSERT_EQUAL(shot.deck_entry(bounds, 0, 2), locate(x + 2, y - 12, z), "A starboard offset must be preserved on the narrow face.")
	TEST_ASSERT_EQUAL(shot.deck_entry(bounds, 90, 2), locate(x - 6, y - 2, z), "Turning the hull must preserve the same two-tile offset on the long face.")
	TEST_ASSERT_EQUAL(shot.deck_entry(bounds, 0, 4.25), locate(x + 4, y - 12, z), "A grazing shot inside the outer tile must reach its column.")
	TEST_ASSERT_NULL(shot.deck_entry(bounds, 0, 4.75), "A shot outside the outer tile must miss the narrow face.")

/// Two parallel sector shots straddle the outer edge of the rotated two-by-three test hull.
/datum/unit_test/overmap_docking/kinetic_edge_hit/Run()
	var/datum/overmap/sector/space/sector = navigation.sector
	sector.place_ship(navigation, 0, 0, dir2angle(ship.preferred_direction) + 90)
	var/turf/edge = locate(ship.x + 1, ship.y + 2, ship.z)
	edge = edge.ChangeTurf(/turf/closed/wall)
	var/turf/center = get_step(edge, SOUTH).ChangeTurf(/turf/closed/wall)
	for(var/turf/panel as anything in list(edge, center))
		get_step(panel, EAST).ChangeTurf(/turf/open/space)
		get_step(get_step(panel, EAST), EAST).ChangeTurf(/turf/open/space)
	var/datum/overmap/kinetic_shot/miss
	for(var/offset in list(1.25, 1.75))
		var/datum/overmap/kinetic_shot/shot = allocate(__IMPLIED_TYPE__)
		shot.sector_ref = WEAKREF(sector)
		shot.sector_x = offset
		shot.sector_y = -20
		shot.direction_x = 0
		shot.direction_y = 1
		shot.remaining = 40
		shot.start_sector_travel(sector, world.time - 1 SECONDS)
		miss = shot
	sector.step_kinetics(world.time - 1 SECONDS, world.time, list((navigation) = list(0, 0)))
	TEST_ASSERT_EQUAL(miss.sector_y, 20, "The shot clearing the hull by a quarter tile must continue to its full range.")
	var/deadline = world.time + 3 SECONDS
	UNTIL(edge.GetComponent(/datum/component/torn_wall) || world.time >= deadline)
	TEST_ASSERT(edge.GetComponent(/datum/component/torn_wall), "The shot inside the edge must hit the outer wall of the rotated hull.")
	TEST_ASSERT(!center.GetComponent(/datum/component/torn_wall), "The parallel centre row must remain untouched.")

/// Real shield interception and native hits must drive one crew cue with the strongest result.
/datum/unit_test/overmap_docking/power/combat_impact_feedback/Run()
	var/turf/mount = get_turf(ship)
	var/obj/structure/cable/wire = allocate(/obj/structure/cable, mount)
	wire.propagate_if_no_network()
	var/obj/machinery/power/rtg/abductor/generator = allocate(__IMPLIED_TYPE__, mount)
	var/obj/machinery/power/apc/apc = allocate(__IMPLIED_TYPE__, mount)
	allocate(/obj/machinery/power/terminal, mount)
	apc.make_terminal()
	apc.connect_to_network()
	apc.cell = allocate(/obj/item/stock_parts/power_store/battery/upgraded, apc)
	apc.set_machine_stat(apc.machine_stat & ~MAINT)
	apc.toggle_breaker()
	generator.process(2)
	wire.powernet.reset()
	apc.early_process()
	var/obj/machinery/overmap_combat_power/bus = allocate(__IMPLIED_TYPE__, mount)
	bus.connect_to_shuttle(FALSE, ship)
	bus.set_machine_stat(bus.machine_stat & ~NOPOWER)
	var/obj/machinery/overmap_ship_shield/shield = allocate(__IMPLIED_TYPE__, mount)
	shield.connect_to_shuttle(FALSE, ship)
	shield.set_machine_stat(shield.machine_stat & ~NOPOWER)
	var/charge_seconds = (2 MINUTES) / (1 SECONDS)
	shield.receive_power(shield.power_demand(ship, charge_seconds), charge_seconds)
	TEST_ASSERT(ship.combat_shield_active(), "A real powered field must intercept the first shot")

	var/datum/overmap/sector/space/chart = navigation.sector
	var/datum/overmap/kinetic_shot/shot = allocate(__IMPLIED_TYPE__)
	var/obj/projectile/bullet/overmap_kinetic/round_type = shot.projectile_type
	var/charge_before_hit = shield.charge
	shot.apply_impact(chart, navigation, null, null, 1, 0)
	TEST_ASSERT_EQUAL(shield.charge, charge_before_hit - initial(round_type.shield_impact), "The shield must absorb the first round")
	TEST_ASSERT(!navigation.pending_impact_feedback && !navigation.pending_impact_location, "A fully absorbed round must leave the hull impact queue empty")
	TEST_ASSERT(!navigation.pending_shield_loss, "The first hit must leave the field up")
	// Both rays clear the deck and would hit the obstacle behind it. Register the later grazing hit first.
	chart.place_ship(navigation, 0, 0, navigation.motion.heading)
	chart.contacts += new /datum/overmap/terrain(20, -8, 20, 8)
	shield.charge = 1.5 * initial(round_type.shield_impact)
	var/impacts_before = chart.next_kinetic_impact
	var/datum/overmap/kinetic_shot/first_graze = allocate(__IMPLIED_TYPE__)
	var/datum/overmap/kinetic_shot/later_graze = allocate(__IMPLIED_TYPE__)
	for(var/datum/overmap/kinetic_shot/graze as anything in list(later_graze, first_graze))
		graze.sector_ref = WEAKREF(chart)
		graze.sector_x = graze == first_graze ? -20 : -25
		graze.sector_y = 5
		graze.direction_x = 1
		graze.direction_y = 0
		graze.remaining = 55
		graze.start_sector_travel(chart, world.time - 1 SECONDS)
	chart.step_kinetics(world.time - 1 SECONDS, world.time, list((navigation) = list(0, 0)))
	TEST_ASSERT(first_graze.sector_x < 0 && !first_graze.remaining_strength, "The earliest round must stop on the near side of the raised field.")
	TEST_ASSERT_EQUAL(later_graze.sector_x, 20, "The next round must reach the obstacle beyond the depleted field.")
	TEST_ASSERT_EQUAL(later_graze.remaining_strength, 0.5, "The remaining field charge must remove half of the later round.")
	TEST_ASSERT_EQUAL(chart.next_kinetic_impact - impacts_before, 3, "The chart must record two field contacts and one downstream impact.")
	TEST_ASSERT(!shield.raised && navigation.pending_shield_loss && !navigation.pending_impact_feedback, "Losing the field to a grazing round must register shield loss without an internal hit.")

	var/turf/side = get_step(ship, EAST)
	var/obj/structure/closet/target = allocate(__IMPLIED_TYPE__, side)
	var/obj/projectile/bullet/overmap_kinetic/heavy/heavy_round = allocate(__IMPLIED_TYPE__, side)
	heavy_round.target_hull_ref = WEAKREF(ship)
	target.bullet_act(heavy_round)
	var/heavy_feedback = navigation.pending_impact_feedback
	TEST_ASSERT(heavy_feedback, "The heavy physical hit must queue a hull cue")
	TEST_ASSERT_EQUAL(navigation.pending_impact_location?.resolve(), side, "The loudest cue must use the actual location of the impact")
	TEST_ASSERT(navigation.pending_shield_loss, "The hull cue must preserve the separate shield-loss warning")

	var/obj/projectile/bullet/overmap_kinetic/light_round = allocate(__IMPLIED_TYPE__, mount)
	light_round.target_hull_ref = WEAKREF(ship)
	var/obj/structure/closet/other = allocate(__IMPLIED_TYPE__, mount)
	other.bullet_act(light_round)
	TEST_ASSERT_EQUAL(navigation.pending_impact_feedback, heavy_feedback, "A later light hit must not downgrade a heavy group")
	var/deadline = world.time + 2 SECONDS
	UNTIL(!navigation.pending_impact_feedback || world.time >= deadline)
	TEST_ASSERT(!navigation.pending_impact_feedback && !navigation.pending_shield_loss && !navigation.pending_impact_location, "One timer must consume the entire group")
	var/camera_ready_at = navigation.impact_shake_cooldown
	TEST_ASSERT(camera_ready_at > world.time, "The heavy group must give the camera time to settle")
	var/obj/projectile/bullet/overmap_kinetic/next_round = allocate(__IMPLIED_TYPE__, mount)
	next_round.target_hull_ref = WEAKREF(ship)
	other.bullet_act(next_round)
	TEST_ASSERT(navigation.pending_impact_feedback > NONE && navigation.pending_impact_feedback < heavy_feedback, "A light physical hit must queue a cue below the heavy impact")
	var/obj/projectile/bullet/overmap_kinetic/heavy/followup = allocate(__IMPLIED_TYPE__, side)
	followup.target_hull_ref = WEAKREF(ship)
	var/obj/structure/closet/new_target = allocate(__IMPLIED_TYPE__, side)
	new_target.bullet_act(followup)
	deadline = world.time + 2 SECONDS
	UNTIL(!navigation.pending_impact_feedback || world.time >= deadline)
	TEST_ASSERT_EQUAL(navigation.impact_shake_cooldown, camera_ready_at, "The next heavy group must not restart unsettled camera motion")

/datum/unit_test/torn_wall/ship_plasma
	var/turf/flank_wall
	var/turf/open/floor/flank_floor

/datum/unit_test/torn_wall/ship_plasma/Destroy()
	flank_wall?.ChangeTurf(/turf/open/indestructible)
	flank_floor?.ChangeTurf(/turf/open/indestructible)
	flank_wall = flank_floor = null
	return ..()

/// A real impact bursts one tile outward; the shield weakens the direct hit and its splash together.
/datum/unit_test/torn_wall/ship_plasma/Run()
	var/turf/entry = get_step(run_loc_floor_bottom_left, NORTH)
	test_wall = get_step(get_step(entry, EAST), EAST)
	flank_wall = get_step(test_wall, NORTHWEST).ChangeTurf(/turf/closed/wall)
	flank_floor = get_step(test_wall, SOUTHWEST).ChangeTurf(/turf/open/floor/iron)
	var/mob/living/carbon/human/bystander = allocate(/mob/living/carbon/human/consistent, flank_floor)
	var/obj/structure/closet/nearby = allocate(__IMPLIED_TYPE__, get_step(test_wall, EAST))
	var/obj/structure/closet/distant = allocate(__IMPLIED_TYPE__, get_step(nearby, EAST))
	// The first breach vents the room. Keep both splash targets at their measured distances.
	nearby.set_anchored(TRUE)
	distant.set_anchored(TRUE)
	var/datum/overmap/kinetic_shot/shot = allocate(/datum/overmap/kinetic_shot)
	for(var/strength in list(1, 0.5))
		test_wall = test_wall.ChangeTurf(/turf/closed/wall)
		var/integrity = nearby.get_integrity()
		var/obj/projectile/bullet/overmap_kinetic/energy/plasma/bolt = allocate(__IMPLIED_TYPE__, entry)
		shot.fire_incoming(bolt, 90, strength, 3)
		var/deadline = world.time + 2 SECONDS
		UNTIL(QDELETED(bolt) || world.time >= deadline)
		TEST_ASSERT(QDELETED(bolt), "The plasma bolt must complete its physical trajectory.")
		if(strength == 1)
			TEST_ASSERT(!iswallturf(test_wall), "A direct plasma hit must breach fresh plating.")
		else
			TEST_ASSERT(iswallturf(test_wall) && test_wall.GetComponent(/datum/component/torn_wall), "A half-absorbed plasma bolt must leave a repairable tear.")
		TEST_ASSERT_EQUAL(integrity - nearby.get_integrity(), 60 * strength, "Adjacent equipment must take one quarter of the remaining bolt damage.")
	TEST_ASSERT(iswallturf(flank_wall) && flank_wall.GetComponent(/datum/component/torn_wall), "The wave must crack adjacent plating diagonally.")
	TEST_ASSERT(flank_floor.burnt && bystander.get_fire_loss() > 0, "Exposed crew and flooring must be scorched diagonally.")
	TEST_ASSERT_EQUAL(distant.get_integrity(), distant.max_integrity, "The wave must stop after one tile.")

	var/obj/structure/closet/direct = allocate(__IMPLIED_TYPE__, entry)
	var/obj/projectile/bullet/overmap_kinetic/energy/plasma/bolt = allocate(__IMPLIED_TYPE__, entry)
	bolt.damage = 40
	direct.bullet_act(bolt)
	TEST_ASSERT_EQUAL(direct.max_integrity - direct.get_integrity(), 40, "The primary target must take the direct hit exactly once.")
	TEST_ASSERT(locate(/obj/effect/temp_visual/circle_wave) in entry, "A hit on equipment must emit the shockwave at the impact point.")

/datum/unit_test/overmap_autocannon_loading/Run()
	var/obj/machinery/overmap_autocannon_loader/tray = allocate(/obj/machinery/overmap_autocannon_loader)
	var/mob/living/carbon/human/gunner = allocate(/mob/living/carbon/human/consistent)
	// Keep each action open for the ordinary crew duration, including the interrupted second shell.
	gunner.add_or_update_variable_actionspeed_modifier(/datum/actionspeed_modifier/base, multiplicative_slowdown = 1)
	var/obj/item/stack/overmap_autocannon_shell/ammo = allocate(/obj/item/stack/overmap_autocannon_shell, null, 3)
	TEST_ASSERT(gunner.put_in_active_hand(ammo), "The gunner needs the stack in hand.")
	ASYNC
		tray.item_interaction(gunner, ammo, list())
	TEST_ASSERT(DOING_INTERACTION(gunner, tray) && !tray.reserve_shells, "The first shell must wait for a loading action.")
	var/deadline = world.time + 5 SECONDS
	UNTIL(tray.reserve_shells || world.time >= deadline)
	TEST_ASSERT_EQUAL(tray.reserve_shells, 1, "Exactly one round should enter the tray when its first loading action completes.")
	TEST_ASSERT(DOING_INTERACTION(gunner, tray), "Loading the second shell from the stack must start a new action.")
	gunner.dropItemToGround(ammo)
	UNTIL(!DOING_INTERACTION(gunner, tray) || world.time >= deadline)
	TEST_ASSERT(!DOING_INTERACTION(gunner, tray) && tray.reserve_shells == 1 && ammo.get_amount() == 2, "Dropping the stack must interrupt the next shell while preserving the first.")

	var/mob/living/carbon/human/helper = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/stack/overmap_autocannon_shell/last_shell = allocate(/obj/item/stack/overmap_autocannon_shell, helper)
	TEST_ASSERT(helper.put_in_active_hand(last_shell) && gunner.put_in_active_hand(ammo), "Both loaders need their own ammunition.")
	tray.reserve_shells = tray.reserve_capacity - 1
	ASYNC
		tray.item_interaction(gunner, ammo, list())
	TEST_ASSERT(DOING_INTERACTION(gunner, tray), "The gunner must be mid-load when the helper fills the last slot.")
	tray.item_interaction(helper, last_shell, list())
	deadline = world.time + 5 SECONDS
	UNTIL(!DOING_INTERACTION(gunner, tray) || world.time >= deadline)
	TEST_ASSERT_EQUAL(tray.reserve_shells, tray.reserve_capacity, "Two loaders must not overfill the last slot.")
	TEST_ASSERT(QDELETED(last_shell) && ammo.get_amount() == 2 && !DOING_INTERACTION(gunner, tray), "Only the helper who filled the slot may spend a round.")

	tray.reserve_shells--
	tray.item_interaction(gunner, ammo, list())
	var/turf/hand = get_turf(gunner)
	var/shell_visible = FALSE
	for(var/atom/movable/flick_visual/transfer in hand.vis_contents)
		if(transfer.icon == ammo.icon && transfer.icon_state == "shell")
			shell_visible = TRUE
			break
	TEST_ASSERT(shell_visible, "Loading from a cassette must animate a single round moving from the gunner to the tray.")

/// A physical shell can be withdrawn mid-stroke. Only a complete feed may arm the mounted gun.
/datum/unit_test/overmap_docking/capital_artillery/Run()
	ship.width = 8
	var/turf/pad_tile = get_step(ship, NORTH)
	var/turf/tile = pad_tile
	for(var/index in 1 to 8)
		tile = tile.ChangeTurf(index == 3 ? /turf/closed/wall : /turf/open/floor/plating)
		tile.change_area(get_area(tile), hull_area)
		tile = get_step(tile, EAST)
	var/turf/muzzle = tile.ChangeTurf(/turf/open/space)
	// Seal the loading room. The reserved exterior otherwise vents the loose round off the tray.
	var/turf/crew_tile = get_step(pad_tile, NORTH).ChangeTurf(/turf/open/floor/plating)
	get_step(pad_tile, WEST).ChangeTurf(/turf/closed/wall)
	get_step(crew_tile, WEST).ChangeTurf(/turf/closed/wall)
	get_step(crew_tile, NORTH).ChangeTurf(/turf/closed/wall)
	get_step(crew_tile, EAST).ChangeTurf(/turf/closed/wall)
	for(var/turf/inside as anything in list(pad_tile, get_step(pad_tile, EAST)))
		get_step(inside, SOUTH).ChangeTurf(/turf/closed/wall)
	var/obj/machinery/overmap_artillery_tray/tray = allocate(__IMPLIED_TYPE__, pad_tile)
	tray.setDir(EAST)
	var/obj/machinery/overmap_autocannon_loader/capital/loader = allocate(__IMPLIED_TYPE__, get_step(tray, EAST))
	loader.setDir(EAST)
	var/turf/wall = get_step(loader, EAST)
	var/obj/machinery/overmap_autocannon/heavy/capital/gun = allocate(__IMPLIED_TYPE__, get_step(wall, EAST))
	gun.setDir(EAST)
	gun.connect_to_shuttle(TRUE, ship)
	tile = get_step(gun, EAST)
	for(var/section_type in list(/obj/structure/overmap_autocannon_barrel/capital, /obj/structure/overmap_autocannon_barrel/capital/jacket, /obj/structure/overmap_autocannon_barrel/capital/chase))
		var/obj/structure/overmap_autocannon_barrel/capital/section = allocate(section_type, tile)
		section.setDir(EAST)
		tile = get_step(tile, EAST)
	var/obj/structure/overmap_autocannon_barrel/capital/muzzle/tip = allocate(__IMPLIED_TYPE__, tile)
	tip.setDir(EAST)
	TEST_ASSERT_EQUAL(gun.firing_muzzle(), muzzle, "A complete five-tile assembly must fire from its tip.")
	TEST_ASSERT_EQUAL(loader.mounted_gun(), gun, "The interior loader must link through its supporting wall.")
	var/mob/living/carbon/human/gunner = allocate(/mob/living/carbon/human/consistent, crew_tile)
	var/obj/structure/overmap_artillery_shell/shell = allocate(__IMPLIED_TYPE__, loader.loc)
	gunner.start_pulling(shell)
	tray.attack_hand(gunner, list())
	TEST_ASSERT_EQUAL(shell.loc, pad_tile, "Clicking the tray while pulling must roll the shell into place.")
	gunner.stop_pulling()
	var/deadline = world.time + 10 SECONDS
	UNTIL(loader.reserve_shells || world.time >= deadline)
	TEST_ASSERT(loader.reserve_shells && !gun.shells, "Entering the tray must begin a visible stroke before charging the gun.")
	var/atom/movable/flick_visual/hatch = loader.shutters
	TEST_ASSERT(hatch && (hatch in loader.vis_contents), "The lift must display its shutters above the incoming round.")
	var/datum/sound_token/motor = loader.lift_sound
	TEST_ASSERT(!QDELETED(motor) && motor.source == loader, "The hydraulic sound must originate at the active lift.")
	shell.forceMove(loader.loc)
	TEST_ASSERT(QDELETED(motor), "Withdrawing a round must stop the previous motor sound before another stroke.")
	TEST_ASSERT(!loader.reserve_shells && !gun.shells, "Withdrawing a shell must cancel the stroke immediately.")
	TEST_ASSERT(!loader.shutters && !(hatch in loader.vis_contents), "An interrupted cycle must release the shutters before another round enters.")
	TEST_ASSERT(shell.pixel_x == shell.base_pixel_x && shell.pixel_y == shell.base_pixel_y && shell.transform.a == 1, "An interrupted shell must return to its original position and scale.")
	shell.forceMove(pad_tile)
	var/obj/structure/overmap_artillery_shell/next_shell = allocate(__IMPLIED_TYPE__, loader.loc)
	TEST_ASSERT(!next_shell.Move(pad_tile, WEST), "A second shell must wait outside the occupied intake tile.")
	deadline = world.time + 12 SECONDS
	UNTIL(gun.shells || world.time >= deadline)
	TEST_ASSERT(gun.shells == 1 && QDELETED(shell), "Exactly one physical shell must become a single ready shot.")
	TEST_ASSERT(next_shell.Move(pad_tile, WEST), "The waiting shell must be able to roll onto the cleared intake tile.")
	TEST_ASSERT_NULL(loader.lift_sound, "A completed stroke must release the motor sound when the shell locks in.")
	ship.combat_power_managed = TRUE
	gun.capacitor_charge = gun.energy_per_shot
	var/obj/machinery/computer/overmap_weapon_console/controls = allocate(__IMPLIED_TYPE__, pad_tile)
	controls.connect_to_shuttle(TRUE, ship)
	var/heading = gun.firing_heading(navigation)
	var/cx = navigation.motion.sector_x
	var/cy = navigation.motion.sector_y
	TEST_ASSERT_NULL(gun.aim_at(navigation, cx + 500 * sin(heading + 16), cy + 500 * cos(heading + 16)), "A target outside the 30-degree sector must be rejected.")
	TEST_ASSERT_NULL(gun.aim_at(navigation, cx + 521 * sin(heading), cy + 521 * cos(heading)), "The gun must reject an aim point beyond 520 metres.")
	var/aim_x = cx + 500 * sin(heading + 14)
	var/aim_y = cy + 500 * cos(heading + 14)
	TEST_ASSERT(gun.start_burst(controls, gunner, navigation, aim_x, aim_y), "A loaded gun must fire at 500 metres inside the narrow sector.")
	var/obj/effect/projectile/muzzle/capital/flash = locate() in muzzle
	TEST_ASSERT(flash && flash.pixel_x == -80 && flash.pixel_y == -64, "The capital flash must originate at the lip of the east-facing gun.")
	TEST_ASSERT(!gun.start_burst(controls, gunner, navigation, aim_x, aim_y) && !gun.shells && !isnull(gun.last_shot_time), "Two requests must produce only the one loaded shot.")
	tip.setDir(WEST)
	TEST_ASSERT_NULL(gun.firing_muzzle(), "A reversed muzzle section must disable firing.")
	tip.setDir(EAST)
	wall.ChangeTurf(/turf/open/floor/plating)
	TEST_ASSERT(!gun.is_mounted(ship) && !loader.mounted_gun(), "Losing the supporting wall must disconnect the mount and feed.")
	wall.ChangeTurf(/turf/closed/indestructible/riveted)
	TEST_ASSERT_EQUAL(loader.mounted_gun(), gun, "Replacing the support with Trurl's riveted hull wall must reconnect the feed.")

/// One full interception, then a depleted field and a second hit on the same exposed hull section.
/datum/unit_test/overmap_docking/power/capital_impact/Run()
	var/turf/mount = get_turf(ship)
	var/obj/structure/cable/wire = allocate(/obj/structure/cable, mount)
	wire.propagate_if_no_network()
	var/obj/machinery/power/rtg/abductor/generator = allocate(__IMPLIED_TYPE__, mount)
	var/obj/machinery/power/apc/apc = allocate(/obj/machinery/power/apc, mount)
	apc.make_terminal()
	apc.connect_to_network()
	apc.cell = allocate(/obj/item/stock_parts/power_store/battery/upgraded, apc)
	apc.set_machine_stat(apc.machine_stat & ~MAINT)
	apc.toggle_breaker()
	generator.process(2)
	wire.powernet.reset()
	var/obj/machinery/overmap_combat_power/bus = allocate(__IMPLIED_TYPE__, mount)
	bus.connect_to_shuttle(FALSE, ship)
	var/obj/machinery/overmap_ship_shield/shield = allocate(__IMPLIED_TYPE__, mount)
	shield.connect_to_shuttle(FALSE, ship)
	shield.set_machine_stat(shield.machine_stat & ~NOPOWER)
	bus.set_machine_stat(bus.machine_stat & ~NOPOWER)

	var/turf/center = get_step(ship, NORTHEAST).ChangeTurf(/turf/closed/wall)
	var/turf/adjoining = get_step(center, SOUTH).ChangeTurf(/turf/closed/wall)
	var/turf/foreign = get_step(center, NORTH).ChangeTurf(/turf/closed/wall)
	foreign.change_area(get_area(foreign), exterior)
	// Reserve a clear entry corridor just beyond the eastern side of the hull.
	get_step(center, EAST).ChangeTurf(/turf/open/space)
	get_step(get_step(center, EAST), EAST).ChangeTurf(/turf/open/space)
	var/datum/overmap/kinetic_shot/shot = allocate(__IMPLIED_TYPE__)
	shot.projectile_type = /obj/machinery/overmap_autocannon/heavy/capital::projectile_type
	var/heading = 270 + navigation.motion.heading - dir2angle(ship.preferred_direction)
	shot.direction_x = sin(heading)
	shot.direction_y = cos(heading)
	var/heavy_burst = /obj/machinery/overmap_autocannon/heavy::burst_size
	TEST_ASSERT(initial(shot.projectile_type.damage) > heavy_burst * /obj/projectile/bullet/overmap_kinetic/heavy::damage, "One capital shell must outdamage a full heavy burst.")
	var/charge_seconds = (2 MINUTES) / (1 SECONDS)
	shield.receive_power(shield.power_demand(ship, charge_seconds), charge_seconds)
	// Enough to stop the first shell and absorb three quarters of the second.
	shield.charge = 1680 KILO JOULES
	TEST_ASSERT(ship.combat_shield_active(), "The real powered field must be raised before impact.")
	shot.apply_impact(navigation.sector, navigation, null, null, 0, 0)
	TEST_ASSERT_EQUAL(shield.charge, 720 KILO JOULES, "One intercepted capital shell must drain 960 kJ.")
	TEST_ASSERT(iswallturf(center) && !center.GetComponent(/datum/component/torn_wall), "The shield must protect the fresh wall.")
	shot.apply_impact(navigation.sector, navigation, null, null, 0, 0)
	var/deadline = world.time + 3 SECONDS
	UNTIL(center.GetComponent(/datum/component/torn_wall) || world.time >= deadline)
	TEST_ASSERT(!shield.raised && iswallturf(center) && center.GetComponent(/datum/component/torn_wall), "The remaining field must reduce the next hit to a repairable tear.")
	TEST_ASSERT(!adjoining.GetComponent(/datum/component/torn_wall) && iswallturf(adjoining), "A stopped breach must leave the adjoining panel intact.")
	shot.apply_impact(navigation.sector, navigation, null, null, 0, 0)
	deadline = world.time + 3 SECONDS
	UNTIL(!iswallturf(adjoining) || world.time >= deadline)
	TEST_ASSERT(!iswallturf(center) && !iswallturf(adjoining), "An unshielded hit must breach the struck wall and the fresh adjacent panel.")
	TEST_ASSERT(iswallturf(foreign) && !foreign.GetComponent(/datum/component/torn_wall), "Damage must stop at the edge of the target's hull area.")

/// Strike shipboard equipment and check the footprint as well as native wall and machinery damage.
/datum/unit_test/overmap_docking/capital_blast/Run()
	ship.width = 14
	ship.height = 7
	var/turf/center = locate(ship.x + 5, ship.y + 3, ship.z)
	var/turf/outside = locate(center.x + 7, center.y, center.z)
	for(var/turf/tile as anything in block(get_step(center, SOUTHWEST), outside))
		tile = tile.ChangeTurf(/turf/open/floor/plating)
		tile.change_area(get_area(tile), hull_area)
	var/turf/diagonal = get_step(center, SOUTHEAST).ChangeTurf(/turf/closed/wall)
	var/turf/core_edge = locate(center.x + 2, center.y, center.z)
	var/turf/heavy_edge = locate(center.x + 4, center.y, center.z)
	var/turf/light_edge = locate(center.x + 6, center.y, center.z)
	var/turf/foreign = get_step(center, NORTH).ChangeTurf(/turf/closed/wall)
	var/obj/machinery/overmap_artillery_tray/target = allocate(__IMPLIED_TYPE__, center)
	var/obj/machinery/overmap_artillery_tray/equipment = allocate(__IMPLIED_TYPE__, core_edge)
	var/obj/projectile/bullet/overmap_kinetic/heavy/capital/round = allocate(__IMPLIED_TYPE__, center)
	round.target_hull_ref = WEAKREF(ship)
	target.bullet_act(round)
	TEST_ASSERT((core_edge in SSexplosions.highturf) && (diagonal in SSexplosions.highturf), "The two-tile core must include diagonal hull and installed equipment.")
	TEST_ASSERT((heavy_edge in SSexplosions.medturf) && (light_edge in SSexplosions.lowturf), "An unshielded impact must reach four tiles at heavy severity and six at light severity.")
	TEST_ASSERT(!(outside in SSexplosions.lowturf) && !(foreign in SSexplosions.highturf), "The blast must stop at its radius and at the edge of the target area.")
	var/deadline = world.time + 5 SECONDS
	UNTIL((QDELETED(equipment) && !iswallturf(diagonal)) || world.time >= deadline)
	TEST_ASSERT(QDELETED(equipment) && !iswallturf(diagonal) && iswallturf(foreign), "The actual explosion must remove nearby equipment and the diagonal hull panel within the target.")
