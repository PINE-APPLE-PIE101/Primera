/datum/overmap/navigation/space
	/// Recent sensor and effect lists shared by consoles reading this hull.
	var/list/console_snapshot
	/// Earliest time the next reader must refresh moving contacts and effects.
	var/console_snapshot_expires = 0

/** Build each requested layer once, even when several consoles open just after an invalidation. */
/datum/overmap/navigation/space/proc/console_chart_snapshot(include_navigation, include_weapon_effects)
	if(!cruise_system_available(OVERMAP_CRUISE_RADAR))
		return list("ship_contacts" = cruise_echoes)
	if(!console_snapshot || world.time >= console_snapshot_expires)
		console_snapshot = list("ship_contacts" = observer.ship_echo_data())
		console_snapshot_expires = world.time + OVERMAP_GUNNERY_REFRESH
	if(include_navigation)
		console_snapshot["drop_pods"] ||= drop_pod_echo_data()
		console_snapshot["emissions"] ||= observer.radar_emission_data()
	if(include_weapon_effects)
		console_snapshot["kinetic_shots"] ||= kinetic_echo_data()
		console_snapshot["impact_waves"] ||= kinetic_impact_data()
	return console_snapshot

/** Force the next console read to use the current sensor observations and effects. */
/datum/overmap/navigation/space/proc/invalidate_console_snapshot()
	console_snapshot = null
