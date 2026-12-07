/** Find the first real hull barrier on the impact ray; this runs only on contact, not every helm tick. */
/proc/overmap_navigation_hull_target(obj/docking_port/mobile/vessel, heading, decks, dx, dy, bow_direction = EAST)
	if(QDELETED(vessel))
		return null
	var/rotation = heading - dir2angle(bow_direction)
	var/local_x = dx * cos(rotation) - dy * sin(rotation)
	var/local_y = dx * sin(rotation) + dy * cos(rotation)
	var/list/bounds = vessel.return_coords()
	var/hull_width = abs(bounds[3] - bounds[1]) + 1
	var/hull_height = abs(bounds[4] - bounds[2]) + 1
	var/extent = max(abs(local_x) / max(1, hull_width / 2), abs(local_y) / max(1, hull_height / 2))
	if(!extent)
		return null
	local_x /= extent
	local_y /= extent
	var/turf/center = locate(round((bounds[1] + bounds[3]) / 2), round((bounds[2] + bounds[4]) / 2), vessel.z + min(1, decks - 1))
	if(!center)
		return null
	for(var/step in 0 to max(hull_width, hull_height))
		var/fraction = 1 - step / max(hull_width, hull_height)
		var/turf/tile = locate(round(center.x + local_x * fraction), round(center.y + local_y * fraction), center.z)
		if(!tile || !vessel.shuttle_areas[get_area(tile)])
			continue
		if(iswallturf(tile))
			return tile
		for(var/obj/barrier in tile)
			if(barrier.density && (istype(barrier, /obj/structure/window) || istype(barrier, /obj/machinery/door)))
				return barrier
	return null

/**
 * The single entry for external hits on a ship hull: the impact ray finds the struck plating, native TG effects apply the damage.
 *
 * Arguments:
 * * vessel - struck hull
 * * heading - hull course, degrees clockwise from north
 * * dx, dy - overmap direction from the hull towards the hit source, east and north
 * * kind - SHIP_HIT_* effect
 * * power - effect strength, see the SHIP_HIT_* defines
 *
 * Returns the struck wall or barrier, or null when the ray found no plating.
 */
/proc/overmap_hull_hit(obj/docking_port/mobile/vessel, heading, dx, dy, kind, power)
	if(QDELETED(vessel) || power <= 0)
		return null
	var/atom/target = overmap_navigation_hull_target(vessel, heading, 1, dx, dy, vessel.preferred_direction)
	if(!target)
		return null
	switch(kind)
		if(SHIP_HIT_IMPACT)
			if(power < 5)
				return null
			if(iswallturf(target))
				target.AddComponent(/datum/component/torn_wall, power >= 35 ? 1 : 0)
				if(power >= 60 && iswallturf(target))
					target.AddComponent(/datum/component/torn_wall)
			else if(isobj(target))
				var/obj/barrier = target
				barrier.take_damage(power * 5, BRUTE, MELEE)
			playsound(target, 'sound/effects/meteorimpact.ogg', 70, TRUE)
		if(SHIP_HIT_KINETIC)
			explosion(get_turf(target), heavy_impact_range = power, light_impact_range = power + 1, flame_range = 0, flash_range = 0, explosion_cause = vessel)
		if(SHIP_HIT_EMP)
			empulse(get_turf(target), heavy_range = power, light_range = power * 2, emp_source = vessel)
		else
			CRASH("Unknown hull hit kind [kind]")
	for(var/mob/viewer as anything in GLOB.player_list)
		if(vessel.is_in_shuttle_bounds(viewer))
			to_chat(viewer, span_danger("Корпус сотрясается от внешнего удара!"))
	return target

/datum/overmap/navigation/space/on_collision(datum/overmap/terrain/obstacle, impact_speed)
	var/list/nearest = obstacle.nearest(motion.sector_x, motion.sector_y)
	// A full-speed impact (5 sector units/s) reaches the severe, repairable hull tear tier.
	var/atom/struck = overmap_hull_hit(vessel, motion.heading, nearest[1] - motion.sector_x, nearest[2] - motion.sector_y, SHIP_HIT_IMPACT, impact_speed * 12)
	overmap_ship_jolt(get_turf(struck) || get_turf(vessel), "СТОЛКНОВЕНИЕ С АСТЕРОИДОМ!", impact_speed >= 1)

/// A confirmed crossing comes through the same physical hull damage as an asteroid impact.
/datum/overmap/navigation/space/proc/cruise_impact(kind, impact_speed, bearing)
	if(QDELETED(vessel))
		return
	var/atom/struck = overmap_hull_hit(vessel, motion.heading, sin(bearing), cos(bearing), SHIP_HIT_IMPACT, impact_speed * (kind == "meteors" ? 9 : 12))
	var/message = kind == "meteors" ? "МЕТЕОРИТНЫЙ ПОТОК!" : "СТОЛКНОВЕНИЕ С АСТЕРОИДОМ!"
	overmap_ship_jolt(get_turf(struck) || get_turf(vessel), message, TRUE)

/datum/overmap/navigation/space
	COOLDOWN_DECLARE(impact_shake_cooldown)
	/// Strongest confirmed impact waiting for the crew cue.
	var/pending_impact_feedback = NONE
	/// Physical contact for the strongest impact, used for sound direction.
	var/datum/weakref/pending_impact_location
	/// A depleted shield is reported even when a hull impact takes priority.
	var/pending_shield_loss = FALSE

/** Group nearby hits into one crew cue without delaying damage or chart updates. */
/datum/overmap/navigation/space/proc/queue_impact_feedback(severity, turf/impact_location, shield_lost = FALSE)
	if(!pending_impact_feedback && !pending_shield_loss)
		addtimer(CALLBACK(src, PROC_REF(play_impact_feedback)), OVERMAP_IMPACT_FEEDBACK_WINDOW)
	if(severity > pending_impact_feedback)
		pending_impact_feedback = severity
		pending_impact_location = impact_location ? WEAKREF(impact_location) : null
	pending_shield_loss ||= shield_lost

/datum/overmap/navigation/space/proc/play_impact_feedback()
	PRIVATE_PROC(TRUE)
	var/severity = pending_impact_feedback
	var/turf/impact = pending_impact_location?.resolve()
	var/shield_lost = pending_shield_loss
	pending_impact_feedback = NONE
	pending_impact_location = null
	pending_shield_loss = FALSE
	if(QDELETED(vessel))
		return

	var/clip
	var/volume
	switch(severity)
		if(OVERMAP_IMPACT_FEEDBACK_HULL)
			clip = 'sound/effects/clang.ogg'
			volume = 45
		if(OVERMAP_IMPACT_FEEDBACK_HEAVY)
			clip = 'sound/effects/meteorimpact.ogg'
			volume = 65

	var/shake = severity == OVERMAP_IMPACT_FEEDBACK_HEAVY && COOLDOWN_FINISHED(src, impact_shake_cooldown)
	if(shake)
		COOLDOWN_START(src, impact_shake_cooldown, OVERMAP_IMPACT_SHAKE_COOLDOWN)
	var/list/decks = length(vessel.owned_z_levels) ? vessel.owned_z_levels : list(vessel.z)
	for(var/deck in decks)
		for(var/mob/living/crew as anything in SSmobs.clients_by_zlevel[deck])
			if(!crew.client || !vessel.shuttle_areas[get_area(crew)] || !vessel.is_in_shuttle_bounds(crew))
				continue
			if(shield_lost)
				to_chat(crew, span_userdanger("Защитное поле корабля выбито!"))
			if(clip)
				var/turf/source = impact?.z == deck && vessel.is_in_shuttle_bounds(impact) ? impact : get_turf(crew)
				crew.playsound_local(source, clip, volume, distance_multiplier = 0.25, pressure_affected = FALSE, use_reverb = FALSE, volume_preference = /datum/preference/numeric/volume/sound_ship_ambience_volume)
			// Keep the helm visible for players who replace shaking with a full-screen flash.
			if(shake && !crew.client.prefs?.read_preference(/datum/preference/toggle/screen_shake_darken))
				shake_camera(crew, 0.25 SECONDS, 0.125)
