/mob/living/silicon/robot
	/// The manual standby control follows the currently visible chassis.
	var/datum/action/niko_standby/niko_standby_action

/mob/living/silicon/robot/proc/sync_niko_standby_action()
	if(QDELING(src) || !has_niko_chassis())
		if(niko_standby_action)
			QDEL_NULL(niko_standby_action)
		return

	if(!niko_standby_action)
		niko_standby_action = new(src)
		niko_standby_action.Grant(src)
	niko_standby_action.update_label(niko_standby_requested)

/datum/action/niko_standby
	name = "Перейти в режим ожидания"
	desc = "Опуститься на колени и погасить глаза. Чтобы снова двигаться, нажмите REST ещё раз."
	button_icon = 'icons/hud/screen_midnight.dmi'
	button_icon_state = "act_rest"
	check_flags = AB_CHECK_CONSCIOUS | AB_CHECK_INCAPACITATED
	can_be_shared = FALSE

/datum/action/niko_standby/Destroy()
	var/mob/living/silicon/robot/robot = target
	if(robot?.niko_standby_action == src)
		robot.niko_standby_action = null
	return ..()

/datum/action/niko_standby/IsAvailable(feedback = FALSE)
	if(!..())
		return FALSE
	var/mob/living/silicon/robot/robot = target
	return owner == robot && (robot.niko_standby_requested || robot.can_niko_standby())

/datum/action/niko_standby/Trigger(mob/clicker, trigger_flags)
	if(!..())
		return FALSE
	var/mob/living/silicon/robot/robot = target
	return robot.set_niko_standby(!robot.niko_standby_requested)

/datum/action/niko_standby/proc/update_label(in_standby)
	var/new_name = in_standby ? "Выйти из режима ожидания" : initial(name)
	if(name == new_name)
		return
	name = new_name
	desc = in_standby ? "Подняться и вернуться в рабочее положение." : initial(desc)
	build_all_button_icons(UPDATE_BUTTON_NAME | UPDATE_BUTTON_STATUS)
