#define TANYA_COMBAT_MARKED 1
#define TANYA_COMBAT_DEFENSE 2
#define TANYA_COMBAT_ORDER 3

/// Validate a living target independently of what any particular droid can see.
/obj/machinery/tanya_relay/proc/valid_hostile_body(mob/living/target)
	if(!isliving(target) || QDELETED(target) || target.stat == DEAD || target == operator || (target in droids) || HAS_TRAIT(target, TRAIT_GODMODE))
		return FALSE
	var/obj/docking_port/mobile/overmap_ship/ship = linked_ship()
	return !ship?.is_in_shuttle_bounds(target)

/// Accept damageable cover and walls in addition to living targets.
/obj/machinery/tanya_relay/proc/valid_attack_mark(atom/target)
	if(isliving(target))
		return isturf(target.loc) && valid_hostile_body(target)
	if(QDELETED(target) || target == src || target == fabricator_ref?.resolve() || (target.resistance_flags & INDESTRUCTIBLE))
		return FALSE
	var/obj/docking_port/mobile/overmap_ship/ship = linked_ship()
	if(ship?.is_in_shuttle_bounds(target))
		return FALSE
	if(istype(target, /turf/closed/wall))
		return TRUE
	return isobj(target) && isturf(target.loc) && !isitem(target) && target.uses_integrity && target.get_integrity()

/// Clicking the floor selects an occupant, prioritizing an existing mark on that tile.
/obj/machinery/tanya_relay/proc/attack_mark_target(atom/clicked)
	if(!isturf(clicked) || istype(clicked, /turf/closed/wall))
		return clicked
	var/turf/tile = clicked
	var/atom/candidate
	for(var/atom/movable/occupant in tile)
		if(!camera_sees(occupant))
			continue
		if(WEAKREF(occupant) in hostile_targets)
			return occupant
		if(!candidate && valid_attack_mark(occupant))
			candidate = occupant
	return candidate

/// Register an explicitly identified target until it is unmarked or destroyed.
/obj/machinery/tanya_relay/proc/mark_hostile(atom/target)
	if(!valid_attack_mark(target))
		return FALSE
	var/datum/weakref/reference = WEAKREF(target)
	if(reference in hostile_targets)
		return FALSE
	hostile_targets[reference] = target.name
	RegisterSignal(target, COMSIG_QDELETING, PROC_REF(on_hostile_lost))
	if(isliving(target))
		RegisterSignal(target, COMSIG_LIVING_DEATH, PROC_REF(on_hostile_lost))
	else if(isturf(target))
		RegisterSignal(target, COMSIG_TURF_CHANGE, PROC_REF(on_marked_wall_changed))
		RegisterSignal(target, COMSIG_ATOM_BULLET_ACT, PROC_REF(on_marked_wall_shot))
	for(var/mob/living/basic/tanya_droid/unit as anything in droids)
		COOLDOWN_RESET(unit, hostile_scan)
	update_order_displays()
	return TRUE

/// Remove an identification even when its body is outside camera coverage.
/obj/machinery/tanya_relay/proc/unmark_hostile(datum/weakref/reference)
	if(!(reference in hostile_targets))
		return FALSE
	hostile_targets -= reference
	wall_breach_damage -= reference
	var/atom/target = reference.resolve()
	if(target)
		UnregisterSignal(target, list(COMSIG_LIVING_DEATH, COMSIG_QDELETING, COMSIG_TURF_CHANGE, COMSIG_ATOM_BULLET_ACT))
	update_order_displays()
	return TRUE

/obj/machinery/tanya_relay/proc/on_hostile_lost(atom/target)
	SIGNAL_HANDLER
	unmark_hostile(target.weak_reference)

/// ChangeTurf detaches the old turf's weak reference before emitting this signal.
/obj/machinery/tanya_relay/proc/on_marked_wall_changed(turf/target)
	SIGNAL_HANDLER
	var/target_ref = REF(target)
	for(var/datum/weakref/reference as anything in hostile_targets)
		if(reference.reference == target_ref)
			UnregisterSignal(target, list(COMSIG_TURF_CHANGE, COMSIG_QDELETING, COMSIG_ATOM_BULLET_ACT))
			unmark_hostile(reference)
			return

/// Count real projectile impacts from an autonomous droid firing its assigned gun.
/obj/machinery/tanya_relay/proc/on_marked_wall_shot(turf/closed/wall/wall, obj/projectile/shot, def_zone, piercing_hit, blocked)
	SIGNAL_HANDLER
	var/mob/living/basic/tanya_droid/unit = shot.firer
	if(!istype(unit) || !(unit in droids) || !unit.can_receive_relay_order() \
		|| unit.combat_target_ref?.resolve() != wall || shot.fired_from != unit.autonomous_weapon || !isgun(shot.fired_from) \
		|| shot.damage <= 0)
		return
	addtimer(CALLBACK(src, PROC_REF(apply_marked_wall_damage), WEAKREF(wall), shot.damage), 0)

/mob/living/basic/tanya_droid
	/// Combat tactics may differ between chassis while sharing the same target selection.
	var/combat_subtree = /datum/bt_node/subtree/tanya_combat/melee
	/// Priority and identity of the current engagement. During a search the blackboard holds only a turf.
	var/combat_priority = 0
	var/datum/weakref/combat_target_ref
	var/turf/combat_last_contact
	var/combat_contact_until
	/// An autonomous engagement can pause one operator order without losing its destination.
	var/paused_order
	var/datum/weakref/paused_destination_ref
	/// Latest locally witnessed attack on a squadmate.
	var/datum/weakref/defense_target_ref
	var/defense_contact_until
	/// Avoid immediately retrying the same unreachable marked body.
	var/datum/weakref/failed_combat_target_ref
	COOLDOWN_DECLARE(failed_combat_retry)
	COOLDOWN_DECLARE(hostile_scan)

/// Respond to attributed attacks against this deployed body, including when it has a pilot.
/mob/living/basic/tanya_droid/proc/on_relay_attacked(atom/source, atom/attacker, attack_flags)
	SIGNAL_HANDLER
	if(!(attack_flags & (ATTACKER_DAMAGING_ATTACK | ATTACKER_STAMINA_ATTACK)) || (!isliving(attacker) && !isobj(attacker)))
		return
	var/obj/machinery/tanya_relay/relay = tanya_ref?.resolve()
	if(!relay?.reaches(src) || (isliving(attacker) && !relay.valid_hostile_body(attacker)))
		return
	for(var/mob/living/basic/tanya_droid/unit as anything in relay.droids)
		if(unit.combat_priority >= TANYA_COMBAT_DEFENSE || !unit.can_receive_relay_order() || unit.z != z || get_dist(unit, src) > 6 || !relay.reaches(unit))
			continue
		if(unit.sees_combat_target(attacker))
			unit.defense_target_ref = WEAKREF(attacker)
			unit.defense_contact_until = world.time + 2 SECONDS

/// Autonomous acquisition uses real map visibility in addition to the attack strategy.
/mob/living/basic/tanya_droid/proc/sees_combat_target(atom/target)
	if(QDELETED(target) || !target.alpha || !can_attack_relay_target(target) || (!isturf(target) && !isturf(target.loc)) || !in_fov(target))
		return FALSE
	var/range = min(MAX_CAMERA_RANGE, ai_controller.max_target_distance)
	return get_dist(src, target) <= range && (target in view(range, src))

/// A deferred swing must still have authorization and a visible, reachable target when it executes.
/mob/living/basic/tanya_droid/proc/can_strike_relay_target(atom/target)
	var/obj/machinery/tanya_relay/relay = tanya_ref?.resolve()
	if(!combat_priority || combat_target_ref?.resolve() != target || !relay?.reaches(src))
		return FALSE
	if(combat_priority == TANYA_COMBAT_MARKED && !(combat_target_ref in relay.hostile_targets))
		return FALSE
	return (isliving(target) || combat_priority == TANYA_COMBAT_MARKED) ? sees_combat_target(target) : can_attack_relay_target(target)

/// Change the active behavior while keeping any previously saved order.
/mob/living/basic/tanya_droid/proc/set_relay_order(command, atom/destination, datum/bt_node/subtree/subtree_type)
	ai_controller.cancel_current_plan()
	order = command
	ai_controller.set_blackboard_key(BB_CURRENT_PET_TARGET, destination)
	ai_controller.set_behavior_tree_override(SUBPLAN_ID_PET_COMMAND, subtree_type)

/mob/living/basic/tanya_droid/proc/start_combat_order(atom/target)
	start_engagement(target, TANYA_COMBAT_ORDER)

/mob/living/basic/tanya_droid/proc/start_engagement(atom/target, priority)
	if(!combat_priority && order != "hold")
		paused_order = order
		var/atom/destination = ai_controller.blackboard[BB_CURRENT_PET_TARGET]
		paused_destination_ref = destination ? WEAKREF(destination) : null
	combat_priority = priority
	combat_target_ref = WEAKREF(target)
	combat_last_contact = get_turf(target)
	combat_contact_until = world.time + 2 SECONDS
	if(selected_module != autonomous_weapon)
		select_module(autonomous_weapon)
	set_relay_order("attack", target, engagement_subtree())

/mob/living/basic/tanya_droid/proc/engagement_subtree()
	return isgun(selected_module) ? /datum/bt_node/subtree/tanya_combat/ranged : combat_subtree

/// Forget both active and requested combat when the operator deliberately changes orders.
/mob/living/basic/tanya_droid/proc/clear_combat_intent()
	clear_engagement()
	paused_order = null
	paused_destination_ref = null
	defense_target_ref = null
	defense_contact_until = null
	failed_combat_target_ref = null
	COOLDOWN_RESET(src, failed_combat_retry)

/mob/living/basic/tanya_droid/proc/clear_engagement()
	if(combat_priority && selected_module)
		holster_module()
	combat_priority = 0
	combat_target_ref = null
	combat_last_contact = null
	combat_contact_until = null

/// Resume the exact paused leg of the patrol or the previous movement/follow order.
/mob/living/basic/tanya_droid/proc/finish_engagement(failed = FALSE)
	if(failed)
		failed_combat_target_ref = combat_target_ref
		COOLDOWN_START(src, failed_combat_retry, 3 SECONDS)
	clear_engagement()
	var/atom/destination = paused_destination_ref?.resolve()
	var/previous_order = paused_order
	paused_order = null
	paused_destination_ref = null
	if(destination && destination.z == z)
		switch(previous_order)
			if("move")
				set_relay_order(previous_order, destination, /datum/bt_node/subtree/pet_command/move_to)
				return
			if("follow")
				set_relay_order(previous_order, destination, /datum/bt_node/subtree/pet_command/follow)
				return
			if("patrol")
				set_relay_order(previous_order, destination, /datum/bt_node/subtree/tanya_patrol)
				return
	patrol_first = null
	patrol_second = null
	ai_controller.clear_blackboard_key(BB_CURRENT_PET_TARGET)
	ai_controller.set_behavior_tree_override(SUBPLAN_ID_PET_COMMAND, null)
	order = "hold"

/// Look at the operator's marked targets only. Keep an existing contact stable until it ends.
/mob/living/basic/tanya_droid/proc/find_marked_combat_target(obj/machinery/tanya_relay/relay)
	if(!length(relay.hostile_targets) || !COOLDOWN_FINISHED(src, hostile_scan))
		return null
	COOLDOWN_START(src, hostile_scan, 0.5 SECONDS)
	var/atom/closest
	var/closest_distance = MAX_CAMERA_RANGE + 1
	for(var/datum/weakref/reference as anything in relay.hostile_targets)
		if(reference == failed_combat_target_ref && !COOLDOWN_FINISHED(src, failed_combat_retry))
			continue
		var/atom/candidate = reference.resolve()
		if(!candidate || candidate.z != z)
			continue
		if(!isliving(candidate) && !is_autonomous_weapon(autonomous_weapon))
			continue
		var/distance = get_dist(src, candidate)
		if(distance < closest_distance && sees_combat_target(candidate))
			closest = candidate
			closest_distance = distance
	return closest

/// Run targeting before movement and weapons, with the same priorities for every chassis.
/mob/living/basic/tanya_droid/proc/update_combat_order()
	var/obj/machinery/tanya_relay/relay = tanya_ref?.resolve()
	if(!combat_priority && !defense_target_ref && (!length(relay?.hostile_targets) || !COOLDOWN_FINISHED(src, hostile_scan)))
		return
	if(!relay?.reaches(src))
		if(combat_priority)
			finish_engagement()
		return
	if(combat_priority < TANYA_COMBAT_DEFENSE && defense_target_ref)
		var/atom/attacker = defense_target_ref.resolve()
		defense_target_ref = null
		if(world.time <= defense_contact_until && attacker && sees_combat_target(attacker))
			start_engagement(attacker, TANYA_COMBAT_DEFENSE)
			return
	if(!combat_priority)
		if(order == "move")
			return
		var/atom/marked = find_marked_combat_target(relay)
		if(marked)
			start_engagement(marked, TANYA_COMBAT_MARKED)
		return

	var/atom/target = combat_target_ref?.resolve()
	if(!target || (combat_priority == TANYA_COMBAT_MARKED && !(combat_target_ref in relay.hostile_targets)))
		finish_engagement()
		return
	if(!isliving(target))
		if(combat_priority == TANYA_COMBAT_MARKED ? !sees_combat_target(target) : !can_attack_relay_target(target))
			finish_engagement()
		return
	var/mob/living/body = target
	if(!relay.valid_hostile_body(body) || body.stat > HARD_CRIT)
		finish_engagement()
		return
	if(sees_combat_target(body))
		combat_last_contact = get_turf(body)
		combat_contact_until = world.time + 2 SECONDS
		if(ai_controller.blackboard[BB_CURRENT_PET_TARGET] != body)
			if(selected_module != autonomous_weapon)
				select_module(autonomous_weapon)
			set_relay_order("attack", body, engagement_subtree())
		return
	if(paused_order == "patrol")
		finish_engagement()
		return
	if(!combat_last_contact || combat_last_contact == loc || combat_last_contact.z != z || world.time >= combat_contact_until || combat_last_contact.is_blocked_turf(exclude_mobs = TRUE))
		finish_engagement(TRUE)
		return
	if(ai_controller.blackboard[BB_CURRENT_PET_TARGET] != combat_last_contact)
		set_relay_order("attack", combat_last_contact, /datum/bt_node/subtree/pet_command/move_to)

#undef TANYA_COMBAT_MARKED
#undef TANYA_COMBAT_DEFENSE
#undef TANYA_COMBAT_ORDER
