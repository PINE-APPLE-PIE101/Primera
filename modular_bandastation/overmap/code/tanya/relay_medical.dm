/// Heal a single, total budget through the mob's damage system, never its health variable.
/proc/restore_tanya_health(mob/living/target, amount)
	if(QDELETED(target) || amount <= 0)
		return 0
	// Toxin-loving physiology reverses ordinary toxin healing; the medical module repairs actual loss.
	var/healed = target.heal_ordered_damage(amount, list(BRUTE, BURN, OXY), update_health = FALSE)
	if(healed < amount && target.get_tox_loss() > 0)
		healed += target.adjust_tox_loss(-min(amount - healed, target.get_tox_loss()), updating_health = FALSE, forced = TRUE)
	if(healed)
		target.updatehealth()
	return healed

/datum/action/cooldown/tanya_heal
	name = "Лечение / реанимация"
	desc = "Восстановить до 50 HP себе или соседней цели либо выполнить дефибрилляцию."
	button_icon = 'modular_bandastation/overmap/icons/relay_hud.dmi'
	button_icon_state = "heal"
	cooldown_time = 20 SECONDS
	click_to_activate = TRUE
	ranged_mousepointer = 'modular_bandastation/overmap/icons/relay_heal_cursor.png'
	check_flags = AB_CHECK_CONSCIOUS | AB_CHECK_INCAPACITATED

/datum/action/cooldown/tanya_heal/IsAvailable(feedback = FALSE)
	var/mob/living/basic/tanya_droid/unit = owner
	return istype(unit) && unit.can_resuscitate && !unit.in_transit && !unit.detonating && ..()

/datum/action/cooldown/tanya_heal/set_click_ability(mob/on_who)
	var/mob/living/basic/tanya_droid/unit = owner
	unit.select_module(null)
	return ..()

/// A failed medical click must never fall through into a melee attack.
/datum/action/cooldown/tanya_heal/InterceptClickOn(mob/living/clicker, params, atom/target)
	var/list/modifiers = params2list(params)
	if(LAZYACCESS(modifiers, SHIFT_CLICK) || LAZYACCESS(modifiers, CTRL_CLICK) || LAZYACCESS(modifiers, ALT_CLICK))
		return FALSE
	if(LAZYACCESS(modifiers, RIGHT_CLICK))
		unset_click_ability(clicker)
		return TRUE
	if(IsAvailable() && Activate(target))
		unset_click_ability(clicker, refund_cooldown = FALSE)
	return TRUE

/datum/action/cooldown/tanya_heal/Activate(atom/target)
	var/mob/living/basic/tanya_droid/unit = owner
	if(!IsAvailable() || !isliving(target) || !isturf(unit.loc) || !unit.Adjacent(target) || !target.IsReachableBy(unit))
		return FALSE
	var/mob/living/patient = target
	var/effect = FALSE
	if(patient.stat == DEAD && iscarbon(patient))
		var/mob/living/carbon/body = patient
		var/defib_result = body.can_defib()
		if((defib_result == DEFIB_POSSIBLE || defib_result == DEFIB_NOGRAB_AGHOST) && !(SEND_SIGNAL(body, COMSIG_DEFIBRILLATOR_PRE_HELP_ZAP, unit, null) & COMPONENT_DEFIB_STOP))
			// The signal may move/delete either participant; adjacency is checked at the effect.
			if(QDELETED(body) || QDELETED(unit) || !IsAvailable() || !unit.Adjacent(body) || !body.IsReachableBy(unit))
				return FALSE
			defib_result = body.can_defib()
			if(defib_result == DEFIB_POSSIBLE || defib_result == DEFIB_NOGRAB_AGHOST)
				body.apply_defibrillation(defib_result)
				effect = body.stat != DEAD
				if(effect)
					playsound(unit, 'sound/machines/defib/defib_success.ogg', 50, FALSE)
					log_combat(unit, body, "revived")
	if(!effect)
		if(QDELETED(patient) || QDELETED(unit) || !IsAvailable() || !unit.Adjacent(patient) || !patient.IsReachableBy(unit))
			return FALSE
		effect = restore_tanya_health(patient, 50) > 0
	if(!effect)
		return FALSE
	StartCooldown()
	return TRUE
