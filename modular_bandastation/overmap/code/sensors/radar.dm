#define OVERMAP_RADAR_ACTIVE_MULTIPLIER 1.5
#define OVERMAP_RADAR_EMISSION_MEMORY (12 SECONDS)
#define OVERMAP_RADAR_EMISSION_CELL 120
#define OVERMAP_RADAR_SHIP_EMISSION_RANGE 1200

/datum/overmap/observer
	/// Earliest time another pulse can be sent at full power.
	var/next_scan = 0
	/// Crew request, retained while the radar is temporarily unable to emit.
	var/active_radar_enabled = FALSE
	/// Quiet loop at the powered transmitter, shared by all its consoles.
	var/datum/sound_token/active_radar_sound

/datum/overmap/observer/proc/radar_online()
	return navigation.radar_online()

/datum/overmap/observer/proc/radar_power_source()
	return navigation.radar_power_source()

/datum/overmap/observer/proc/passive_radar_range()
	return navigation.passive_radar_range()

/datum/overmap/observer/proc/active_radar_range()
	return navigation.active_radar_range()

/datum/overmap/observer/proc/radar_emission_range()
	return navigation.radar_emission_range()

/datum/overmap/navigation/proc/active_radar_range()
	return passive_radar_range() * OVERMAP_RADAR_ACTIVE_MULTIPLIER

/// A powered console supplies the transmitter on installations without a tactical distributor.
/datum/overmap/navigation/proc/radar_power_source()
	return null

/// Announce one batch of newly detected chart marks from the powered console.
/datum/overmap/observer/proc/announce_new_radar_contacts(count)
	if(count > 0)
		var/obj/machinery/console = radar_power_source()
		console?.overmap_local_announcement("Новых отметок на радаре: [count].")

/// Console speech travels locally as runechat and TTS220 without a chat log copy.
/obj/machinery/proc/overmap_local_announcement(message)
	var/list/listeners = list()
	var/static/list/voice_spans = list(SPAN_ROBOT)
	for(var/mob/living/listener in get_hearers_in_view(7, src))
		if(!listener.client || IS_UNCONSCIOUS_AND_ALIVE(listener))
			continue
		listeners += listener
		if(!listener.is_blind() && runechat_prefs_check(listener))
			listener.create_chat_message(src, raw_message = message, spans = voice_spans)
	if(length(listeners))
		cast_tts(listeners, message, check_deafness = TRUE)

/// Fraction of rated transmitter power, optionally paying for a pulse from the local APC.
/datum/overmap/observer/proc/radar_active_fraction(pay = FALSE)
	var/obj/machinery/device = radar_power_source()
	if(!device)
		return 0
	if(pay)
		return device.use_energy(OVERMAP_RADAR_PULSE_ENERGY, force = FALSE) == OVERMAP_RADAR_PULSE_ENERGY
	return device.available_energy() >= OVERMAP_RADAR_PULSE_ENERGY

/// Use the same refractory period for all consoles even when the mode is toggled.
/datum/overmap/observer/proc/radar_cooldown_left(power_fraction)
	var/ready_at = next_scan
	if(next_scan && power_fraction >= OVERMAP_RADAR_MIN_ACTIVE_POWER)
		ready_at += OVERMAP_RADAR_ACTIVE_FIX * (1 / power_fraction - 1)
	return max(0, ready_at - world.time)

/datum/overmap/observer/proc/begin_radar_pulse()
	if(!radar_can_emit())
		return FALSE
	var/power_fraction = radar_active_fraction()
	if(power_fraction < OVERMAP_RADAR_MIN_ACTIVE_POWER || radar_cooldown_left(power_fraction) || radar_active_fraction(pay = TRUE) < OVERMAP_RADAR_MIN_ACTIVE_POWER)
		return FALSE
	last_ping = world.time
	next_scan = world.time + OVERMAP_RADAR_ACTIVE_FIX
	return TRUE

/datum/overmap/observer/proc/can_toggle_active_radar()
	return active_radar_enabled || radar_online()

/datum/overmap/observer/proc/radar_can_emit()
	return radar_online()

/datum/overmap/observer/proc/toggle_active_radar()
	if(!can_toggle_active_radar())
		return FALSE
	active_radar_enabled = !active_radar_enabled
	update_active_radar_sound()
	return TRUE

/** Match the background loop to the available transmitter, including time between pulses. */
/datum/overmap/observer/proc/update_active_radar_sound()
	var/obj/machinery/transmitter
	if(active_radar_enabled && radar_can_emit() && radar_active_fraction() >= OVERMAP_RADAR_MIN_ACTIVE_POWER)
		transmitter = radar_power_source()
	if(!QDELETED(active_radar_sound) && active_radar_sound.source == transmitter)
		return
	QDEL_NULL(active_radar_sound)
	if(transmitter)
		active_radar_sound = new(transmitter, 'modular_bandastation/overmap/sound/active_radar_loop.wav', _range = 4, _volume = 12, _repeating = TRUE)

/datum/overmap/observer/proc/radar_data()
	var/online = radar_online()
	var/power_fraction = radar_can_emit() ? radar_active_fraction() : 0
	return list(
		"online" = online,
		"active_enabled" = active_radar_enabled,
		"active_powered" = power_fraction >= OVERMAP_RADAR_MIN_ACTIVE_POWER,
		"active_range" = active_radar_range(),
		"cooldown" = radar_cooldown_left(power_fraction) / (1 SECONDS),
	)

/datum/overmap/navigation/proc/radar_emission_range()
	return OVERMAP_RADAR_SHIP_EMISSION_RANGE

/datum/overmap/observer/proc/emit_radar_pulse()
	var/datum/overmap/sector/chart = get_sector()
	if(!chart || (navigation && navigation.radar_visibility() == OVERMAP_RADAR_HIDDEN))
		return FALSE
	var/datum/overmap/navigation/space/ship = navigation
	if(istype(ship) && ship.quiet_running.phase)
		return FALSE
	chart.broadcast_radar_pulse(src)
	if(istype(ship))
		ship.signature.radar_pulse_until = world.time + OVERMAP_RADAR_EMISSION_MEMORY
	return TRUE

/datum/overmap/sector/proc/broadcast_radar_pulse(datum/overmap/observer/source)
	for(var/datum/overmap/observer/receiver as anything in get_observers())
		receiver.receive_radar_pulse(source)

/datum/overmap/observer/proc/receive_radar_pulse(datum/overmap/observer/source)
	if(source == src || !radar_online() || get_sector() != source.get_sector())
		return
	var/datum/overmap/sector/space/space_sector = get_sector()
	if(istype(space_sector) && (space_sector.zone_kind_at(position_x(), position_y()) == "nebula" || space_sector.zone_kind_at(source.position_x(), source.position_y()) == "nebula"))
		return
	var/reach = radar_emission_range()
	if((position_x() - source.position_x()) ** 2 + (position_y() - source.position_y()) ** 2 > reach ** 2)
		return
	// Send the centre of the coarse cell, with no emitter key or live position.
	var/x = floor(source.position_x() / OVERMAP_RADAR_EMISSION_CELL) * OVERMAP_RADAR_EMISSION_CELL + OVERMAP_RADAR_EMISSION_CELL / 2
	var/y = floor(source.position_y() / OVERMAP_RADAR_EMISSION_CELL) * OVERMAP_RADAR_EMISSION_CELL + OVERMAP_RADAR_EMISSION_CELL / 2
	radar_emissions[REF(source)] = list("x" = x, "y" = y, "expires" = world.time + OVERMAP_RADAR_EMISSION_MEMORY)
	chart_changed()
	return TRUE

/datum/overmap/observer/proc/chart_changed()
	var/datum/overmap/navigation/space/ship = navigation
	if(istype(ship))
		ship.invalidate_console_snapshot()

/datum/overmap/observer/proc/prune_radar_emissions()
	for(var/id in radar_emissions)
		if(radar_emissions[id]["expires"] <= world.time)
			radar_emissions -= id

/datum/overmap/observer/proc/radar_emission_data()
	var/list/visible = list()
	var/list/cells = list()
	for(var/id in radar_emissions)
		var/list/echo = radar_emissions[id]
		if(echo["expires"] <= world.time)
			continue
		var/cell = "[echo["x"]]:[echo["y"]]"
		var/list/previous = cells[cell]
		if(!previous || echo["expires"] > previous["expires"])
			cells[cell] = echo
	for(var/cell in cells)
		var/list/echo = cells[cell]
		visible += list(list(
			"x" = echo["x"], "y" = echo["y"], "radius" = OVERMAP_RADAR_EMISSION_CELL,
			"pulse" = echo["expires"],
			"age" = (world.time + OVERMAP_RADAR_EMISSION_MEMORY - echo["expires"]) / (1 SECONDS),
			"duration" = OVERMAP_RADAR_EMISSION_MEMORY / (1 SECONDS),
		))
	return visible

/datum/overmap/navigation/space
	/// Contact ID selected by navigation for radar tracking.
	var/radar_lock_id
	/// Retained indication until a replacement target is acquired or the crew acknowledges it.
	var/radar_target_lost = FALSE
	/// Last permitted fix of the selected contact, retained after the live track ends.
	var/list/radar_target_sample

/datum/overmap/navigation/space/passive_radar_range()
	if(!vessel?.combat_power_managed)
		return sensor_range
	var/obj/machinery/overmap_combat_power/distributor = vessel.combat_power_ref?.resolve()
	return distributor?.can_route(vessel) ? sensor_range * distributor.passive_radar_fraction : 0

/datum/overmap/navigation/space/active_radar_range()
	return sensor_range * OVERMAP_RADAR_ACTIVE_MULTIPLIER

/datum/overmap/navigation/space/radar_emission_range()
	return sensor_range > 0 ? ..() * passive_radar_range() / sensor_range : 0

/datum/overmap/navigation/space/radar_online()
	return passive_radar_range() > 0 && !!radar_power_source()

/datum/overmap/navigation/space/radar_power_source()
	if(!is_operational() || !cruise_system_available(OVERMAP_CRUISE_RADAR) || current_jump())
		return null
	for(var/obj/machinery/computer/overmap_navigation/device as anything in vessel.radar_consoles)
		if(!QDELETED(device) && device.anchored && !device.panel_open && device.is_operational && vessel.shuttle_areas[get_area(device)])
			return device
	return null

/datum/overmap/observer/ship/radar_active_fraction(pay)
	var/datum/overmap/navigation/space/ship = navigation
	if(!ship.vessel?.combat_power_managed)
		return ..()
	var/obj/machinery/overmap_combat_power/distributor = ship.vessel.combat_power_ref?.resolve()
	return distributor?.transmitter_fraction(ship.vessel, pay) || 0

/datum/overmap/observer/ship/radar_cooldown_left(power_fraction)
	var/datum/overmap/navigation/space/ship = navigation
	. = ..()
	var/obj/machinery/overmap_combat_power/distributor = ship.vessel?.combat_power_ref?.resolve()
	if(distributor && power_fraction >= OVERMAP_RADAR_MIN_ACTIVE_POWER)
		var/charging_seconds = (OVERMAP_RADAR_PULSE_ENERGY - distributor.radar_charge) / (OVERMAP_RADAR_ACTIVE_POWER * power_fraction)
		return max(., charging_seconds * (1 SECONDS))

/// Stopping the request remains possible when the equipment has lost power.
/datum/overmap/observer/ship/can_toggle_active_radar()
	var/datum/overmap/navigation/space/ship = navigation
	return active_radar_enabled || (!ship.quiet_running.phase && !ship.preparing && !ship.relocating && !ship.berth_operation && !!radar_power_source())

/datum/overmap/observer/ship/radar_can_emit()
	var/datum/overmap/navigation/space/ship = navigation
	var/datum/overmap/sector/space/space_sector = ship.sector
	if(istype(space_sector) && space_sector.zone_kind_at(ship.motion.sector_x, ship.motion.sector_y) == "nebula")
		return FALSE
	return !ship.quiet_running.phase && !ship.preparing && !ship.relocating && !ship.berth_operation && ..()

/datum/overmap/navigation/space/proc/lock_radar_contact(number)
	if(!isnum(number))
		return FALSE
	for(var/id in observer.ship_observations)
		if(observer.ship_observations[id]["id"] != number)
			continue
		var/list/record = observer.radar_track(id)
		if(!record)
			return FALSE
		radar_lock_id = id
		radar_target_sample = record
		radar_target_lost = FALSE
		return TRUE
	return FALSE

/datum/overmap/navigation/space/proc/clear_radar_lock(lost = FALSE)
	var/had_lock = !!radar_lock_id || radar_target_lost
	radar_target_lost = lost && !!radar_lock_id
	radar_lock_id = null
	if(!radar_target_lost)
		radar_target_sample = null
	return had_lock

/datum/overmap/navigation/space/proc/update_radar_lock()
	if(!radar_lock_id)
		return
	var/list/record = observer.radar_track(radar_lock_id)
	if(record)
		radar_target_sample = record
	else
		clear_radar_lock(lost = TRUE)

/datum/overmap/navigation/space/proc/radar_lock_data()
	update_radar_lock()
	return radar_lock_id ? radar_target_data(radar_target_sample) : null

/// Serialize only data from the permitted sensor fix.
/datum/overmap/navigation/space/proc/radar_target_data(list/record)
	if(!record)
		return null
	return list(
		"id" = record["id"], "x" = record["x"], "y" = record["y"],
		"vx" = record["vx"], "vy" = record["vy"],
		"identity" = record["identity"], "heading" = record["heading"],
		"mode" = record["mode"], "trackable" = !!radar_lock_id,
		"age" = (world.time - record["seen"]) / (1 SECONDS),
	)

/datum/overmap/navigation/space/proc/reset_radar_sector()
	clear_radar_lock(lost = TRUE)
	radar_target_sample = null
	observer.radar_emissions.Cut()
	invalidate_console_snapshot()

#undef OVERMAP_RADAR_ACTIVE_MULTIPLIER
#undef OVERMAP_RADAR_EMISSION_MEMORY
#undef OVERMAP_RADAR_EMISSION_CELL
#undef OVERMAP_RADAR_SHIP_EMISSION_RANGE
