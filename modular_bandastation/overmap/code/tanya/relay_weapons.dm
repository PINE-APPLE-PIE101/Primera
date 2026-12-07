/// A fixed 50-round supply using the unchanged .40 Sol projectile.
/obj/item/ammo_box/magazine/c40sol_rifle/tanya
	max_ammo = 50

/obj/item/ammo_box/magazine/recharge/tanya
	max_ammo = 30

/// Self-contained reload that survives swapping weapons or storing the chassis.
/datum/component/tanya_weapon_reload
	dupe_mode = COMPONENT_DUPE_UNIQUE
	var/reload_timer
	var/reload_duration = 15 SECONDS
	var/datum/weakref/droid_ref

/datum/component/tanya_weapon_reload/Initialize()
	var/obj/item/gun/ballistic/gun = parent
	if(!istype(gun))
		return COMPONENT_INCOMPATIBLE
	if(istype(gun.loc, /mob/living/basic/tanya_droid))
		droid_ref = WEAKREF(gun.loc)

/datum/component/tanya_weapon_reload/Destroy()
	if(reload_timer)
		deltimer(reload_timer)
		reload_timer = null
		update_indicator()
	droid_ref = null
	return ..()

/datum/component/tanya_weapon_reload/proc/start_reload()
	var/obj/item/gun/ballistic/gun = parent
	if(reload_timer || !gun.magazine || gun.magazine.ammo_count(FALSE) >= gun.magazine.max_ammo)
		return FALSE
	var/datum/component/automatic_fire/autofire = gun.GetComponent(/datum/component/automatic_fire)
	autofire?.stop_autofiring()
	reload_timer = addtimer(CALLBACK(src, PROC_REF(finish_reload)), reload_duration, TIMER_STOPPABLE)
	update_indicator()
	return TRUE

/datum/component/tanya_weapon_reload/proc/finish_reload()
	reload_timer = null
	var/obj/item/gun/ballistic/gun = parent
	if(gun.chambered)
		gun.clear_chambered()
	QDEL_NULL(gun.magazine)
	gun.magazine = new gun.spawn_magazine_type(gun)
	gun.bolt_locked = FALSE
	gun.chamber_round()
	gun.update_appearance()
	update_indicator()

/datum/component/tanya_weapon_reload/proc/update_indicator()
	var/mob/living/basic/tanya_droid/unit = droid_ref?.resolve()
	if(!QDELETED(unit))
		unit.update_appearance(UPDATE_OVERLAYS)

/// Open-bolt magazines keep their chambered case until it is explicitly removed.
/datum/component/tanya_weapon_reload/proc/discard_spent_casing()
	var/obj/item/gun/ballistic/gun = parent
	var/obj/item/ammo_casing/spent = gun.chambered
	if(!spent)
		return
	gun.clear_chambered()
	gun.magazine.stored_ammo -= spent
	qdel(spent)

/obj/item/gun/ballistic/automatic/carwo/auto/machinegun/top_fed/tanya
	spawn_magazine_type = /obj/item/ammo_box/magazine/c40sol_rifle/tanya
	internal_magazine = TRUE
	weapon_weight = WEAPON_LIGHT
	casing_ejector = FALSE
	pinless = TRUE

/obj/item/gun/ballistic/automatic/carwo/auto/machinegun/top_fed/tanya/Initialize(mapload)
	. = ..()
	AddComponent(/datum/component/tanya_weapon_reload)

/obj/item/gun/ballistic/automatic/carwo/auto/machinegun/top_fed/tanya/process_fire(atom/target, mob/living/user, message = TRUE, params = null, zone_override = "", bonus_spread = 0)
	var/mob/living/basic/tanya_droid/unit = user
	if(!istype(unit) || !unit.module_ready(src) || !can_shoot())
		return FALSE
	return ..()

/obj/item/gun/ballistic/automatic/carwo/auto/machinegun/top_fed/tanya/handle_chamber(empty_chamber = TRUE, from_firing = TRUE, chamber_next_round = TRUE)
	var/datum/component/tanya_weapon_reload/reload = GetComponent(/datum/component/tanya_weapon_reload)
	if(from_firing)
		reload?.discard_spent_casing()
	. = ..()
	if(from_firing && !chambered?.loaded_projectile)
		reload?.start_reload()

/obj/item/gun/ballistic/automatic/carwo/auto/machinegun/top_fed/tanya/can_shoot()
	var/datum/component/tanya_weapon_reload/reload = GetComponent(/datum/component/tanya_weapon_reload)
	return !reload?.reload_timer && ..()

/obj/item/gun/ballistic/automatic/laser/tanya
	spawn_magazine_type = /obj/item/ammo_box/magazine/recharge/tanya
	internal_magazine = TRUE
	weapon_weight = WEAPON_LIGHT
	pinless = TRUE

/obj/item/gun/ballistic/automatic/laser/tanya/Initialize(mapload)
	. = ..()
	AddComponent(/datum/component/automatic_fire, fire_delay)
	AddComponent(/datum/component/tanya_weapon_reload)

/obj/item/gun/ballistic/automatic/laser/tanya/process_fire(atom/target, mob/living/user, message = TRUE, params = null, zone_override = "", bonus_spread = 0)
	var/mob/living/basic/tanya_droid/unit = user
	if(!istype(unit) || !unit.module_ready(src) || !can_shoot())
		return FALSE
	return ..()

/obj/item/gun/ballistic/automatic/laser/tanya/handle_chamber(empty_chamber = TRUE, from_firing = TRUE, chamber_next_round = TRUE)
	var/datum/component/tanya_weapon_reload/reload = GetComponent(/datum/component/tanya_weapon_reload)
	if(from_firing)
		reload?.discard_spent_casing()
	. = ..()
	if(from_firing && !chambered?.loaded_projectile)
		reload?.start_reload()

/obj/item/gun/ballistic/automatic/laser/tanya/can_shoot()
	var/datum/component/tanya_weapon_reload/reload = GetComponent(/datum/component/tanya_weapon_reload)
	return !reload?.reload_timer && ..()

/// An inert wheel entry. Only the server's throw action creates a live grenade.
/obj/item/grenade/frag/tanya/attack_self(mob/user, modifiers)
	return TRUE

/obj/item/borg/stun/tanya

/obj/item/melee/energy/blade/hardlight/tanya

/obj/item/restraints/handcuffs/cable/zipties/tanya

/// Click interception preserves normal modifiers, pulling, and the strip-menu gesture.
/mob/living/basic/tanya_droid/ClickOn(atom/target, params)
	var/list/modifiers = params2list(params)
	if(LAZYACCESS(modifiers, SHIFT_CLICK) || LAZYACCESS(modifiers, CTRL_CLICK) || LAZYACCESS(modifiers, ALT_CLICK))
		return ..()
	if(LAZYACCESS(modifiers, RIGHT_CLICK) && selected_module)
		select_module(null)
		return
	if(istype(selected_module, /obj/item/grenade/frag/tanya))
		throw_relay_grenade(target)
		return
	if(istype(selected_module, /obj/item/restraints/handcuffs/cable/zipties/tanya))
		apply_relay_cuffs(target)
		return
	return ..()

/// Native throws resolve collisions and trajectory; cooldown starts only after admission.
/mob/living/basic/tanya_droid/proc/throw_relay_grenade(atom/target)
	var/turf/destination = get_turf(target)
	if(!module_ready(selected_module) || !COOLDOWN_FINISHED(src, grenade_cooldown) || !istype(selected_module, /obj/item/grenade/frag/tanya) \
		|| !destination || destination.z != z || get_dist(src, destination) > selected_module.throw_range || !can_see(src, destination, selected_module.throw_range))
		return FALSE
	var/obj/item/grenade/frag/grenade = new(get_turf(src))
	if(!grenade.throw_at(destination, grenade.throw_range, grenade.throw_speed, src))
		qdel(grenade)
		return FALSE
	grenade.arm_grenade(src)
	COOLDOWN_START(src, grenade_cooldown, 15 SECONDS)
	select_module(null)
	return TRUE

/// Binding is interruptible, adds no stun, and rechecks the body and pilot at completion.
/mob/living/basic/tanya_droid/proc/apply_relay_cuffs(mob/living/carbon/target)
	if(!istype(target) || cuffing || !module_ready(selected_module) || !istype(selected_module, /obj/item/restraints/handcuffs/cable/zipties/tanya) \
		|| !Adjacent(target) || !target.canBeHandcuffed() || target.handcuffed || !target.IsReachableBy(src))
		return FALSE
	cuffing = TRUE
	var/generation = control_generation
	var/obj/item/module = selected_module
	playsound(src, 'sound/items/weapons/cablecuff.ogg', 30, TRUE)
	visible_message(span_warning("[src] пытается связать [target]."))
	var/completed = do_after(src, 4 SECONDS, target)
	cuffing = FALSE
	if(!completed || QDELETED(target) || generation != control_generation || !module_ready(module) || !Adjacent(target) \
		|| !target.IsReachableBy(src) || target.handcuffed || !target.canBeHandcuffed())
		return FALSE
	target.set_handcuffed(new /obj/item/restraints/handcuffs/cable/zipties(target))
	log_combat(src, target, "handcuffed")
	return TRUE

/// No held module can leak an attack out of peaceful mode; ordinary animal help remains available.
/mob/living/basic/tanya_droid/UnarmedAttack(atom/attack_target, proximity_flag, list/modifiers)
	if(!combat_mode && isliving(attack_target))
		if(proximity_flag && !incapacitated && attack_target.IsReachableBy(src))
			visible_message(span_notice("[src] гладит [attack_target]."))
			playsound(src, 'sound/items/weapons/thudswoosh.ogg', 30, TRUE)
		return TRUE
	if(!combat_mode && !client)
		return FALSE
	return ..()

/// Cover direct AI/melee calls as well as the player's normal click chain.
/mob/living/basic/tanya_droid/early_melee_attack(atom/target, list/modifiers, ignore_cooldown = FALSE)
	if(!combat_mode || combat_mode_timer)
		return BASIC_MOB_END_ATTACK_CHAIN
	return ..()
