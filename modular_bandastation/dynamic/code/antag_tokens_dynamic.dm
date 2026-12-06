/datum/controller/subsystem/dynamic
	/// Separate from ordinary antag events and the tier's random ruleset budget.
	var/antag_tokens_enabled = TRUE
	/// Prepared paid rulesets, owned here until assignment or cancellation.
	var/list/datum/dynamic_ruleset/roundstart/antag_token_rulesets = list()
	/// Prevent re-entry while a debit or role assignment yields.
	var/antag_token_execution_started = FALSE
	/// Before-job restrictions to restore when a prepared request is cancelled.
	var/list/antag_token_previous_occupations = list()
	/// Borrowed candidate list only while roundstart selection is running.
	var/list/antag_token_candidates

/** Release reservations when token spawning is cancelled during roundstart preparation. */
/datum/controller/subsystem/dynamic/proc/cancel_antag_token_rulesets()
	// An in-flight debit owns its ruleset until it can revalidate and refund.
	if(antag_token_execution_started)
		return
	for(var/datum/dynamic_ruleset/roundstart/ruleset as anything in antag_token_rulesets)
		var/datum/mind/player_mind = ruleset.selected_minds[1]
		var/mob/dead/new_player/reserved_player = player_mind?.current
		if(istype(reserved_player) && reserved_player.ready == PLAYER_READY_FOR_ANTAG_TOKEN)
			reserved_player.ready = PLAYER_READY_TO_PLAY
		if(!QDELETED(player_mind))
			release_token_job_restrictions(ruleset, player_mind, antag_token_previous_occupations[ruleset])
		if(antag_token_candidates && !QDELETED(player_mind))
			for(var/mob/dead/new_player/player as anything in GLOB.new_player_list)
				if(player.mind == player_mind && player.ready == PLAYER_READY_TO_PLAY)
					antag_token_candidates |= player
					break
		qdel(ruleset)
	antag_token_rulesets.Cut()
	antag_token_previous_occupations.Cut()

/** Leave other sources of job restrictions intact when a lobby reservation falls through. */
/datum/controller/subsystem/dynamic/proc/release_token_job_restrictions(datum/dynamic_ruleset/roundstart/ruleset, datum/mind/player_mind, list/previous_restrictions)
	var/list/restrictions = LAZYACCESS(SSjob.prevented_occupations, player_mind) || list()
	var/list/token_restrictions = ruleset.get_blacklisted_roles()
	if(previous_restrictions)
		token_restrictions -= previous_restrictions
	restrictions -= token_restrictions
	if(previous_restrictions)
		restrictions |= previous_restrictions
	if(length(restrictions))
		LAZYSET(SSjob.prevented_occupations, player_mind, restrictions)
	else
		LAZYREMOVE(SSjob.prevented_occupations, player_mind)

/** Reserve eligible token users without consuming any ordinary ruleset slots. */
/datum/controller/subsystem/dynamic/proc/prepare_antag_token_rulesets(list/mob/antag_candidates)
	antag_token_execution_started = FALSE
	cancel_antag_token_rulesets()
	antag_token_candidates = antag_candidates
	if(!antag_tokens_enabled)
		antag_token_candidates = null
		return
	for(var/mob/dead/new_player/player as anything in antag_candidates.Copy())
		var/player_ckey = player.ckey
		var/role_id = SScentral.antag_token_requests[player_ckey]
		if(!role_id)
			continue
		var/role_type = SScentral.antag_token_roles[role_id]
		if(!role_type || !player.client || player.ready != PLAYER_READY_TO_PLAY)
			continue
		if(role_type == /datum/dynamic_ruleset/roundstart/space_ninja && (locate(role_type) in antag_token_rulesets))
			to_chat(player, span_warning("Место космического ниндзи уже занято. Токен останется на балансе."))
			continue
		var/list/account = SScentral.load_antag_tokens(player_ckey)
		if(!antag_tokens_enabled || !player || player.client?.ckey != player_ckey || player.ready != PLAYER_READY_TO_PLAY || SScentral.antag_token_requests[player_ckey] != role_id)
			continue
		if(!account || account["tokens"] < 1 || (role_type in admin_disabled_rulesets))
			to_chat(player, span_warning("Антаг токен не использован: баланс или выбранная роль недоступны."))
			continue
		if(role_type == /datum/dynamic_ruleset/roundstart/space_ninja && LAZYACCESS(SSjob.forced_occupations, player.mind))
			to_chat(player, span_warning("Вам уже назначена другая профессия. Антаг токен не использован."))
			continue
		var/datum/dynamic_ruleset/roundstart/ruleset = new role_type(dynamic_config)
		var/datum/mind/player_mind = player.mind
		var/list/previous_restrictions = LAZYACCESS(SSjob.prevented_occupations, player_mind)
		previous_restrictions = previous_restrictions?.Copy()
		ruleset.antag_token_ckey = player_ckey
		ruleset.min_antag_cap = 1
		ruleset.max_antag_cap = 1
		if(!ruleset.prepare_execution(length(antag_candidates), list(player)))
			to_chat(player, span_warning("Антаг токен не использован: персонаж не подходит для выбранной роли."))
			qdel(ruleset)
			continue
		if(!antag_tokens_enabled || !player || player.client?.ckey != player_ckey || player.ready != PLAYER_READY_TO_PLAY || SScentral.antag_token_requests[player_ckey] != role_id)
			if(previous_restrictions)
				LAZYSET(SSjob.prevented_occupations, player_mind, previous_restrictions)
			else
				LAZYREMOVE(SSjob.prevented_occupations, player_mind)
			qdel(ruleset)
			continue
		antag_token_rulesets += ruleset
		if(istype(ruleset, /datum/dynamic_ruleset/roundstart/space_ninja))
			player.ready = PLAYER_READY_FOR_ANTAG_TOKEN
		antag_token_previous_occupations[ruleset] = previous_restrictions
		antag_candidates -= player
		log_dynamic("Antag token: [player_ckey] reserved [ruleset.config_tag] in addition to ordinary roundstart rulesets.")

/** A balance or ban lookup can yield while the request, client, or admin settings change. */
/datum/controller/subsystem/dynamic/proc/is_token_request_current(datum/dynamic_ruleset/roundstart/ruleset, client/buyer)
	if(!buyer || buyer.ckey != ruleset.antag_token_ckey || buyer.interviewee || !antag_tokens_enabled || (ruleset.type in admin_disabled_rulesets))
		return FALSE
	var/role_id = SScentral.antag_token_requests[ruleset.antag_token_ckey]
	return role_id && SScentral.antag_token_roles[role_id] == ruleset.type && buyer.get_remaining_days(ruleset.minimum_required_age) <= 0

/** Revalidate the character after job assignment and after every SQL wait. */
/datum/controller/subsystem/dynamic/proc/can_assign_token_role(datum/dynamic_ruleset/roundstart/ruleset, datum/mind/player_mind)
	if(QDELETED(player_mind) || QDELETED(player_mind.current) || length(player_mind.antag_datums) || !is_token_request_current(ruleset, player_mind.current.client))
		return FALSE
	if(istype(ruleset, /datum/dynamic_ruleset/roundstart/space_ninja))
		var/mob/dead/new_player/lobby = player_mind.current
		return istype(lobby) && lobby.ready == PLAYER_READY_FOR_ANTAG_TOKEN && !lobby.spawning && is_unassigned_job(player_mind.assigned_role)
	var/mob/living/carbon/human/player = player_mind.current
	if(!istype(player) || player.stat == DEAD)
		return FALSE
	if(!player_mind.assigned_role || (player_mind.assigned_role.title in ruleset.get_blacklisted_roles()))
		return FALSE
	if(istype(ruleset, /datum/dynamic_ruleset/roundstart/blood_worm) && !CAN_HAVE_BLOOD(player))
		return FALSE
	if(istype(ruleset, /datum/dynamic_ruleset/roundstart/vampire) && !player.dna.species.is_vampire_compatible())
		return FALSE
	return TRUE

/** Crew token roles go first. The ninja selects targets once ordinary antagonists also have their roles. */
/datum/controller/subsystem/dynamic/proc/execute_antag_token_rulesets()
	if(antag_token_execution_started)
		return
	antag_token_execution_started = TRUE
	for(var/datum/dynamic_ruleset/roundstart/ruleset as anything in antag_token_rulesets)
		if(istype(ruleset, /datum/dynamic_ruleset/roundstart/space_ninja))
			. = ruleset
			continue
		execute_antag_token_ruleset(ruleset)
	antag_token_rulesets.Cut()

/** Charge one selected player and refund a confirmed debit if their role cannot be delivered. */
/datum/controller/subsystem/dynamic/proc/execute_antag_token_ruleset(datum/dynamic_ruleset/roundstart/ruleset)
	var/player_ckey = ruleset.antag_token_ckey
	var/datum/mind/player_mind = ruleset.selected_minds[1]
	var/mob/dead/new_player/lobby = player_mind?.current
	var/list/previous_restrictions = antag_token_previous_occupations[ruleset]
	antag_token_previous_occupations -= ruleset
	var/list/ban_roles = list(ROLE_SYNDICATE, ruleset.jobban_flag || ruleset.pref_flag)
	var/eligible = can_assign_token_role(ruleset, player_mind) && !is_banned_from(player_ckey, ban_roles)
	if(eligible && can_assign_token_role(ruleset, player_mind) && SScentral.consume_antag_token(player_ckey))
		eligible = !is_banned_from(player_ckey, ban_roles) && can_assign_token_role(ruleset, player_mind)
		if(eligible && (!istype(lobby) || spawn_token_ninja(ruleset, lobby)))
			ruleset.execute()
			if(player_mind.has_antag_datum(ruleset.preview_antag_datum))
				executed_rulesets += ruleset
				log_dynamic("Antag token: [player_ckey] spent one token on [ruleset.config_tag].")
				log_admin("[player_ckey] spent one antag token on [ruleset.config_tag].")
				to_chat(player_mind, span_notice("За роль [ruleset.name] списан 1 антаг токен."))
				return
		SScentral.refund_antag_token(player_ckey)
		log_dynamic("Antag token: role assignment failed for [player_ckey] ([ruleset.config_tag]); refund requested.")
	if(istype(ruleset, /datum/dynamic_ruleset/roundstart/space_ninja) && !QDELETED(player_mind))
		release_token_job_restrictions(ruleset, player_mind, previous_restrictions)
	if(istype(lobby) && !QDELETED(lobby) && lobby.ready == PLAYER_READY_FOR_ANTAG_TOKEN)
		lobby.ready = PLAYER_NOT_READY
	to_chat(player_mind, span_warning("Антаг токен не использован: роль или баланс недоступны."))
	qdel(ruleset)

/** An invader has no crew job. Keep the buyer in the lobby until the dedicated job and body are ready. */
/datum/controller/subsystem/dynamic/proc/spawn_token_ninja(datum/dynamic_ruleset/roundstart/space_ninja/ruleset, mob/dead/new_player/lobby)
	var/datum/mind/buyer_mind = lobby.mind
	var/previous_activity = buyer_mind.active
	var/datum/job/ninja_job = SSjob.get_job_type(/datum/job/space_ninja)
	var/atom/destination = ninja_job.get_roundstart_spawn_point()
	if(!destination || !can_assign_token_role(ruleset, buyer_mind) || !SSjob.assign_role(lobby, ninja_job))
		return FALSE
	lobby.spawning = TRUE
	var/datum/callback/validate = CALLBACK(src, PROC_REF(validate_token_ninja_spawn), ruleset, lobby, buyer_mind)
	var/mob/living/carbon/human/body = lobby.create_character(destination, validate_spawn = validate)
	if(QDELETED(body))
		if(lobby)
			lobby.release_latejoin_assignment(ninja_job, buyer_mind, previous_activity)
		else
			ninja_job.current_positions = max(0, ninja_job.current_positions - 1)
		return FALSE
	ninja_job.after_roundstart_spawn(body, lobby.client)
	body.clear_personalities()
	SEND_SIGNAL(body, COMSIG_HUMAN_CHARACTER_SETUP_FINISHED)
	SSticker.minds |= buyer_mind
	GLOB.joined_player_list |= ruleset.antag_token_ckey
	lobby.transfer_character()
	return TRUE

/** Recheck the purchase after body creation, before create_character commits the mind and character slot. */
/datum/controller/subsystem/dynamic/proc/validate_token_ninja_spawn(datum/dynamic_ruleset/roundstart/space_ninja/ruleset, mob/dead/new_player/lobby, datum/mind/buyer_mind, mob/living/body)
	if(is_banned_from(ruleset.antag_token_ckey, list(ROLE_SYNDICATE, ruleset.jobban_flag || ruleset.pref_flag)))
		return FALSE
	return !QDELETED(lobby) && lobby.ready == PLAYER_READY_FOR_ANTAG_TOKEN && is_token_request_current(ruleset, lobby.client) \
		&& !QDELETED(buyer_mind) && lobby.mind == buyer_mind && istype(buyer_mind.assigned_role, /datum/job/space_ninja) \
		&& !length(buyer_mind.antag_datums) && !QDELETED(body) && ishuman(body) && body.stat != DEAD
