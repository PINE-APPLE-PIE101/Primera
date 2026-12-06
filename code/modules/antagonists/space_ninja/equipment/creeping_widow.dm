/// The neural instructor shares its focus cooldown across suit changes.
/obj/item/mod/module/creeping_widow
	name = "нейроинструктор «Ползучая вдова»"
	desc = "Обучает носителя боевому искусству клана Паука. Комбинации можно посмотреть в меню боевых искусств."
	icon = 'icons/mob/actions/actions_ninja.dmi'
	icon_state = "spider_red"
	removable = FALSE
	var/datum/martial_art/creeping_widow/style

/obj/item/mod/module/creeping_widow/Initialize(mapload)
	. = ..()
	style = new()

/obj/item/mod/module/creeping_widow/on_equip()
	var/obj/item/mod/control/pre_equipped/ninja/suit = mod
	if(istype(suit) && suit.operator(suit.wearer))
		style.teach(suit.wearer)

/obj/item/mod/module/creeping_widow/on_unequip()
	style.unlearn(mod.wearer)

/obj/item/mod/module/creeping_widow/Destroy()
	. = ..()
	QDEL_NULL(style)

/datum/martial_art/creeping_widow
	name = "Ползучая вдова"
	id = "creeping widow"
	help_verb = "Вспомнить приёмы клана"
	display_combos = TRUE
	grab_escape_chance_modifier = -20
	COOLDOWN_DECLARE(focus)

/datum/martial_art/creeping_widow/activate_style(mob/living/new_holder)
	. = ..()
	RegisterSignal(new_holder, COMSIG_ATOM_PRE_BULLET_ACT, PROC_REF(deflect))

/datum/martial_art/creeping_widow/deactivate_style(mob/living/old_holder)
	UnregisterSignal(old_holder, COMSIG_ATOM_PRE_BULLET_ACT)
	reset_streak()
	return ..()

/datum/martial_art/creeping_widow/proc/linked_katana(mob/living/ninja)
	var/obj/item/mod/control/suit = ninja.get_item_by_slot(ITEM_SLOT_BACK)
	if(!istype(suit))
		return null
	var/obj/item/mod/module/weapon_recall/recall = locate() in suit.modules
	return astype(recall?.linked_weapon, /obj/item/energy_katana)

/datum/martial_art/creeping_widow/proc/deflect(mob/living/source, obj/projectile/projectile)
	SIGNAL_HANDLER
	if(source.incapacitated || source.body_position == LYING_DOWN || HAS_TRAIT(source, TRAIT_HULK) || !isturf(source.loc) || !projectile.starting)
		return NONE
	var/obj/item/energy_katana/blade = linked_katana(source)
	if(!blade || !source.is_holding(blade) || !prob(50))
		return NONE
	source.visible_message(span_danger("[source] отбивает снаряд катаной!"))
	projectile.reflect(source)
	if(projectile.original)
		projectile.set_angle(get_angle(projectile.starting, projectile.original))
	return COMPONENT_BULLET_PIERCED

/datum/martial_art/creeping_widow/help_act(mob/living/attacker, mob/living/defender)
	if(attacker != defender)
		add_to_streak("E", defender)
	return MARTIAL_ATTACK_INVALID

/datum/martial_art/creeping_widow/disarm_act(mob/living/attacker, mob/living/defender)
	return try_combo(attacker, defender, "D")

/datum/martial_art/creeping_widow/harm_act(mob/living/attacker, mob/living/defender)
	return try_combo(attacker, defender, "H")

/datum/martial_art/creeping_widow/grab_act(mob/living/attacker, mob/living/defender)
	if(attacker == defender || attacker.body_position == LYING_DOWN)
		return MARTIAL_ATTACK_INVALID
	if(defender.check_block(attacker, 0, attacker.name, UNARMED_ATTACK))
		return MARTIAL_ATTACK_FAIL
	var/old_grab_state = attacker.grab_state
	defender.grabbedby(attacker, TRUE)
	if(attacker.pulling != defender)
		return MARTIAL_ATTACK_FAIL
	if(old_grab_state == GRAB_PASSIVE)
		attacker.setGrabState(GRAB_AGGRESSIVE)
	if(defender.body_position == STANDING_UP && !defender.stat && COOLDOWN_FINISHED(src, focus) && get_dir(attacker, defender) == defender.dir)
		COOLDOWN_START(src, focus, 30 SECONDS)
		defender.adjust_silence_up_to(40 SECONDS, 40 SECONDS)
		defender.apply_damage(20, OXY)
		defender.apply_damage(5, BRUTE, BODY_ZONE_HEAD)
		defender.visible_message(span_danger("[attacker] сдавливает горло [defender.declent_ru(GENITIVE)] со спины!"))
		log_combat(attacker, defender, "silenced with Creeping Widow")
	return MARTIAL_ATTACK_SUCCESS

/datum/martial_art/creeping_widow/proc/try_combo(mob/living/attacker, mob/living/defender, step)
	if(attacker == defender || !COOLDOWN_FINISHED(src, focus) || HAS_TRAIT(attacker, TRAIT_PACIFISM))
		return MARTIAL_ATTACK_INVALID
	add_to_streak(step, defender)
	var/technique
	var/recovery
	if(findtext(streak, "HDHH"))
		technique = "Энергетический вихрь"
		recovery = 10 SECONDS
	else if(findtext(streak, "DHD") && ishuman(defender) && (defender.stat || defender.body_position == LYING_DOWN))
		var/obj/item/energy_katana/katana = linked_katana(attacker)
		if(!katana || attacker.get_inactive_held_item() != katana)
			return MARTIAL_ATTACK_INVALID
		technique = "Удар по шее"
		recovery = 5 MINUTES
	else if(findtext(streak, "HHH") && !defender.stat && defender.body_position == STANDING_UP)
		technique = "Удар ладонью"
		recovery = 5 SECONDS
	else if(findtext(streak, "EH") && defender.body_position == STANDING_UP)
		technique = "Залом кисти"
		recovery = 5 SECONDS
	else
		return MARTIAL_ATTACK_INVALID
	reset_streak()
	if(defender.check_block(attacker, 0, attacker.name, UNARMED_ATTACK))
		return MARTIAL_ATTACK_FAIL
	attacker.do_attack_animation(defender)
	defender.visible_message(span_danger("[attacker] проводит приём «[technique]» против [defender.declent_ru(GENITIVE)]!"))
	log_combat(attacker, defender, "used [technique] (Creeping Widow)")
	switch(technique)
		if("Энергетический вихрь")
			attacker.spin(1 SECONDS, 1)
			playsound(attacker, SFX_PUNCH, 50, TRUE)
			var/datum/action/cooldown/spell/aoe/repulse/whirlwind = new(attacker)
			whirlwind.aoe_radius = 1
			whirlwind.cast(attacker)
			qdel(whirlwind)
			var/obj/item/mod/control/suit = attacker.get_item_by_slot(ITEM_SLOT_BACK)
			if(istype(suit))
				var/obj/item/mod/module/spider_clan/smoke/smoke = locate() in suit.modules
				smoke?.auto_smoke()
		if("Удар по шее")
			var/obj/item/bodypart/head/head = defender.get_bodypart(BODY_ZONE_HEAD)
			if(isgolem(defender) || !head?.dismember())
				recovery = 30 SECONDS
			else
				playsound(defender, 'sound/items/weapons/bladeslice.ogg', 75, TRUE)
		if("Удар ладонью")
			playsound(defender, SFX_PUNCH, 50, TRUE)
			defender.safe_throw_at(get_edge_target_turf(defender, get_dir(attacker, defender)), 3, 4, attacker)
			defender.Knockdown(4 SECONDS)
		if("Залом кисти")
			playsound(defender, 'sound/items/weapons/punchmiss.ogg', 50, TRUE)
			defender.dropItemToGround(defender.get_active_held_item())
			defender.apply_damage(5, BRUTE, pick(BODY_ZONE_L_ARM, BODY_ZONE_R_ARM))
			defender.Stun(2 SECONDS)
	COOLDOWN_START(src, focus, recovery)
	return MARTIAL_ATTACK_SUCCESS

/datum/martial_art/creeping_widow/get_style_help()
	return list(
		span_notice("Приёмы требуют концентрации. Удар — ЛКМ в боевом режиме, толчок — ПКМ, помощь — ЛКМ вне боя."),
		"Удар ладонью (три удара) отбрасывает стоящую цель. Залом кисти (помощь, удар) обезоруживает. После каждого приёма концентрация восстановится за 5 секунд.",
		"Энергетический вихрь (удар, толчок, два удара) отбрасывает всех вокруг. Восстановление — 10 секунд.",
		"Удар по шее (толчок, удар, толчок) обезглавливает лежащую цель. Держите привязанную к вашему костюму катану в неактивной руке. Восстановление — 5 минут.",
		"Захват сразу становится агрессивным. Со спины он лишает противника голоса и расходует концентрацию на 30 секунд. Стоя с привязанной катаной в любой руке, вы можете отразить снаряд обратно в стрелявшего с вероятностью 50%.",
	)
