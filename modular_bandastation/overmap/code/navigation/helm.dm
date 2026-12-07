/// Invalidate both the retained course and any search that yielded to another helm order.
/datum/overmap/navigation/proc/cancel_autopilot()
	control_revision++
	autopilot.cancel()

/datum/overmap/navigation/proc/engage_autopilot()
	return autopilot.engage(src)

/// Rechecked after route planning yields to a new helm or engineering order.
/datum/overmap/navigation/proc/can_follow_route()
	return propulsion_available()

/** Pilot throttle changes a command, never the existing velocity. */
/datum/overmap/navigation/proc/command_throttle(value)
	if(!IS_FINITE(value) || value < 0 || value > 100)
		return FALSE
	advance()
	cancel_autopilot()
	braking = FALSE
	throttle = value
	return TRUE

/** Cancel automation and request braking from the available drive. */
/datum/overmap/navigation/proc/request_brake(emergency = FALSE)
	if(emergency)
		return FALSE
	advance()
	cancel_autopilot()
	throttle = 0
	if(!motion.speed || !get_braking_acceleration())
		braking = FALSE
		helm_engaged = FALSE
		status = motion.speed ? "Дрейф: нет тяги для торможения" : "Движение остановлено"
		return FALSE
	braking = TRUE
	helm_engaged = TRUE
	status = "Торможение"
	return TRUE

/// Update the braking order after the sector publishes the new velocity.
/datum/overmap/navigation/proc/finish_braking()
	if(motion.speed && get_braking_acceleration())
		status = "Торможение"
		return
	braking = FALSE
	helm_engaged = FALSE
	status = motion.speed ? "Дрейф: нет тяги для торможения" : "Движение остановлено"

/** Available braking acceleration per second; propulsion adapters supply actual engine capability. */
/datum/overmap/navigation/proc/get_braking_acceleration()
	return 0

/// Counterthrust available when flying a leg nose first.
/datum/overmap/navigation/proc/get_route_braking_acceleration()
	return get_braking_acceleration()

/** Stopping distance at the current speed, or null without braking capability. */
/datum/overmap/navigation/proc/get_braking_distance()
	return null
