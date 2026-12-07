/// Delta-817 bodies own their equipment for their whole lifetime, including storage.
/mob/living/basic/tanya_droid
	/// Class labels never replace the body's name in local or radio speech.
	var/class_name = "Штурмовой"
	var/network_class = "Штурмовая"
	var/network_number = 0
	var/regen_per_second = 1
	var/can_resuscitate = FALSE
	var/list/module_types = list(
		/obj/item/gun/ballistic/automatic/carwo/auto/machinegun/top_fed/tanya,
		/obj/item/grenade/frag/tanya,
		/obj/item/borg/stun/tanya,
		/obj/item/melee/energy/blade/hardlight/tanya,
		/obj/item/restraints/handcuffs/cable/zipties/tanya,
	)
	var/list/obj/item/modules = list()
	var/obj/item/selected_module
	/// Module assigned by the operator for autonomous engagements.
	var/obj/item/autonomous_weapon
	var/obj/item/radio/internal_radio
	/// Client whose mouse-up signal restores the selected module's cursor after native autofire.
	var/client/module_client
	/// Invalidates a wheel or delayed action when its pilot or mode changes.
	var/control_generation = 0
	var/cuffing = FALSE
	COOLDOWN_DECLARE(grenade_cooldown)

/mob/living/basic/tanya_droid/assault

/mob/living/basic/tanya_droid/laser
	class_name = "Лазерный"
	network_class = "Лазерная"
	module_types = list(
		/obj/item/gun/ballistic/automatic/laser/tanya,
		/obj/item/grenade/frag/tanya,
		/obj/item/borg/stun/tanya,
		/obj/item/melee/energy/blade/hardlight/tanya,
		/obj/item/restraints/handcuffs/cable/zipties/tanya,
	)

/mob/living/basic/tanya_droid/medic
	class_name = "Хиллер"
	network_class = "Хиллер"
	can_resuscitate = TRUE
	module_types = list(
		/obj/item/gun/medbeam,
		/obj/item/borg/stun/tanya,
		/obj/item/melee/energy/blade/hardlight/tanya,
		/obj/item/restraints/handcuffs/cable/zipties/tanya,
	)

/mob/living/basic/tanya_droid/commander
	class_name = "Командирский"
	network_class = "Командирская"
	combat_mode_icon = 'modular_bandastation/overmap/icons/droid_relay_commander_combat.dmi'
	combat_mode_icon_state = "817 combat beret"
	combat_mode_desc = "Берет сидит безупречно даже поверх тяжёлой боевой экипировки. По её осанке легко понять, кто здесь командует. Спорить с ней вряд ли захочется."
	health = 300
	maxHealth = 300
	regen_per_second = 2
	can_resuscitate = TRUE
	module_types = list(
		/obj/item/gun/ballistic/automatic/carwo/auto/machinegun/top_fed/tanya,
		/obj/item/gun/ballistic/automatic/laser/tanya,
		/obj/item/grenade/frag/tanya,
		/obj/item/borg/stun/tanya,
		/obj/item/melee/energy/blade/hardlight/tanya,
		/obj/item/gun/medbeam,
		/obj/item/restraints/handcuffs/cable/zipties/tanya,
	)

/datum/armor/tanya_droid
	melee = 80
	bullet = 80
	laser = 50
	energy = 60
	bomb = 100
	bio = 100
	fire = 100
	acid = 100

/// Basic mobs normally skip projectile armor. Use the same calculation as living mobs.
/mob/living/basic/tanya_droid/check_projectile_armor(def_zone, obj/projectile/impacting_projectile, is_silent)
	return run_armor_check(def_zone, impacting_projectile.armor_flag, "", "", impacting_projectile.armour_penetration, "", is_silent, impacting_projectile.weak_against_armour)

/mob/living/basic/tanya_droid/Life(seconds_per_tick = SSMOBS_DT)
	. = ..()
	if(stat != DEAD)
		restore_tanya_health(src, regen_per_second * seconds_per_tick)

/// Stable within this relay even when the body is stored, repiloted, or redeployed.
/mob/living/basic/tanya_droid/proc/network_name()
	return "[network_class] - [network_number]"

/// Create each module once; switching weapons must never refresh ammunition or timers.
/mob/living/basic/tanya_droid/proc/initialize_modules()
	ADD_TRAIT(src, TRAIT_ADVANCEDTOOLUSER, INNATE_TRAIT)
	var/has_reloadable_weapon = FALSE
	for(var/module_type in module_types)
		var/obj/item/module = new module_type(src)
		modules += module
		ADD_TRAIT(module, TRAIT_NODROP, INNATE_TRAIT)
		ADD_TRAIT(module, TRAIT_NO_STRIP, INNATE_TRAIT)
		RegisterSignal(module, COMSIG_ITEM_PRE_ATTACK, PROC_REF(validate_module_attack))
		if(isgun(module))
			RegisterSignal(module, COMSIG_GUN_TRY_FIRE, PROC_REF(validate_module_fire))
			has_reloadable_weapon ||= !!module.GetComponent(/datum/component/tanya_weapon_reload)
	GRANT_ACTION(/datum/action/innate/tanya_combat_mode)
	GRANT_ACTION(/datum/action/innate/tanya_weapon)
	if(has_reloadable_weapon)
		GRANT_ACTION(/datum/action/innate/tanya_reload)
	if(can_resuscitate)
		GRANT_ACTION(/datum/action/cooldown/tanya_heal)
	internal_radio = new /obj/item/radio/headset/headset_cent(src)

/// Every weapon entry point, including automatic fire, uses the current server state.
/mob/living/basic/tanya_droid/proc/module_ready(obj/item/module)
	return !QDELETED(module) && stat == STABLE && !incapacitated && !in_transit && !detonating && isturf(loc) \
		&& combat_mode && !combat_mode_timer && selected_module == module && (module in modules) && is_holding(module)

/mob/living/basic/tanya_droid/proc/validate_module_attack(obj/item/source)
	SIGNAL_HANDLER
	if(!module_ready(source))
		return COMPONENT_CANCEL_ATTACK_CHAIN

/// Feeding uses the item attack chain, but does not require the droid to be able to deal melee damage.
/mob/living/basic/tanya_droid/proc/validate_combat_attack(datum/source, obj/item/held, atom/target)
	SIGNAL_HANDLER
	if(combat_mode && !combat_mode_timer)
		return
	if(!combat_mode_timer && held == get_active_held_item() && isliving(target))
		var/datum/component/edible/food = held.GetComponent(/datum/component/edible)
		food?.TryToEat(target, src)
	return COMPONENT_CANCEL_ATTACK_CHAIN

/mob/living/basic/tanya_droid/proc/validate_module_fire(obj/item/source, mob/user)
	SIGNAL_HANDLER
	if(user != src || !module_ready(source))
		return COMPONENT_CANCEL_GUN_FIRE

/// Check the chassis state both when requesting the change and when committing it.
/mob/living/basic/tanya_droid/proc/can_switch_combat_mode()
	return stat == STABLE && !incapacitated && !in_transit && !detonating && isturf(loc) && !HAS_TRAIT(src, TRAIT_COMBAT_MODE_LOCK)

/mob/living/basic/tanya_droid/proc/request_combat_mode(new_mode)
	if(combat_mode_timer || combat_mode == new_mode || !can_switch_combat_mode())
		return FALSE
	combat_mode_timer = addtimer(CALLBACK(src, PROC_REF(finish_combat_mode), new_mode), 5 SECONDS, TIMER_STOPPABLE)
	holster_module()
	var/mode_sound = new_mode ? 'sound/machines/synth/synth_yes.ogg' : 'sound/machines/synth/synth_no.ogg'
	playsound(src, mode_sound, 50, TRUE, SHORT_RANGE_SOUND_EXTRARANGE, frequency = 6000)
	update_mob_action_buttons(UPDATE_BUTTON_STATUS)
	return TRUE

/mob/living/basic/tanya_droid/proc/cancel_combat_mode_transition()
	if(combat_mode_timer)
		deltimer(combat_mode_timer)
		combat_mode_timer = null

/mob/living/basic/tanya_droid/proc/finish_combat_mode(new_mode)
	combat_mode_timer = null
	if(can_switch_combat_mode())
		set_combat_mode(new_mode)
	update_appearance(UPDATE_OVERLAYS)
	update_mob_action_buttons(UPDATE_BUTTON_STATUS)

/// The standard combat hotkeys and HUD intent use the non-silent setter.
/mob/living/basic/tanya_droid/set_combat_mode(new_mode, silent = TRUE, force = FALSE)
	if(!silent && !force)
		return request_combat_mode(new_mode)
	var/old_mode = combat_mode
	. = ..()
	if(old_mode == combat_mode)
		return
	desc = combat_mode ? combat_mode_desc : initial(desc)
	if(!combat_mode)
		clear_order()
	clear_module_actions()
	update_appearance()
	var/datum/action/innate/tanya_combat_mode/action = locate() in actions
	action?.refresh_mode(combat_mode)
	update_mob_action_buttons(UPDATE_BUTTON_STATUS)

/mob/living/basic/tanya_droid/proc/is_autonomous_weapon(obj/item/module)
	return !QDELETED(module) && (module in modules) && (istype(module, /obj/item/gun/ballistic) || istype(module, /obj/item/melee/energy/blade) || istype(module, /obj/item/borg/stun))

/mob/living/basic/tanya_droid/proc/set_autonomous_weapon(obj/item/module)
	if(!can_receive_relay_order() || (module && !is_autonomous_weapon(module)))
		return FALSE
	if(module == autonomous_weapon)
		return TRUE
	autonomous_weapon = module
	if(combat_priority)
		var/atom/target = combat_target_ref?.resolve()
		if(can_strike_relay_target(target))
			start_engagement(target, combat_priority)
	return TRUE

/// Leave persistent limits intact while ending every action belonging to the old pilot.
/mob/living/basic/tanya_droid/proc/clear_module_actions()
	control_generation++
	if(istype(click_intercept, /datum/action/cooldown/tanya_grasp))
		var/datum/action/cooldown/tanya_grasp/grasp = click_intercept
		grasp.unset_click_ability(src)
	if(istype(click_intercept, /datum/action/cooldown/tanya_heal))
		var/datum/action/cooldown/tanya_heal/heal = click_intercept
		heal.unset_click_ability(src)
	holster_module()

/// Holster first to stop autofire and beams, then validate the selected module again.
/mob/living/basic/tanya_droid/proc/select_module(obj/item/module)
	if(module && (!(module in modules) || !combat_mode || combat_mode_timer || stat != STABLE || in_transit || detonating))
		return FALSE
	if(istype(module, /obj/item/grenade) && !COOLDOWN_FINISHED(src, grenade_cooldown))
		return FALSE
	holster_module()
	if(module)
		if(!put_in_hand(module, active_hand_index))
			return FALSE
		selected_module = module
	update_module_cursor()
	update_appearance()
	return TRUE

/// A separate non-sleeping cleanup path is safe from deletion and loss-of-control signals.
/mob/living/basic/tanya_droid/proc/holster_module()
	var/obj/item/previous = selected_module
	control_generation++
	selected_module = null
	if(previous)
		if(isgun(previous))
			var/obj/item/gun/gun = previous
			gun.firing_burst = FALSE
			var/datum/component/automatic_fire/autofire = gun.GetComponent(/datum/component/automatic_fire)
			autofire?.autofire_off()
		if(istype(previous, /obj/item/gun/medbeam))
			var/obj/item/gun/medbeam/beam = previous
			beam.LoseTarget()
		transferItemToLoc(previous, src, force = TRUE)
	update_module_cursor()
	update_appearance()

/// Aim uses a module cursor only while that module is selected.
/mob/living/basic/tanya_droid/proc/update_module_cursor()
	if(!client)
		return
	client.mouse_override_icon = null
	if(isgun(selected_module))
		client.mouse_override_icon = 'icons/effects/mouse_pointers/weapon_pointer.dmi'
	else if(istype(selected_module, /obj/item/grenade))
		client.mouse_override_icon = 'icons/effects/mouse_pointers/throw_target.dmi'
	update_mouse_pointer()

/mob/living/basic/tanya_droid/update_icon_state()
	var/show_normal_sprite = stat != DEAD && !combat_mode
	var/show_combat_sprite = stat != DEAD && combat_mode && combat_mode_icon
	if(show_normal_sprite)
		icon = normal_mode_icon
	else if(show_combat_sprite)
		icon = combat_mode_icon
	else if(icon == normal_mode_icon || icon == combat_mode_icon)
		icon = initial(icon)
	. = ..()
	if(stat == DEAD)
		return
	if(show_normal_sprite)
		icon_state = normal_mode_icon_state
		return
	if(show_combat_sprite)
		icon_state = combat_mode_icon_state
		return
	var/state = "droid_combat"
	if(selected_module)
		if(istype(selected_module, /obj/item/gun/medbeam))
			state = "droid_medbeam"
		else if(istype(selected_module, /obj/item/gun/ballistic/automatic/laser))
			state = "droid_laser"
		else if(isgun(selected_module))
			state = "droid_machinegun"
		else if(istype(selected_module, /obj/item/borg/stun))
			state = "droid_stun"
		else if(istype(selected_module, /obj/item/melee/energy/blade))
			state = "droid_blade"
	icon_state = (state in icon_states(icon)) ? state : icon_living

/mob/living/basic/tanya_droid/update_overlays()
	. = ..()
	if(stat == DEAD)
		return
	var/show_cog = !!combat_mode_timer
	if(!show_cog)
		for(var/obj/item/module as anything in modules)
			if(QDELETED(module))
				continue
			var/datum/component/tanya_weapon_reload/reload = module.GetComponent(/datum/component/tanya_weapon_reload)
			if(reload?.reload_timer)
				show_cog = TRUE
				break
	if(show_cog)
		var/mutable_appearance/cog = mutable_appearance('icons/effects/progressbar.dmi', "cog", offset_spokesman = src, plane = HIGH_GAME_PLANE)
		cog.pixel_y = ICON_SIZE_Y
		. += cog

/mob/living/basic/tanya_droid/Login()
	. = ..()
	if(client && module_client != client)
		clear_order()
		update_move_intent_slowdown()
		update_movespeed()
		if(module_client)
			UnregisterSignal(module_client, COMSIG_CLIENT_MOUSEUP)
		module_client = client
		RegisterSignal(module_client, COMSIG_CLIENT_MOUSEUP, PROC_REF(on_module_mouseup))
		update_module_cursor()

/mob/living/basic/tanya_droid/Logout()
	if(module_client)
		UnregisterSignal(module_client, COMSIG_CLIENT_MOUSEUP)
		module_client = null
	clear_module_actions()
	dropItemToGround(get_active_held_item(), force = TRUE)
	return ..()

/mob/living/basic/tanya_droid/proc/on_module_mouseup()
	SIGNAL_HANDLER
	// Automatic_fire restores the default cursor later in the same mouse-up signal dispatch.
	if(isgun(selected_module))
		addtimer(CALLBACK(src, PROC_REF(update_module_cursor)), 0)

/// Guests return to observing; only the relay owner's mind returns to the relay.
/mob/living/basic/tanya_droid/proc/leave_body()
	cancel_combat_mode_transition()
	clear_module_actions()
	clear_order()
	dropItemToGround(get_active_held_item(), force = TRUE)
	stop_pulling()
	var/obj/machinery/tanya_relay/relay = tanya_ref?.resolve()
	if(relay?.controlled == src)
		relay.release_control(src, keep_camera = TRUE)
	else if(key || mind)
		ghostize(can_reenter_corpse = FALSE)
		if(mind)
			mind.current = null
			mind = null
		key = null
	if(!player_logged)
		var/datum/element/ssd/ssd = SSdcs.GetElement(list(/datum/element/ssd), init_element = FALSE)
		ssd?.handle_detach(src)
	ai_controller?.reset_ai_status()

/datum/action/innate/tanya_combat_mode
	name = "Обычный режим"
	desc = "Переключить мирный и боевой режим корпуса."
	button_icon = 'icons/obj/service/hydroponics/harvest.dmi'
	button_icon_state = "lily"

/datum/action/innate/tanya_combat_mode/proc/refresh_mode(combat_mode)
	name = combat_mode ? "Боевой режим" : "Обычный режим"
	button_icon = combat_mode ? 'icons/obj/weapons/transforming_energy.dmi' : 'icons/obj/service/hydroponics/harvest.dmi'
	button_icon_state = combat_mode ? "e_sword_on_purple" : "lily"
	build_all_button_icons(force = TRUE)

/datum/action/innate/tanya_combat_mode/Activate()
	var/mob/living/basic/tanya_droid/unit = owner
	unit.request_combat_mode(!unit.combat_mode)

/datum/action/innate/tanya_combat_mode/IsAvailable(feedback = FALSE)
	var/mob/living/basic/tanya_droid/unit = owner
	return unit && !unit.combat_mode_timer && unit.can_switch_combat_mode() && ..()

/datum/action/innate/tanya_weapon
	name = "Выбор вооружения"
	desc = "Выбрать встроенное вооружение или сложить его повторным выбором."
	button_icon = 'icons/obj/weapons/transforming_energy.dmi'
	button_icon_state = "lightblade"

/datum/action/innate/tanya_weapon/IsAvailable(feedback = FALSE)
	var/mob/living/basic/tanya_droid/unit = owner
	return unit?.combat_mode && !unit.combat_mode_timer && !unit.in_transit && !unit.detonating && ..()

/datum/action/innate/tanya_weapon/Activate()
	var/mob/living/basic/tanya_droid/unit = owner
	if(istype(unit.click_intercept, /datum/action/cooldown/tanya_heal))
		var/datum/action/cooldown/tanya_heal/heal = unit.click_intercept
		heal.unset_click_ability(unit)
	var/generation = unit.control_generation
	var/list/choices = list()
	for(var/obj/item/module as anything in unit.modules)
		if(istype(module, /obj/item/grenade) && !COOLDOWN_FINISHED(unit, grenade_cooldown))
			continue
		choices[module] = image(module.icon, icon_state = module.icon_state)
	var/obj/item/choice = show_radial_menu(unit, unit, choices)
	if(QDELETED(unit) || owner != unit || usr != unit || !IsAvailable() || generation != unit.control_generation || !(choice in unit.modules))
		return
	unit.select_module(choice == unit.selected_module ? null : choice)

/datum/action/innate/tanya_reload
	name = "Перезарядить"
	desc = "Перезарядить пулемёт или лазер за 15 секунд."
	button_icon = 'modular_bandastation/overmap/icons/relay_reload.dmi'
	button_icon_state = "reload"

/datum/action/innate/tanya_reload/IsAvailable(feedback = FALSE)
	var/mob/living/basic/tanya_droid/unit = owner
	return unit?.combat_mode && !unit.combat_mode_timer && !unit.in_transit && !unit.detonating && ..()

/datum/action/innate/tanya_reload/Activate()
	var/mob/living/basic/tanya_droid/unit = owner
	if(!IsAvailable() || unit.stat != STABLE || unit.incapacitated)
		return
	var/datum/component/tanya_weapon_reload/reload = unit.selected_module?.GetComponent(/datum/component/tanya_weapon_reload)
	if(reload)
		reload.start_reload()
		return
	for(var/obj/item/module as anything in unit.modules)
		reload = module.GetComponent(/datum/component/tanya_weapon_reload)
		if(reload?.start_reload())
			return

/datum/action/cooldown/tanya_grasp
	name = "Манипулятор"
	desc = "Захватывает предмет рядом с дроном. Чтобы использовать предмет, нажмите на цель. Повторное нажатие на кнопку манипулятора кладёт предмет на пол."
	button_icon = 'modular_bandastation/overmap/icons/tanya_grasp.dmi'
	button_icon_state = "grasp"
	check_flags = AB_CHECK_CONSCIOUS | AB_CHECK_INCAPACITATED
	click_to_activate = TRUE

/datum/action/cooldown/tanya_grasp/IsAvailable(feedback = FALSE)
	var/mob/living/basic/tanya_droid/unit = owner
	return istype(unit) && !unit.in_transit && !unit.detonating && ..()

/datum/action/cooldown/tanya_grasp/set_click_ability(mob/on_who)
	var/mob/living/basic/tanya_droid/unit = owner
	var/obj/item/held = unit.get_active_held_item()
	if(held && !(held in unit.modules))
		unit.dropItemToGround(held)
		return
	return ..()

/datum/action/cooldown/tanya_grasp/InterceptClickOn(mob/living/clicker, params, atom/target)
	var/list/modifiers = params2list(params)
	if(LAZYACCESS(modifiers, SHIFT_CLICK) || LAZYACCESS(modifiers, CTRL_CLICK) || LAZYACCESS(modifiers, ALT_CLICK))
		return FALSE
	if(LAZYACCESS(modifiers, RIGHT_CLICK))
		unset_click_ability(clicker)
		return TRUE
	return ..()

/datum/action/cooldown/tanya_grasp/Activate(atom/target)
	var/mob/living/basic/tanya_droid/unit = owner
	if(!IsAvailable() || !isitem(target) || !isturf(unit.loc) || !isturf(target.loc) || !unit.Adjacent(target) || !target.IsReachableBy(unit))
		return FALSE
	var/obj/item/item = target
	var/obj/item/held = unit.get_active_held_item()
	if(item.anchored || HAS_TRAIT(item, TRAIT_NODROP) || !(item.interaction_flags_item & INTERACT_ITEM_ATTACK_HAND_PICKUP) || (held && held != unit.selected_module))
		return FALSE
	unit.holster_module()
	unit.pickup_target = item
	item.attempt_pickup(unit, TRUE)
	unit.pickup_target = null
	return unit.is_holding(item)

/// Keep the native walk/run control in the lower right; mode is the HUD action above.
/datum/hud/dextrous/tanya
	give_generic_combat = FALSE

/datum/hud/dextrous/tanya/initialize_screen_objects()
	. = ..()
	remove_screen_object(screen_objects[HUD_MOB_SWAPHAND_2], FALSE)
	remove_screen_object(screen_objects[HUD_MOB_DROP], FALSE)
	add_screen_object(/atom/movable/screen/mov_intent, HUD_MOB_MOVE_INTENT, HUD_GROUP_STATIC, ui_style)

/datum/hud/dextrous/tanya/held_item_slot_type()
	return /atom/movable/screen/inventory/hand/tanya

/datum/hud/dextrous/tanya/build_hand_slots(update_hud = FALSE)
	. = ..()
	var/atom/movable/screen/hand = screen_objects[HUD_KEY_HAND_SLOT(1)]
	if(hand)
		hand.name = ""

/atom/movable/screen/inventory/hand/tanya/update_icon_state()
	. = ..()
	var/static/icon/single_hand
	if(!single_hand)
		// Copy the plain slot background over the side marker, leaving the hand itself intact.
		single_hand = icon('icons/hud/screen_midnight.dmi', "hand_l")
		var/icon/corner = icon('icons/hud/screen_midnight.dmi', "storage_cell")
		corner.Crop(23, 22, 30, 29)
		single_hand.DrawBox(null, 23, 22, 30, 29)
		single_hand.Blend(corner, ICON_OVERLAY, 23, 22)
	icon = single_hand
	icon_state = ""

/atom/movable/screen/inventory/hand/tanya/update_overlays()
	. = ..()
	. -= list("lhandactive", "rhandactive")
