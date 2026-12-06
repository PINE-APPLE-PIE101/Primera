/obj/item/mod/module/johyo
	name = "верёвочный кунай"
	desc = "Метает дротик на цепи и притягивает задетую живую цель к носителю костюма."
	icon = 'icons/mob/actions/actions_ninja.dmi'
	icon_state = "kunai"
	removable = FALSE
	module_type = MODULE_ACTIVE
	use_energy_cost = STANDARD_CELL_CHARGE * 0.1
	cooldown_time = 5 SECONDS
	required_slots = list(ITEM_SLOT_GLOVES)

/obj/item/mod/module/johyo/on_select_use(atom/target)
	if(!..())
		return
	var/obj/projectile/johyo/kunai = new(get_turf(mod.wearer))
	kunai.aim_projectile(target, mod.wearer)
	kunai.firer = mod.wearer
	playsound(mod.wearer, 'sound/items/weapons/batonextend.ogg', 40, TRUE)
	drain_power(use_energy_cost)
	INVOKE_ASYNC(kunai, TYPE_PROC_REF(/obj/projectile, fire))

/obj/projectile/johyo
	name = "верёвочный кунай"
	icon = 'icons/obj/antags/ninja/gear.dmi'
	icon_state = "kunai"
	damage = 5
	armour_penetration = 100
	knockdown = 2 SECONDS
	var/datum/beam/chain

/obj/projectile/johyo/fire(setAngle)
	if(firer)
		chain = firer.Beam(src, icon_state = "chain", emissive = NONE)
	return ..()

/obj/projectile/johyo/on_hit(atom/target, blocked, pierce_hit)
	. = ..()
	if(. == BULLET_ACT_BLOCK || !isliving(target) || QDELETED(firer) || !isturf(firer.loc))
		return
	var/mob/living/victim = target
	if(victim.anchored || victim == firer || victim.z != firer.z)
		return
	victim.visible_message(span_danger("Цепь тянет [victim.declent_ru(ACCUSATIVE)] к [firer.declent_ru(DATIVE)]!"))
	victim.safe_throw_at(firer.loc, get_dist(victim, firer), 4, ismob(firer) ? firer : null)

/obj/projectile/johyo/Destroy()
	QDEL_NULL(chain)
	return ..()

/obj/item/mod/module/ninja_caltrops
	name = "энергетические шипы"
	desc = "Рассыпает шипы на трёх клетках за спиной. Через десять секунд они рассеиваются."
	icon = 'icons/mob/actions/actions_ninja.dmi'
	icon_state = "caltrop"
	removable = FALSE
	module_type = MODULE_USABLE
	use_energy_cost = STANDARD_CELL_CHARGE * 0.3
	cooldown_time = 1 SECONDS

/obj/item/mod/module/ninja_caltrops/on_use(mob/activator)
	var/behind = REVERSE_DIR(mod.wearer.dir)
	var/placed = FALSE
	for(var/angle in list(-45, 0, 45))
		var/turf/spot = get_step(mod.wearer, turn(behind, angle))
		if(!isopenturf(spot) || locate(/obj/structure/grille) in spot)
			continue
		var/obj/structure/ninja_caltrops/previous = locate() in spot
		if(previous)
			qdel(previous)
		new /obj/structure/ninja_caltrops(spot)
		placed = TRUE
	if(placed)
		drain_power(use_energy_cost)
		playsound(mod.wearer, 'sound/items/weapons/bladeslice.ogg', 35, TRUE)
		var/obj/item/mod/module/spider_clan/smoke/smoke = locate() in mod.modules
		smoke?.auto_smoke()

/obj/structure/ninja_caltrops
	name = "энергетические шипы"
	desc = "Острые шипы из концентрированной энергии."
	icon = 'icons/obj/antags/ninja/gear.dmi'
	icon_state = "caltrops"
	anchored = TRUE
	density = FALSE

/obj/structure/ninja_caltrops/Initialize(mapload)
	. = ..()
	AddComponent(/datum/component/caltrop, min_damage = 5, max_damage = 10, paralyze_duration = 6 SECONDS, flags = CALTROP_BYPASS_SHOES | CALTROP_NOCRAWL | CALTROP_PIERCE_ROBOTIC_LEGS, soundfile = 'sound/items/weapons/bladeslice.ogg')
	QDEL_IN(src, 10 SECONDS)
