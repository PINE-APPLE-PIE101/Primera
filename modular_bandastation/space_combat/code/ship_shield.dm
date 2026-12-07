/** One physical field generator and charge reservoir for the entire ship. */
/obj/machinery/overmap_ship_shield
	name = "генератор корабельного щита"
	desc = "Поддерживает защитное поле вокруг корабля и накапливает энергию для поглощения попаданий."
	icon = 'modular_bandastation/space_combat/icons/patrol_machines.dmi'
	icon_state = "shield"
	anchored = TRUE
	integrity_failure = 0.5
	circuit = /obj/item/circuitboard/machine/overmap_ship_shield
	use_power = IDLE_POWER_USE
	idle_power_usage = BASE_MACHINE_IDLE_CONSUMPTION
	processing_flags = NONE
	var/datum/weakref/vessel_ref
	var/enabled = TRUE
	var/raised = FALSE
	var/charge = 0
	var/recover_at = 0
	/// Hold ordinary impact sounds until the current clip has finished.
	CLIENT_COOLDOWN_DECLARE(impact_sound_cooldown)

/obj/machinery/overmap_ship_shield/post_machine_initialize()
	. = ..()
	connect_to_shuttle(FALSE, SSshuttle.get_containing_shuttle(src))

/obj/machinery/overmap_ship_shield/connect_to_shuttle(mapload, obj/docking_port/mobile/port, obj/docking_port/stationary/dock)
	. = ..()
	var/obj/docking_port/mobile/overmap_ship/ship = vessel_ref?.resolve()
	if(ship && ship.combat_shield_ref == weak_reference)
		if(port == ship && ship.is_in_shuttle_bounds(src) && ship.shuttle_areas[get_area(src)])
			return
		ship.combat_shield_ref = null
	set_raised(FALSE)
	vessel_ref = null
	if(!istype(port, /obj/docking_port/mobile/overmap_ship))
		return
	ship = port
	if(ship.is_in_shuttle_bounds(src) && ship.shuttle_areas[get_area(src)] && !ship.combat_shield_ref?.resolve())
		ship.combat_shield_ref = WEAKREF(src)
		vessel_ref = WEAKREF(ship)

/obj/machinery/overmap_ship_shield/Moved(atom/old_loc, movement_dir, forced, list/old_locs, momentum_change = TRUE)
	. = ..()
	// Shuttle relocation updates the hull and its contents separately.
	if(momentum_change && old_loc != loc && !QDELETED(src))
		connect_to_shuttle(FALSE, isturf(loc) ? SSshuttle.get_containing_shuttle(src) : null)

/obj/machinery/overmap_ship_shield/screwdriver_act(mob/living/user, obj/item/tool)
	return default_deconstruction_screwdriver(user, tool)

/obj/machinery/overmap_ship_shield/crowbar_act(mob/living/user, obj/item/tool)
	return default_deconstruction_crowbar(user, tool)

/obj/item/circuitboard/machine/overmap_ship_shield
	name = /obj/machinery/overmap_ship_shield::name
	greyscale_colors = CIRCUIT_COLOR_ENGINEERING
	build_path = /obj/machinery/overmap_ship_shield
	req_components = list(
		/datum/stock_part/capacitor = 2,
		/datum/stock_part/micro_laser = 2,
	)

/datum/design/board/overmap_ship_shield
	parent_type = /datum/design/board/stationtrauma_engine
	name = /obj/machinery/overmap_ship_shield::name
	desc = /obj/machinery/overmap_ship_shield::desc
	build_path = /obj/item/circuitboard/machine/overmap_ship_shield

/obj/machinery/overmap_ship_shield/Destroy()
	connect_to_shuttle(FALSE, null)
	return ..()

/obj/machinery/overmap_ship_shield/on_set_machine_stat(old_value)
	. = ..()
	if(!is_operational)
		set_raised(FALSE)

/obj/machinery/overmap_ship_shield/proc/hardware_ready(obj/docking_port/mobile/overmap_ship/ship)
	return !QDELETED(ship) && anchored && !panel_open && is_operational && vessel_ref?.resolve() == ship && ship.is_in_shuttle_bounds(src) && ship.shuttle_areas[get_area(src)]

/obj/machinery/overmap_ship_shield/proc/can_project(obj/docking_port/mobile/overmap_ship/ship)
	if(!enabled || !hardware_ready(ship))
		return FALSE
	var/datum/overmap/navigation/space/map = ship.get_navigation()
	return !map?.quiet_running.phase && (!map || map.cruise_system_available(OVERMAP_CRUISE_SHIELDS))

/obj/machinery/overmap_ship_shield/proc/power_demand(obj/docking_port/mobile/overmap_ship/ship, seconds_per_tick)
	if(!can_project(ship))
		return 0
	var/recharge = min(OVERMAP_SHIP_SHIELD_RECHARGE_POWER * seconds_per_tick, OVERMAP_SHIP_SHIELD_CAPACITY - charge)
	return OVERMAP_SHIP_SHIELD_HOLD_POWER * seconds_per_tick + recharge

/obj/machinery/overmap_ship_shield/proc/receive_power(joules, seconds_per_tick)
	var/obj/docking_port/mobile/overmap_ship/ship = vessel_ref?.resolve()
	var/maintenance = OVERMAP_SHIP_SHIELD_HOLD_POWER * seconds_per_tick
	if(seconds_per_tick <= 0 || !can_project(ship) || joules < maintenance)
		set_raised(FALSE)
		return
	charge = min(OVERMAP_SHIP_SHIELD_CAPACITY, charge + joules - maintenance)
	if(charge >= OVERMAP_SHIP_SHIELD_START_CHARGE && world.time >= recover_at)
		set_raised(TRUE)

/obj/machinery/overmap_ship_shield/proc/set_raised(new_value)
	if(raised == new_value)
		return
	raised = new_value
	var/obj/docking_port/mobile/overmap_ship/ship = vessel_ref?.resolve()
	ship?.get_navigation()?.update_stealth_field()
	update_appearance(UPDATE_ICON_STATE)

/obj/machinery/overmap_ship_shield/update_icon_state()
	var/obj/docking_port/mobile/overmap_ship/ship = vessel_ref?.resolve()
	icon_state = ship?.combat_shield_active() ? "shield_active" : "shield"
	return ..()

/** Return the energy intercepted by the field. The remainder reaches the hull. */
/obj/machinery/overmap_ship_shield/proc/absorb(joules)
	var/obj/docking_port/mobile/overmap_ship/ship = vessel_ref?.resolve()
	if(!ship?.combat_shield_active() || joules <= 0)
		return 0

	var/static/list/hit_sounds = list(
		'modular_bandastation/space_combat/sound/shield_hit1.ogg',
		'modular_bandastation/space_combat/sound/shield_hit2.ogg',
		'modular_bandastation/space_combat/sound/shield_hit3.ogg',
		'modular_bandastation/space_combat/sound/shield_hit4.ogg',
		'modular_bandastation/space_combat/sound/shield_hit5.ogg',
		'modular_bandastation/space_combat/sound/shield_hit6.ogg',
		'modular_bandastation/space_combat/sound/shield_hit7.ogg',
	)
	var/absorbed = min(charge, joules)
	charge -= absorbed
	var/collapsed = charge <= 0
	if(collapsed)
		set_raised(FALSE)
		recover_at = world.time + OVERMAP_SHIP_SHIELD_RECOVERY
	else if(!CLIENT_COOLDOWN_FINISHED(src, impact_sound_cooldown))
		return absorbed

	var/shield_sound = collapsed ? 'modular_bandastation/space_combat/sound/shield_failure.ogg' : pick(hit_sounds)
	var/sound_played = FALSE
	for(var/mob/living/crew in SSmobs.clients_by_zlevel[ship.z])
		if(!ship.shuttle_areas[get_area(crew)] || !ship.is_in_shuttle_bounds(crew))
			continue
		if(crew.playsound_local(get_turf(crew), shield_sound, 70, channel = CHANNEL_SHIP_SHIELD, pressure_affected = FALSE, use_reverb = FALSE))
			sound_played = TRUE
	if(sound_played && !collapsed)
		// All shipped impact clips are 6.5 seconds if duration metadata is unavailable.
		var/sound_duration = SSsounds.get_sound_length(shield_sound) || (6.5 SECONDS)
		CLIENT_COOLDOWN_START(src, impact_sound_cooldown, sound_duration)
	return absorbed
