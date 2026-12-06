/** Cancelling prepared token roles must restore ordinary candidacy and pre-existing job restrictions. */
/datum/unit_test/antag_token_reservation_cancellation
	/// Preserve the job subsystem's original restriction table even if an assertion fails.
	var/list/original_prevented_occupations
	/// Only save/restore the live subsystem's token fields; constructing a subsystem replaces its global.
	var/list/original_dynamic_state

/datum/unit_test/antag_token_reservation_cancellation/Destroy()
	if(original_dynamic_state)
		SSjob.prevented_occupations = original_prevented_occupations
		SSdynamic.antag_token_rulesets = original_dynamic_state["rulesets"]
		SSdynamic.antag_token_previous_occupations = original_dynamic_state["occupations"]
		SSdynamic.antag_token_candidates = original_dynamic_state["candidates"]
		SSdynamic.antag_tokens_enabled = original_dynamic_state["enabled"]
		SSdynamic.antag_token_execution_started = original_dynamic_state["execution_started"]
	original_prevented_occupations = null
	original_dynamic_state = null
	return ..()

/datum/unit_test/antag_token_reservation_cancellation/Run()
	original_prevented_occupations = SSjob.prevented_occupations
	original_dynamic_state = list(
		"rulesets" = SSdynamic.antag_token_rulesets,
		"occupations" = SSdynamic.antag_token_previous_occupations,
		"candidates" = SSdynamic.antag_token_candidates,
		"enabled" = SSdynamic.antag_tokens_enabled,
		"execution_started" = SSdynamic.antag_token_execution_started,
	)
	SSjob.prevented_occupations = list()
	var/datum/controller/subsystem/dynamic/dynamic = SSdynamic
	dynamic.antag_token_rulesets = list()
	dynamic.antag_token_previous_occupations = list()
	dynamic.antag_token_execution_started = FALSE
	var/mob/dead/new_player/player = allocate(/mob/dead/new_player)
	var/datum/mind/player_mind = allocate(/datum/mind)
	player.mind = player_mind
	player_mind.current = player
	player.ready = PLAYER_READY_TO_PLAY
	var/datum/dynamic_ruleset/roundstart/traitor/ruleset = allocate(/datum/dynamic_ruleset/roundstart/traitor)
	ruleset.selected_minds += player_mind
	dynamic.antag_token_rulesets += ruleset
	dynamic.antag_token_previous_occupations[ruleset] = list(JOB_MEDICAL_DOCTOR)
	var/mob/dead/new_player/ninja_player = allocate(/mob/dead/new_player)
	var/datum/mind/ninja_mind = allocate(/datum/mind)
	ninja_player.mind = ninja_mind
	ninja_mind.current = ninja_player
	ninja_player.ready = PLAYER_READY_FOR_ANTAG_TOKEN
	var/datum/dynamic_ruleset/roundstart/space_ninja/ninja_ruleset = allocate(__IMPLIED_TYPE__)
	ninja_ruleset.antag_token_ckey = "ninjabuyer"
	ninja_ruleset.selected_minds += ninja_mind
	dynamic.antag_token_rulesets += ninja_ruleset
	dynamic.antag_token_candidates = list()
	SSjob.prevented_occupations[player_mind] = list(JOB_MEDICAL_DOCTOR, JOB_AI)
	dynamic.antag_tokens_enabled = FALSE

	dynamic.cancel_antag_token_rulesets()

	TEST_ASSERT(player in dynamic.antag_token_candidates, "Cancelled token user was not returned to ordinary antagonist candidates.")
	TEST_ASSERT_EQUAL(ninja_player.ready, PLAYER_READY_TO_PLAY, "Cancelling a ninja purchase left the player waiting for a paid spawn.")
	TEST_ASSERT(ninja_player in dynamic.antag_token_candidates, "Cancelling a ninja purchase left the player out of ordinary role selection.")
	var/list/restrictions = SSjob.prevented_occupations[player_mind]
	TEST_ASSERT_EQUAL(length(restrictions), 1, "Token-only job restrictions remained after cancellation.")
	TEST_ASSERT(JOB_MEDICAL_DOCTOR in restrictions, "Cancellation removed a restriction that existed before the token request.")
	TEST_ASSERT_EQUAL(length(dynamic.antag_token_rulesets), 0, "Cancelled token rulesets remained prepared.")
	TEST_ASSERT_EQUAL(length(dynamic.antag_token_previous_occupations), 0, "Cancellation retained references to prepared rulesets.")
	dynamic.antag_token_candidates = null

	// A buyer who loses their client before checkout must be free to latejoin afterwards.
	var/datum/dynamic_ruleset/roundstart/space_ninja/disconnected_purchase = allocate(__IMPLIED_TYPE__)
	disconnected_purchase.antag_token_ckey = "ninjabuyer"
	disconnected_purchase.selected_minds += ninja_mind
	ninja_player.ready = PLAYER_READY_FOR_ANTAG_TOKEN
	dynamic.antag_tokens_enabled = TRUE
	dynamic.antag_token_previous_occupations[disconnected_purchase] = list(JOB_MEDICAL_DOCTOR)
	SSjob.prevented_occupations[ninja_mind] = list(JOB_MEDICAL_DOCTOR, JOB_AI)
	dynamic.execute_antag_token_ruleset(disconnected_purchase)

	TEST_ASSERT_EQUAL(ninja_player.ready, PLAYER_NOT_READY, "A failed purchase kept the lobby blocked for latejoin.")
	TEST_ASSERT_NULL(ninja_player.new_character, "A buyer without a client received a body.")
	var/list/remaining_restrictions = SSjob.prevented_occupations[ninja_mind]
	TEST_ASSERT_EQUAL(length(remaining_restrictions), 1, "A failed purchase retained its job restrictions.")
	TEST_ASSERT(JOB_MEDICAL_DOCTOR in remaining_restrictions, "A failed purchase removed an unrelated job restriction.")
