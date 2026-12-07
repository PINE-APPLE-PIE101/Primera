/obj/item/dualsaber/legendary_saber
	name = "Malice"
	desc = "\"Злоба\" - один из легендарных энергетических мечей Галактики. Словно источая мистическую энергию, \"Злоба\" является олицетворением самой Тьмы, вызывающей трепет и ужас врагов её владельца. Гладкая и простая рукоять меча не может похвастаться орнаментами, узорами или древними рунами, но способна выплескивать рванный энергетический клинок кроваво-красного света, словно кричащий о непокорности и ярости своего владельца.  Некоторые истории гласят, что в этом клинке прибывает сама темная сущность могущества и бесконечного гнева, готовая исполнить волю своего хозяина даже за пределами пространства и времени. \n Создатель: Согда К'Трим. Текущий владелец: Миднайт Блэк."
	icon = 'modular_bandastation/weapon/icons/melee/legendary.dmi'
	lefthand_file = 'modular_bandastation/weapon/icons/melee/inhands/lefthand.dmi'
	righthand_file = 'modular_bandastation/weapon/icons/melee/inhands/righthand.dmi'
	icon_state = "mid_dualsaber0"
	inhand_icon_state = "mid_dualsaber0"
	saber_color = "midnight"
	light_color = LIGHT_COLOR_INTENSE_RED
	hit_wield = 'modular_bandastation/weapon/sound/melee/mid_saberhit.ogg'
	var/wieldsound = 'modular_bandastation/weapon/sound/melee/mid_saberon.ogg'
	var/unwieldsound = 'modular_bandastation/weapon/sound/melee/mid_saberoff.ogg'
	var/saber_name = "mid"
	var/ranged = FALSE
	var/power = 1
	var/refusal_text = "Злоба неподвластна твоей воле, усмрить её сможет лишь сильнейший."
	var/datum/enchantment/enchant
	/// Ckeys allowed to use this sword without the CentCom officer role.
	var/list/ckey_whitelist = list("mooniverse")
	/// Only swords with their own moveset can form a bond.
	var/list/legendary_abilities
	/// The bonded mind keeps this action when the item leaves its hands.
	var/datum/action/cooldown/malice_recall/recall
	possible_colors = null
	block_chance = 88
	two_hand_force = 35
	attack_speed = CLICK_CD_RAGE_MELEE
	bypass_nodrop = TRUE

/obj/item/dualsaber/legendary_saber/Initialize(mapload)
	. = ..()
	AddComponent(/datum/component/ckey_and_role_locked_pickup, TRUE, ckey_whitelist, pickup_damage = 10, refusal_text = refusal_text)
	var/datum/component/two_handed/th = src.GetComponent(/datum/component/two_handed)
	th.wieldsound = wieldsound
	th.unwieldsound = unwieldsound
	// Malice uses the base item path; named swords are its subtypes.
	if(type == /obj/item/dualsaber/legendary_saber)
		legendary_abilities = list(
			/datum/action/cooldown/legendary_sword/malice_dance,
			/datum/action/cooldown/legendary_sword/malice_shadow,
			/datum/action/cooldown/legendary_sword/malice_rage,
			/datum/action/cooldown/legendary_sword/malice_omnislash,
			/datum/action/cooldown/legendary_sword/malice_guard,
		)
	if(!length(legendary_abilities))
		add_enchantment(new /datum/enchantment/dash())
		return
	reach = 5
	for(var/ability_path in legendary_abilities)
		add_item_action(ability_path)

/obj/item/dualsaber/legendary_saber/update_icon_state()
	. = ..()
	icon_state = inhand_icon_state = HAS_TRAIT(src, TRAIT_WIELDED) ? "[saber_name]_dualsaber[saber_color][HAS_TRAIT(src, TRAIT_WIELDED)]" : "[saber_name]_dualsaber0"
	if(recall?.in_flight)
		icon_state = "[saber_name]_dualsaber[saber_color]1"
	for(var/datum/action/cooldown/legendary_sword/ability in actions)
		ability.build_all_button_icons(UPDATE_BUTTON_STATUS)

/obj/item/dualsaber/legendary_saber/Destroy()
	QDEL_NULL(recall)
	return ..()

/obj/item/dualsaber/legendary_saber/get_sharpness()
	return recall?.in_flight ? sharpness : ..()

/obj/item/dualsaber/legendary_saber/Process_Spacemove(movement_dir, continuous_move)
	return recall?.in_flight || ..()

/obj/item/dualsaber/legendary_saber/jedi_spin(mob/living/user)
	if(type != /obj/item/dualsaber/legendary_saber)
		return ..()
	var/datum/status_effect/legendary_sword_sequence/sequence = locate() in user.status_effects
	if(istype(sequence, /datum/status_effect/malice_dance))
		dance_rotate(user, CALLBACK(user, TYPE_PROC_REF(/mob, dance_flip)), lifetime = sequence)
	else if(!sequence)
		// An ordinary flourish must leave the facing chosen for the next frontal guard intact.
		animate(user, tag = "malice_flip")
		user.SpinAnimation(FLIP_EMOTE_DURATION, 1, tag = "malice_flip")

/obj/item/dualsaber/legendary_saber/sorrow_catcher
	name = "Sorrow Catcher"
	desc = "\"Ловец  Скорби\" -  один из легендарных энергетических мечей Галактики. \
	Согласно легенде, предсмертные крики тех, кого сразило это оружие вырываются при каждой его активации, создавая специфических \"плачущий\" звук. "
	ckey_whitelist = list("grombila")
	icon_state = "gr_dualsaber0"
	inhand_icon_state  = "gr_dualsaber0"
	saber_color = "gromov"
	refusal_text = "Ну, заплачь."
	light_color = LIGHT_COLOR_LIGHT_CYAN
	saber_name = "gr"
	wieldsound = 'modular_bandastation/weapon/sound/melee/gr_saberon.ogg'
	unwieldsound = 'modular_bandastation/weapon/sound/melee/gr_saberoff.ogg'
	hit_wield = 'modular_bandastation/weapon/sound/melee/gr_saberhit.ogg'

/obj/item/dualsaber/legendary_saber/flame
	name = "Flame"
	ckey_whitelist = null
	desc = "\"Пламя\" - один из легендарных энергетических мечей Галактики. \
	Согласно легенде, этот меч - оружие завоевателей и праведников, долго время являвшийся фамильной реликвией одного знатного Эллизианского дома."
	icon_state = "sh_dualsaber0"
	inhand_icon_state = "sh_dualsaber0"
	saber_color = "sharlotta"
	refusal_text = "Кровь и свет принадлежат лишь одному."
	light_color = LIGHT_COLOR_LAVENDER
	saber_name = "sh"
	wieldsound = 'modular_bandastation/weapon/sound/melee/sh_saberon.ogg'
	unwieldsound = 'modular_bandastation/weapon/sound/melee/sh_saberoff.ogg'
	hit_wield = 'modular_bandastation/weapon/sound/melee/sh_saberhit.ogg'

/obj/item/dualsaber/legendary_saber/devotion
	name = "Oath's Fidelity"
	ckey_whitelist = null
	desc = "\"Верность Клятве\" - один из легендарных энергетических мечей Галактики. \
	В настоящий момент утерян."
	icon_state = "kir_dualsaber0"
	inhand_icon_state = "kir_dualsaber0"
	saber_color = "kirien"
	refusal_text = "Только достойный узрит свет."
	light_color = LIGHT_COLOR_VIVID_GREEN
	saber_name = "kir"
	wieldsound = 'modular_bandastation/weapon/sound/melee/kir_saberon.ogg'
	unwieldsound = 'modular_bandastation/weapon/sound/melee/kir_saberoff.ogg'
	hit_wield = 'modular_bandastation/weapon/sound/melee/kir_saberhit.ogg'

/obj/item/dualsaber/legendary_saber/sister
	name = "Light Sister"
	attack_spin_chance = 0
	legendary_abilities = list(
		/datum/action/cooldown/legendary_sword/sister_dome,
		/datum/action/cooldown/legendary_sword/sister_sting,
		/datum/action/cooldown/legendary_sword/sister_dawn,
		/datum/action/cooldown/legendary_sword/sister_petals,
	)
	desc = "\"Светлая Сестра\" - один из легендарных энергетических мечей Галактики. \
	Согласно легенде, этот элегантный меч был создан для одного из лидеров Синдиката прошлого, что по иронии судьбы была им же и убита."
	icon_state = "norm_dualsaber0"
	inhand_icon_state = "norm_dualsaber0"
	saber_color = "normandy"
	meditation_color = COLOR_WHITE
	refusal_text = "Ты не принадлежишь сестре, верни её законному владельцу."
	light_color = LIGHT_COLOR_HOLY_MAGIC
	saber_name = "norm"
	wieldsound = 'modular_bandastation/weapon/sound/melee/norm_saberon.ogg'
	unwieldsound = 'modular_bandastation/weapon/sound/melee/norm_saberoff.ogg'
	hit_wield = 'modular_bandastation/weapon/sound/melee/norm_saberhit.ogg'

/// The Normandy gauntlet closes lower around the hilt than a bare hand.
/obj/item/dualsaber/legendary_saber/sister/worn_overlays(mutable_appearance/standing, isinhands = FALSE, icon_file, bodyshape = NONE)
	var/mob/living/carbon/human/wielder = loc
	if(isinhands && HAS_TRAIT(src, TRAIT_WIELDED) && istype(wielder))
		var/obj/item/clothing/gloves/combat/normandy/gauntlets = wielder.gloves
		// Unequipping clears IN_INVENTORY before it clears the wearer's glove slot.
		if(istype(gauntlets) && (gauntlets.item_flags & IN_INVENTORY))
			standing.icon = 'modular_bandastation/weapon/icons/melee/sister_gauntlet.dmi'
			standing.icon_state = icon_file == lefthand_file ? "blade_left" : "blade_right"
	return ..()

/obj/item/dualsaber/legendary_saber/flee_catcher
	name = "Flee Catcher"
	ckey_whitelist = null
	desc = "\"Ловец Бегущих\" - один из легендарных энергетических мечей Галактики. \
	Согласно легенде, это потрепанное временем оружие есть страшная кара всех беглецов и предателей, всегда находящая цель."
	icon_state = "kel_dualsaber0"
	inhand_icon_state = "kel_dualsaber0"
	saber_color = "kelly"
	refusal_text = "Ловец бегущих не слушается тебя, кажется он хочет вернуться к хозяину."
	light_color = LIGHT_COLOR_HOLY_MAGIC
	saber_name = "kel"
	wieldsound = 'modular_bandastation/weapon/sound/melee/kel_saberon.ogg'
	unwieldsound = 'modular_bandastation/weapon/sound/melee/kel_saberoff.ogg'
	hit_wield = 'modular_bandastation/weapon/sound/melee/kel_saberhit.ogg'

/obj/item/dualsaber/legendary_saber/bsword
	name = "Sunderer"
	ckey_whitelist = null
	desc = "\"Рассекающий\" — легендарный двуручный меч, покрытый напылением из разрушенного энергетического кристалла. Согласно легенде, кузнец стремился создать меч, который убивает не изяществом, а неизбежностью."
	icon_state = "hel_dualsaber0"
	inhand_icon_state = "hel_dualsaber0"
	worn_icon = 'modular_bandastation/weapon/icons/melee/melee_back.dmi'
	saber_color = "kirien"
	refusal_text = "Только достойный узрит свет."
	light_color = LIGHT_COLOR_VIVID_GREEN
	slot_flags = ITEM_SLOT_BACK
	w_class = WEIGHT_CLASS_BULKY
	saber_name = "hel"
	wieldsound = 'modular_bandastation/weapon/sound/melee/kir_saberon.ogg'
	unwieldsound = 'modular_bandastation/weapon/sound/melee/kir_saberoff.ogg'
	hit_wield = 'modular_bandastation/weapon/sound/melee/kir_saberhit.ogg'

/// Mooniverse's legendary energy sword.
/obj/item/dualsaber/legendary_saber/dark_star
	name = "Dark Star"
	legendary_abilities = list(
		/datum/action/cooldown/legendary_sword/star_judgment_cut,
		/datum/action/cooldown/legendary_sword/star_phantom_blades,
		/datum/action/cooldown/legendary_sword/star_void_slash,
		/datum/action/cooldown/legendary_sword/star_deep_stinger,
		/datum/action/cooldown/legendary_sword/star_eclipse_double,
	)
	desc = "\"Тёмная Звезда\" - Тёмная звезда - легендарный энергетический меч, цвета ночного неба,  по легенде он был создан из осколков упавшей звезды. Тот кто его носит, обречен на странствия, одиночество и скорбь, ибо звёзды светят лишь в ночи."
	ckey_whitelist = list("mooniverse")
	icon_state = "ds_dualsaber0"
	inhand_icon_state = "ds_dualsaber0"
	saber_color = "darkstar"
	meditation_color = "#918cb4"
	refusal_text = "Тёмная Звезда не признаёт тебя своим хозяином."
	light_color = COLOR_AMMO_RUBBER
	saber_name = "ds"
	wieldsound = 'modular_bandastation/weapon/sound/melee/ds_saber_on.ogg'
	unwieldsound = 'modular_bandastation/weapon/sound/melee/ds_saber_off.ogg'
	hit_wield = 'modular_bandastation/weapon/sound/melee/ds_saber_hit.ogg'

/// MiracleSpirit's legendary energy sword.
/obj/item/dualsaber/legendary_saber/liar
	name = "Liar"
	legendary_abilities = list(
		/datum/action/cooldown/legendary_sword/liar_backstep,
		/datum/action/cooldown/legendary_sword/liar_last_lie,
		/datum/action/cooldown/legendary_sword/liar_four_faces,
	)
	desc = "\"Лжец \" - один из легендарных энергетических мечей Галактики. Его природа так же обманчива, как и имя: титановая рукоять с багровыми прожилками и особой формой делает удары непредсказуемыми. Жёлтый мерцающий клинок создан был для защиты - отсюда и название. Ведь, как сказано, искусство существует, чтобы люди не умерли от правды. И в этом случае правда буквальна - единственная неизбежная истина мира это смерть."
	ckey_whitelist = list("miraclespirit")
	icon_state = "lz_dualsaber0"
	inhand_icon_state = "lz_dualsaber0"
	saber_color = "liar"
	meditation_color = "#ffe269"
	refusal_text = "Лжец не подчинится лжецу."
	light_color = LIGHT_COLOR_DIM_YELLOW
	saber_name = "lz"
	wieldsound = 'modular_bandastation/weapon/sound/melee/lz_saber_on.ogg'
	unwieldsound = 'modular_bandastation/weapon/sound/melee/lz_saber_off.ogg'
	hit_wield = 'modular_bandastation/weapon/sound/melee/lz_saber_hit.ogg'

/obj/item/dualsaber/legendary_saber/orphan
	name = "Orphan"
	ckey_whitelist = null
	desc = "\"Сирота\" -  один из легендарных энергетических мечей Галактики. \
	Элегантное на вид, но вселяющее ужас орудие неизвестного происхождения."
	icon_state = "lex_dualsaber0"
	inhand_icon_state = "lex_dualsaber0"
	saber_color = "lebel"
	refusal_text = "Сироте ты не хозяин."
	light_color = COLOR_AMMO_INCENDIARY
	saber_name = "lex"
	wieldsound = 'modular_bandastation/weapon/sound/melee/lex_saberon.ogg'
	unwieldsound = 'modular_bandastation/weapon/sound/melee/lex_saberoff.ogg'
	hit_wield = 'modular_bandastation/weapon/sound/melee/lex_saberhit.ogg'

/obj/item/dualsaber/legendary_saber/pre_attack(atom/target, mob/living/user, list/modifiers, list/attack_modifiers)
	if(!length(legendary_abilities))
		var/charged = FALSE
		var/proximity = get_proximity(target, user)
		if(isliving(target))
			charged = enchant?.on_legendary_hit(target, usr, proximity, src)
		if(!proximity && !charged)
			return COMPONENT_SKIP_ATTACK
		return ..()
	. = ..()
	if(. || target.IsReachableBy(user))
		return
	if(!isliving(target) || !HAS_TRAIT(src, TRAIT_WIELDED) || !user.is_holding(src) || !target.IsReachableBy(user, reach))
		return COMPONENT_SKIP_ATTACK
	var/mob/living/victim = target
	if(victim.stat == DEAD || !isturf(victim.loc) || !isturf(user.loc) || IS_UNCONSCIOUS_OR_CRIT(user) || HAS_TRAIT(user, TRAIT_PACIFISM))
		return COMPONENT_SKIP_ATTACK
	var/turf/origin = user.loc
	var/normal_block_chance = block_chance
	block_chance = 100
	for(var/step_index in 1 to reach)
		if(victim.IsReachableBy(user))
			break
		var/turf/previous_location = user.loc
		if(!step_to(user, victim, 1) || user.loc == previous_location)
			break
		var/obj/effect/temp_visual/decoy/afterimage = new(previous_location, user)
		animate(afterimage, alpha = 0, color = light_color, time = 0.3 SECONDS)
	block_chance = normal_block_chance
	if(user.loc == origin)
		return COMPONENT_SKIP_ATTACK
	user.apply_damage(10, STAMINA)
	if(QDELETED(victim) || !victim.IsReachableBy(user) || IS_UNCONSCIOUS_OR_CRIT(user) || HAS_TRAIT(user, TRAIT_INCAPACITATED) || !user.is_holding(src) || !HAS_TRAIT(src, TRAIT_WIELDED))
		return COMPONENT_SKIP_ATTACK
	for(var/datum/action/cooldown/legendary_sword/ability in actions)
		if(can_use_legendary_ability(user, ability.required_bond))
			ability.OnSwordDash(user, origin)

/// Attempts a normal protected melee attack with an ability-specific force and reports damage inflicted.
/obj/item/dualsaber/legendary_saber/proc/legendary_strike(mob/living/user, mob/living/victim, damage, silence_hitsound = FALSE)
	if(!can_use_legendary_ability(user) || QDELETED(victim) || victim == user || victim.stat == DEAD)
		return 0
	if(!isturf(user.loc) || !isturf(victim.loc) || !victim.IsReachableBy(user) || HAS_TRAIT(user, TRAIT_PACIFISM))
		return 0
	var/list/attack_modifiers = list(FORCE_OVERRIDE = damage, SILENCE_HITSOUND = silence_hitsound)
	melee_attack_chain(user, victim, attack_modifiers = attack_modifiers)
	return LAZYACCESS(attack_modifiers, DAMAGE_DONE) || 0

/obj/item/dualsaber/legendary_saber/proc/add_enchantment(datum/enchantment/E)
	enchant = E
	enchant.on_gain(src)
	enchant.power *= power
	for(var/path in enchant.actions_types)
		add_item_action(path)
	enchant.actions_types = null

/obj/item/dualsaber/legendary_saber/proc/get_proximity(atom/A, mob/living/user)
	reach = 1
	var/proximity = A.IsReachableBy(user)
	reach = enchant.range
	return proximity

/datum/enchantment/dash
	name = "Рывок"
	desc = "Этот клинок несёт владельца прямо к цели. Никто не уйдёт."
	ranged = TRUE
	range = 5
	actions_types = list(/datum/action/item_action/legendary_saber/rage)
	var/movespeed = 0.8
	var/on_leap_cooldown = FALSE
	var/charging = FALSE
	var/anim_time = 3 DECISECONDS
	var/anim_loop = 3 DECISECONDS
	var/rage_dashes = 7

/datum/enchantment/proc/on_legendary_hit(mob/living/target, mob/living/user, proximity, obj/item/dualsaber/legendary_saber/S)
	if(world.time < cooldown)
		return FALSE
	if(!istype(target))
		return FALSE
	if(target.stat == DEAD)
		return FALSE
	if(!ranged && !proximity)
		return FALSE
	cooldown = world.time + initial(cooldown)
	return TRUE

/datum/enchantment/dash/on_legendary_hit(mob/living/target, mob/living/user, proximity, obj/item/dualsaber/legendary_saber/S)
	if(proximity || !HAS_TRAIT(S, TRAIT_WIELDED)) // don't put it on cooldown if adjacent
		return FALSE
	. = ..()
	if(!.)
		return FALSE
	return charge(user, target, S)

/datum/enchantment/dash/proc/charge(mob/living/user, atom/chargeat, obj/item/dualsaber/legendary_saber/S)
	if(on_leap_cooldown)
		return FALSE
	if(!chargeat)
		return FALSE
	var/turf/destination_turf  = get_turf(chargeat)
	if(!destination_turf)
		return FALSE
	charging = TRUE
	S.block_chance = 100
	var/obj/effect/temp_visual/decoy/D = new /obj/effect/temp_visual/decoy(user.loc, user)
	animate(D, alpha = 0, color = "#271e77", transform = matrix()*1, time = anim_time, loop = anim_loop)
	var/i
	for(i=0, i<5, i++)
		spawn(i * 9 MILLISECONDS)
			step_to(user, destination_turf , 1, movespeed)
			var/obj/effect/temp_visual/decoy/D2 = new /obj/effect/temp_visual/decoy(user.loc, user)
			animate(D2, alpha = 0, color = "#271e77", transform = matrix()*1, time = anim_time, loop = anim_loop)

	spawn(45 MILLISECONDS)
		if(get_dist(user, destination_turf) > 1)
			charging = FALSE
		S.block_chance = initial(S.block_chance)
	if(!charging)
		return FALSE
	return charge_end(user, S)

/datum/enchantment/dash/proc/charge_end(mob/living/user, obj/item/dualsaber/legendary_saber/S)
	charging = FALSE
	user.apply_damage(10, STAMINA)
	return TRUE

/datum/action/item_action/legendary_saber/rage
	name = "Swordsman Rage"

/// Activates the sword and chains attacks against nearby targets.
/datum/action/item_action/legendary_saber/rage/do_effect(trigger_flags)
	if(!target || QDELETED(target))
		return FALSE
	var/mob/living/user = owner
	if(!istype(user))
		return FALSE
	var/obj/item/dualsaber/legendary_saber/S = target
	if(!S)
		return FALSE
	if(!HAS_TRAIT(S, TRAIT_WIELDED))
		S.attack_self(user)
	log_combat(user, user, "triggered [name]")
	message_admins("[key_name(user)] triggered [name]")
	var/list/mob/living/charged_targets = list(user)
	var/datum/enchantment/dash/dash = S.enchant
	if(!dash)
		return FALSE
	var/mob/range_center = user
	for(var/count in 1 to dash.rage_dashes)
		var/mob/living/target
		for(var/turf/T in RANGE_TURFS(3, range_center))
			for(var/mob/living/L in T.contents)
				if(!(L in charged_targets))
					target = L
					charged_targets += L
					if(!do_after(user, 5 DECISECONDS, target, IGNORE_USER_LOC_CHANGE | IGNORE_TARGET_LOC_CHANGE))
						target = null
					break
			if(target)
				break
		if(!target)
			break
		S.melee_attack_chain(user, target)
		range_center = target
	return TRUE
