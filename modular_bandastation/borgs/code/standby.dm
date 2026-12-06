#define NIKO_KNEEL_STEPS 10

/mob/living/silicon/robot
	/// The pilot can reverse the transition before reaching either endpoint.
	var/niko_standby_requested = FALSE
	/// Also the vertical displacement of equipment from its standing position, in pixels.
	var/niko_standby_step = 0
	var/niko_standby_timer

/mob/living/silicon/robot/proc/has_niko_chassis()
	return icon == 'modular_bandastation/borgs/icons/humanoid_borgs.dmi' && model?.cyborg_icon == icon

/mob/living/silicon/robot/proc/can_niko_standby()
	return has_niko_chassis() && stat == STABLE && !incapacitated && !is_empty_shell() && !HAS_TRAIT(src, TRAIT_NO_TRANSFORM) && !low_power_mode && cell?.charge > 0

/mob/living/silicon/robot/toggle_resting()
	if(niko_standby_action)
		return niko_standby_action.Trigger(src)
	return ..()

/mob/living/silicon/robot/proc/set_niko_standby(enabled)
	if(niko_standby_requested == enabled || (enabled && !can_niko_standby()))
		return FALSE
	if(enabled && !niko_standby_step)
		ADD_TRAIT(src, TRAIT_IMMOBILIZED, RESTING_TRAIT)
		RegisterSignal(src, COMSIG_MOB_CLIENT_PRE_LIVING_MOVE, PROC_REF(block_niko_step))
		RegisterSignals(src, list(COMSIG_KB_MOVEMENT_ZLEVEL_MOVEUP_DOWN, COMSIG_KB_MOVEMENT_ZLEVEL_MOVEDOWN_DOWN), PROC_REF(block_niko_vertical_key))
		RegisterSignal(src, COMSIG_LADDER_TRAVEL, PROC_REF(block_niko_climb))
	niko_standby_requested = enabled
	if(!enabled && !niko_standby_step)
		reset_niko_standby()
	else if(!niko_standby_timer)
		schedule_niko_standby_step()
	update_icons()
	return TRUE

/mob/living/silicon/robot/proc/schedule_niko_standby_step()
	niko_standby_timer = addtimer(CALLBACK(src, PROC_REF(advance_niko_standby)), 0.1 SECONDS, TIMER_STOPPABLE | TIMER_DELETE_ME)

/mob/living/silicon/robot/proc/advance_niko_standby()
	niko_standby_timer = null
	if(niko_standby_requested && niko_standby_step < NIKO_KNEEL_STEPS)
		niko_standby_step++
		// Hold the last lit pose for one interval before switching off the visor.
		schedule_niko_standby_step()
	else if(!niko_standby_requested && niko_standby_step)
		niko_standby_step--
		if(niko_standby_step)
			schedule_niko_standby_step()
		else
			reset_niko_standby()
	update_icons()

/mob/living/silicon/robot/proc/reset_niko_standby()
	deltimer(niko_standby_timer)
	niko_standby_timer = null
	niko_standby_step = 0
	niko_standby_requested = FALSE
	REMOVE_TRAIT(src, TRAIT_IMMOBILIZED, RESTING_TRAIT)
	UnregisterSignal(src, list(COMSIG_MOB_CLIENT_PRE_LIVING_MOVE, COMSIG_KB_MOVEMENT_ZLEVEL_MOVEUP_DOWN, COMSIG_KB_MOVEMENT_ZLEVEL_MOVEDOWN_DOWN, COMSIG_LADDER_TRAVEL))

/mob/living/silicon/robot/proc/block_niko_step(datum/source)
	SIGNAL_HANDLER
	return COMSIG_MOB_CLIENT_BLOCK_PRE_LIVING_MOVE

/mob/living/silicon/robot/proc/block_niko_vertical_key(datum/source)
	SIGNAL_HANDLER
	return COMSIG_KB_ACTIVATED

/mob/living/silicon/robot/proc/block_niko_climb(datum/source)
	SIGNAL_HANDLER
	return LADDER_TRAVEL_BLOCK

/mob/living/silicon/robot/can_z_move(direction, turf/start, turf/destination, z_move_flags = ZMOVE_FLIGHT_FLAGS, mob/living/rider)
	// Flight can finish after the pilot has already pressed REST.
	if((z_move_flags & ZMOVE_CAN_FLY_CHECKS) && (niko_standby_requested || niko_standby_step))
		return FALSE
	return ..()

#undef NIKO_KNEEL_STEPS
