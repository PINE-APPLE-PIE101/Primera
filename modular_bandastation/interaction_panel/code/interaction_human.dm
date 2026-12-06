/// Persists InteractionPanel auto-close preference per player across rounds.
/datum/preference/toggle/interaction_auto_close
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_PLAYER
	savefile_key = "interaction_auto_close"
	default_value = TRUE

/// Persists favorited InteractionPanel action IDs per player across rounds.
/datum/preference/interaction_favorites
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_PLAYER
	savefile_key = "interaction_favorites"
	can_randomize = FALSE
	should_update_preview = FALSE

/datum/preference/interaction_favorites/create_default_value()
	return list("wave", "hug", "handshake")

/datum/preference/interaction_favorites/serialize(list/input)
	return islist(input) ? input.Copy() : list()

/datum/preference/interaction_favorites/deserialize(input, datum/preferences/preferences)
	if(!islist(input))
		return null
	var/list/sanitized = list()
	for(var/action_id in input)
		if(!istext(action_id) || !isnull(input[action_id]) || !get_interaction_panel_action(action_id))
			continue
		sanitized |= action_id
		if(length(sanitized) >= INTERACTION_MAX_FAVORITES)
			break
	return sanitized

/datum/preference/interaction_favorites/is_valid(value, datum/preferences/preferences)
	if(!islist(value) || length(value) > INTERACTION_MAX_FAVORITES)
		return FALSE
	for(var/action_id in value)
		if(!istext(action_id) || !isnull(value[action_id]) || !get_interaction_panel_action(action_id))
			return FALSE
	return TRUE

/mob/living/carbon/human
	/// Lazily created interaction menu controller for dragging self onto another human.
	var/datum/interaction_menu/interaction_menu

/mob/living/carbon/human/Initialize(mapload, datum/species/species)
	. = ..()
	RegisterSignal(src, COMSIG_MOUSEDROP_ONTO, PROC_REF(on_interaction_mousedrop))

/mob/living/carbon/human/Destroy()
	QDEL_NULL(interaction_menu)
	return ..()

/// Opens the character interaction panel when dragging self onto another humanoid in view.
/mob/living/carbon/human/proc/on_interaction_mousedrop(atom/source, atom/over, mob/user)
	SIGNAL_HANDLER

	if(user != src || IS_UNCONSCIOUS_OR_CRIT(user) || HAS_TRAIT(user, TRAIT_LESSER_HUMANOID))
		return NONE
	if(!ishuman(over) || over == src)
		return NONE
	var/mob/living/carbon/human/target = over
	if(HAS_TRAIT(target, TRAIT_LESSER_HUMANOID) || target.can_piggyback(user))
		return NONE
	if(!can_interaction_reach_target(src, target))
		return NONE

	if(!interaction_menu)
		interaction_menu = new(src)
	INVOKE_ASYNC(interaction_menu, TYPE_PROC_REF(/datum/interaction_menu, open_for_target), src, target)
	return COMPONENT_CANCEL_MOUSEDROP_ONTO

#undef INTERACTION_MAX_FAVORITES
