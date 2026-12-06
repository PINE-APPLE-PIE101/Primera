/obj/item/mod/module/spider_clan/chameleon
	name = "Хамелеон"
	desc = "Выберите человека, чтобы записать его внешность, голос и должность на ID. Выберите себя, чтобы включить или снять маскировку. Для проекции ID нужен свободный слот. Удар разрушает проекцию."
	icon_state = "chameleon"
	module_type = MODULE_ACTIVE
	cooldown_time = 2 SECONDS
	/// Keep only a visual snapshot, so the disguise survives the disappearance of its subject.
	var/datum/icon_snapshot/spider_clan/snapshot
	var/image/projection
	var/obj/item/card/id/advanced/ninja_projection/projected_id

/obj/item/mod/module/spider_clan/chameleon/Destroy()
	. = ..()
	QDEL_NULL(snapshot)

/obj/item/mod/module/spider_clan/chameleon/on_select_use(atom/target)
	var/mob/living/carbon/human/ninja = mod.wearer
	if(!ishuman(target) || !(target in view(ninja)) || !..())
		return FALSE
	if(projection)
		clear_disguise()
		return TRUE
	if(target == ninja && !snapshot)
		balloon_alert(ninja, "нет образца!")
		return FALSE
	balloon_alert(ninja, target == ninja ? "маскировка..." : "сканирование...")
	if(!do_after(ninja, 2 SECONDS, target = ninja) || !active || mod?.wearer != ninja || !mod.active || QDELETED(target) || !(target in view(ninja)))
		return FALSE
	if(target != ninja)
		var/mob/living/carbon/human/model = target
		QDEL_NULL(snapshot)
		snapshot = new(model, ninja)
		to_chat(ninja, span_notice("Сохранён образ: [snapshot.name]."))
		return TRUE
	projection = image(snapshot.icon, ninja, snapshot.icon_state, dir = ninja.dir)
	projection.overlays = snapshot.overlays.Copy()
	projection.override = TRUE
	ninja.add_alt_appearance(/datum/atom_hud/alternate_appearance/basic/everyone, REF(src), projection)
	if(!ninja.wear_id && snapshot.id_hud_state)
		projected_id = new(ninja.drop_location())
		projected_id.registered_name = snapshot.id_name
		projected_id.assignment = snapshot.assignment
		projected_id.trim_assignment_override = snapshot.rank
		projected_id.projected_hud_icon = snapshot.id_hud_icon
		projected_id.sechud_icon_state_override = snapshot.id_hud_state
		projected_id.update_label()
		if(!ninja.equip_to_slot_if_possible(projected_id, ITEM_SLOT_ID))
			QDEL_NULL(projected_id)
	RegisterSignals(ninja, list(COMSIG_HUMAN_GET_VISIBLE_NAME, COMSIG_HUMAN_GET_FORCED_NAME), PROC_REF(use_alias))
	RegisterSignal(ninja, COMSIG_ATOM_EXAMINE, PROC_REF(examine_projection))
	RegisterSignal(ninja, COMSIG_ATOM_DIR_CHANGE, PROC_REF(turn_projection))
	RegisterSignal(ninja, COMSIG_MOB_AFTER_APPLY_DAMAGE, PROC_REF(break_disguise))
	RegisterSignal(ninja, COMSIG_MOB_ITEM_ATTACK, PROC_REF(break_disguise))
	RegisterSignal(ninja, COMSIG_LIVING_UNARMED_ATTACK, PROC_REF(on_unarmed_attack))
	ADD_TRAIT(ninja, TRAIT_VOICE_MATCHES_ID, REF(src))
	active_power_cost = DEFAULT_CHARGE_DRAIN * 2
	ninja.update_visible_name()
	return TRUE

/obj/item/mod/module/spider_clan/chameleon/proc/use_alias(datum/source, list/identity)
	SIGNAL_HANDLER
	if(!identity[VISIBLE_NAME_FORCED])
		identity[VISIBLE_NAME_FACE] = snapshot.name
		identity[VISIBLE_NAME_ID] = ""
		identity[VISIBLE_NAME_FORCED] = TRUE

/obj/item/mod/module/spider_clan/chameleon/proc/examine_projection(mob/living/carbon/human/source, mob/viewer, list/examine_list)
	SIGNAL_HANDLER
	if(isobserver(viewer))
		return
	examine_list.Cut()
	examine_list += snapshot.clothing
	examine_list += source.get_hud_examine_info(viewer)

/obj/item/mod/module/spider_clan/chameleon/proc/turn_projection(datum/source, old_dir, new_dir)
	SIGNAL_HANDLER
	projection.dir = new_dir

/obj/item/mod/module/spider_clan/chameleon/proc/on_unarmed_attack(datum/source, atom/target)
	SIGNAL_HANDLER
	if(isliving(target))
		clear_disguise()

/obj/item/mod/module/spider_clan/chameleon/proc/break_disguise(datum/source)
	SIGNAL_HANDLER
	clear_disguise()

/obj/item/mod/module/spider_clan/chameleon/on_deactivation(mob/activator, display_message = TRUE, deleting = FALSE)
	clear_disguise()

/obj/item/mod/module/spider_clan/chameleon/proc/clear_disguise()
	if(!projection)
		return
	var/mob/living/carbon/human/ninja = mod.wearer
	UnregisterSignal(ninja, list(COMSIG_HUMAN_GET_VISIBLE_NAME, COMSIG_HUMAN_GET_FORCED_NAME, COMSIG_ATOM_EXAMINE, COMSIG_ATOM_DIR_CHANGE, COMSIG_MOB_AFTER_APPLY_DAMAGE, COMSIG_MOB_ITEM_ATTACK, COMSIG_LIVING_UNARMED_ATTACK))
	ninja.remove_alt_appearance(REF(src))
	QDEL_NULL(projection)
	QDEL_NULL(projected_id)
	REMOVE_TRAIT(ninja, TRAIT_VOICE_MATCHES_ID, REF(src))
	active_power_cost = 0
	ninja.update_ID_card()

/datum/icon_snapshot/spider_clan
	var/list/clothing = list()
	var/id_name
	var/assignment
	var/rank
	var/id_hud_icon
	var/id_hud_state

/datum/icon_snapshot/spider_clan/New(mob/living/carbon/human/model, mob/living/scanner)
	name = model.get_visible_name(add_id_name = FALSE)
	icon = model.icon
	icon_state = model.icon_state
	overlays = model.get_overlays_copy(list(HANDS_LAYER))
	if(HAS_TRAIT(model, TRAIT_UNKNOWN_APPEARANCE))
		clothing += span_warning("Вам сложно разглядеть какие-либо детали...")
		return
	for(var/line in model.get_clothing_examine_info(scanner))
		// Links and item images belong to the scanned body and its examiner.
		clothing += GLOB.html_tags.Replace(line, "")
	var/obj/item/card/id/card = model.wear_id?.GetID()
	if(card)
		id_name = card.registered_name
		assignment = card.assignment
		rank = card.get_trim_assignment()
		id_hud_icon = card.get_trim_sechud_icon()
		id_hud_state = card.get_trim_sechud_icon_state()

/obj/item/card/id/advanced/ninja_projection
	name = "голографическая ID-карта"
	desc = "Проекция удостоверения личности клана Паука."
	trim_changeable = FALSE
	var/projected_hud_icon

/obj/item/card/id/advanced/ninja_projection/Initialize(mapload)
	item_flags |= DROPDEL
	. = ..()
	ADD_TRAIT(src, TRAIT_NODROP, INNATE_TRAIT)

/obj/item/card/id/advanced/ninja_projection/get_trim_sechud_icon()
	return projected_hud_icon || ..()

/obj/item/card/id/advanced/ninja_projection/GetAccess()
	return list()
