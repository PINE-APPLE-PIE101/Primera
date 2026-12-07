#define SISTER_PETAL_RANGE 7
#define SISTER_PETAL_RISE_TIME (0.8 SECONDS)
#define SISTER_PETAL_FLIGHT_TIME (0.4 SECONDS)
#define SISTER_PETAL_WAVE_INTERVAL (0.4 SECONDS)
#define SISTER_PETAL_DAMAGE 18
#define SISTER_PETAL_ICON 'modular_bandastation/weapon/icons/melee/sister_petals.dmi'

/datum/action/cooldown/legendary_sword/sister_petals
	name = "Серебряная метель"
	desc = "Выберите место в пределах семи клеток. Вокруг вас поднимутся клинки и рассыплются на серебряные лепестки. Через 1,2 секунды три волны пройдут по отмеченной области 3×3. Каждая наносит 18 урона всем, кроме вас. Из метели можно выйти, от неё защищают броня и укрытия. Если погасить или выпустить меч, метель прервётся."
	button_icon = 'modular_bandastation/weapon/icons/melee/sister_petals_action.dmi'
	button_icon_state = "sister_petals"
	required_bond = 100
	click_to_activate = TRUE
	cooldown_time = 75 SECONDS

/datum/action/cooldown/legendary_sword/sister_petals/Activate(atom/target)
	var/mob/living/user = owner
	if(!saber?.can_use_legendary_ability(user, required_bond) || HAS_TRAIT(user, TRAIT_PACIFISM))
		return FALSE
	var/turf/center = get_turf(target)
	if(!(isturf(target) || isturf(target?.loc)) || !isturf(user.loc) || !isopenturf(center) || center.z != user.z || get_dist(user, center) > SISTER_PETAL_RANGE || user.is_blind() || !sister_petals_clear_path(user.loc, center))
		user.balloon_alert(user, "нужна видимая клетка в пределах семи шагов!")
		return FALSE
	if(!user.apply_status_effect(/datum/status_effect/sister_petals, saber, required_bond, center))
		return FALSE
	StartCooldown()
	return TRUE

/// Rays pass over people. Transparent solid cover and directional borders still stop the blades.
/proc/sister_petals_clear_path(turf/origin, turf/destination)
	if(!isopenturf(origin) || !isopenturf(destination) || origin.z != destination.z || !is_in_sight(origin, destination))
		return FALSE
	var/turf/previous = origin
	for(var/turf/tile as anything in get_line(origin, destination) - origin)
		if(tile.is_blocked_turf(exclude_mobs = TRUE) || !tile.Adjacent(previous))
			return FALSE
		previous = tile
	return TRUE

/datum/status_effect/sister_petals
	parent_type = /datum/status_effect/legendary_sword_sequence
	id = "sister_petals"
	tick_interval = STATUS_EFFECT_NO_TICK
	var/turf/center
	var/list/markers = list()
	var/list/blades = list()
	var/waves_left = 3
	var/phase_timer

/datum/status_effect/sister_petals/on_apply(obj/item/dualsaber/legendary_saber/saber, required_bond, turf/center)
	src.center = center
	if(!..(saber, required_bond))
		return FALSE
	RegisterSignal(owner, COMSIG_MOVABLE_MOVED, PROC_REF(check_position))
	RegisterSignal(owner, SIGNAL_ADDTRAIT(TRAIT_PACIFISM), TYPE_PROC_REF(/datum/status_effect/legendary_sword_sequence, stop_sequence))

	for(var/turf/tile as anything in RANGE_TURFS(1, center))
		if(sister_petals_clear_path(owner.loc, tile) && sister_petals_clear_path(center, tile))
			markers += new /obj/effect/temp_visual/sister_petals/mark(tile)
	var/facing = get_dir(owner, center) || owner.dir
	for(var/side in list(turn(facing, 90), turn(facing, -90)))
		var/turf/flank = get_step(owner, side)
		if(!flank)
			continue
		for(var/turf/tile in list(flank, get_step(flank, facing), get_step(flank, turn(facing, 180))))
			if(sister_petals_clear_path(owner.loc, tile) && sister_petals_clear_path(tile, center))
				blades += new /obj/effect/temp_visual/sister_petals/rise(tile)
	owner.visible_message(span_warning("По обе стороны от [owner.declent_ru(GENITIVE)] поднимаются серебряные клинки!"), span_notice("Светлая Сестра отзывается звоном. Вокруг вас поднимаются клинки."))
	playsound(owner, 'modular_bandastation/weapon/sound/melee/sister_petals_rise.ogg', 45, FALSE)
	phase_timer = addtimer(CALLBACK(src, PROC_REF(release_petals)), SISTER_PETAL_RISE_TIME, TIMER_STOPPABLE)
	return TRUE

/datum/status_effect/sister_petals/on_remove()
	UnregisterSignal(owner, list(COMSIG_MOVABLE_MOVED, SIGNAL_ADDTRAIT(TRAIT_PACIFISM)))
	deltimer(phase_timer)
	QDEL_LIST(markers)
	QDEL_LIST(blades)
	center = null
	return ..()

/datum/status_effect/sister_petals/can_continue()
	return ..() && isopenturf(center) && owner.z == center.z && get_dist(owner, center) <= SISTER_PETAL_RANGE && !owner.is_blind() && sister_petals_clear_path(owner.loc, center)

/datum/status_effect/sister_petals/proc/check_position()
	SIGNAL_HANDLER
	if(!can_continue())
		qdel(src)

/// Animate the six streams from their real starting tiles to the locked target.
/datum/status_effect/sister_petals/proc/release_petals()
	phase_timer = null
	if(!can_continue())
		qdel(src)
		return
	playsound(owner, 'modular_bandastation/weapon/sound/melee/sister_petals_flight.ogg', 42, FALSE)
	for(var/obj/effect/temp_visual/sister_petals/blade as anything in blades)
		if(QDELETED(blade))
			continue
		blade.icon_state = "swarm"
		blade.transform = matrix().Turn(dir2angle(get_dir(blade, center)) - 90)
		animate(blade, pixel_x = (center.x - blade.x) * ICON_SIZE_X, pixel_y = (center.y - blade.y) * ICON_SIZE_Y, time = SISTER_PETAL_FLIGHT_TIME, easing = QUAD_EASING | EASE_IN)
	phase_timer = addtimer(CALLBACK(src, PROC_REF(strike_wave)), SISTER_PETAL_FLIGHT_TIME, TIMER_STOPPABLE)

/datum/status_effect/sister_petals/proc/strike_wave()
	phase_timer = null
	if(!can_continue())
		qdel(src)
		return
	QDEL_LIST(blades)
	playsound(center, 'modular_bandastation/weapon/sound/melee/sister_petals_wave.ogg', 40, TRUE)
	var/list/struck = list()
	for(var/obj/effect/temp_visual/sister_petals/mark/marker as anything in markers)
		var/turf/tile = get_turf(marker)
		if(!sister_petals_clear_path(owner.loc, tile) || !sister_petals_clear_path(center, tile))
			continue
		var/obj/effect/temp_visual/sister_petals/swarm/petals = new(tile)
		var/angle = tile == center ? (3 - waves_left) * 45 : dir2angle(get_dir(tile, center)) - 90
		petals.transform = matrix().Turn(angle)
		for(var/mob/living/victim in tile)
			if(victim == owner || victim.stat == DEAD || (victim in struck))
				continue
			struck += victim
			if(!victim.check_block(saber, SISTER_PETAL_DAMAGE, "рой серебряных лепестков", MELEE_ATTACK))
				var/armor = victim.run_armor_check(BODY_ZONE_CHEST, MELEE, silent = TRUE)
				if(victim.apply_damage(SISTER_PETAL_DAMAGE, BRUTE, BODY_ZONE_CHEST, armor, wound_bonus = CANT_WOUND, sharpness = SHARP_EDGED, attacking_item = saber))
					log_combat(owner, victim, "struck with Silver Blizzard using", saber)
			if(QDELETED(src))
				return
	if(--waves_left == 0)
		qdel(src)
		return
	phase_timer = addtimer(CALLBACK(src, PROC_REF(strike_wave)), SISTER_PETAL_WAVE_INTERVAL, TIMER_STOPPABLE)

/obj/effect/temp_visual/sister_petals
	name = "серебряные лепестки"
	icon = SISTER_PETAL_ICON
	icon_state = "swarm"
	randomdir = FALSE
	duration = 3 SECONDS

/obj/effect/temp_visual/sister_petals/rise
	name = "призрачный клинок"
	icon_state = "rise"

/obj/effect/temp_visual/sister_petals/mark
	name = "отблески Серебряной метели"
	icon_state = "mark"
	layer = BELOW_MOB_LAYER

/obj/effect/temp_visual/sister_petals/swarm
	duration = SISTER_PETAL_WAVE_INTERVAL

#undef SISTER_PETAL_RANGE
#undef SISTER_PETAL_RISE_TIME
#undef SISTER_PETAL_FLIGHT_TIME
#undef SISTER_PETAL_WAVE_INTERVAL
#undef SISTER_PETAL_DAMAGE
#undef SISTER_PETAL_ICON
