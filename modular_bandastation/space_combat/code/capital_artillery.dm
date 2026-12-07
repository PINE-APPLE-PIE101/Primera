/// Mapper layout, all facing outward: tray, loader, hull wall, receiver, three barrel sections, muzzle.
#define CAPITAL_ARTILLERY_ICON 'modular_bandastation/space_combat/icons/capital_artillery.dmi'

/obj/machinery/overmap_autocannon/heavy/capital
	name = "корабельное орудие главного калибра"
	desc = "Пятисекционное орудие на креплении к обшивке. Стреляет одиночными снарядами, которые заряжают с внутренней стороны стены."
	icon = CAPITAL_ARTILLERY_ICON
	dir = NORTH
	density = TRUE
	ammo_type = /obj/structure/overmap_artillery_shell
	projectile_type = /obj/projectile/bullet/overmap_kinetic/heavy/capital
	barrel_sections = list(
		/obj/structure/overmap_autocannon_barrel/capital,
		/obj/structure/overmap_autocannon_barrel/capital/jacket,
		/obj/structure/overmap_autocannon_barrel/capital/chase,
		/obj/structure/overmap_autocannon_barrel/capital/muzzle,
	)
	sector_range = 2 * OVERMAP_AUTOCANNON_RANGE
	half_arc = 15
	burst_size = 1
	feed_capacity = 1
	shells = 0
	muzzle_flash_type = /obj/effect/projectile/muzzle/capital
	muzzle_flash_duration = 0.7 SECONDS
	firing_sound = 'modular_bandastation/space_combat/sound/capital_autocannon.ogg'

/obj/machinery/overmap_autocannon/heavy/capital/is_mounted(obj/docking_port/mobile/overmap_ship/vessel)
	if(!..())
		return FALSE
	var/turf/support = get_step(src, REVERSE_DIR(dir))
	if(!iswallturf(support) && !istype(support, /turf/closed/indestructible/riveted))
		return FALSE
	return vessel.shuttle_areas[get_area(support)] && vessel.is_in_shuttle_bounds(support)

/// The four synchronized tiles show one recoiling barrel behind the fixed cradle.
/obj/machinery/overmap_autocannon/heavy/capital/show_muzzle_flash(turf/muzzle, local_angle)
	var/obj/effect/projectile/muzzle/capital/flash = ..()
	// Pivot on the lip of the last barrel tile, even when aiming off-axis.
	var/turf/tip = get_step(muzzle, REVERSE_DIR(dir))
	flash.pixel_x += (tip.x - muzzle.x) * world.icon_size / 2
	flash.pixel_y += (tip.y - muzzle.y) * world.icon_size / 2
	flick(flash.icon_state, flash)
	addtimer(CALLBACK(flash, TYPE_PROC_REF(/atom, set_light), 0), 0.25 SECONDS)
	var/turf/section_tile = get_turf(src)
	for(var/section_type in barrel_sections)
		section_tile = get_step(section_tile, dir)
		var/obj/structure/overmap_autocannon_barrel/capital/section = locate(section_type) in section_tile
		if(!QDELETED(section))
			flick("[section.icon_state]_recoil", section)
	return flash

/obj/effect/projectile/muzzle/capital
	icon = 'modular_bandastation/space_combat/icons/capital_muzzle.dmi'
	icon_state = "capital_flash"
	pixel_x = -64
	pixel_y = -64

/obj/machinery/overmap_autocannon/heavy/capital/play_firing_sound(obj/machinery/computer/overmap_weapon_console/console, mob/user, obj/docking_port/mobile/overmap_ship/ship)
	var/sound/hull_report = sound(firing_sound)
	hull_report.echo = new /list(18)
	// BYOND's DirectHF setting attenuates the high end of the report carried through the hull.
	hull_report.echo[2] = -1200
	var/list/decks = length(ship.owned_z_levels) > 1 ? ship.owned_z_levels : list(ship.z)
	for(var/deck in decks)
		for(var/mob/living/crew in SSmobs.clients_by_zlevel[deck])
			if(ship.shuttle_areas[get_area(crew)] && ship.is_in_shuttle_bounds(crew))
				crew.playsound_local(get_turf(crew), null, 45, pressure_affected = FALSE, sound_to_use = hull_report, use_reverb = FALSE)

/obj/structure/overmap_autocannon_barrel/capital
	name = "люлька главного калибра"
	desc = "Наружная опора с направляющими отката. Ставится сразу перед казёнником."
	icon = CAPITAL_ARTILLERY_ICON
	dir = NORTH

/obj/structure/overmap_autocannon_barrel/capital/jacket
	name = "кожух ствола главного калибра"
	desc = "Средняя бронированная секция между люлькой и передней частью ствола."
	icon_state = "jacket"

/obj/structure/overmap_autocannon_barrel/capital/chase
	name = "ствол орудия главного калибра"
	desc = "Передняя часть ствола, соединяющая кожух с дульной секцией."
	icon_state = "chase"

/obj/structure/overmap_autocannon_barrel/capital/muzzle
	name = "дульная секция главного калибра"
	desc = "Концевая секция корабельного орудия. За дульным срезом должен быть открытый космос."
	icon_state = "muzzle"

/obj/projectile/bullet/overmap_kinetic/heavy/capital
	name = "артиллерийский снаряд главного калибра"
	damage = 660
	shield_impact = 960 KILO JOULES
	impact_strength = 6
	sector_speed = 60
	speed = OVERMAP_AUTOCANNON_LOCAL_SPEED * (60 / OVERMAP_AUTOCANNON_SPEED)

	/// A forced piercing hit must not detonate the same shell twice.
	var/detonated = FALSE

/obj/projectile/bullet/overmap_kinetic/heavy/capital/on_hit(atom/target, blocked = 0, pierce_hit)
	var/turf/center = get_turf(target)
	. = ..()
	if(. != BULLET_ACT_HIT || blocked >= 100 || detonated || !center || impact_strength < 3)
		return
	detonated = TRUE
	// Apply the native explosion response to walls, floors and their contents on this target.
	var/obj/docking_port/mobile/overmap_ship/hull = target_hull_ref?.resolve()
	var/datum/overmap/site/space/docking_target/site = target_site_ref?.resolve()
	var/core_squared = (impact_strength / 3) ** 2
	var/heavy_squared = (impact_strength * 2 / 3) ** 2
	var/outer_squared = impact_strength ** 2
	for(var/turf/tile as anything in RANGE_TURFS(FLOOR(impact_strength, 1), center))
		if(target_hull_ref && (!hull || !hull.shuttle_areas[get_area(tile)] || !hull.is_in_shuttle_bounds(tile)))
			continue
		if(target_site_ref && !site?.contains_combat_turf(tile))
			continue
		var/distance_squared = (tile.x - center.x) ** 2 + (tile.y - center.y) ** 2
		if(distance_squared <= core_squared)
			SSexplosions.highturf += tile
		else if(distance_squared <= heavy_squared)
			SSexplosions.medturf += tile
		else if(distance_squared <= outer_squared)
			SSexplosions.lowturf += tile
	new /obj/effect/temp_visual/explosion(center)
	SSexplosions.shake_the_room(center, impact_strength, impact_strength * 4, impact_strength / 3, impact_strength * 2 / 3)

/obj/structure/overmap_artillery_shell
	name = "снаряд главного калибра"
	desc = "Снаряд главного калибра пробивает обшивку и разносит оборудование в отсеке за ней. Подтащите его на приёмную площадку загрузчика."
	icon = CAPITAL_ARTILLERY_ICON
	icon_state = "shell"
	density = TRUE
	anchored = FALSE
	layer = ABOVE_OBJ_LAYER

/obj/machinery/overmap_artillery_tray
	name = "приёмная площадка главного калибра"
	desc = "Закатите снаряд на направляющие. Когда казённик освободится, ролики подадут снаряд на соседний лифт."
	icon = CAPITAL_ARTILLERY_ICON
	icon_state = "tray"
	dir = NORTH
	anchored = TRUE
	density = FALSE
	layer = BELOW_OBJ_LAYER
	use_power = NO_POWER_USE
	interaction_flags_machine = NONE

/obj/machinery/overmap_artillery_tray/Initialize(mapload)
	. = ..()
	var/static/list/connections = list(
		COMSIG_ATOM_ENTERED = PROC_REF(shell_arrived),
		COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON = PROC_REF(shell_arrived),
	)
	AddElement(/datum/element/connect_loc, connections)
	AddElement(/datum/element/force_move_pulled)

/obj/machinery/overmap_artillery_tray/proc/shell_arrived(turf/source, atom/movable/arrived)
	SIGNAL_HANDLER
	if(istype(arrived, /obj/structure/overmap_artillery_shell))
		begin_processing()

/obj/machinery/overmap_artillery_tray/process(seconds_per_tick)
	if(!(locate(/obj/structure/overmap_artillery_shell) in loc))
		return PROCESS_KILL
	var/obj/machinery/overmap_autocannon_loader/capital/loader = locate() in get_step(src, dir)
	if(loader?.dir == dir)
		loader.feed_gun()

/obj/machinery/overmap_autocannon_loader/capital
	name = "боеприпасный лифт главного калибра"
	desc = "Створки в палубе открываются для одного снаряда. Лифт опускает его к подпалубной подаче орудия."
	icon = CAPITAL_ARTILLERY_ICON
	dir = NORTH
	ammo_type = /obj/structure/overmap_artillery_shell
	reserve_capacity = 1
	shell_load_time = 2 SECONDS
	processing_flags = START_PROCESSING_MANUALLY
	/// Actual floor round being animated. Movement or deletion invalidates the stroke immediately.
	var/obj/structure/overmap_artillery_shell/loading_shell
	/// The shell regains its original scale if it is pulled off the lift.
	var/matrix/shell_rest_transform
	/// Foreground shutters occlude the round while it descends into the open well.
	var/atom/movable/flick_visual/shutters
	/// Stoppable completion callback for the current stroke.
	var/stroke_timer
	/// Motor sound for the current stroke, stopped if the round is withdrawn.
	var/datum/sound_token/lift_sound

/obj/machinery/overmap_autocannon_loader/capital/mounted_gun()
	var/obj/machinery/overmap_autocannon/heavy/capital/gun = ..()
	return istype(gun) && gun.dir == dir ? gun : null

/obj/machinery/overmap_autocannon_loader/capital/feed_gun()
	if(loading_shell)
		return
	var/obj/machinery/overmap_artillery_tray/tray = locate() in get_step(src, REVERSE_DIR(dir))
	var/obj/machinery/overmap_autocannon/heavy/capital/gun = mounted_gun()
	if(!ready_to_feed(tray, gun))
		return
	var/obj/structure/overmap_artillery_shell/shell = locate() in tray.loc
	if(QDELETED(shell) || shell.anchored)
		return
	loading_shell = shell
	shell_rest_transform = shell.transform
	reserve_shells = 1
	update_appearance(UPDATE_ICON_STATE)
	RegisterSignals(shell, list(COMSIG_MOVABLE_MOVED, COMSIG_QDELETING), PROC_REF(cancel_stroke))
	shell.setDir(dir)
	var/mutable_appearance/hatch = mutable_appearance(icon, "hatch_closed", SHUTTER_LAYER)
	shutters = flick_overlay_view(hatch, shell_load_time)
	shutters.setDir(dir)
	flick("hatch_cycle", shutters)
	var/dx = shell.base_pixel_x + (x - tray.x) * world.icon_size
	var/dy = shell.base_pixel_y + (y - tray.y) * world.icon_size
	// The doors open first. The carriage finishes lowering before they meet over it.
	animate(shell, pixel_x = shell.base_pixel_x, time = 0.3 SECONDS)
	animate(pixel_x = dx, pixel_y = dy, time = 0.8 SECONDS)
	animate(transform = matrix(shell_rest_transform).Scale(0.65), pixel_y = dy - 2, time = 0.55 SECONDS)
	lift_sound = playsoundtoken(src, 'sound/vehicles/mecha/hydraulic.ogg', volume = 35, range = SOUND_RANGE + SHORT_RANGE_SOUND_EXTRARANGE)
	stroke_timer = addtimer(CALLBACK(src, PROC_REF(finish_stroke), WEAKREF(tray), WEAKREF(gun)), shell_load_time, TIMER_STOPPABLE)

/// Check the same hull and alignment at both ends of a timed stroke.
/obj/machinery/overmap_autocannon_loader/capital/proc/ready_to_feed(obj/machinery/overmap_artillery_tray/tray, obj/machinery/overmap_autocannon/heavy/capital/gun)
	if(QDELETED(tray) || !tray.anchored || tray.panel_open || (tray.machine_stat & (BROKEN|MAINT)) || tray.dir != dir || tray.loc != get_step(src, REVERSE_DIR(dir)))
		return FALSE
	if(QDELETED(gun) || !feeder_available(gun) || gun.firing_burst || gun.shells >= gun.feed_capacity)
		return FALSE
	var/obj/docking_port/mobile/overmap_ship/ship = gun.vessel_ref?.resolve()
	var/area/shuttle/overmap_ship/room = get_area(tray)
	return istype(room) && !room.vacuum_by_design && ship.shuttle_areas[room] && ship.is_in_shuttle_bounds(tray)

/obj/machinery/overmap_autocannon_loader/capital/proc/finish_stroke(datum/weakref/tray_ref, datum/weakref/gun_ref)
	stroke_timer = null
	var/obj/machinery/overmap_artillery_tray/tray = tray_ref.resolve()
	var/obj/machinery/overmap_autocannon/heavy/capital/gun = gun_ref.resolve()
	var/obj/structure/overmap_artillery_shell/shell = loading_shell
	var/loaded = !QDELETED(shell) && !shell.anchored && shell.loc == tray?.loc && mounted_gun() == gun && ready_to_feed(tray, gun)
	cancel_stroke()
	if(loaded)
		gun.shells++
		qdel(shell)
		playsound(src, 'sound/machines/piston/piston_lower.ogg', 30, FALSE, extrarange = SHORT_RANGE_SOUND_EXTRARANGE)

/obj/machinery/overmap_autocannon_loader/capital/proc/cancel_stroke()
	SIGNAL_HANDLER
	QDEL_NULL(lift_sound)
	if(stroke_timer)
		deltimer(stroke_timer)
		stroke_timer = null
	if(loading_shell)
		UnregisterSignal(loading_shell, list(COMSIG_MOVABLE_MOVED, COMSIG_QDELETING))
		animate(loading_shell, pixel_x = loading_shell.base_pixel_x, pixel_y = loading_shell.base_pixel_y, transform = shell_rest_transform, time = 0, flags = ANIMATION_END_NOW)
		loading_shell = null
	shell_rest_transform = null
	if(shutters)
		vis_contents -= shutters
		shutters = null
	reserve_shells = 0
	update_appearance(UPDATE_ICON_STATE)

/obj/machinery/overmap_autocannon_loader/capital/Destroy()
	cancel_stroke()
	return ..()

#undef CAPITAL_ARTILLERY_ICON
