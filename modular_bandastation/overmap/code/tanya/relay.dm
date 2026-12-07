/// Configuration shared by all installations running this relay role.
/datum/tanya_relay_profile
	/// Role name shown to the operator and potential guest pilots.
	var/role_name = "Таня - ИИ"
	/// Printed body types this role can deploy.
	var/list/droid_types = list(
		/mob/living/basic/tanya_droid/assault,
		/mob/living/basic/tanya_droid/laser,
		/mob/living/basic/tanya_droid/medic,
		/mob/living/basic/tanya_droid/commander,
	)
	/// Simultaneously active bodies, including bodies in transit.
	var/deployment_limit = 10
	/// Number of stored bodies the relay can physically hold.
	var/storage_limit = 8

/obj/machinery/tanya_relay
	name = "реле управления дроидами"
	desc = "Терминал оператора боевого отряда. Принимает напечатанные корпуса и связывается с периферией через мультитул."
	icon = 'modular_bandastation/overmap/icons/droid_relay.dmi'
	icon_state = "relay"
	density = TRUE
	anchored = TRUE
	use_power = NO_POWER_USE
	idle_power_usage = 0
	processing_flags = START_PROCESSING_MANUALLY
	/// Profile used by this installation.
	var/datum/tanya_relay_profile/profile_type = /datum/tanya_relay_profile
	/// Instance owned by this machine.
	var/datum/tanya_relay_profile/profile
	/// Stationary body representing the operator.
	var/mob/living/basic/tanya_operator/operator
	/// Active bodies and pending transports. Stored bodies are inside chassis items.
	var/list/mob/living/basic/tanya_droid/droids = list()
	/// Next permanent network identifier, per chassis class.
	var/list/class_numbers = list()
	/// Marked attack targets, keyed by weak reference with their name at identification.
	var/list/datum/weakref/hostile_targets = list()
	/// Accumulated melee damage to marked wall turfs, which have no native integrity.
	var/list/datum/weakref/wall_breach_damage = list()
	/// Optional peripherals, resolved again before use.
	var/datum/weakref/board_ref
	/// Optional fabricator.
	var/datum/weakref/fabricator_ref
	/// Each transport can be chosen independently.
	var/list/datum/weakref/transport_refs = list()
	/// Portable deployment markers paired to this relay, in their original initialization order.
	var/list/obj/item/tanya_beacon/deployment_beacons = list()
	/// Controlled body while the operator's mind is away from the relay.
	var/mob/living/basic/tanya_droid/controlled
	/// Body supplying the active camera.
	var/mob/living/basic/tanya_droid/viewing
	/// Movable eye whose view is limited to the squad's combined coverage.
	var/mob/eye/camera/remote/tanya/camera_eye
	/// Bodies selected by the operator through the map or the squad panel.
	var/list/mob/living/basic/tanya_droid/selected_units = list()
	/// Current click operation, chosen through TGUI.
	var/click_order
	/// Starting point while selecting a patrol.
	var/turf/patrol_start
	/// Ordered list of prepared chassis in the relay's stock.
	var/list/datum/weakref/prepared_chassis = list()
	/// Transport and site captured when the operator arms the next click.
	var/datum/weakref/drop_transport_ref
	var/datum/weakref/drop_site_ref
	/// Use a Nanotrasen capsule for the armed station deployment.
	var/drop_station_pod = FALSE
	/// Selected overmap site for deployment.
	var/datum/weakref/selected_site_ref

/obj/machinery/tanya_relay/Initialize(mapload)
	. = ..()
	profile = new profile_type
	name = profile.role_name
	operator = new(src, src)
	operator.name = profile.role_name
	operator.real_name = profile.role_name
	RegisterSignals(operator, list(COMSIG_MOB_LOGIN, COMSIG_MOB_LOGOUT), PROC_REF(refresh_ghost_orbit))

/obj/machinery/tanya_relay/Destroy()
	clear_camera()
	normandy_cameras.Cut()
	for(var/datum/weakref/reference as anything in hostile_targets.Copy())
		unmark_hostile(reference)
	for(var/mob/living/basic/tanya_droid/unit as anything in droids.Copy())
		unit.clear_order()
		remove_unit(unit)
	for(var/obj/item/tanya_chassis/chassis in contents)
		if(chassis.stored_unit)
			chassis.stored_unit.tanya_ref = null
		chassis.forceMove(drop_location())
	board_ref = null
	fabricator_ref = null
	selected_site_ref = null
	selected_units.Cut()
	prepared_chassis.Cut()
	transport_refs.Cut()
	for(var/obj/item/tanya_beacon/beacon as anything in deployment_beacons)
		if(beacon.tanya_ref == weak_reference)
			beacon.tanya_ref = null
	deployment_beacons.Cut()
	operator?.ghostize(can_reenter_corpse = FALSE, forced = TRUE)
	QDEL_NULL(operator)
	QDEL_NULL(profile)
	return ..()

/// The operator may be at the console or piloting one chassis personally.
/obj/machinery/tanya_relay/proc/has_online_operator()
	var/mob/pilot = controlled || operator
	return !QDELETED(pilot) && !!GET_CLIENT(pilot)

/obj/machinery/tanya_relay/proc/refresh_ghost_orbit(datum/source)
	SIGNAL_HANDLER
	// Login and Logout can both fire during one mind transfer. Refresh after it settles.
	addtimer(CALLBACK(GLOB.orbit_menu, TYPE_PROC_REF(/datum, update_static_data_for_all_viewers)), 1, TIMER_UNIQUE)

/// Whether this actor is the operator and currently allowed to issue commands.
/obj/machinery/tanya_relay/proc/can_operate(mob/actor)
	return !QDELETED(src) && !QDELETED(operator) && actor == operator && !controlled \
		&& actor.loc == src && actor.stat == STABLE && actor.client \
		&& anchored && !(machine_stat & (BROKEN | MAINT))

/obj/machinery/tanya_relay/can_interact(mob/user)
	if(istype(user, /mob/living/basic/tanya_operator))
		return can_operate(user)
	return ..()

/// A relay cannot be reassigned while its operator or remote pilot is present.
/obj/machinery/tanya_relay/proc/available_to_occupy()
	return !QDELETED(src) && !QDELETED(operator) && !operator.key && operator.stat == STABLE && !controlled

/// Take an available relay from an administrator's observer.
/obj/machinery/tanya_relay/proc/claim(client/administrator)
	if(!check_rights_for(administrator, R_ADMIN) || !isobserver(administrator.mob) || !available_to_occupy())
		return FALSE
	var/mob/dead/observer/previous = administrator.mob
	operator.PossessByPlayer(administrator.ckey)
	if(administrator.mob != operator)
		return FALSE
	qdel(previous)
	operator.reset_perspective()
	log_admin("[key_name(administrator)] took control of droid relay [src] at [AREACOORD(src)].")
	return TRUE

/// Returns the physical ship containing this relay, even without the computer.
/obj/machinery/tanya_relay/proc/linked_ship()
	var/obj/docking_port/mobile/overmap_ship/ship = SSshuttle.get_containing_shuttle(src)
	return istype(ship) && ship.is_in_shuttle_bounds(src) && ship.shuttle_areas[get_area(src)] ? ship : null

/// Devices need a continuous pipe connection on the same hull or on the ground.
/obj/machinery/tanya_relay/proc/valid_link(obj/machinery/device, list/conduit_devices)
	if(QDELETED(device) || !isturf(device.loc) || !isturf(loc) || !device.anchored)
		return FALSE
	if(isnull(conduit_devices))
		conduit_devices = tanya_conduit_devices(src)
	if(!(device in conduit_devices))
		return FALSE
	var/obj/docking_port/mobile/overmap_ship/ship = linked_ship()
	if(ship)
		return aboard_ship(device, ship)
	return !SSshuttle.get_containing_shuttle(device)

/// Attaches a supported device to this relay.
/obj/machinery/tanya_relay/proc/link_device(obj/machinery/device, list/conduit_devices)
	if(!valid_link(device, conduit_devices))
		return FALSE
	if(istype(device, /obj/machinery/computer/overmap_navigation/tanya_board))
		var/obj/machinery/computer/overmap_navigation/tanya_board/board = device
		var/obj/machinery/tanya_relay/previous = board.tanya_ref?.resolve()
		if(previous && previous != src && previous.valid_link(board))
			return FALSE
		board.tanya_ref = WEAKREF(src)
		board_ref = WEAKREF(board)
	else if(istype(device, /obj/machinery/tanya_fabricator))
		fabricator_ref = WEAKREF(device)
	else if(istype(device, /obj/machinery/tanya_transport))
		transport_refs |= WEAKREF(device)
	else
		return FALSE
	return TRUE

/// Discover connected machinery, preserving the player's selection while it remains reachable.
/obj/machinery/tanya_relay/proc/refresh_device_links()
	var/list/devices = tanya_conduit_devices(src)
	if(!valid_link(board_ref?.resolve(), devices))
		board_ref = null
	if(!valid_link(fabricator_ref?.resolve(), devices))
		fabricator_ref = null
	transport_refs.Cut()
	for(var/obj/machinery/device as anything in devices)
		if(istype(device, /obj/machinery/tanya_resource_storage))
			continue
		if((board_ref && istype(device, /obj/machinery/computer/overmap_navigation/tanya_board)) \
			|| (fabricator_ref && istype(device, /obj/machinery/tanya_fabricator)))
			continue
		link_device(device, devices)
	return devices

/// Discover machinery and pair the scenario shuttle's portable beacons.
/obj/machinery/tanya_relay/proc/connect_peripherals()
	refresh_device_links()
	var/obj/docking_port/mobile/overmap_ship/ship = linked_ship()
	for(var/area/ship_area as anything in ship?.shuttle_areas)
		for(var/obj/item/tanya_beacon/beacon in ship_area)
			if(ship.is_in_shuttle_bounds(beacon) && !beacon.tanya_ref?.resolve())
				beacon.bind(src)

/obj/machinery/tanya_relay/multitool_act(mob/living/user, obj/item/multitool/tool)
	if(!check_rights_for(user.client, R_ADMIN))
		return ITEM_INTERACT_BLOCKING
	if(ismachinery(tool.buffer) && link_device(tool.buffer))
		balloon_alert(user, "периферия подключена")
	else
		tool.set_buffer(src)
		balloon_alert(user, "реле сохранено в буфер")
	return ITEM_INTERACT_SUCCESS

/obj/machinery/tanya_relay/item_interaction(mob/living/user, obj/item/item, list/modifiers)
	if(istype(item, /obj/item/tanya_chassis))
		var/obj/item/tanya_chassis/chassis = item
		if(!(chassis.droid_type in profile.droid_types) || chassis.stored_unit || !has_storage_space())
			balloon_alert(user, "нет места или корпус несовместим")
			return ITEM_INTERACT_BLOCKING
		if(user.transferItemToLoc(chassis, src))
			balloon_alert(user, "корпус загружен")
		return ITEM_INTERACT_SUCCESS
	if(istype(item, /obj/item/tanya_beacon) && check_rights_for(user.client, R_ADMIN))
		var/obj/item/tanya_beacon/beacon = item
		beacon.bind(src)
		balloon_alert(user, "маяк привязан")
		return ITEM_INTERACT_SUCCESS
	return ..()

/obj/machinery/tanya_relay/centcom

/// A living member of this relay's deployed roster that is standing on a map tile.
/obj/machinery/tanya_relay/proc/is_deployed_unit(mob/living/basic/tanya_droid/unit)
	return !QDELETED(unit) && (unit in droids) && unit.stat != DEAD && !unit.in_transit && isturf(unit.loc)

/// True for active units receiving the signal of this installation.
/obj/machinery/tanya_relay/proc/reaches(mob/living/basic/tanya_droid/unit)
	if(!is_deployed_unit(unit))
		return FALSE
	var/obj/docking_port/mobile/overmap_ship/ship = linked_ship()
	if(aboard_ship(unit, ship))
		return TRUE
	var/datum/overmap/sector/space/sector = unit.sector_ref?.resolve()
	if(sector)
		var/datum/overmap/navigation/space/navigation = ship?.get_navigation()
		return navigation?.sector == sector && !navigation.jump
	return z == unit.z

/obj/machinery/tanya_relay/centcom/reaches(mob/living/basic/tanya_droid/unit)
	return is_deployed_unit(unit)

/// A body on this hull stays in local contact as the hull changes sectors.
/obj/machinery/tanya_relay/proc/aboard_ship(atom/movable/body, obj/docking_port/mobile/overmap_ship/ship)
	return ship && ship.shuttle_areas[get_area(body)] && ship.is_in_shuttle_bounds(body) && SSshuttle.get_containing_shuttle(body) == ship

/obj/machinery/tanya_relay/process(seconds_per_tick)
	if(!length(droids))
		return PROCESS_KILL
	update_order_displays()


/// Consume a compatible printed chassis and track its living independent body.
/obj/machinery/tanya_relay/proc/launch(obj/item/tanya_chassis/chassis, turf/destination, obj/machinery/tanya_transport/transport, datum/overmap/site/space/site, station_pod = FALSE)
	if(QDELETED(chassis) || chassis.loc != src || !(chassis.droid_type in profile.droid_types) || length(droids) >= profile.deployment_limit || !destination)
		return FALSE
	var/mob/living/basic/tanya_droid/unit = chassis.stored_unit
	if(unit && (QDELETED(unit) || unit.stat == DEAD || unit.loc != chassis))
		return FALSE
	var/new_unit = !unit
	if(new_unit)
		unit = new chassis.droid_type(chassis)
	var/obj/docking_port/mobile/overmap_ship/ship = linked_ship()
	unit.tanya_ref = WEAKREF(src)
	var/datum/overmap/sector/sector = ship?.get_navigation()?.sector
	unit.sector_ref = sector ? WEAKREF(sector) : null
	unit.site_ref = site ? WEAKREF(site) : null
	droids += unit
	RegisterSignals(unit, list(COMSIG_LIVING_DEATH, COMSIG_QDELETING), PROC_REF(unit_lost))
	var/deployed
	if(transport)
		deployed = transport.deploy(unit, destination)
	else if(station_pod)
		deployed = istype(src, /obj/machinery/tanya_relay/centcom) && launch_drop_pod(unit, destination, direct_drop = TRUE)
	else
		deployed = unit.forceMove(destination)
	if(!deployed)
		remove_unit(unit)
		if(new_unit)
			qdel(unit)
		return FALSE
	chassis.clear_stored_unit()
	prepared_chassis -= WEAKREF(chassis)
	qdel(chassis)
	if(!unit.network_number)
		class_numbers[unit.type] = (class_numbers[unit.type] || 0) + 1
		unit.network_number = class_numbers[unit.type]
	track_order_display_unit(unit)
	START_PROCESSING(SSmachines, src)
	if(!unit.in_transit)
		new /obj/effect/temp_visual/tanya_portal(get_turf(unit))
		unit.reset_perspective()
	return TRUE

/// Stop counting a unit as active.
/obj/machinery/tanya_relay/proc/remove_unit(mob/living/basic/tanya_droid/unit)
	if(viewing == unit)
		viewing = null
	selected_units -= unit
	if(controlled == unit)
		release_control(unit, keep_camera = TRUE)
	droids -= unit
	untrack_order_display_unit(unit)
	UnregisterSignal(unit, list(COMSIG_LIVING_DEATH, COMSIG_QDELETING))
	unit.site_ref = null
	unit.sector_ref = null

/obj/machinery/tanya_relay/proc/unit_lost(mob/living/basic/tanya_droid/unit)
	SIGNAL_HANDLER
	remove_unit(unit)
	unit.tanya_ref = null

/// Assign the operator's own mind to a free body; guests keep possession of theirs.
/obj/machinery/tanya_relay/proc/take_control(mob/living/basic/tanya_droid/unit)
	if(!can_operate(operator) || !reaches(unit) || unit.client || unit.key || unit.mind || unit.polling || !operator.mind)
		return
	clear_camera()
	unit.clear_order()
	unit.clear_module_actions()
	controlled = unit
	RegisterSignals(unit, list(COMSIG_MOB_LOGIN, COMSIG_MOB_LOGOUT), PROC_REF(refresh_ghost_orbit))
	operator.mind.transfer_to(unit)
	if(unit.mind)
		unit.reset_perspective()
		// A deliberate transfer out of the relay console also runs Logout.
		if(!operator.player_logged && !operator.mind && !operator.client)
			var/datum/element/ssd/ssd = SSdcs.GetElement(list(/datum/element/ssd), init_element = FALSE)
			ssd?.handle_detach(operator)

/// Return from manual control, optionally keeping the view at the body's last position.
/obj/machinery/tanya_relay/proc/release_control(mob/living/basic/tanya_droid/unit, keep_camera = FALSE)
	if(controlled != unit)
		return
	unit.clear_module_actions()
	UnregisterSignal(unit, list(COMSIG_MOB_LOGIN, COMSIG_MOB_LOGOUT))
	controlled = null
	if(QDELETED(src) || QDELETED(operator) || operator.stat == DEAD || !unit.mind)
		return
	var/turf/last_position = keep_camera ? get_turf(unit) : null
	unit.mind.transfer_to(operator)
	operator.reset_perspective()
	if(last_position)
		if(reaches(unit) && !unit.is_blind())
			set_camera(unit)
		else
			focus_camera_at(last_position)
	if(QDELETED(unit) || unit.client || unit.mind)
		return
	if(unit.key)
		unit.key = null
	// Logout marks the old body SSD even when its pilot intentionally transferred away.
	if(!unit.player_logged)
		var/datum/element/ssd/ssd = SSdcs.GetElement(list(/datum/element/ssd), init_element = FALSE)
		ssd?.handle_detach(unit)
	unit.ai_controller?.reset_ai_status()

/// Recruit a guest without authorizing them to operate the relay.
/obj/machinery/tanya_relay/proc/offer_droid(mob/actor, mob/living/basic/tanya_droid/unit)
	if(!can_operate(actor) || !reaches(unit) || unit.client || unit.key || unit.mind || unit.polling || !(GLOB.ghost_role_flags & GHOSTROLE_SPAWNER))
		return
	unit.polling = TRUE
	var/mob/dead/observer/chosen = SSpolling.poll_ghosts_for_target(
		question = "Управлять боевым дроном? Оператор может отозвать или подорвать ваш корпус.",
		check_jobban = ROLE_SENTIENCE,
		poll_time = 15 SECONDS,
		checked_target = unit,
		alert_pic = unit,
		role_name_text = "Боевой дроид",
	)
	if(QDELETED(unit))
		return
	unit.polling = FALSE
	if(!can_operate(actor) || !reaches(unit) || unit.client || unit.key || unit.mind || !chosen?.client || !(GLOB.ghost_role_flags & GHOSTROLE_SPAWNER))
		return
	unit.clear_order()
	unit.clear_module_actions()
	unit.PossessByPlayer(chosen.ckey)

/// Whether this deployed body can be recalled, regardless of signal range or camera coverage.
/obj/machinery/tanya_relay/proc/can_recover_unit(mob/living/basic/tanya_droid/unit)
	return is_deployed_unit(unit) && !unit.polling && !unit.detonating && has_storage_space()

/// Recall an active unit into a physical storage chassis and leave a portal on its tile.
/obj/machinery/tanya_relay/proc/recover_unit(mob/living/basic/tanya_droid/unit)
	if(!can_recover_unit(unit))
		return FALSE
	var/turf/departure = unit.loc
	if(!stow_unit(unit))
		return FALSE
	new /obj/effect/temp_visual/tanya_portal(departure)
	return TRUE

/// Complete a return, including rollback of a launch that lost its landing zone.
/obj/machinery/tanya_relay/proc/stow_unit(mob/living/basic/tanya_droid/unit)
	if(QDELETED(src) || QDELETED(unit) || unit.stat == DEAD || !(unit in droids))
		return FALSE
	var/obj/item/tanya_chassis/chassis = new(src, unit.type)
	unit.leave_body()
	unit.clear_order()
	remove_unit(unit)
	chassis.stow(unit)
	unit.forceMove(chassis)
	unit.reset_perspective(src)
	return TRUE

/// Announce a message to the connected participants of this relay.
/obj/machinery/tanya_relay/proc/hivemind(mob/living/speaker)
	if(!can_operate(speaker) && !reaches(speaker))
		return
	var/message = tgui_input_text(speaker, "Сообщение отряду", "Канал реле", max_length = MAX_MESSAGE_LEN)
	if(!message || QDELETED(src) || QDELETED(speaker) || !speaker.client || speaker.stat == DEAD \
		|| (!can_operate(speaker) && !reaches(speaker)))
		return
	speaker.say(":f [message]")

/// In-flight capsules keep room available in case the delivery must be rolled back.
/obj/machinery/tanya_relay/proc/has_storage_space()
	var/count = 0
	for(var/obj/item/tanya_chassis/chassis in contents)
		count += 1
	for(var/mob/living/basic/tanya_droid/unit as anything in droids)
		if(unit.in_transit)
			count += 1
	return count < profile.storage_limit
