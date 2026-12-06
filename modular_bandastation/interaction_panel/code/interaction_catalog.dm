#define INTERACTION_MAX_FAVORITES 60

/// Base definition for an action shown inside InteractionPanel.
/datum/interaction_action
	abstract_type = /datum/interaction_action
	/// Stable action identifier sent from TGUI to ui_act; defaults to emote_key.
	var/id
	/// Russian button label shown in TGUI.
	var/label
	/// Short Russian hint shown below the label.
	var/description
	/// Primary tab category: friendly, gesture, contact, aggressive, species.
	var/category
	/// Card accent tone: neutral, friendly, aggressive, species.
	var/tone = "neutral"
	/// FontAwesome icon name verified in html/font-awesome.
	var/icon
	/// TRUE if the action requires Adjacent(target).
	var/contact = FALSE
	/// Linked /datum/emote key, if gated or dispatched through an emote.
	var/emote_key
	/// TRUE if emote eligibility/gating is bypassed when choosing/running this action.
	var/skip_emote_gate = FALSE
	/// Grammatical case for masked target name declension (NOMINATIVE/GENITIVE/DATIVE/ACCUSATIVE).
	var/grammatical_case = ACCUSATIVE
	/// Display ordering key for valid_subtypesof() catalog sorting.
	var/sort_order = 1000
	/// Prebuilt UI payload shared across all players to minimize allocations.
	var/list/ui_entry

/datum/interaction_action/New()
	if(!id)
		id = emote_key
	ui_entry = list(
		"id" = id,
		"label" = label,
		"description" = description,
		"category" = category,
		"tone" = tone,
		"icon" = icon,
		"contact" = contact,
	)

/// Returns TRUE if this action should appear in static_data for user.
/datum/interaction_action/proc/is_eligible_for_user(mob/living/carbon/human/user)
	if(!emote_key || skip_emote_gate)
		return TRUE
	return !isnull(get_available_emote(user, emote_key, status_check = FALSE))

/// Returns null if user can currently run this action against target, or a Russian block reason.
/datum/interaction_action/proc/get_disabled_reason(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	if(contact && !adjacent)
		return "Нужно подойти вплотную"
	if(emote_key && !skip_emote_gate)
		var/datum/emote/emote = get_available_emote(user, emote_key, status_check = TRUE, intentional = FALSE)
		if(!emote)
			return "Недоступно в текущем состоянии"
		if(user.emotes_used && (user.emotes_used[emote] + emote.cooldown > world.time))
			return "Перезарядка"
	return get_action_disabled_reason(user, target, adjacent)

/// Shared hand/restraint validation helper for contact and hand-item actions.
/datum/interaction_action/proc/get_hand_disabled_reason(mob/living/carbon/human/user, require_free_slot = TRUE, require_usable_hand = TRUE)
	if(user.incapacitated || HAS_TRAIT(user, TRAIT_HANDS_BLOCKED) || (require_usable_hand && user.usable_hands <= 0))
		return require_free_slot ? "Нужна свободная рука" : "Руки заняты или связаны"
	if(require_free_slot && !length(user.get_empty_held_indexes()))
		return "Нужна свободная рука"
	return null

/// Evaluates subtype-specific requirements beyond distance and base emote status.
/datum/interaction_action/proc/get_action_disabled_reason(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	return null

/// Executes this action from user onto target after server validation.
/datum/interaction_action/proc/execute(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	if(!emote_key)
		return FALSE
	var/datum/emote/emote = get_available_emote(user, emote_key, status_check = TRUE, intentional = FALSE)
	var/target_label = (!emote || emote.message_param) ? get_interaction_target_label(target, grammatical_case) : null
	return user.emote(emote_key, message = target_label, intentional = TRUE)

/// Abstract base for physical touch actions requiring usable hands and an upright, unlit target.
/datum/interaction_action/body_touch
	abstract_type = /datum/interaction_action/body_touch
	contact = TRUE

/datum/interaction_action/body_touch/get_action_disabled_reason(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	. = get_hand_disabled_reason(user, require_free_slot = FALSE)
	if(.)
		return
	if(target.on_fire)
		return "Цель горит"
	if(target.body_position == LYING_DOWN)
		return "Цель лежит"
	return null

/// Abstract base for actions backed by spawning a temporary /obj/item/hand_item in user's hands.
/datum/interaction_action/hand_item
	abstract_type = /datum/interaction_action/hand_item
	/// Hand item typepath instantiated in the user's hands on execution.
	var/hand_item_type
	/// Whether hand readiness also requires usable_hands > 0.
	var/require_usable_hand = TRUE
	/// Whether active offering status blocks starting this action.
	var/blocks_while_offering = FALSE

/datum/interaction_action/hand_item/get_action_disabled_reason(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	. = get_hand_disabled_reason(user, require_free_slot = TRUE, require_usable_hand = require_usable_hand)
	if(.)
		return
	if(blocks_while_offering && user.has_status_effect(/datum/status_effect/offering))
		return "Вы уже делаете предложение"
	return null

/datum/interaction_action/hand_item/execute(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	var/obj/item/hand_item/item = equip_temp_hand_item(user, hand_item_type)
	if(!item)
		return FALSE
	return perform_hand_item(item, user, target, adjacent)

/// Verifies free hand slot and emote cooldown before placing a temporary hand item into user's hands.
/datum/interaction_action/hand_item/proc/equip_temp_hand_item(mob/living/carbon/human/user, spawn_type)
	if(!length(user.get_empty_held_indexes()))
		return null
	var/datum/emote/emote = get_available_emote(user, emote_key, status_check = TRUE)
	if(!emote || !emote.check_cooldown(user, intentional = TRUE))
		return null
	var/obj/item/hand_item/item = new spawn_type(user)
	if(!user.put_in_hands(item))
		qdel(item)
		return null
	return item

/// Applies the equipped temporary hand item against target.
/datum/interaction_action/hand_item/proc/perform_hand_item(obj/item/hand_item/item, mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	item.attack(target, user)
	if(!QDELETED(item))
		qdel(item)
	return TRUE

/// Runs a delayed hand item attack asynchronously and cleans up the temporary item afterwards.
/proc/run_interaction_hand_attack(obj/item/hand_item/item, mob/living/carbon/human/target, mob/living/carbon/human/user)
	item.attack(target, user)
	if(!QDELETED(item))
		qdel(item)

// --- Friendly ---

/datum/interaction_action/smile
	label = "Улыбнуться"
	description = "Тёплая улыбка в сторону цели"
	category = "friendly"
	tone = "friendly"
	icon = "face-smile"
	emote_key = "smile"
	grammatical_case = DATIVE
	sort_order = 10

/datum/interaction_action/wsmile
	label = "Слабо улыбнуться"
	description = "Робкая или мягкая улыбка"
	category = "friendly"
	tone = "friendly"
	icon = "face-meh"
	emote_key = "wsmile"
	grammatical_case = DATIVE
	sort_order = 20

/datum/interaction_action/wink
	label = "Подмигнуть"
	description = "Дружеский или кокетливый жест"
	category = "friendly"
	tone = "friendly"
	icon = "face-grin-wink"
	emote_key = "wink"
	grammatical_case = DATIVE
	sort_order = 30

/datum/interaction_action/hug
	label = "Обнять"
	description = "Тёплое ролевое объятие"
	category = "friendly"
	tone = "friendly"
	icon = "heart"
	contact = TRUE
	emote_key = "hug"
	grammatical_case = ACCUSATIVE
	sort_order = 40

/datum/interaction_action/body_touch/headpat
	id = "headpat"
	label = "Погладить по голове"
	description = "Ласково погладить персонажа"
	category = "friendly"
	tone = "friendly"
	icon = "hand-holding-heart"
	grammatical_case = ACCUSATIVE
	sort_order = 50

/datum/interaction_action/body_touch/headpat/get_action_disabled_reason(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	. = ..()
	if(.)
		return
	if(!target.get_bodypart(BODY_ZONE_HEAD))
		return "У цели нет головы"
	return null

/datum/interaction_action/body_touch/headpat/execute(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	return target.do_headpat(user)

/datum/interaction_action/hand_item/kiss
	label = "Поцеловать"
	description = "Прямой или воздушный поцелуй"
	category = "friendly"
	tone = "friendly"
	icon = "heart"
	emote_key = "kiss"
	grammatical_case = DATIVE
	sort_order = 60
	hand_item_type = /obj/item/hand_item/kisser
	require_usable_hand = FALSE

/datum/interaction_action/hand_item/kiss/get_action_disabled_reason(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	. = ..()
	if(.)
		return
	if(adjacent && get_dist(user, target) == 0)
		return "Отойдите на шаг от цели"
	if(adjacent && user.has_status_effect(/datum/status_effect/offering))
		return "Вы уже делаете предложение"
	return null

/datum/interaction_action/hand_item/kiss/execute(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	var/kiss_type = /obj/item/hand_item/kisser
	if(HAS_TRAIT(user, TRAIT_GARLIC_BREATH))
		kiss_type = /obj/item/hand_item/kisser/french
	if(HAS_TRAIT(user, TRAIT_CHEF_KISS))
		kiss_type = /obj/item/hand_item/kisser/chef
	if(HAS_TRAIT(user, TRAIT_SYNDIE_KISS))
		kiss_type = /obj/item/hand_item/kisser/syndie
	if(HAS_TRAIT(user, TRAIT_KISS_OF_DEATH))
		kiss_type = /obj/item/hand_item/kisser/death
	var/datum/action/cooldown/ink_spit/ink_action = locate() in user.actions
	if(ink_action?.IsAvailable())
		kiss_type = /obj/item/hand_item/kisser/ink
	else
		ink_action = null

	var/obj/item/hand_item/kisser/kisser = equip_temp_hand_item(user, kiss_type)
	if(!kisser)
		return FALSE
	if(adjacent)
		kisser.on_offered(user, target)
		if(!user.has_status_effect(/datum/status_effect/offering))
			if(!QDELETED(kisser))
				qdel(kisser)
			return FALSE
		ink_action?.StartCooldown()
		return TRUE
	ink_action?.StartCooldown()
	kisser.ranged_interact_with_atom(target, user)
	return TRUE

// --- Gestures ---

/datum/interaction_action/wave
	label = "Помахать"
	description = "Приветственный жест издалека"
	category = "gesture"
	tone = "friendly"
	icon = "hand"
	emote_key = "wave"
	grammatical_case = DATIVE
	sort_order = 110

/datum/interaction_action/nod
	label = "Кивнуть"
	description = "Согласиться или кивнуть в ответ"
	category = "gesture"
	icon = "check"
	emote_key = "nod"
	grammatical_case = DATIVE
	sort_order = 120

/datum/interaction_action/bow
	label = "Отвесить поклон"
	description = "Почтительный поклон"
	category = "gesture"
	icon = "person-praying"
	emote_key = "bow"
	grammatical_case = DATIVE
	sort_order = 130

/datum/interaction_action/salute
	label = "Отдать честь"
	description = "Воинское приветствие"
	category = "gesture"
	icon = "star"
	emote_key = "salute"
	grammatical_case = DATIVE
	sort_order = 140

/datum/interaction_action/point
	label = "Указать пальцем"
	description = "Привлечь внимание к цели"
	category = "gesture"
	icon = "hand-point-up"
	emote_key = "point"
	skip_emote_gate = TRUE
	grammatical_case = ACCUSATIVE
	sort_order = 150

/datum/interaction_action/point/get_action_disabled_reason(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	if(!TIMER_COOLDOWN_FINISHED(user, "pointed_cooldown"))
		return "Перезарядка"
	return null

/datum/interaction_action/point/execute(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	if(!INCAPACITATED_IGNORING(user, INCAPABLE_RESTRAINTS) && user.usable_hands > 0 && !HAS_TRAIT(user, TRAIT_HANDS_BLOCKED))
		return user._pointed(target)
	return ..()

/datum/interaction_action/look
	label = "Посмотреть"
	description = "Бросить взгляд на персонажа"
	category = "gesture"
	icon = "eye"
	emote_key = "look"
	grammatical_case = ACCUSATIVE
	sort_order = 160

/datum/interaction_action/stare
	label = "Уставиться"
	description = "Пристально смотреть на цель"
	category = "gesture"
	icon = "eye"
	emote_key = "stare"
	grammatical_case = ACCUSATIVE
	sort_order = 170

/datum/interaction_action/shush
	label = "Призвать к тишине"
	description = "Жест «тише» в сторону цели"
	category = "gesture"
	icon = "comment-slash"
	emote_key = "shush"
	grammatical_case = ACCUSATIVE
	sort_order = 180

/datum/interaction_action/beckon
	label = "Подозвать"
	description = "Поманить жестом подойти ближе"
	category = "gesture"
	icon = "hand-peace"
	emote_key = "beckon"
	grammatical_case = ACCUSATIVE
	sort_order = 190

/datum/interaction_action/snap
	label = "Щёлкнуть пальцами"
	description = "Щёлкнуть пальцами в сторону цели"
	category = "gesture"
	icon = "hand-sparkles"
	emote_key = "snap"
	grammatical_case = GENITIVE
	sort_order = 200

/datum/interaction_action/thumbsup
	label = "Показать класс"
	description = "Одобрительный жест"
	category = "gesture"
	tone = "friendly"
	icon = "thumbs-up"
	emote_key = "thumbsup"
	grammatical_case = DATIVE
	sort_order = 210

/datum/interaction_action/thumbsdown
	label = "Не одобрить"
	description = "Опустить большой палец вниз"
	category = "gesture"
	icon = "thumbs-down"
	emote_key = "thumbsdown"
	grammatical_case = ACCUSATIVE
	sort_order = 220

/datum/interaction_action/frown
	label = "Нахмуриться"
	description = "Недовольно нахмуриться"
	category = "gesture"
	icon = "face-frown"
	emote_key = "frown"
	grammatical_case = ACCUSATIVE
	sort_order = 230

// --- Contact ---

/datum/interaction_action/handshake
	label = "Пожать руку"
	description = "Крепкое рукопожатие"
	category = "contact"
	tone = "friendly"
	icon = "handshake"
	contact = TRUE
	emote_key = "handshake"
	grammatical_case = DATIVE
	sort_order = 310

/datum/interaction_action/dap
	label = "Отбить кулачок"
	description = "Дружеский жест рукой"
	category = "contact"
	tone = "friendly"
	icon = "hand-fist"
	contact = TRUE
	emote_key = "dap"
	grammatical_case = DATIVE
	sort_order = 320

/datum/interaction_action/hand_item/high_five
	id = "high_five"
	label = "Дать пять"
	description = "Предложить хлопнуть по ладони"
	category = "contact"
	tone = "friendly"
	icon = "hands-clapping"
	contact = TRUE
	emote_key = "slap"
	grammatical_case = DATIVE
	sort_order = 330
	hand_item_type = /obj/item/hand_item/slapper
	blocks_while_offering = TRUE

/datum/interaction_action/hand_item/high_five/get_action_disabled_reason(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	. = ..()
	if(.)
		return
	if(target.incapacitated || !HAS_TRAIT(target, TRAIT_CAN_HOLD_ITEMS))
		return "Цель не может ответить"
	return null

/datum/interaction_action/hand_item/high_five/perform_hand_item(obj/item/hand_item/slapper/slapper, mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	user.give(target, slapper)
	return TRUE

/datum/interaction_action/hand_item/hand
	label = "Протянуть руку"
	description = "Помочь встать или повести за руку"
	category = "contact"
	icon = "handshake-angle"
	contact = TRUE
	emote_key = "hand"
	grammatical_case = DATIVE
	sort_order = 340
	hand_item_type = /obj/item/hand_item/hand
	blocks_while_offering = TRUE

/datum/interaction_action/hand_item/hand/get_action_disabled_reason(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	if(user.body_position == LYING_DOWN)
		return "Нельзя делать это лёжа"
	return ..()

/datum/interaction_action/hand_item/hand/perform_hand_item(obj/item/hand_item/hand/hand_item, mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	hand_item.on_offered(user, target)
	return TRUE

/datum/interaction_action/give
	id = "give"
	label = "Передать предмет"
	description = "Передать предмет из активной руки"
	category = "contact"
	icon = "gift"
	contact = TRUE
	grammatical_case = DATIVE
	sort_order = 350

/datum/interaction_action/give/get_action_disabled_reason(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	if(user.incapacitated)
		return "Нельзя передать сейчас"
	if(user.has_status_effect(/datum/status_effect/offering))
		return "Вы уже передаёте предмет"
	var/obj/item/held = user.get_active_held_item()
	if(!held || ((held.item_flags & ABSTRACT) && !HAS_TRAIT(held, TRAIT_BORG_GIVE) && !HAS_TRAIT(held, TRAIT_OFFERED_WHEN_PULLED) && !(held.item_flags & HAND_ITEM)))
		return "В активной руке нет предмета"
	if(target.incapacitated || !HAS_TRAIT(target, TRAIT_CAN_HOLD_ITEMS))
		return "Цель не может принять предмет"
	return null

/datum/interaction_action/give/execute(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	user.give(target)
	return TRUE

/datum/interaction_action/sniffle
	label = "Понюхать"
	description = "Принюхаться к персонажу"
	category = "contact"
	icon = "search"
	contact = TRUE
	emote_key = "sniffle"
	grammatical_case = ACCUSATIVE
	sort_order = 360

// --- Aggressive ---

/datum/interaction_action/glare
	label = "Сверлить взглядом"
	description = "Недружелюбный пристальный взгляд"
	category = "aggressive"
	tone = "aggressive"
	icon = "face-angry"
	emote_key = "glare"
	grammatical_case = ACCUSATIVE
	sort_order = 410

/datum/interaction_action/slit
	label = "Жест по горлу"
	description = "Угрожающе провести пальцем"
	category = "aggressive"
	tone = "aggressive"
	icon = "skull"
	emote_key = "slit"
	grammatical_case = ACCUSATIVE
	sort_order = 420

/datum/interaction_action/taunt
	label = "Дразнить"
	description = "Провокационная насмешка"
	category = "aggressive"
	tone = "aggressive"
	icon = "bullseye"
	emote_key = "taunt"
	grammatical_case = ACCUSATIVE
	sort_order = 430

/datum/interaction_action/crazy
	label = "Покрутить у виска"
	description = "Намекнуть на безумие цели"
	category = "aggressive"
	tone = "aggressive"
	icon = "face-angry"
	emote_key = "crazy"
	grammatical_case = ACCUSATIVE
	sort_order = 440

/datum/interaction_action/roar
	label = "Рыкнуть"
	description = "Грозно рыкнуть в сторону цели"
	category = "aggressive"
	tone = "aggressive"
	icon = "volume-high"
	emote_key = "roar"
	grammatical_case = ACCUSATIVE
	sort_order = 450

/datum/interaction_action/hiss
	label = "Зашипеть"
	description = "Предупреждающе зашипеть на цель"
	category = "aggressive"
	tone = "aggressive"
	icon = "fire"
	emote_key = "hiss"
	grammatical_case = ACCUSATIVE
	sort_order = 460

/datum/interaction_action/hand_item/slap
	label = "Дать пощёчину"
	description = "Ударить ладонью по цели"
	category = "aggressive"
	tone = "aggressive"
	icon = "bolt"
	contact = TRUE
	emote_key = "slap"
	grammatical_case = DATIVE
	sort_order = 470
	hand_item_type = /obj/item/hand_item/slapper

/datum/interaction_action/body_touch/tail_pull
	id = "tail_pull"
	label = "Дёрнуть за хвост"
	description = "Схватить цель за хвост"
	category = "aggressive"
	tone = "aggressive"
	icon = "cat"
	grammatical_case = GENITIVE
	sort_order = 480

/datum/interaction_action/body_touch/tail_pull/get_action_disabled_reason(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	. = ..()
	if(.)
		return
	if(!target.has_pullable_tail())
		return "У цели нет хвоста"
	return null

/datum/interaction_action/body_touch/tail_pull/execute(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	return target.do_tail_pull(user)

/datum/interaction_action/hand_item/noogie
	label = "Потереть костяшками"
	description = "Потереть макушку цели костяшками"
	category = "aggressive"
	tone = "aggressive"
	icon = "hand-fist"
	contact = TRUE
	emote_key = "noogie"
	grammatical_case = DATIVE
	sort_order = 490
	hand_item_type = /obj/item/hand_item/noogie
	require_usable_hand = FALSE

/datum/interaction_action/hand_item/noogie/get_action_disabled_reason(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	if(HAS_TRAIT(user, TRAIT_PACIFISM))
		return "Мешает пацифизм"
	. = ..()
	if(.)
		return
	if(user.pulling != target || user.grab_state < GRAB_AGGRESSIVE)
		return "Нужен агрессивный захват цели"
	if(user.get_stamina_loss() > 80)
		return "Слишком устали"
	var/obj/item/bodypart/head/head_part = target.get_bodypart(BODY_ZONE_HEAD)
	if(!head_part || !(head_part.biological_state & (BIO_FLESH | BIO_CHITIN)))
		return "Неподходящая голова цели"
	return null

/datum/interaction_action/hand_item/noogie/perform_hand_item(obj/item/hand_item/noogie/noogie_item, mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	INVOKE_ASYNC(GLOBAL_PROC, GLOBAL_PROC_REF(run_interaction_hand_attack), noogie_item, target, user)
	return TRUE

/datum/interaction_action/hand_item/shoesteal
	label = "Стянуть обувь"
	description = "Снять обувь цели из положения лёжа"
	category = "aggressive"
	tone = "aggressive"
	icon = "shoe-prints"
	contact = TRUE
	emote_key = "shoesteal"
	grammatical_case = GENITIVE
	sort_order = 500
	hand_item_type = /obj/item/hand_item/stealer
	require_usable_hand = FALSE

/datum/interaction_action/hand_item/shoesteal/get_action_disabled_reason(mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	. = ..()
	if(.)
		return
	if(user.body_position != LYING_DOWN)
		return "Нужно лежать на полу"
	if(!target.shoes)
		return "На цели нет обуви"
	return null

/datum/interaction_action/hand_item/shoesteal/perform_hand_item(obj/item/hand_item/stealer/stealer_item, mob/living/carbon/human/user, mob/living/carbon/human/target, adjacent)
	INVOKE_ASYNC(GLOBAL_PROC, GLOBAL_PROC_REF(run_interaction_hand_attack), stealer_item, target, user)
	return TRUE

// --- Species (automatically filtered by user's species/anatomy via is_eligible_for_user) ---

/datum/interaction_action/species
	abstract_type = /datum/interaction_action/species
	category = "species"
	tone = "species"
	sort_order = 600

/datum/interaction_action/species/purr_t
	label = "Мурлыкать"
	description = "Мурлыкать в сторону цели"
	icon = "cat"
	emote_key = "purr_t"

/datum/interaction_action/species/pur
	label = "Кратко муркнуть"
	description = "Короткое кошачье мурчание"
	icon = "cat"
	emote_key = "pur"

/datum/interaction_action/species/purrr
	label = "Длительно мурлыкать"
	description = "Протяжное кошачье мурчание"
	icon = "cat"
	emote_key = "purrr"

/datum/interaction_action/species/meow_t
	label = "Мяукнуть"
	description = "Мяукнуть в сторону цели"
	icon = "cat"
	emote_key = "meow_t"

/datum/interaction_action/species/mow
	label = "Раздражённо мяукнуть"
	description = "Недовольно мяукнуть на цель"
	icon = "cat"
	emote_key = "mow"

/datum/interaction_action/species/hiss_t
	label = "Зашипеть по-кошачьи"
	description = "Кошачье шипение на цель"
	icon = "fire"
	emote_key = "hiss_t"

/datum/interaction_action/species/howl
	label = "Завыть"
	description = "Завыть в сторону цели"
	icon = "dog"
	emote_key = "howl"

/datum/interaction_action/species/growl
	label = "Зарычать"
	description = "Предупреждающе зарычать на цель"
	icon = "dog"
	emote_key = "growl"

/datum/interaction_action/species/purr
	label = "Мурчать"
	description = "Мурчать в сторону цели"
	icon = "paw"
	emote_key = "purr"

/datum/interaction_action/species/bark
	label = "Гавкнуть"
	description = "Гавкнуть в сторону цели"
	icon = "dog"
	emote_key = "bark"

/datum/interaction_action/species/wbark
	label = "Дважды гавкнуть"
	description = "Двойной лай в сторону цели"
	icon = "dog"
	emote_key = "wbark"

/datum/interaction_action/species/warble
	label = "Издать трель"
	description = "Трель в сторону цели"
	icon = "frog"
	emote_key = "warble"

/datum/interaction_action/species/melodicwarble
	label = "Мелодичная трель"
	description = "Мелодично затрелить на цель"
	icon = "frog"
	emote_key = "melodicwarble"

/datum/interaction_action/species/croak
	label = "Квакнуть"
	description = "Квакнуть на цель"
	icon = "frog"
	emote_key = "croak"

/datum/interaction_action/species/croak_anger
	label = "Гневно квакнуть"
	description = "Сердито квакнуть на цель"
	icon = "frog"
	emote_key = "croak_anger"

/datum/interaction_action/species/quill
	label = "Шелестеть перьями"
	description = "Зашелестеть перьями на цель"
	icon = "crow"
	emote_key = "quill"

/datum/interaction_action/species/click
	label = "Щёлкнуть клювом"
	description = "Щёлкнуть клювом на цель"
	icon = "crow"
	emote_key = "click"

/datum/interaction_action/species/beep
	label = "Бипнуть"
	description = "Электронный сигнал цели"
	icon = "robot"
	emote_key = "beep"

/datum/interaction_action/species/buzz
	label = "Жужжать"
	description = "Недовольное жужжание на цель"
	icon = "microchip"
	emote_key = "buzz"

/datum/interaction_action/species/ping
	label = "Сигналить"
	description = "Короткий пинг в сторону цели"
	icon = "robot"
	emote_key = "ping"

/datum/interaction_action/species/boop
	label = "Бупнуть"
	description = "Игривый электронный буп"
	icon = "microchip"
	emote_key = "boop"

/datum/interaction_action/species/yes
	label = "Положительный сигнал"
	description = "Подтверждающий синтетический тон"
	icon = "check"
	emote_key = "yes"

/datum/interaction_action/species/no
	label = "Отрицательный сигнал"
	description = "Отказывающий синтетический тон"
	icon = "times"
	emote_key = "no"

/// Returns target's visible name without leaking hidden identity, declining unknown label cleanly.
/proc/get_interaction_target_label(mob/living/carbon/human/target, grammatical_case = ACCUSATIVE)
	if(target.is_face_obscured() || HAS_TRAIT(target, TRAIT_UNKNOWN_APPEARANCE))
		switch(grammatical_case)
			if(GENITIVE, ACCUSATIVE)
				return "Неизвестного"
			if(DATIVE)
				return "Неизвестному"
			else
				return "Неизвестный"
	return target.get_visible_name(add_id_name = FALSE)

/// Comparator ordering interaction panel actions by sort_order ascending.
/proc/cmp_interaction_action_asc(datum/interaction_action/left, datum/interaction_action/right)
	return left.sort_order - right.sort_order

/// Builds and returns the cached ordered catalog assembled from valid /datum/interaction_action subtypes.
/proc/get_interaction_panel_catalog()
	var/static/list/catalog
	if(!catalog)
		catalog = list()
		for(var/datum/interaction_action/action_type as anything in valid_subtypesof(/datum/interaction_action))
			catalog += new action_type
		sortTim(catalog, GLOBAL_PROC_REF(cmp_interaction_action_asc))
	return catalog

/// Returns a /datum/interaction_action by id using an O(1) cached associative lookup.
/proc/get_interaction_panel_action(action_id)
	var/static/list/lookup
	if(!lookup)
		lookup = list()
		for(var/datum/interaction_action/entry as anything in get_interaction_panel_catalog())
			lookup[entry.id] = entry
	return lookup[action_id]
