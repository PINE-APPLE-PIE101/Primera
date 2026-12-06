/datum/unit_test/interaction_panel
	var/last_emote_key
	var/last_emote_params
	var/emoted_count = 0

/datum/unit_test/interaction_panel/Run()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/monkey = allocate(/mob/living/carbon/human/species/monkey)

	user.forceMove(run_loc_floor_bottom_left)
	target.forceMove(locate(run_loc_floor_bottom_left.x + 3, run_loc_floor_bottom_left.y, run_loc_floor_bottom_left.z))
	monkey.forceMove(locate(run_loc_floor_bottom_left.x + 1, run_loc_floor_bottom_left.y, run_loc_floor_bottom_left.z))

	var/mob/old_usr = usr
	usr = user

	// Lesser humanoids are ignored.
	SEND_SIGNAL(user, COMSIG_MOUSEDROP_ONTO, monkey, user)
	TEST_ASSERT_NULL(user.interaction_menu, "Interaction panel must not open for lesser humanoids.")

	// Dragging self onto another humanoid in view opens and targets the menu even at range > 1.
	SEND_SIGNAL(user, COMSIG_MOUSEDROP_ONTO, target, user)
	TEST_ASSERT_NOTNULL(user.interaction_menu, "Interaction panel did not open on MouseDrop onto humanoid target.")
	TEST_ASSERT_EQUAL(user.interaction_menu.target_ref?.resolve(), target, "Interaction panel tracked the wrong target.")
	TEST_ASSERT_EQUAL(GLOB.interaction_panel_state.can_use_topic(user.interaction_menu, user), UI_INTERACTIVE, "Panel state should be interactive while target is in view.")

	// Piggyback priority: when target is aggressively grabbing user adjacent, panel must NOT intercept MouseDrop.
	var/datum/interaction_menu/menu = user.interaction_menu
	menu.target_ref = null
	target.forceMove(locate(run_loc_floor_bottom_left.x + 1, run_loc_floor_bottom_left.y, run_loc_floor_bottom_left.z))
	target.start_pulling(user, supress_message = TRUE)
	target.setGrabState(GRAB_AGGRESSIVE)
	TEST_ASSERT(target.can_piggyback(user), "Setup error: target should be able to piggyback user.")
	SEND_SIGNAL(user, COMSIG_MOUSEDROP_ONTO, target, user)
	TEST_ASSERT_NULL(menu.target_ref?.resolve(), "Interaction panel intercepted MouseDrop while target can piggyback user.")
	target.stop_pulling()

	// Move back out of adjacent range for ranged/contact & static_data checks.
	target.forceMove(locate(run_loc_floor_bottom_left.x + 3, run_loc_floor_bottom_left.y, run_loc_floor_bottom_left.z))
	SEND_SIGNAL(user, COMSIG_MOUSEDROP_ONTO, target, user)

	// Static data filters species emotes to user's species.
	var/list/seen_ids = list()
	for(var/datum/interaction_action/entry as anything in get_interaction_panel_catalog())
		TEST_ASSERT(istext(entry.id) && length(entry.id), "Catalog action [entry.type] missing id.")
		TEST_ASSERT(!(entry.id in seen_ids), "Duplicate interaction catalog id '[entry.id]'.")
		seen_ids[entry.id] = TRUE
		TEST_ASSERT(istext(entry.label) && istext(entry.category) && istext(entry.icon), "Catalog action '[entry.id]' missing required UI metadata.")

	var/list/static_payload = menu.ui_static_data(user)
	var/list/human_ids = list()
	for(var/list/entry as anything in static_payload["actions"])
		human_ids += entry["id"]
	TEST_ASSERT("wave" in human_ids, "Human static catalog missing 'wave'.")
	TEST_ASSERT("hug" in human_ids, "Human static catalog missing 'hug'.")
	TEST_ASSERT(!("purr_t" in human_ids), "Human static catalog must not expose Tajaran emote 'purr_t'.")

	// Dynamic data disables contact actions at distance > 1 and obscures masked real_name.
	var/obj/item/clothing/mask/gas/mask = new(target)
	target.equip_to_slot_or_del(mask, ITEM_SLOT_MASK)
	TEST_ASSERT(target.is_face_obscured(), "Setup error: target face should be obscured by gas mask.")

	var/list/data_payload = menu.ui_data(user)
	TEST_ASSERT_EQUAL(data_payload["adjacent"], FALSE, "Expected non-adjacent state at 3 tiles distance.")
	TEST_ASSERT_EQUAL(data_payload["target_obscured"], TRUE, "Expected target_obscured for masked character.")
	TEST_ASSERT_EQUAL(data_payload["target_name"], "Неизвестный", "Masked target leaked real_name instead of Неизвестный.")
	TEST_ASSERT_NULL(data_payload["target_species"], "Masked target should not expose target_species.")
	TEST_ASSERT_NOTNULL(data_payload["disabled_reasons"]["hug"], "Contact emote 'hug' must be disabled out of adjacent range.")

	// Server-side masked declension uses expected cases without leaking identity.
	TEST_ASSERT_EQUAL(get_interaction_target_label(target, DATIVE), "Неизвестному", "Wrong dative label for masked target.")
	TEST_ASSERT_EQUAL(get_interaction_target_label(target, ACCUSATIVE), "Неизвестного", "Wrong accusative label for masked target.")

	// Verify contact action refuses range and ranged emote dispatches cleanly with target name.
	var/datum/interaction_action/hug_action = get_interaction_panel_action("hug")
	var/datum/interaction_action/wave_action = get_interaction_panel_action("wave")
	TEST_ASSERT_NOTNULL(hug_action.get_disabled_reason(user, target, FALSE), "Hug must report disabled reason at distance.")
	TEST_ASSERT_NULL(wave_action.get_disabled_reason(user, target, FALSE), "Wave should be allowed at distance.")

	RegisterSignal(user, COMSIG_MOB_EMOTE, PROC_REF(on_emote))
	TEST_ASSERT(wave_action.execute(user, target, FALSE), "Wave execution failed.")
	TEST_ASSERT_EQUAL(emoted_count, 1, "Wave did not emit COMSIG_MOB_EMOTE.")
	TEST_ASSERT_EQUAL(last_emote_key, "wave", "Wrong emote key dispatched.")
	TEST_ASSERT_EQUAL(last_emote_params, "Неизвестному", "Wave passed wrong declined target param.")

	// Emotes without message_param (e.g., cat purr from TRAIT_CAT_EMOTES_ALLOWED) must not pass raw target name as msg.
	ADD_TRAIT(user, TRAIT_CAT_EMOTES_ALLOWED, INNATE_TRAIT)
	var/datum/interaction_action/purr_action = get_interaction_panel_action("purr")
	TEST_ASSERT(purr_action.is_eligible_for_user(user), "Cat-trait user should see purr.")
	TEST_ASSERT(purr_action.execute(user, target, FALSE), "Purr execution failed.")
	TEST_ASSERT_NULL(last_emote_params, "Emote without message_param received target name as raw message.")
	REMOVE_TRAIT(user, TRAIT_CAT_EMOTES_ALLOWED, INNATE_TRAIT)

	// Point respects hands and masked identity both free-handed and while restrained.
	var/datum/interaction_action/point_action = get_interaction_panel_action("point")
	TEST_ASSERT_NULL(point_action.get_action_disabled_reason(user, target, FALSE), "Free-handed point should not be disabled.")

	// Verify ui_data stays fresh across temporary state changes without leaking ineligible species actions.
	target.forceMove(get_step(user, EAST))
	ADD_TRAIT(user, TRAIT_HANDS_BLOCKED, INNATE_TRAIT)
	var/list/blocked_payload = menu.ui_data(user)
	TEST_ASSERT_EQUAL(blocked_payload["disabled_reasons"]["kiss"], "Нужна свободная рука", "An adjacent kiss must report the blocked hand.")
	TEST_ASSERT_NULL(blocked_payload["disabled_reasons"]["purr_t"], "Ineligible species emote leaked into ui_data disabled_reasons.")
	REMOVE_TRAIT(user, TRAIT_HANDS_BLOCKED, INNATE_TRAIT)
	var/list/unblocked_payload = menu.ui_data(user)
	TEST_ASSERT_NULL(unblocked_payload["disabled_reasons"]["kiss"], "The adjacent kiss stayed blocked after freeing the hands.")
	TEST_ASSERT_NULL(unblocked_payload["disabled_reasons"]["smile"], "Unblocked ranged emote unexpectedly disabled in ui_data.")

	// Ownership and non-turf container boundaries must isolate the panel.
	var/mob/living/carbon/human/stranger = allocate(/mob/living/carbon/human/consistent)
	stranger.forceMove(target.loc)
	TEST_ASSERT_EQUAL(GLOB.interaction_panel_state.can_use_topic(menu, stranger), UI_CLOSE, "Non-owner human passed interaction_panel_state check.")

	var/obj/structure/closet/locker = allocate(/obj/structure/closet, target.loc)
	target.forceMove(locker)
	TEST_ASSERT_EQUAL(GLOB.interaction_panel_state.can_use_topic(menu, user), UI_CLOSE, "Containerized target stayed interactive in interaction_panel_state.")
	target.forceMove(locker.loc)
	TEST_ASSERT_EQUAL(GLOB.interaction_panel_state.can_use_topic(menu, user), UI_INTERACTIVE, "Target returned to turf should be interactive again.")

	// Kiss requires stepping aside when sharing the exact same tile (on_offered uses orange(1)), and allows dist 1.
	var/datum/interaction_action/kiss_action = get_interaction_panel_action("kiss")
	target.forceMove(user.loc)
	TEST_ASSERT_EQUAL(kiss_action.get_disabled_reason(user, target, TRUE), "Отойдите на шаг от цели", "Same-tile kiss must require stepping aside.")
	target.forceMove(locate(user.x + 1, user.y, user.z))
	TEST_ASSERT_NULL(kiss_action.get_disabled_reason(user, target, TRUE), "Adjacent non-overlapping kiss should be allowed.")

	// Pointing with restrained hands can make the user fall. Exercise it after the free-hand checks.
	target.forceMove(locate(user.x + 3, user.y, user.z))
	ADD_TRAIT(user, TRAIT_HANDS_BLOCKED, INNATE_TRAIT)
	TEST_ASSERT(point_action.execute(user, target, FALSE), "Restrained point execution failed.")
	TEST_ASSERT_EQUAL(last_emote_key, "point", "Restrained point did not fall back to point emote.")
	TEST_ASSERT_EQUAL(last_emote_params, "Неизвестного", "Restrained point leaked masked target name.")
	UnregisterSignal(user, COMSIG_MOB_EMOTE)
	REMOVE_TRAIT(user, TRAIT_HANDS_BLOCKED, INNATE_TRAIT)

	// Deleting target closes UI state immediately.
	qdel(target)
	TEST_ASSERT_EQUAL(GLOB.interaction_panel_state.can_use_topic(menu, user), UI_CLOSE, "Deleting target should close UI state.")

	usr = old_usr

/datum/unit_test/interaction_panel/proc/on_emote(datum/source, datum/emote/emote, key, emote_type, message, intentional, message_override)
	SIGNAL_HANDLER
	emoted_count++
	last_emote_key = emote?.key
	last_emote_params = message

/// Keep test preferences away from player save directories while exercising real JSON storage.
/datum/preferences/interaction_panel_test/load_path(ckey, filename = "preferences.json")
	path = "data/interaction_panel_tests/[ckey]-[filename]"

/datum/preferences/interaction_panel_test/Destroy(force)
	if(parent?.prefs == src)
		parent.prefs = null
	parent = null
	return ..()

/// Verifies cross-round PREFERENCE_PLAYER persistence and sanitization for interaction settings.
/datum/unit_test/interaction_panel_preferences
	var/test_save_path

/datum/unit_test/interaction_panel_preferences/Destroy()
	. = ..()
	if(test_save_path)
		fdel(test_save_path)
		fdel(PREFS_BACKUP_PATH(test_save_path))

/datum/unit_test/interaction_panel_preferences/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/interaction_panel_test, mock_client)
	test_save_path = preferences.path

	var/datum/preference/auto_close_pref = GLOB.preference_entries[/datum/preference/toggle/interaction_auto_close]
	var/datum/preference/favorites_pref = GLOB.preference_entries[/datum/preference/interaction_favorites]

	TEST_ASSERT_EQUAL(preferences.read_preference(/datum/preference/toggle/interaction_auto_close), TRUE, "Default interaction_auto_close should be TRUE.")
	TEST_ASSERT_EQUAL(json_encode(preferences.read_preference(/datum/preference/interaction_favorites)), json_encode(list("wave", "hug", "handshake")), "Unexpected default interaction_favorites.")

	TEST_ASSERT(preferences.write_preference(auto_close_pref, FALSE), "Failed to write interaction_auto_close.")
	TEST_ASSERT(preferences.write_preference(favorites_pref, list("smile", "wink", "missing_id", "smile")), "Failed to write sanitized interaction_favorites.")
	TEST_ASSERT(preferences.save_preferences(), "Could not save interaction preferences to JSON.")

	// Invalid payloads must be rejected by is_valid() without clobbering saved values.
	for(var/invalid_value in list("wave", 42, list(1, 2, 3), list("wave" = "bad")))
		TEST_ASSERT(!favorites_pref.is_valid(invalid_value, preferences), "Accepted malformed interaction_favorites payload.")

	var/datum/preferences/reloaded = allocate(/datum/preferences/interaction_panel_test, mock_client)
	TEST_ASSERT_EQUAL(reloaded.read_preference(/datum/preference/toggle/interaction_auto_close), FALSE, "interaction_auto_close did not persist across reload.")
	TEST_ASSERT_EQUAL(json_encode(reloaded.read_preference(/datum/preference/interaction_favorites)), json_encode(list("smile", "wink")), "interaction_favorites did not persist or deduplicate across reload.")

	// Player-scoped preferences survive character slot switches and an explicitly emptied favorites list.
	reloaded.switch_to_slot(2)
	TEST_ASSERT_EQUAL(reloaded.read_preference(/datum/preference/toggle/interaction_auto_close), FALSE, "interaction_auto_close changed when switching character slot.")
	TEST_ASSERT(reloaded.write_preference(favorites_pref, list()), "Failed to clear interaction_favorites.")
	TEST_ASSERT(reloaded.save_preferences(), "Failed to save cleared interaction_favorites.")

	var/datum/preferences/reloaded_empty = allocate(/datum/preferences/interaction_panel_test, mock_client)
	TEST_ASSERT_EQUAL(length(reloaded_empty.read_preference(/datum/preference/interaction_favorites)), 0, "Cleared interaction_favorites reset to defaults on reload.")

	// Verify interaction_menu reads and reflects persistent preferences through mock_client.
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human/consistent)
	user.mock_client = mock_client
	mock_client.prefs = reloaded_empty
	TEST_ASSERT(reloaded_empty.write_preference(favorites_pref, list("smile", "wink")), "Failed to prepare menu favorites.")

	var/datum/interaction_menu/menu = allocate(/datum/interaction_menu, user)
	menu.target_ref = WEAKREF(target)
	var/list/data_payload = menu.ui_data(user)
	TEST_ASSERT_EQUAL(data_payload["auto_close"], FALSE, "Menu ui_data did not read persisted auto_close.")
	TEST_ASSERT_EQUAL(json_encode(data_payload["favorites"]), json_encode(list("smile", "wink")), "Menu ui_data did not read persisted favorites.")

	// Deferred preference flush via mark_preferences_dirty + ui_close must reach preferences.json.
	TEST_ASSERT(reloaded_empty.write_preference(favorites_pref, list("wave")), "Failed to stage deferred favorites.")
	menu.dirty_prefs = TRUE
	menu.ui_close(user)
	TEST_ASSERT_EQUAL(menu.dirty_prefs, FALSE, "ui_close did not clear dirty_prefs after flushing.")
	var/datum/preferences/reloaded_after_close = allocate(/datum/preferences/interaction_panel_test, mock_client)
	TEST_ASSERT_EQUAL(json_encode(reloaded_after_close.read_preference(/datum/preference/interaction_favorites)), json_encode(list("wave")), "Deferred ui_close flush did not persist to JSON.")
