/// Available in the gameplay window while operating the relay.
/datum/keybinding/living/tanya_mark_hostile
	hotkey_keys = list("H")
	name = "tanya_mark_hostile"
	full_name = "Реле ИИ: метка атаки"
	description = "Поставить или снять метку кликом по цели. Повторное H отменяет выбор."
	keybind_signal = "keybinding_tanya_mark_hostile_down"

/datum/keybinding/living/tanya_mark_hostile/can_use(client/user)
	return istype(user.mob, /mob/living/basic/tanya_operator)

/datum/keybinding/living/tanya_mark_hostile/down(client/user, turf/target, mousepos_x, mousepos_y)
	. = ..()
	if(.)
		return
	var/mob/living/basic/tanya_operator/operator = user.mob
	var/obj/machinery/tanya_relay/relay = operator.tanya_ref?.resolve()
	return relay?.toggle_hostile_marking(operator)

/obj/machinery/tanya_relay/proc/toggle_hostile_marking(mob/actor)
	if(!can_operate(actor) || !camera_eye || actor.client.eye != camera_eye)
		return FALSE
	var/was_marking = click_order == "mark_hostile"
	cancel_click_order()
	if(!was_marking)
		click_order = "mark_hostile"
		to_chat(actor, span_notice("Нажмите ЛКМ по цели, чтобы поставить или снять метку атаки. ПКМ отменяет выбор."))
	return TRUE

/// Keep the unit selected across the map and the squad panel.
/obj/machinery/tanya_relay/proc/select_unit(mob/living/basic/tanya_droid/unit, additive = FALSE, toggle = FALSE)
	if(!is_deployed_unit(unit))
		return
	if(!additive)
		selected_units.Cut()
	if(toggle && (unit in selected_units))
		selected_units -= unit
	else
		selected_units |= unit
	update_order_displays()

/// Drag selection is limited to connected bodies actually visible on this deck.
/obj/machinery/tanya_relay/proc/select_rectangle(turf/start, turf/end, additive = FALSE)
	if(!additive)
		selected_units.Cut()
	for(var/mob/living/basic/tanya_droid/unit as anything in droids)
		if(unit.z == start.z && ISINRANGE(unit.x, min(start.x, end.x), max(start.x, end.x)) \
			&& ISINRANGE(unit.y, min(start.y, end.y), max(start.y, end.y)) && camera_sees(unit))
			selected_units |= unit
	update_order_displays()

/// End a pending world click without changing the prepared stock.
/obj/machinery/tanya_relay/proc/cancel_click_order()
	click_order = null
	patrol_start = null
	drop_transport_ref = null
	drop_site_ref = null
	drop_station_pod = FALSE

/// Apply a command only to selected, reachable autonomous units.
/obj/machinery/tanya_relay/proc/issue_tactical_order(command, atom/target, turf/start)
	var/turf/target_turf = get_turf(target)
	var/issued = 0
	var/list/movers = list()
	for(var/mob/living/basic/tanya_droid/unit as anything in selected_units)
		if(!reaches(unit) || !unit.can_receive_relay_order() || (target_turf && unit.z != target_turf.z))
			continue
		if(command == "context")
			if(!istype(target, /obj/machinery/door) && unit.can_attack_relay_target(target))
				issued += !!unit.receive_order("attack", target)
			else if(istype(target, /mob/living/basic/tanya_droid) && (target in droids))
				issued += !!unit.receive_order("follow", target)
			else if(!isliving(target))
				movers += unit
		else if(command == "move")
			movers += unit
		else if(command == "patrol")
			issued += !!unit.receive_order(command, target_turf, start || get_turf(unit))
		else
			issued += !!unit.receive_order(command, target)
	if(length(movers) && target_turf)
		issued += move_selected_units(movers, target_turf)
	if(issued)
		update_order_displays()
	return issued

/// Assign distinct stopping tiles around a group destination.
/obj/machinery/tanya_relay/proc/move_selected_units(list/mob/living/basic/tanya_droid/movers, turf/destination)
	var/list/turf/reserved = reserved_move_stops(movers)
	var/issued = 0
	var/list/turf/candidates = RANGE_TURFS(2, destination)
	for(var/mob/living/basic/tanya_droid/unit as anything in movers)
		var/turf/stop = find_move_stop(unit, destination, candidates, reserved)
		if(stop && unit.receive_order("move", stop))
			unit.move_anchor = destination
			reserved += stop
			issued += 1
		else
			unit.clear_order()
	return issued

/obj/machinery/tanya_relay/proc/reserved_move_stops(list/excluded)
	var/list/turf/reserved = list()
	for(var/mob/living/basic/tanya_droid/ally as anything in droids)
		if(ally in excluded)
			continue
		if(ally.order == "move")
			reserved |= get_turf(ally.ai_controller?.blackboard[BB_CURRENT_PET_TARGET])
		else if(ally.paused_order == "move")
			reserved |= get_turf(ally.paused_destination_ref?.resolve())

	return reserved

/// Prefer the clicked tile, then the nearest free ring of tiles around it.
/obj/machinery/tanya_relay/proc/find_move_stop(mob/living/basic/tanya_droid/unit, turf/destination, list/turf/candidates, list/turf/reserved)
	var/datum/can_pass_info/pass_info = new(unit, unit.get_access())
	var/turf/best_tile
	var/best_ring = INFINITY
	var/best_distance = INFINITY
	for(var/turf/tile as anything in candidates)
		var/ring = get_dist(tile, destination)
		var/distance = get_dist(unit, tile)
		if(ring > best_ring || (ring == best_ring && distance >= best_distance) || (tile in reserved))
			continue
		if(!can_stop_at(unit, tile, pass_info))
			continue
		best_tile = tile
		best_ring = ring
		best_distance = distance
		if(!ring)
			break
	qdel(pass_info)
	return best_tile

/// Admit a closed access door using the same passability checks as the movement loop.
/obj/machinery/tanya_relay/proc/can_stop_at(mob/living/basic/tanya_droid/unit, turf/tile, datum/can_pass_info/pass_info)
	if(!isopenturf(tile) || SSpathfinder.space_type_cache[tile.type] || !tile.can_cross_safely(unit))
		return FALSE
	for(var/mob/occupant in tile)
		if(occupant != unit && occupant.density)
			return FALSE
	if(tile == unit.loc)
		return TRUE
	for(var/direction in GLOB.cardinals)
		var/turf/approach = get_step(tile, direction)
		if(isopenturf(approach) && !approach.LinkBlockedWithAccess(tile, pass_info))
			return TRUE
	return FALSE

/// Handle an armed click mode or the default tactical mouse bindings.
/obj/machinery/tanya_relay/proc/handle_tactical_click(atom/target, list/modifiers)
	if(!camera_eye || !can_operate(operator))
		return
	if(LAZYACCESS(modifiers, BUTTON4) || LAZYACCESS(modifiers, BUTTON5))
		return
	var/button = LAZYACCESS(modifiers, BUTTON)
	var/left_click = button ? button == LEFT_CLICK : LAZYACCESS(modifiers, LEFT_CLICK)
	var/right_click = button ? button == RIGHT_CLICK : LAZYACCESS(modifiers, RIGHT_CLICK)
	var/middle_click = button ? button == MIDDLE_CLICK : LAZYACCESS(modifiers, MIDDLE_CLICK)
	if(!left_click && !right_click && !middle_click)
		return
	if(right_click && click_order)
		cancel_click_order()
		return
	var/turf/target_turf = camera_eye.click_turf(target, modifiers)
	if(!turf_in_camera_viewport(target_turf))
		return
	if(!target || istype(target, /atom/movable/screen/click_catcher))
		target = target_turf
	var/target_visible = camera_sees(target)
	if(click_order == "mark_hostile")
		if(!left_click || !target_visible)
			return
		var/atom/marked = attack_mark_target(target)
		if(marked && unmark_hostile(WEAKREF(marked)))
			cancel_click_order()
			to_chat(operator, span_notice("Метка атаки снята."))
		else if(mark_hostile(marked))
			cancel_click_order()
			to_chat(operator, span_notice("Цель отмечена как враждебная."))
		else
			to_chat(operator, span_warning("Выберите живую цель, стену или разрушаемый объект."))
		return
	if(click_order == "drop")
		if(!left_click)
			return
		var/obj/machinery/tanya_transport/transport = drop_transport_ref?.resolve()
		var/datum/overmap/site/space/site = drop_site_ref?.resolve()
		var/station_pod = drop_station_pod
		if(drop_transport_ref ? (!transport || !site || !site_camera_sees(target_turf, site) || !transport.target_valid(src, site.id, target_turf)) : !camera_deployment_turf(target_turf, station_pod))
			to_chat(operator, span_warning("Выберите свободную площадку в поле зрения камеры."))
			return
		cancel_click_order()
		INVOKE_ASYNC(src, PROC_REF(request_batch_launch), operator, prepared_chassis.Copy(), transport, site, "aimed", null, target_turf, station_pod)
		return
	if(click_order)
		if(middle_click)
			return
		if(!target_visible && !((click_order in list("move", "patrol")) && left_click))
			return
		if(click_order == "patrol" && (!patrol_start || patrol_start.z != target_turf.z))
			patrol_start = target_turf
			to_chat(operator, span_notice("Выберите вторую точку патруля."))
			return
		var/atom/order_target = (click_order in list("attack", "follow")) ? target : target_turf
		if(issue_tactical_order(click_order, order_target, patrol_start))
			cancel_click_order()
		return
	if(target_visible && ismachinery(target) && (left_click || (right_click && !length(selected_units))))
		INVOKE_ASYNC(src, PROC_REF(handle_camera_machine_click), target, modifiers)
	else if(right_click)
		if(target_visible)
			issue_tactical_order("context", target)
		else
			issue_tactical_order("move", target_turf)
	else if(middle_click)
		if(target_visible && isliving(target))
			issue_tactical_order("follow", target)
		else
			issue_tactical_order("patrol", target_turf)
	else if(target_visible && istype(target, /mob/living/basic/tanya_droid) && reaches(target))
		var/additive = LAZYACCESS(modifiers, SHIFT_CLICK)
		select_unit(target, additive, additive)
	else if(!LAZYACCESS(modifiers, SHIFT_CLICK))
		selected_units.Cut()
		update_order_displays()

/// Only allied droids physically present on this site can illuminate a landing tile.
/obj/machinery/tanya_relay/proc/site_camera_sees(turf/tile, datum/overmap/site/space/site)
	var/datum/overmap/site_territory/territory = site?.get_territory()
	if(!camera_sees(tile) || !territory?.contains(tile))
		return FALSE
	for(var/mob/living/basic/tanya_droid/unit as anything in droids)
		if(droid_sees(unit, tile, tile) && territory.contains(get_turf(unit)))
			return TRUE
	return FALSE
