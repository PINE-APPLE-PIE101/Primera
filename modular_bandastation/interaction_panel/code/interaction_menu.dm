GLOBAL_DATUM_INIT(interaction_panel_state, /datum/ui_state/interaction_panel_state, new)

/// Checks turf residency, Chebyshev range <= world.view, and mob-only BYOND line of sight.
/proc/can_interaction_reach_target(mob/living/carbon/human/user, mob/living/carbon/human/target)
	if(QDELETED(user) || QDELETED(target) || user == target)
		return FALSE
	if(!isturf(user.loc) || !isturf(target.loc))
		return FALSE
	if(user.z != target.z || get_dist(user, target) > world.view)
		return FALSE
	return (user in viewers(world.view, target))

/datum/ui_state/interaction_panel_state/can_use_topic(datum/interaction_menu/menu, mob/user)
	if(!ishuman(user) || IS_UNCONSCIOUS_OR_CRIT(user) || HAS_TRAIT(user, TRAIT_LESSER_HUMANOID))
		return UI_CLOSE
	if(!istype(menu) || menu.owner_ref?.resolve() != user)
		return UI_CLOSE
	var/mob/living/carbon/human/target = menu.target_ref?.resolve()
	if(!istype(target) || HAS_TRAIT(target, TRAIT_LESSER_HUMANOID))
		return UI_CLOSE
	if(!can_interaction_reach_target(user, target))
		return UI_CLOSE
	return UI_INTERACTIVE

/// Per-player TGUI controller for the character interaction menu.
/datum/interaction_menu
	/// Weakref to the owning human player.
	var/datum/weakref/owner_ref
	/// Weakref to the currently inspected humanoid target.
	var/datum/weakref/target_ref
	/// Last species datum type sent in ui_static_data, used to refresh species actions on change.
	var/last_species_type
	/// Fallback auto-close state when the user has no preferences datum.
	var/auto_close = TRUE
	/// Fallback ordered list of favorited action IDs when the user has no preferences datum.
	var/list/favorites = list("wave", "hug", "handshake")
	/// Tracks player preference edits deferred to ui_close to rate-limit synchronous JSON writes.
	var/dirty_prefs = FALSE
	/// Cooldown throttling disk writes during rapid toggle/favorite clicks.
	COOLDOWN_DECLARE(save_cooldown)

/datum/interaction_menu/New(mob/living/carbon/human/owner)
	owner_ref = WEAKREF(owner)
	sync_preferences(owner)

/datum/interaction_menu/Destroy()
	if(dirty_prefs)
		dirty_prefs = FALSE
		get_user_prefs(owner_ref?.resolve())?.save_preferences()
	owner_ref = null
	target_ref = null
	favorites = null
	return ..()

/// Returns the persistent preferences datum for user when backed by a client or test mock client.
/datum/interaction_menu/proc/get_user_prefs(mob/living/carbon/human/user)
	RETURN_TYPE(/datum/preferences)
	var/client/viewer = user ? GET_CLIENT(user) : null
	return viewer?.prefs

/// Syncs fallback menu preferences from the user's persistent client preferences when present.
/datum/interaction_menu/proc/sync_preferences(mob/living/carbon/human/user)
	var/datum/preferences/prefs = get_user_prefs(user)
	if(!prefs)
		return
	auto_close = !!prefs.read_preference(/datum/preference/toggle/interaction_auto_close)
	var/list/saved_favorites = prefs.read_preference(/datum/preference/interaction_favorites)
	favorites = islist(saved_favorites) ? saved_favorites.Copy() : list()

/// Persists preference edits immediately outside cooldown, or defers disk flush until ui_close.
/datum/interaction_menu/proc/mark_preferences_dirty(mob/living/carbon/human/user)
	var/datum/preferences/prefs = get_user_prefs(user)
	if(!prefs)
		return
	if(COOLDOWN_FINISHED(src, save_cooldown))
		prefs.save_preferences()
		COOLDOWN_START(src, save_cooldown, 2 SECONDS)
		dirty_prefs = FALSE
		return
	dirty_prefs = TRUE

/datum/interaction_menu/ui_close(mob/user)
	if(dirty_prefs)
		dirty_prefs = FALSE
		get_user_prefs(user || owner_ref?.resolve())?.save_preferences()
	return ..()

/// Retargets the panel onto target and opens or refreshes the pooled TGUI window.
/datum/interaction_menu/proc/open_for_target(mob/living/carbon/human/owner, mob/living/carbon/human/target)
	owner_ref = WEAKREF(owner)
	target_ref = WEAKREF(target)
	sync_preferences(owner)
	ui_interact(owner)

/datum/interaction_menu/ui_interact(mob/user, datum/tgui/ui)
	var/mob/living/carbon/human/human_user = user
	if(!istype(human_user))
		return
	var/existing_ui = !isnull(ui)
	ui = SStgui.try_update_ui(human_user, src, ui)
	if(!ui)
		if(existing_ui)
			return
		ui = new(human_user, src, "InteractionPanel")
		ui.open()
	else if(human_user.dna?.species?.type != last_species_type)
		update_static_data(human_user, ui)

/datum/interaction_menu/ui_state(mob/user)
	return GLOB.interaction_panel_state

/datum/interaction_menu/ui_static_data(mob/user)
	var/mob/living/carbon/human/human_user = user
	if(!istype(human_user))
		return list("actions" = list())

	var/list/eligible = list()
	for(var/datum/interaction_action/entry as anything in get_interaction_panel_catalog())
		if(entry.is_eligible_for_user(human_user))
			eligible += list(entry.ui_entry)

	last_species_type = human_user.dna?.species?.type
	return list("actions" = eligible)

/datum/interaction_menu/ui_data(mob/user)
	var/mob/living/carbon/human/human_user = user
	var/mob/living/carbon/human/target = target_ref?.resolve()
	if(!istype(human_user) || QDELETED(target))
		return list()

	var/obscured = target.is_face_obscured() || HAS_TRAIT(target, TRAIT_UNKNOWN_APPEARANCE)
	var/adjacent = isturf(human_user.loc) && isturf(target.loc) && human_user.Adjacent(target)
	var/list/disabled_reasons = list()

	for(var/datum/interaction_action/entry as anything in get_interaction_panel_catalog())
		if(!entry.emote_key || entry.skip_emote_gate)
			var/reason = entry.get_disabled_reason(human_user, target, adjacent)
			if(reason)
				disabled_reasons[entry.id] = reason
			continue

		// Resolve base eligibility first so wrong-species emotes exit in one lookup per tick.
		var/datum/emote/eligible_emote = get_available_emote(human_user, entry.emote_key, status_check = FALSE, intentional = FALSE)
		if(!eligible_emote)
			continue

		if(entry.contact && !adjacent)
			disabled_reasons[entry.id] = "Нужно подойти вплотную"
			continue

		var/datum/emote/runnable_emote
		if(eligible_emote.can_run_emote(human_user, status_check = TRUE, intentional = FALSE))
			runnable_emote = eligible_emote
		else if(length(GLOB.emote_list[entry.emote_key]) > 1)
			runnable_emote = get_available_emote(human_user, entry.emote_key, status_check = TRUE, intentional = FALSE)

		if(!runnable_emote)
			disabled_reasons[entry.id] = "Недоступно в текущем состоянии"
			continue

		if(human_user.emotes_used && (human_user.emotes_used[runnable_emote] + runnable_emote.cooldown > world.time))
			disabled_reasons[entry.id] = "Перезарядка"
			continue

		var/action_reason = entry.get_action_disabled_reason(human_user, target, adjacent)
		if(action_reason)
			disabled_reasons[entry.id] = action_reason

	var/datum/preferences/prefs = get_user_prefs(human_user)
	var/current_auto_close = prefs ? !!prefs.read_preference(/datum/preference/toggle/interaction_auto_close) : auto_close
	var/list/current_favorites = prefs ? prefs.read_preference(/datum/preference/interaction_favorites) : favorites

	return list(
		"target_name" = target.get_visible_name(add_id_name = FALSE),
		"target_obscured" = obscured,
		"target_species" = obscured ? null : (target.dna?.species?.name || "Человек"),
		"adjacent" = adjacent,
		"distance" = get_dist(human_user, target),
		"user_species" = human_user.dna?.species?.name || "Человек",
		"auto_close" = current_auto_close,
		"favorites" = current_favorites,
		"disabled_reasons" = disabled_reasons,
	)

/datum/interaction_menu/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	var/mob/living/carbon/human/human_user = ui.user
	if(!istype(human_user) || owner_ref?.resolve() != human_user || IS_UNCONSCIOUS_OR_CRIT(human_user) || HAS_TRAIT(human_user, TRAIT_LESSER_HUMANOID))
		return FALSE

	var/datum/preferences/prefs = get_user_prefs(human_user)
	switch(action)
		if("toggle_auto_close")
			var/current_auto_close = prefs ? !!prefs.read_preference(/datum/preference/toggle/interaction_auto_close) : auto_close
			var/next_value = ("enabled" in params) ? !!params["enabled"] : !current_auto_close
			if(next_value == current_auto_close)
				return FALSE
			auto_close = next_value
			if(prefs)
				var/datum/preference/auto_close_pref = GLOB.preference_entries[/datum/preference/toggle/interaction_auto_close]
				if(prefs.write_preference(auto_close_pref, next_value))
					mark_preferences_dirty(human_user)
			return TRUE

		if("toggle_favorite")
			var/action_id = params["id"]
			if(!get_interaction_panel_action(action_id))
				return FALSE
			var/list/source_favorites = prefs ? prefs.read_preference(/datum/preference/interaction_favorites) : favorites
			var/list/next_favorites = islist(source_favorites) ? source_favorites.Copy() : list()
			if(action_id in next_favorites)
				next_favorites -= action_id
			else if(length(next_favorites) < INTERACTION_MAX_FAVORITES)
				next_favorites += action_id
			else
				return FALSE
			favorites = next_favorites.Copy()
			if(prefs)
				var/datum/preference/favorites_pref = GLOB.preference_entries[/datum/preference/interaction_favorites]
				if(prefs.write_preference(favorites_pref, next_favorites))
					mark_preferences_dirty(human_user)
			return TRUE

		if("interact")
			var/datum/interaction_action/entry = get_interaction_panel_action(params["id"])
			var/mob/living/carbon/human/target = target_ref?.resolve()
			if(!entry || QDELETED(target) || HAS_TRAIT(target, TRAIT_LESSER_HUMANOID))
				return FALSE
			if(!can_interaction_reach_target(human_user, target))
				return FALSE
			var/adjacent = isturf(human_user.loc) && isturf(target.loc) && human_user.Adjacent(target)
			if(!entry.is_eligible_for_user(human_user) || entry.get_disabled_reason(human_user, target, adjacent))
				return FALSE
			var/executed = entry.execute(human_user, target, adjacent)
			var/should_close = prefs ? !!prefs.read_preference(/datum/preference/toggle/interaction_auto_close) : auto_close
			if(executed && should_close && !QDELETED(ui))
				ui.close()
			return TRUE

	return FALSE
