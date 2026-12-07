/// Both autonomous orders and manual attacks use the same melee chain against an airlock.
/datum/unit_test/tanya_relay_attack_airlock/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/turf/unit_turf = get_step(home, NORTH)
	var/turf/door_turf = get_step(unit_turf, EAST)
	var/obj/machinery/tanya_relay/relay = allocate(/obj/machinery/tanya_relay, home)
	var/obj/item/tanya_chassis/chassis = allocate(/obj/item/tanya_chassis, relay)
	var/obj/machinery/door/airlock/door = allocate(/obj/machinery/door/airlock, door_turf)
	TEST_ASSERT(relay.launch(chassis, unit_turf, null, null), "The fixture must deploy an autonomous droid.")
	var/mob/living/basic/tanya_droid/unit = relay.droids[1]
	unit.set_combat_mode(TRUE)
	allocated += unit

	TEST_ASSERT(unit.receive_order("attack", door), "The relay droid must accept an attack order against a reachable airlock.")
	var/initial_integrity = door.get_integrity()
	unit.ClickOn(door, "")
	TEST_ASSERT(door.get_integrity() < initial_integrity, "A manual droid melee attack must overcome normal airlock deflection.")
	var/post_manual_integrity = door.get_integrity()
	var/attack_deadline = world.time + 5 SECONDS
	UNTIL(QDELETED(door) || door.get_integrity() < post_manual_integrity || world.time >= attack_deadline)
	TEST_ASSERT(!QDELETED(door) && door.get_integrity() < post_manual_integrity, "The autonomous melee subtree must also reach and damage the airlock.")

	door.resistance_flags |= INDESTRUCTIBLE
	unit.ai_controller.SelectBehaviors(0.1)
	TEST_ASSERT_EQUAL(unit.order, "hold", "The droid must stop attacking a target that it can no longer damage.")
	TEST_ASSERT_NULL(unit.ai_controller.blackboard[BB_CURRENT_PET_TARGET], "The invalid attack target must be removed.")

/// Combat pathing should choose the reachable flank and reroute when an ally steps into the passage.
/datum/unit_test/tanya_relay_combat_path/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/turf/start = locate(home.x, home.y + 2, home.z)
	var/turf/target_turf = locate(home.x + 4, home.y + 2, home.z)
	var/turf/shortest_flank = locate(home.x + 3, home.y + 3, home.z)
	var/turf/passage = locate(home.x + 2, home.y + 3, home.z)
	var/obj/machinery/tanya_relay/relay = allocate(/obj/machinery/tanya_relay, home)
	var/obj/item/tanya_chassis/chassis = allocate(/obj/item/tanya_chassis, relay)
	var/obj/item/tanya_chassis/blocker_chassis = allocate(/obj/item/tanya_chassis, relay)
	var/obj/machinery/door/airlock/target = allocate(/obj/machinery/door/airlock, target_turf)
	// A public closed airlock and two windows block the direct route.
	allocate(/obj/machinery/door/airlock/glass, locate(home.x + 2, home.y + 2, home.z))
	allocate(/obj/structure/window/fulltile, locate(home.x + 2, home.y + 1, home.z))
	allocate(/obj/structure/window/fulltile, locate(home.x + 2, home.y, home.z))
	TEST_ASSERT(relay.launch(chassis, start, null, null), "The fixture must deploy its attacker.")
	TEST_ASSERT(relay.launch(blocker_chassis, get_step(home, EAST), null, null), "The fixture must deploy its idle squadmate.")
	var/mob/living/basic/tanya_droid/unit = relay.droids[1]
	unit.set_combat_mode(TRUE)
	var/mob/living/basic/tanya_droid/blocker = relay.droids[2]
	allocated += list(unit, blocker)
	TEST_ASSERT(unit.receive_order("attack", target), "The attack order must be accepted.")

	unit.ai_controller.SelectBehaviors(0.1)
	unit.ai_controller.SelectBehaviors(0.1)
	TEST_ASSERT_EQUAL(unit.ai_controller.blackboard["BB_relay_melee_slot"], shortest_flank, "The first reservation should be the flank with the shortest walkable route.")
	var/datum/move_loop/has_target/jps/initial_route = GLOB.move_manager.processing_on(unit, SSai_movement)
	TEST_ASSERT(initial_route && (passage in initial_route.movement_path), "The first planned route should use the open passage.")

	blocker.forceMove(passage)
	var/initial_integrity = target.get_integrity()
	var/attack_deadline = world.time + 6 SECONDS
	UNTIL(target.get_integrity() < initial_integrity || world.time >= attack_deadline)
	TEST_ASSERT(target.get_integrity() < initial_integrity, "The droid should take the other passage and attack after the original passage is blocked.")
	TEST_ASSERT_EQUAL(blocker.loc, passage, "The attacking droid must not displace its idle squadmate.")

/// A real attacker prompts nearby autonomous units to defend a deployed body.
/datum/unit_test/tanya_relay_defend_squad/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/turf/victim_turf = get_step(home, NORTH)
	var/turf/guard_turf = get_step(victim_turf, EAST)
	var/turf/hostile_turf = get_step(victim_turf, NORTH)
	var/obj/machinery/tanya_relay/relay = allocate(/obj/machinery/tanya_relay, home)
	var/obj/item/tanya_chassis/victim_stock = allocate(/obj/item/tanya_chassis, relay)
	var/obj/item/tanya_chassis/guard_stock = allocate(/obj/item/tanya_chassis, relay)
	TEST_ASSERT(relay.launch(victim_stock, victim_turf, null, null), "The fixture must deploy the defender's squadmate.")
	TEST_ASSERT(relay.launch(guard_stock, guard_turf, null, null), "The fixture must deploy the nearby guard.")
	var/mob/living/basic/tanya_droid/victim = relay.droids[1]
	var/mob/living/basic/tanya_droid/guard = relay.droids[2]
	guard.set_combat_mode(TRUE)
	victim.set_combat_mode(TRUE)
	allocated += list(victim, guard)
	var/mob/living/basic/tanya_droid/attacker = allocate(/mob/living/basic/tanya_droid, hostile_turf)

	guard.ai_controller.SelectBehaviors(0.1)
	TEST_ASSERT_EQUAL(guard.order, "hold", "An unmarked and peaceful target must be ignored.")
	var/turf/follow_destination = get_step(guard_turf, EAST)
	TEST_ASSERT(guard.receive_order("move", follow_destination), "The guard must start with a movement order.")
	SEND_SIGNAL(victim, COMSIG_ATOM_WAS_ATTACKED, attacker, ATTACKER_DAMAGING_ATTACK, NORTH)
	guard.ai_controller.SelectBehaviors(0.1)
	TEST_ASSERT_EQUAL(guard.order, "attack", "An autonomous squadmate who sees the attacker must respond.")
	TEST_ASSERT_EQUAL(guard.ai_controller.blackboard[BB_CURRENT_PET_TARGET], attacker, "The temporary order must target the actual attacker.")
	TEST_ASSERT_EQUAL(length(relay.hostile_targets), 0, "Self-defense must not add an operator's hostile mark.")
	// Each changed subtree starts on the tick after its order was set.
	guard.ai_controller.SelectBehaviors(0.1)
	victim.ai_controller.SelectBehaviors(0.1)
	victim.ai_controller.SelectBehaviors(0.1)
	var/turf/victim_slot = victim.ai_controller.blackboard["BB_relay_melee_slot"]
	var/turf/guard_slot = guard.ai_controller.blackboard["BB_relay_melee_slot"]
	TEST_ASSERT(victim_slot && guard_slot && victim_slot != guard_slot, "The two attacking droids must reserve distinct melee positions.")

	attacker.death()
	guard.ai_controller.SelectBehaviors(0.1)
	TEST_ASSERT_EQUAL(guard.order, "move", "The guard must resume its previous order after the attacker is defeated.")
	TEST_ASSERT_EQUAL(guard.ai_controller.blackboard[BB_CURRENT_PET_TARGET], follow_destination, "The movement destination must survive temporary combat.")

/// A hostile identification requires sight and ends immediately when the operator clears it.
/datum/unit_test/tanya_relay_marked_contact/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/turf/unit_turf = get_step(home, NORTH)
	var/turf/destination = get_step(unit_turf, EAST)
	var/turf/contact_turf = get_step(destination, EAST)
	var/turf/hiding_turf = get_step(contact_turf, EAST)
	var/obj/machinery/tanya_relay/relay = allocate(/obj/machinery/tanya_relay, home)
	var/obj/item/tanya_chassis/chassis = allocate(/obj/item/tanya_chassis, relay)
	TEST_ASSERT(relay.launch(chassis, unit_turf, null, null), "The fixture must deploy the mark observer.")
	var/mob/living/basic/tanya_droid/unit = relay.droids[1]
	unit.set_combat_mode(TRUE)
	allocated += unit
	var/mob/living/basic/tanya_droid/marked = allocate(/mob/living/basic/tanya_droid, contact_turf)
	var/obj/structure/closet/concealment = allocate(/obj/structure/closet, hiding_turf)
	var/datum/component/tanya_order_displays/displays = relay.GetComponent(/datum/component/tanya_order_displays)
	TEST_ASSERT(!relay.mark_hostile(unit), "A squadmate cannot be registered as an enemy.")
	TEST_ASSERT(relay.mark_hostile(marked), "The identified external body must be added.")
	TEST_ASSERT(marked in displays.visible_hostiles(unit, null, view(MAX_CAMERA_RANGE, unit)), "A pilot must see the operator's mark on a visible target.")
	marked.forceMove(concealment)
	TEST_ASSERT(!(marked in displays.visible_hostiles(unit, null, view(MAX_CAMERA_RANGE, unit))), "A concealed target must not be tagged through the pilot's view.")
	unit.ai_controller.SelectBehaviors(0.1)
	TEST_ASSERT_EQUAL(unit.order, "hold", "An unseen marked body must not draw aggro.")

	marked.forceMove(contact_turf)
	unit.setDir(EAST)
	COOLDOWN_RESET(unit, hostile_scan)
	unit.ai_controller.SelectBehaviors(0.1)
	TEST_ASSERT_EQUAL(unit.ai_controller.blackboard[BB_CURRENT_PET_TARGET], marked, "A visible marked body must be acquired.")

	TEST_ASSERT(unit.receive_order("move", destination), "The operator can redirect a drone that is already engaging a mark.")
	COOLDOWN_RESET(unit, hostile_scan)
	unit.ai_controller.SelectBehaviors(0.1)
	TEST_ASSERT_EQUAL(unit.order, "move", "A visible mark must not override the operator's movement order.")
	TEST_ASSERT_EQUAL(unit.ai_controller.blackboard[BB_CURRENT_PET_TARGET], destination, "The commanded tile must remain the active destination.")
	var/deadline = world.time + 5 SECONDS
	UNTIL(unit.loc == destination || world.time >= deadline)
	TEST_ASSERT_EQUAL(unit.loc, destination, "The droid must reach the requested tile with the mark still visible.")
	deadline = world.time + 3 SECONDS
	UNTIL(unit.order == "attack" || world.time >= deadline)
	TEST_ASSERT_EQUAL(unit.ai_controller.blackboard[BB_CURRENT_PET_TARGET], marked, "The droid can reacquire the visible mark after arriving.")

	marked.forceMove(concealment)
	unit.ai_controller.SelectBehaviors(0.1)
	TEST_ASSERT_EQUAL(unit.ai_controller.blackboard[BB_CURRENT_PET_TARGET], contact_turf, "A search must use the last visible tile, not the hidden body or its new tile.")
	TEST_ASSERT(relay.unmark_hostile(WEAKREF(marked)), "A mark can be removed after the body moves out of sight.")
	unit.ai_controller.SelectBehaviors(0.1)
	TEST_ASSERT_EQUAL(unit.order, "hold", "Removing a mark must end an engagement based on that mark.")

	var/turf/patrol_destination = get_step(destination, NORTH)
	var/obj/item/gun/ballistic/automatic/carwo/auto/machinegun/top_fed/tanya/gun = locate() in unit.modules
	TEST_ASSERT(unit.set_autonomous_weapon(gun), "The patroller must use its assigned gun.")
	TEST_ASSERT(unit.receive_order("patrol", hiding_turf, patrol_destination), "The droid must accept a two-point patrol.")
	marked.forceMove(contact_turf)
	TEST_ASSERT(relay.mark_hostile(marked), "The target can be marked again.")
	marked.forceMove(concealment)
	unit.ai_controller.SelectBehaviors(0.1)
	TEST_ASSERT_EQUAL(unit.order, "patrol", "A concealed mark must leave the patrol active.")
	marked.forceMove(contact_turf)
	unit.setDir(EAST)
	COOLDOWN_RESET(unit, hostile_scan)
	unit.ai_controller.SelectBehaviors(0.1)
	TEST_ASSERT_EQUAL(unit.order, "attack", "A visible mark must pause an active patrol.")
	var/initial_ammo = gun.magazine.ammo_count()
	var/turf/firing_tile = unit.loc
	deadline = world.time + 3 SECONDS
	UNTIL(gun.magazine.ammo_count() < initial_ammo || world.time >= deadline)
	TEST_ASSERT(gun.magazine.ammo_count() < initial_ammo, "The patroller must fire on the mark.")
	TEST_ASSERT_EQUAL(unit.loc, firing_tile, "The patroller must stop moving while firing.")
	marked.forceMove(concealment)
	unit.ai_controller.SelectBehaviors(0.1)
	TEST_ASSERT_EQUAL(unit.order, "patrol", "Losing sight of a mark must resume the patrol immediately.")
	TEST_ASSERT_EQUAL(unit.ai_controller.blackboard[BB_CURRENT_PET_TARGET], patrol_destination, "The patroller must resume the interrupted leg.")

/datum/unit_test/tanya_relay_assigned_weapon/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/turf/unit_turf = get_step(home, NORTH)
	var/turf/target_turf = get_step(get_step(unit_turf, EAST), EAST)
	var/obj/machinery/tanya_relay/relay = allocate(/obj/machinery/tanya_relay, home)
	var/obj/item/tanya_chassis/chassis = allocate(/obj/item/tanya_chassis, relay)
	TEST_ASSERT(relay.launch(chassis, unit_turf, null, null), "The squad droid must deploy.")
	var/mob/living/basic/tanya_droid/unit = relay.droids[1]
	allocated += unit
	var/mob/living/basic/tanya_droid/target = allocate(/mob/living/basic/tanya_droid, target_turf)
	var/obj/item/gun/ballistic/automatic/carwo/auto/machinegun/top_fed/tanya/gun = locate() in unit.modules
	var/obj/item/melee/energy/blade/hardlight/tanya/blade = locate() in unit.modules
	var/datum/action/innate/tanya_combat_mode/mode_action = locate() in unit.actions
	TEST_ASSERT_EQUAL(mode_action.button_icon_state, "lily", "The normal mode must display the lily.")
	TEST_ASSERT(unit.set_autonomous_weapon(gun), "An owned gun can be assigned.")
	TEST_ASSERT(relay.mark_hostile(target), "The relay must register the visible target.")
	unit.ai_controller.SelectBehaviors(0.1)
	TEST_ASSERT_EQUAL(unit.order, "hold", "A marked target must not trigger a normal-mode attack.")
	unit.set_combat_mode(TRUE)
	unit.setDir(EAST)
	COOLDOWN_RESET(unit, hostile_scan)
	TEST_ASSERT_EQUAL(mode_action.button_icon_state, "e_sword_on_purple", "Combat mode must display the purple sword.")
	var/initial_ammo = gun.magazine.ammo_count()
	for(var/attempt in 1 to 5)
		unit.ai_controller.SelectBehaviors(0.1)
		sleep(1)
		if(gun.magazine.ammo_count() < initial_ammo)
			break
	TEST_ASSERT_EQUAL(unit.selected_module, gun, "The autonomous droid must equip the assigned gun.")
	TEST_ASSERT(gun.magazine.ammo_count() < initial_ammo, "The assigned gun must fire at the visible contact.")
	TEST_ASSERT(unit.set_autonomous_weapon(blade), "The droid must accept its blade while engaged.")
	TEST_ASSERT_EQUAL(unit.selected_module, blade, "Changing the assigned weapon must switch to the blade.")
	TEST_ASSERT_EQUAL(unit.engagement_subtree(), unit.combat_subtree, "The blade must use melee behavior.")
	unit.set_combat_mode(FALSE)
	TEST_ASSERT_NULL(unit.selected_module, "Returning to normal mode must holster the weapon.")
	TEST_ASSERT_EQUAL(unit.autonomous_weapon, blade, "Returning to normal mode must keep the assignment.")

/datum/unit_test/tanya_relay_move_stop/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/turf/door_tile = locate(home.x + 3, home.y + 2, home.z)
	var/turf/wall_tile = locate(home.x + 3, home.y + 3, home.z)
	var/turf/occupied = locate(home.x + 4, home.y + 1, home.z)
	var/obj/machinery/tanya_relay/relay = allocate(/obj/machinery/tanya_relay, home)
	var/obj/item/tanya_chassis/first_stock = allocate(/obj/item/tanya_chassis, relay)
	var/obj/item/tanya_chassis/second_stock = allocate(/obj/item/tanya_chassis, relay)
	TEST_ASSERT(relay.launch(first_stock, get_step(home, NORTH)), "The first droid must deploy.")
	TEST_ASSERT(relay.launch(second_stock, get_step(home, NORTHEAST)), "The second droid must deploy.")
	var/mob/living/basic/tanya_droid/first = relay.droids[1]
	var/mob/living/basic/tanya_droid/second = relay.droids[2]
	relay.select_unit(first)
	relay.select_unit(second, TRUE)
	var/obj/machinery/door/airlock/instant/door = allocate(/obj/machinery/door/airlock/instant, door_tile)
	door.req_access = list(ACCESS_ENGINEERING)
	door.set_machine_stat(door.machine_stat & ~NOPOWER)
	TEST_ASSERT_EQUAL(relay.issue_tactical_order("context", door), 2, "A door click must give both droids a movement order.")
	TEST_ASSERT_EQUAL(first.ai_controller.blackboard[BB_CURRENT_PET_TARGET], door_tile, "The first droid must claim the door tile.")
	var/turf/second_stop = second.ai_controller.blackboard[BB_CURRENT_PET_TARGET]
	TEST_ASSERT_EQUAL(get_dist(second_stop, door_tile), 1, "The second droid must claim an adjacent tile.")
	var/deadline = world.time + 8 SECONDS
	UNTIL((first.order == "hold" && second.order == "hold") || world.time >= deadline)
	TEST_ASSERT(!door.density && first.loc == door_tile && second.loc == second_stop, "The droids must open the door and settle at distinct tiles.")

	allocate(/obj/structure/falsewall, wall_tile)
	allocate(/mob/living/basic/tanya_droid, occupied)
	TEST_ASSERT_EQUAL(relay.issue_tactical_order("move", wall_tile), 2, "Both droids must receive a stop near the wall.")
	TEST_ASSERT_EQUAL(get_dist(first.ai_controller.blackboard[BB_CURRENT_PET_TARGET], wall_tile), 1, "The first droid must stop next to the wall.")
	TEST_ASSERT_EQUAL(get_dist(second.ai_controller.blackboard[BB_CURRENT_PET_TARGET], wall_tile), 1, "The second droid must stop next to the wall.")
	TEST_ASSERT(first.ai_controller.blackboard[BB_CURRENT_PET_TARGET] != second.ai_controller.blackboard[BB_CURRENT_PET_TARGET], "The wall stops must be distinct.")
	relay.select_unit(first)
	relay.issue_tactical_order("move", occupied)
	TEST_ASSERT_EQUAL(get_dist(first.ai_controller.blackboard[BB_CURRENT_PET_TARGET], occupied), 1, "Even a single droid must stop next to an occupied point.")

/datum/unit_test/tanya_relay_pilot_controls/Run()
	var/mob/living/basic/tanya_droid/unit = allocate(/mob/living/basic/tanya_droid, run_loc_floor_bottom_left)
	var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	var/datum/action/innate/tanya_weapon/weapon = locate() in unit.actions
	var/datum/action/innate/tanya_reload/reload = locate() in unit.actions
	TEST_ASSERT_EQUAL(unit.icon, unit.normal_mode_icon, "A new droid must use the ordinary-mode sheet.")
	TEST_ASSERT_EQUAL(unit.icon_state, "817 base", "The ordinary-mode DMI state must be active.")
	TEST_ASSERT_NOTNULL(weapon, "The droid must have a weapon action.")
	TEST_ASSERT_NOTNULL(reload, "A machinegun droid must have a reload action.")
	TEST_ASSERT(!weapon.IsAvailable() && !reload.IsAvailable(), "Both combat actions must be disabled in normal mode.")
	unit.set_combat_mode(TRUE)
	TEST_ASSERT_EQUAL(unit.icon, unit.combat_mode_icon, "Combat mode must show the combat sheet.")
	TEST_ASSERT(weapon.IsAvailable() && reload.IsAvailable(), "Both buttons must be available in combat mode even with the gun holstered.")
	unit.set_combat_mode(FALSE)
	TEST_ASSERT_EQUAL(unit.icon, unit.normal_mode_icon, "Leaving combat mode must restore the ordinary sprite.")
	TEST_ASSERT(!weapon.IsAvailable() && !reload.IsAvailable(), "Leaving combat mode must disable both buttons.")
	unit.set_move_intent(MOVE_INTENT_RUN)
	human.set_move_intent(MOVE_INTENT_RUN)
	var/run_delay = human.cached_multiplicative_slowdown
	TEST_ASSERT_EQUAL(unit.cached_multiplicative_slowdown, run_delay, "The droid must use the human running delay.")
	var/datum/hud/dextrous/tanya/hud = allocate(/datum/hud/dextrous/tanya, unit)
	unit.set_hud_used(hud)
	var/atom/movable/screen/mov_intent/move_button = hud.screen_objects[HUD_MOB_MOVE_INTENT]
	TEST_ASSERT_NOTNULL(move_button, "The pilot HUD must provide the native movement toggle.")
	var/datum/move_loop/has_target/jps/route = unit.ai_controller.ai_movement.start_moving_towards(unit.ai_controller, run_loc_floor_top_right, 0)
	TEST_ASSERT_NOTNULL(route, "The autonomous droid must start a route.")
	TEST_ASSERT_EQUAL(route.delay, max(run_delay, world.tick_lag), "The route must start at running speed.")
	// A stale delay makes the refresh observable even when CI configures equal walk and run delays.
	route.delay += world.tick_lag
	move_button.toggle(unit)
	human.set_move_intent(MOVE_INTENT_WALK)
	var/walk_delay = human.cached_multiplicative_slowdown
	TEST_ASSERT_EQUAL(move_button.icon_state, "walking", "The HUD must show walking once toggled.")
	TEST_ASSERT_EQUAL(unit.cached_multiplicative_slowdown, walk_delay, "The droid must use the human walking delay.")
	TEST_ASSERT_EQUAL(route.delay, max(walk_delay, world.tick_lag), "The active route must adopt the walking delay.")
	route.delay += world.tick_lag
	move_button.toggle(unit)
	TEST_ASSERT_EQUAL(move_button.icon_state, "running", "The HUD must show running after toggling back.")
	TEST_ASSERT_EQUAL(route.delay, max(run_delay, world.tick_lag), "The same route must return to running speed.")
	TEST_ASSERT_EQUAL(unit.cached_multiplicative_slowdown, run_delay, "The droid must return to the human running delay.")
	TEST_ASSERT_EQUAL(unit.get_num_hand_slots(), 1, "The droid must still have a single hand.")
	TEST_ASSERT(!unit.cycle_hand(), "Cycling a single hand must be ignored.")
	TEST_ASSERT_EQUAL(capitalize_word("проверка"), "Проверка", "The chat capitalization helper must support Cyrillic.")
	var/expected_portrait = icon2base64(icon(unit.normal_mode_icon, unit.normal_mode_icon_state, SOUTH, 1))
	TEST_ASSERT_EQUAL(tanya_relay_portrait(unit.type), expected_portrait, "Stock portraits must use the ordinary sprite.")
	unit.death()
	TEST_ASSERT_EQUAL(unit.icon, initial(unit.icon), "Death must restore the original wreck sprite sheet.")
	TEST_ASSERT_EQUAL(unit.icon_state, initial(unit.icon_dead), "The original destroyed sprite must still be used.")

/datum/unit_test/tanya_relay_combat_sprites/Run()
	var/list/body_types = list(
		/mob/living/basic/tanya_droid/assault,
		/mob/living/basic/tanya_droid/laser,
		/mob/living/basic/tanya_droid/medic,
		/mob/living/basic/tanya_droid/commander,
	)
	for(var/body_type in body_types)
		var/mob/living/basic/tanya_droid/unit = allocate(body_type)
		var/datum/action/innate/tanya_tasks/tasks = locate() in unit.actions
		TEST_ASSERT(tasks?.IsAvailable(), "[body_type] must have access to the task briefing.")
		var/is_commander = body_type == /mob/living/basic/tanya_droid/commander
		var/expected_icon = is_commander ? 'modular_bandastation/overmap/icons/droid_relay_commander_combat.dmi' : 'modular_bandastation/overmap/icons/droid_relay_combat.dmi'
		var/expected_state = is_commander ? "817 combat beret" : "817 combat"
		var/expected_combat_text = is_commander ? "Берет сидит безупречно" : "Сине-красная броня"
		TEST_ASSERT_EQUAL(unit.icon_state, "817 base", "[body_type] must start with the regular appearance.")
		TEST_ASSERT(findtext(jointext(unit.examine(unit), "\n"), "Под аккуратной формой"), "[body_type] must show the normal description on examine.")
		unit.set_combat_mode(TRUE)
		TEST_ASSERT_EQUAL(unit.icon, expected_icon, "[body_type] must use its designated combat sheet.")
		TEST_ASSERT_EQUAL(unit.icon_state, expected_state, "[body_type] must use its designated combat state.")
		TEST_ASSERT(findtext(jointext(unit.examine(unit), "\n"), expected_combat_text), "[body_type] must show its designated combat description on examine.")
		unit.set_combat_mode(FALSE)
		TEST_ASSERT_EQUAL(unit.icon_state, "817 base", "[body_type] must return to the regular appearance.")
		TEST_ASSERT(findtext(jointext(unit.examine(unit), "\n"), "Под аккуратной формой"), "[body_type] must restore the normal description on examine.")

/datum/unit_test/tanya_relay_combat_transition/Run()
	var/mob/living/basic/tanya_droid/assault/unit = allocate(/mob/living/basic/tanya_droid/assault, run_loc_floor_bottom_left)
	var/datum/action/innate/tanya_combat_mode/action = locate() in unit.actions
	TEST_ASSERT_NOTNULL(action, "The pilot must have a combat mode action.")
	action.Activate()
	var/timer = unit.combat_mode_timer
	TEST_ASSERT_EQUAL(timeleft(timer), 5 SECONDS, "The action must start a five-second transition.")
	TEST_ASSERT(!unit.combat_mode && !action.IsAvailable(), "The normal mode stays active until the transition ends.")
	TEST_ASSERT_EQUAL(unit.desc, initial(unit.desc), "The description must stay normal during activation.")
	TEST_ASSERT(!unit.request_combat_mode(TRUE), "A repeated request must leave the running timer alone.")
	TEST_ASSERT_EQUAL(unit.combat_mode_timer, timer, "A repeated request must not replace the timer.")
	var/deadline = world.time + 7 SECONDS
	UNTIL(!unit.combat_mode_timer || world.time >= deadline)
	TEST_ASSERT(unit.combat_mode && !unit.combat_mode_timer, "The timer must apply combat mode automatically.")
	unit.set_combat_mode(FALSE, silent = FALSE)
	TEST_ASSERT_EQUAL(timeleft(unit.combat_mode_timer), 5 SECONDS, "The hotkey must start a five-second switch to normal mode.")
	TEST_ASSERT(unit.combat_mode && !action.IsAvailable(), "The combat appearance must remain until the transition ends.")
	TEST_ASSERT_EQUAL(unit.desc, unit.combat_mode_desc, "The description must stay in combat mode during deactivation.")
	deadline = world.time + 7 SECONDS
	UNTIL(!unit.combat_mode_timer || world.time >= deadline)
	TEST_ASSERT(!unit.combat_mode && !unit.combat_mode_timer, "The timer must apply normal mode automatically.")

/datum/unit_test/tanya_relay_camera_retention/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/turf/launch_tile = get_step(home, NORTH)
	var/turf/pan_tile = get_step(launch_tile, EAST)
	var/obj/machinery/tanya_relay/test_operator/relay = allocate(/obj/machinery/tanya_relay/test_operator, home)
	var/obj/item/tanya_chassis/stock = allocate(/obj/item/tanya_chassis, relay)
	TEST_ASSERT(relay.launch(stock, launch_tile), "The drone must deploy.")
	var/mob/living/basic/tanya_droid/unit = relay.droids[1]
	relay.set_camera(unit)
	var/mob/eye/camera/remote/tanya/eye = relay.camera_eye
	TEST_ASSERT_NOTNULL(eye, "The operator must enter the tactical camera.")
	eye.setLoc(pan_tile)
	TEST_ASSERT(unit.request_combat_mode(TRUE), "The deployed drone must accept a mode change.")
	var/timer = unit.combat_mode_timer
	TEST_ASSERT(relay.recover_unit(unit), "The drone must be recalled.")
	TEST_ASSERT_NULL(timeleft(timer), "Recall must cancel the pending mode change.")
	TEST_ASSERT_EQUAL(relay.camera_eye, eye, "Recall must keep the current tactical eye.")
	TEST_ASSERT_EQUAL(get_turf(eye), pan_tile, "Recall must keep the panned position.")
	TEST_ASSERT_NULL(relay.viewing, "The recalled drone must stop being a camera source.")

	stock = allocate(/obj/item/tanya_chassis, relay)
	TEST_ASSERT(relay.launch(stock, launch_tile), "The replacement drone must deploy.")
	unit = relay.droids[1]
	relay.set_camera(unit)
	unit.death()
	TEST_ASSERT_EQUAL(relay.camera_eye, eye, "Droid death must keep the current tactical eye.")
	TEST_ASSERT_EQUAL(get_turf(eye), launch_tile, "Droid death must keep the camera on its last tile.")
	TEST_ASSERT_NULL(relay.viewing, "The dead drone must stop being a camera source.")

/datum/unit_test/tanya_relay_roster_names/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/obj/machinery/tanya_relay/test_operator/relay = allocate(/obj/machinery/tanya_relay/test_operator, home)
	var/obj/item/tanya_chassis/assault = allocate(/obj/item/tanya_chassis, relay, /mob/living/basic/tanya_droid/assault)
	var/obj/item/tanya_chassis/commander = allocate(/obj/item/tanya_chassis, relay, /mob/living/basic/tanya_droid/commander)
	TEST_ASSERT(relay.launch(assault, get_step(home, NORTH)), "The assault droid must deploy.")
	TEST_ASSERT(relay.launch(commander, get_step(home, EAST)), "The commander must deploy.")
	var/list/panel = relay.ui_data(relay.operator)
	var/list/units = panel["units"]
	TEST_ASSERT_EQUAL(units[1]["name"], "Штурмовой - 1", "The roster must show the assault class label and number.")
	TEST_ASSERT_EQUAL(units[2]["name"], "Командирский - 1", "The commander must have an independent class number.")

/datum/unit_test/tanya_relay_huds_and_grasp/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/list/station_levels = SSmapping.levels_by_trait(ZTRAIT_STATION)
	TEST_ASSERT(length(station_levels), "The test station must be loaded.")
	var/station_z = station_levels[1]
	var/turf/watch_tile = locate(40, 40, station_z)
	var/camera_count = length(SScameras.cameras)
	var/obj/machinery/tanya_relay/test_operator/relay = allocate(/obj/machinery/tanya_relay/test_operator, home)
	var/obj/item/tanya_chassis/stock = allocate(/obj/item/tanya_chassis, relay)
	TEST_ASSERT(relay.launch(stock, get_step(home, NORTH)), "The pilot droid must deploy.")
	var/mob/living/basic/tanya_droid/unit = relay.droids[1]
	var/mob/living/carbon/human/outsider = allocate(/mob/living/carbon/human/consistent, home)
	var/mob/eye/camera/remote/tanya/eye = new(watch_tile, relay)
	relay.camera_eye = eye
	TEST_ASSERT_EQUAL(length(SScameras.cameras), camera_count, "Droid bodies and the relay eye must not appear in the station camera registry.")
	TEST_ASSERT(eye.assign_user(outsider) == FALSE, "An outsider must be refused control of the relay eye.")
	TEST_ASSERT_NULL(eye.user_ref?.resolve(), "The rejected assignment must not replace the camera viewer.")
	eye.assign_user(relay.operator)
	TEST_ASSERT_EQUAL(eye.user_ref?.resolve(), relay.operator, "The relay operator must be able to use the private eye.")
	for(var/hud_id in list(DATA_HUD_MEDICAL_ADVANCED, DATA_HUD_SECURITY_ADVANCED))
		var/datum/atom_hud/hud = GLOB.huds[hud_id]
		TEST_ASSERT(hud.hud_users[station_z][relay.operator], "The relay must receive both HUDs on the camera's level.")
		TEST_ASSERT(hud.hud_users[home.z][unit], "The droid must receive both HUDs on its own level.")
	relay.clear_camera()
	for(var/hud_id in list(DATA_HUD_MEDICAL_ADVANCED, DATA_HUD_SECURITY_ADVANCED))
		var/datum/atom_hud/hud = GLOB.huds[hud_id]
		TEST_ASSERT(!hud.hud_users[station_z][relay.operator], "Closing the eye must remove subscriptions to its level.")
		TEST_ASSERT(hud.hud_users[home.z][relay.operator], "The HUDs must return to the operator's physical level.")

	var/datum/action/cooldown/tanya_grasp/grasp = locate() in unit.actions
	var/obj/item/crowbar/tool = allocate(/obj/item/crowbar, get_step(unit, EAST))
	TEST_ASSERT_NOTNULL(grasp, "The droid must have the pickup action.")
	TEST_ASSERT(!unit.can_hold_items(tool), "Ordinary clicks must not bypass the pickup action.")
	tool.anchored = TRUE
	TEST_ASSERT(!grasp.Activate(tool), "An anchored item must stay in place.")
	tool.anchored = FALSE
	TEST_ASSERT(grasp.Activate(tool), "The manipulator must pick up a nearby loose item.")
	TEST_ASSERT_EQUAL(unit.get_active_held_item(), tool, "The item must occupy the normal single hand.")
	grasp.set_click_ability(unit)
	TEST_ASSERT_NULL(unit.get_active_held_item(), "Using the manipulator again must drop the item.")
	TEST_ASSERT_EQUAL(tool.loc, get_turf(unit), "Dropping must return the actual item to the floor.")

/datum/unit_test/tanya_relay_grasp_interactions/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/turf/nearby = get_step(home, EAST)
	var/mob/living/basic/tanya_droid/unit = allocate(/mob/living/basic/tanya_droid/assault, home)
	var/datum/action/cooldown/tanya_grasp/grasp = locate() in unit.actions
	var/mob/living/carbon/human/recipient = allocate(/mob/living/carbon/human/consistent, nearby)
	var/obj/item/food/breadslice/plain/bread = allocate(/obj/item/food/breadslice/plain, home)
	var/datum/component/edible/food = bread.GetComponent(/datum/component/edible)
	TEST_ASSERT(grasp.Activate(bread), "The manipulator must pick up food.")
	unit.ClickOn(recipient, "left=1")
	var/deadline = world.time + 5 SECONDS
	UNTIL(food.bitecount || world.time >= deadline)
	TEST_ASSERT(food.bitecount, "A normal click with food must feed the recipient in peaceful mode.")
	if(unit.get_active_held_item())
		grasp.set_click_ability(unit)

	var/obj/item/crowbar/tool = allocate(/obj/item/crowbar, home)
	TEST_ASSERT(grasp.Activate(tool), "The manipulator must pick up a tool.")
	var/brute_loss = recipient.get_brute_loss()
	unit.next_click = 0
	unit.ClickOn(recipient, "left=1")
	TEST_ASSERT_EQUAL(recipient.get_brute_loss(), brute_loss, "Using an unsuitable item must not deal melee damage in peaceful mode.")
	grasp.set_click_ability(unit)

	var/obj/item/reagent_containers/cup/glass/waterbottle/bottle = allocate(/obj/item/reagent_containers/cup/glass/waterbottle, home)
	TEST_ASSERT(grasp.Activate(bottle), "The manipulator must pick up a bottle of water.")
	var/water_volume = bottle.reagents.total_volume
	unit.next_click = 0
	unit.ClickOn(recipient, "left=1")
	TEST_ASSERT_EQUAL(bottle.reagents.total_volume, water_volume, "A capped bottle must not dispense water.")
	unit.next_click = 0
	unit.ClickOn(bottle, "alt=1;left=1")
	TEST_ASSERT(bottle.is_open_container(), "The droid must be able to open the bottle with Alt-click.")
	unit.next_click = 0
	unit.ClickOn(recipient, "left=1")
	TEST_ASSERT_EQUAL(bottle.reagents.total_volume, water_volume - bottle.gulp_size, "Using the open bottle must give the recipient a regular gulp.")
	grasp.set_click_ability(unit)

	var/obj/item/reagent_containers/cup/beaker/beaker = allocate(/obj/item/reagent_containers/cup/beaker, home)
	TEST_ASSERT(grasp.Activate(beaker), "The manipulator must pick up a beaker.")
	unit.next_click = 0
	unit.next_move = 0
	unit.ClickOn(recipient, "left=1")
	TEST_ASSERT_EQUAL(beaker.reagents.total_volume, 0, "An empty beaker must not dispense anything.")
	beaker.reagents.add_reagent(/datum/reagent/water, 10)
	unit.next_click = 0
	unit.ClickOn(recipient, "left=1")
	TEST_ASSERT_EQUAL(beaker.reagents.total_volume, 10 - beaker.gulp_size, "A filled beaker must use the same drinking interaction.")
	grasp.set_click_ability(unit)

	// Keep station-bound relocation out of this interaction fixture.
	var/obj/item/disk/nuclear/disk = allocate(/obj/item/disk/nuclear/fake, home)
	disk.fake = FALSE
	var/obj/machinery/nuclearbomb/device = allocate(/obj/machinery/nuclearbomb, nearby)
	TEST_ASSERT(grasp.Activate(disk), "The manipulator must pick up the authentication disk.")
	unit.next_click = 0
	unit.ClickOn(device, "left=1")
	TEST_ASSERT_EQUAL(device.auth, disk, "Using an authentication disk must insert it through the native machinery interaction.")
	TEST_ASSERT_NULL(unit.get_active_held_item(), "Inserting a disk must free the manipulator.")

/// Index the actual Orbit rows by target so other fixtures cannot affect the assertions.
/datum/unit_test/tanya_relay_orbit/proc/delta_rows(mob/viewer)
	var/list/data = GLOB.orbit_menu.ui_static_data(viewer)
	var/list/rows = list()
	for(var/list/entry in data["delta_droids"])
		rows[entry["ref"]] = entry["full_name"]
	return rows

/datum/unit_test/tanya_relay_orbit/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/obj/machinery/tanya_relay/relay = allocate(/obj/machinery/tanya_relay, home)
	var/obj/machinery/tanya_relay/other = allocate(/obj/machinery/tanya_relay, home)
	var/obj/item/tanya_chassis/chassis = allocate(/obj/item/tanya_chassis, relay)
	TEST_ASSERT(relay.launch(chassis, home), "The test droid must deploy from its own relay.")
	var/mob/living/basic/tanya_droid/unit = relay.droids[1]
	var/mob/dead/observer/ghost = allocate(/mob/dead/observer, home)
	var/operator_ref = REF(relay.operator)
	var/unit_ref = REF(unit)
	var/datum/client_interface/pilot = allocate(/datum/client_interface)
	unit.mock_client = pilot
	var/list/rows = delta_rows(ghost)
	TEST_ASSERT(!(operator_ref in rows) && !(unit_ref in rows), "A guest in a droid must not reveal an unoccupied relay.")

	unit.mock_client = null
	relay.operator.mock_client = pilot
	rows = delta_rows(ghost)
	TEST_ASSERT_EQUAL(rows[operator_ref], "Таня - ИИ", "An occupied relay must appear under its display name.")
	TEST_ASSERT(unit_ref in rows, "An autonomous droid belonging to an occupied relay must be listed.")
	TEST_ASSERT(!(REF(other.operator) in rows), "One operator must not reveal a different relay.")
	unit.mock_client = allocate(/datum/client_interface)
	rows = delta_rows(ghost)
	TEST_ASSERT_EQUAL(rows[unit_ref], "[unit.network_name()] · Под управлением", "A guest-piloted droid must be listed under its own active relay.")

	relay.operator.mock_client = null
	relay.controlled = unit
	unit.mock_client = pilot
	rows = delta_rows(ghost)
	TEST_ASSERT((operator_ref in rows) && (unit_ref in rows), "The squad must stay visible during personal drone control.")
	unit.mock_client = null
	ghost.orbiting_ref = unit_ref
	TEST_ASSERT_NULL(GLOB.orbit_menu.get_currently_orbiting(ghost), "A disconnected operator must invalidate a stale Orbit selection.")

	relay.controlled = null
	relay.operator.mock_client = pilot
	unit.death()
	rows = delta_rows(ghost)
	TEST_ASSERT(unit_ref in rows, "A deployed wreck must remain listed while its operator is online.")
	relay.operator.mock_client = null
	rows = delta_rows(ghost)
	TEST_ASSERT(!(operator_ref in rows) && !(unit_ref in rows), "The empty relay and its wreck must disappear together.")

/obj/machinery/camera/tanya_test
	view_range = 1

/obj/machinery/camera/tanya_test/can_see()
	var/alist/tiles = alist()
	for(var/turf/tile as anything in RANGE_TURFS(view_range, src))
		tiles += tile
	return tiles

/// Use the normal click dispatch and visibility checks without a BYOND client.
/obj/machinery/tanya_relay/test_operator/camera/turf_in_camera_viewport(turf/tile)
	return tile && tile.z == camera_eye?.z

/datum/unit_test/tanya_relay_structure_marks
	var/turf/test_wall
	var/original_turf_type

/datum/unit_test/tanya_relay_structure_marks/Destroy()
	if(test_wall)
		test_wall.ChangeTurf(original_turf_type)
	return ..()

/datum/unit_test/tanya_relay_structure_marks/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/turf/launch_tile = get_step(home, NORTH)
	var/turf/wall_tile = get_step(launch_tile, EAST)
	original_turf_type = wall_tile.type
	test_wall = wall_tile.ChangeTurf(/turf/closed/wall)
	var/obj/machinery/tanya_relay/test_operator/camera/relay = allocate(/obj/machinery/tanya_relay/test_operator/camera, home)
	var/obj/item/tanya_chassis/stock = allocate(/obj/item/tanya_chassis, relay)
	TEST_ASSERT(relay.launch(stock, launch_tile), "The demolition droid must deploy.")
	var/mob/living/basic/tanya_droid/unit = relay.droids[1]
	relay.set_camera(unit)
	unit.setDir(EAST)
	var/datum/weakref/wall_ref = WEAKREF(test_wall)
	relay.click_order = "mark_hostile"
	relay.handle_tactical_click(test_wall, list(BUTTON = LEFT_CLICK))
	TEST_ASSERT(wall_ref in relay.hostile_targets, "H-click must mark a real wall turf.")
	relay.click_order = "mark_hostile"
	relay.handle_tactical_click(test_wall, list(BUTTON = LEFT_CLICK))
	TEST_ASSERT(!(wall_ref in relay.hostile_targets), "The same H-click must remove the wall mark.")
	var/obj/structure/table/table = allocate(/obj/structure/table, get_step(launch_tile, NORTH))
	relay.click_order = "mark_hostile"
	relay.handle_tactical_click(get_turf(table), list(BUTTON = LEFT_CLICK))
	TEST_ASSERT(WEAKREF(table) in relay.hostile_targets, "H-click on an occupied floor must mark the table.")
	relay.click_order = "mark_hostile"
	relay.handle_tactical_click(table, list(BUTTON = LEFT_CLICK))
	TEST_ASSERT(!(WEAKREF(table) in relay.hostile_targets), "H-click directly on the object must clear its mark.")
	TEST_ASSERT(relay.mark_hostile(test_wall), "The wall can be assigned again.")
	unit.ai_controller.SelectBehaviors(0.1)
	TEST_ASSERT_EQUAL(unit.order, "hold", "A peaceful droid must ignore demolition marks.")
	var/obj/item/melee/energy/blade/hardlight/tanya/blade = locate() in unit.modules
	blade.force = 1000
	TEST_ASSERT(unit.set_autonomous_weapon(blade), "The relay must assign the blade for the melee breach.")
	unit.set_combat_mode(TRUE)
	COOLDOWN_RESET(unit, hostile_scan)
	var/deadline = world.time + 5 SECONDS
	UNTIL(!(wall_ref in relay.hostile_targets) || world.time >= deadline)
	test_wall = get_step(launch_tile, EAST)
	TEST_ASSERT(!istype(test_wall, /turf/closed/wall), "The combat droid must break through the wall.")
	TEST_ASSERT(!(wall_ref in relay.hostile_targets), "Replacing the wall must clear its mark.")
	test_wall = test_wall.ChangeTurf(/turf/closed/wall)
	TEST_ASSERT(relay.mark_hostile(test_wall), "The rebuilt wall can be marked.")
	var/datum/weakref/rebuilt_ref = WEAKREF(test_wall)
	test_wall = test_wall.ChangeTurf(original_turf_type)
	TEST_ASSERT(!(rebuilt_ref in relay.hostile_targets), "External wall replacement must also clear its mark.")
	test_wall = test_wall.ChangeTurf(/turf/closed/wall)
	var/obj/item/gun/ballistic/automatic/carwo/auto/machinegun/top_fed/tanya/gun = locate() in unit.modules
	gun.spread = 0
	TEST_ASSERT(unit.set_autonomous_weapon(gun), "The relay must assign the machinegun for the ranged breach.")
	var/initial_ammo = gun.magazine.ammo_count(FALSE)
	var/datum/weakref/gun_wall_ref = WEAKREF(test_wall)
	TEST_ASSERT(relay.mark_hostile(test_wall), "The rebuilt wall must accept a new attack mark.")
	deadline = world.time + 8 SECONDS
	UNTIL(!(gun_wall_ref in relay.hostile_targets) || world.time >= deadline)
	test_wall = get_step(launch_tile, EAST)
	TEST_ASSERT(!istype(test_wall, /turf/closed/wall), "Projectiles from the assigned gun must breach the wall.")
	TEST_ASSERT(gun.magazine.ammo_count(FALSE) < initial_ammo, "Ranged demolition must spend real ammunition.")

/datum/unit_test/tanya_relay_camera_orders/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/turf/start = locate(home.x, home.y + 2, home.z)
	var/turf/door_tile = locate(home.x + 2, start.y, home.z)
	var/turf/destination = locate(home.x + 4, start.y, home.z)
	var/obj/machinery/tanya_relay/test_operator/camera/relay = allocate(/obj/machinery/tanya_relay/test_operator/camera, home)
	var/obj/item/tanya_chassis/stock = allocate(/obj/item/tanya_chassis, relay)
	for(var/y_coord in home.y to run_loc_floor_top_right.y)
		if(y_coord != door_tile.y)
			allocate(/obj/structure/falsewall, locate(door_tile.x, y_coord, home.z))
	var/obj/machinery/door/airlock/instant/door = allocate(/obj/machinery/door/airlock/instant, door_tile)
	door.req_access = list(ACCESS_ENGINEERING)
	door.interaction_flags_machine |= INTERACT_MACHINE_OFFLINE
	door.set_machine_stat(door.machine_stat & ~NOPOWER)
	TEST_ASSERT(relay.launch(stock, start), "The squad droid must deploy before camera use.")
	var/mob/living/basic/tanya_droid/unit = relay.droids[1]
	relay.set_camera(unit)
	TEST_ASSERT(relay.camera_sees(door), "The droid camera must provide line of sight to the closed airlock.")
	relay.handle_tactical_click(door, list(BUTTON = LEFT_CLICK, SHIFT_CLICK = "1"))
	var/deadline = world.time + 2 SECONDS
	UNTIL(!door.density || world.time >= deadline)
	TEST_ASSERT(!door.density, "Shift-click through a droid camera must open the airlock.")
	door.close()
	TEST_ASSERT(!relay.camera_sees(destination), "The destination must be hidden behind the closed airlock.")
	relay.handle_tactical_click(destination, list(BUTTON = RIGHT_CLICK))
	TEST_ASSERT_EQUAL(unit.order, "move", "Clicking hidden ground must still give the selected droid a movement order.")
	deadline = world.time + 8 SECONDS
	UNTIL(unit.loc == destination || world.time >= deadline)
	TEST_ASSERT_EQUAL(unit.loc, destination, "The autonomous droid must use its station access and path through the airlock.")
	door.close()
	var/turf/detour_destination = get_step(destination, SOUTH)
	unit.forceMove(get_step(start, SOUTH))
	TEST_ASSERT(!relay.camera_sees(detour_destination), "The wall must obscure the new destination.")
	relay.handle_tactical_click(detour_destination, list(BUTTON = RIGHT_CLICK))
	deadline = world.time + 8 SECONDS
	UNTIL(unit.loc == detour_destination || world.time >= deadline)
	TEST_ASSERT_EQUAL(unit.loc, detour_destination, "The autonomous route must go around the wall through the offset doorway.")

/datum/unit_test/tanya_relay_station_coverage/Run()
	var/list/station_levels = SSmapping.levels_by_trait(ZTRAIT_STATION)
	TEST_ASSERT(length(station_levels), "The test station must be loaded.")
	var/station_z = station_levels[1]
	var/turf/first_tile = locate(40, 40, station_z)
	var/turf/second_tile = locate(42, 40, station_z)
	var/turf/private_tile = locate(45, 40, station_z)
	var/obj/machinery/tanya_relay/centcom/relay = allocate(/obj/machinery/tanya_relay/centcom, run_loc_floor_bottom_left)
	var/obj/machinery/camera/tanya_test/first = allocate(/obj/machinery/camera/tanya_test, first_tile)
	var/obj/machinery/camera/tanya_test/second = allocate(/obj/machinery/camera/tanya_test, second_tile)
	var/obj/machinery/camera/tanya_test/private_camera = allocate(/obj/machinery/camera/tanya_test, private_tile)
	private_camera.network = list("tanya_test_private")
	relay.station_camera_ref = WEAKREF(first)
	TEST_ASSERT_EQUAL(relay.station_camera_covering(first_tile), first, "Selecting a camera must retain its live coverage.")
	TEST_ASSERT_EQUAL(relay.station_camera_covering(second_tile), second, "The eye must be able to move into the next station camera's field.")
	TEST_ASSERT_NULL(relay.station_camera_covering(private_tile), "Camera networks other than SS13 must remain private.")
	var/list/turf/coverage = relay.station_camera_coverage(list(39, 39, 46, 41), station_z)
	TEST_ASSERT(coverage[first_tile] && coverage[second_tile], "The viewport must include both station cameras.")
	TEST_ASSERT(!coverage[private_tile], "The viewport must obscure private coverage.")
	var/turf/droid_tile = locate(55, 40, station_z)
	var/obj/item/tanya_chassis/stock = allocate(/obj/item/tanya_chassis, relay)
	TEST_ASSERT(relay.launch(stock, droid_tile), "The droid must deploy on the station level.")
	allocated += relay.droids[1]
	coverage = relay.network_camera_coverage(list(39, 39, 56, 41), station_z)
	TEST_ASSERT(coverage[first_tile] && coverage[second_tile] && coverage[droid_tile], "Station and droid cameras must contribute to one viewport.")
	TEST_ASSERT(!coverage[private_tile], "A private camera must not reveal a gap between the station and droid sources.")
	second.camera_enabled = FALSE
	TEST_ASSERT_NULL(relay.station_camera_covering(second_tile), "Disabled cameras must stop authorizing movement immediately.")
