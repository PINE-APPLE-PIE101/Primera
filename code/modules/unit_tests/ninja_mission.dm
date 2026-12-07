/// Dynamic creates the body at a safe landing before it transfers a volunteer's mind.
/datum/unit_test/ninja_phase_deployment/Run()
	var/datum/dynamic_ruleset/midround/from_ghosts/space_ninja/ruleset = allocate(__IMPLIED_TYPE__)
	var/mob/living/carbon/human/operative = ruleset.create_ruleset_body()
	// Minimal Runtime Station contains only vacuum. A volunteer should keep their ghost.
	if(!operative && SSmapping.current_map.map_name == "Minimal Runtime Station")
		TEST_ASSERT(!ruleset.can_be_selected(), "Dynamic offered the ninja role without a safe arrival point.")
		return
	TEST_ASSERT_NOTNULL(operative, "Dynamic could not deploy a ninja on this station.")
	allocated += operative
	var/turf/landing = get_turf(operative)
	TEST_ASSERT(landing && is_station_level(landing.z) && istype(get_area(landing), /area/station), "The ninja was created outside the station.")
	TEST_ASSERT(locate(/obj/effect/temp_visual/dir_setting/ninja/phase) in landing, "The operative arrived without the phase-in effect.")
	// Ignore the arriving ninja's own density, then check every other occupant.
	TEST_ASSERT(is_safe_turf(landing, extended_safety_checks = TRUE, dense_atoms = TRUE, no_teleport = TRUE), "The ninja arrived on an unsafe floor.")
	for(var/atom/movable/obstacle in landing)
		TEST_ASSERT(obstacle == operative || !obstacle.density, "The ninja arrived inside [obstacle].")
	operative.mind_initialize()
	ruleset.selected_minds += operative.mind
	ruleset.execute()
	var/deadline = world.time + 30 SECONDS
	UNTIL(operative.back || world.time >= deadline)
	TEST_ASSERT(IS_SPACE_NINJA(operative), "Dynamic did not assign the ninja role.")
	TEST_ASSERT(istype(operative.back, /obj/item/mod/control/pre_equipped/ninja), "The deployed operative did not receive their suit.")
	TEST_ASSERT_EQUAL(get_turf(operative), landing, "Assigning the role moved the operative away from the station landing.")

/// Only contracted scans and unique vampire donors advance the operative's objectives.
/datum/unit_test/ninja_mission_scanners/Run()
	var/mob/living/carbon/human/operator = allocate(/mob/living/carbon/human/consistent)
	operator.mind_initialize()
	var/datum/antagonist/ninja/operative = allocate(/datum/antagonist/ninja)
	operative.give_objectives = FALSE
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent)
	patient.mind_initialize()
	patient.mind.set_assigned_role(SSjob.get_job_type(/datum/job/chemist))
	var/datum/objective/ninja_mindscan/scan = allocate(/datum/objective/ninja_mindscan)
	scan.owner = operator.mind
	scan.target = patient.mind
	scan.roles += patient.mind.assigned_role.title
	scan.set_scan_quota(70)
	TEST_ASSERT(scan.target_amount == 6 && findtext(scan.explanation_text, "6 отчётов"), "A large crew did not receive the six-report upper limit in its briefing.")
	scan.set_scan_quota(40)
	TEST_ASSERT_EQUAL(scan.target_amount, 4, "The scan quota did not scale with the number of eligible crew.")
	scan.set_scan_quota(9)
	TEST_ASSERT(scan.target_amount == 3 && findtext(scan.explanation_text, "3 отчёта"), "A small crew did not receive the three-report minimum in its briefing.")
	operative.objectives += scan
	var/datum/objective/ninja_blood/blood_contract = allocate(/datum/objective/ninja_blood)
	blood_contract.owner = operator.mind
	blood_contract.target_amount = 2
	operative.objectives += blood_contract
	operator.mind.add_antag_datum(operative)
	var/deadline = world.time + 30 SECONDS
	UNTIL((locate(/obj/item/ninja_scanner_kit/blood) in operator.get_held_items()) || world.time >= deadline)
	var/obj/machinery/ninja_mind_scanner/scanner = unpack_scanner(operator, /obj/item/ninja_scanner_kit/memory, EAST)
	TEST_ASSERT(istype(scanner), "The operative could not deploy a memory scanner from their issued kit.")
	var/obj/machinery/ninja_blood_scanner/analyser = unpack_scanner(operator, /obj/item/ninja_scanner_kit/blood, NORTH)
	TEST_ASSERT(istype(analyser), "The operative could not deploy a blood analyser from their issued kit.")
	var/obj/item/storage/box/syringes/supplies = (locate(/obj/item/storage/box/syringes) in operator.get_held_items()) || (locate(/obj/item/storage/box/syringes) in get_turf(operator))
	TEST_ASSERT_NOTNULL(supplies, "The field lab arrived without its box of sampling syringes.")
	var/empty_syringes = 0
	for(var/obj/item/reagent_containers/syringe/vial in supplies)
		if(!vial.reagents.total_volume)
			empty_syringes++
	TEST_ASSERT(empty_syringes >= 3, "The issued sampling box cannot hold a full three-donor batch.")
	// Minimal Runtime Station is entirely space. Provide a breathable landing for this test.
	var/turf/open/floor/test_landing
	var/original_type
	var/area/original_area
	if(SSmapping.current_map.map_name == "Minimal Runtime Station")
		var/turf/site = locate(35, 35, SSmapping.levels_by_trait(ZTRAIT_STATION)[1])
		if(isspaceturf(site))
			original_type = site.type
			original_area = get_area(site)
			var/area/station/maintenance/maintenance = new
			allocated += maintenance
			test_landing = site.ChangeTurf(/turf/open/floor/iron, flags = CHANGETURF_NO_AREA_CHANGE)
			test_landing.change_area(original_area, maintenance)
			test_landing.copy_air(SSair.parse_gas_string(OPENTURF_DEFAULT_ATMOS, /datum/gas_mixture/turf))
			GLOB.generic_maintenance_landmarks += test_landing
	var/old_usr = usr
	operator.mock_client = new()
	usr = operator
	patient.MouseDrop(scanner)
	usr = old_usr
	QDEL_NULL(operator.mock_client)
	TEST_ASSERT_EQUAL(scanner.occupant, patient, "The subject was not admitted to the memory scanner.")
	var/datum/tgui/memory_ui = allocate(/datum/tgui, operator, scanner, "NinjaMindScan")
	memory_ui.status = UI_INTERACTIVE
	TEST_ASSERT(scanner.ui_act("scan", list(), memory_ui), "The terminal rejected a valid scan.")
	var/memory_deadline = world.time + 20 SECONDS
	UNTIL(scan.completed || world.time >= memory_deadline)
	var/list/terminal = scanner.ui_data(operator)
	TEST_ASSERT(patient.mind.name in terminal["records"], "The memory scanner did not show the subject in its scan history.")
	TEST_ASSERT(scanner.ui_act("return", list(), memory_ui), "The terminal rejected the patient's return.")
	var/returned = is_station_level(patient.z)
	if(test_landing)
		patient.forceMove(run_loc_floor_bottom_left)
		GLOB.generic_maintenance_landmarks -= test_landing
		test_landing.change_area(get_area(test_landing), original_area)
		test_landing.ChangeTurf(original_type)
	TEST_ASSERT(scan.check_completion(), "A live informant was not credited after the scan")
	TEST_ASSERT(returned, "The scanned informant was not returned to the station")

	var/datum/tgui/blood_ui = allocate(/datum/tgui, operator, analyser, "NinjaBloodScan")
	blood_ui.status = UI_INTERACTIVE
	var/obj/item/reagent_containers/syringe/sample = load_sample(analyser, operator, patient)
	TEST_ASSERT_EQUAL(sample.loc, analyser, "The scanner did not load a pure blood sample.")
	TEST_ASSERT(!analyser.ui_act("start", list(), blood_ui), "The scanner started an incomplete batch.")
	var/mob/living/carbon/human/second = allocate(/mob/living/carbon/human/consistent)
	second.mind_initialize()
	var/datum/antagonist/vampire/second_vampire = allocate(__IMPLIED_TYPE__)
	second_vampire.owner = second.mind
	LAZYADD(second.mind.antag_datums, second_vampire)
	var/obj/item/reagent_containers/syringe/other_sample = load_sample(analyser, operator, second)
	TEST_ASSERT(analyser.ui_act("start", list(), blood_ui), "The scanner rejected a full batch.")
	TEST_ASSERT(analyser.active_contract && !length(blood_contract.samples), "Merely starting the assay credited the samples.")
	TEST_ASSERT(analyser.ui_act("cancel", list(), blood_ui), "The operator could not interrupt an active assay.")
	TEST_ASSERT(!analyser.active_contract && !analyser.scan_timer && length(analyser.vials) == 2, "Interrupting the assay lost the vials or left the timer running.")
	analyser.ui_act("start", list(), blood_ui)
	var/scan_deadline = world.time + 30 SECONDS
	UNTIL(!analyser.active_contract || world.time >= scan_deadline)
	TEST_ASSERT(!length(blood_contract.samples) && length(analyser.vials) == 2, "Ordinary blood passed the vampire assay or consumed the vials.")
	TEST_ASSERT(analyser.ui_act("eject", list("ref" = REF(sample)), blood_ui), "The operator could not eject the rejected sample.")
	operator.dropItemToGround(sample)
	var/obj/item/reagent_containers/syringe/duplicate = load_sample(analyser, operator, second)
	analyser.ui_act("start", list(), blood_ui)
	scan_deadline = world.time + 30 SECONDS
	UNTIL(!analyser.active_contract || world.time >= scan_deadline)
	TEST_ASSERT(!length(blood_contract.samples) && duplicate.loc == analyser, "The same vampire was counted twice.")
	analyser.ui_act("eject", list("ref" = REF(duplicate)), blood_ui)
	operator.dropItemToGround(duplicate)
	var/datum/antagonist/vampire/vampire = allocate(__IMPLIED_TYPE__)
	vampire.owner = patient.mind
	LAZYADD(patient.mind.antag_datums, vampire)
	operator.put_in_hands(sample)
	analyser.item_interaction(operator, sample)
	TEST_ASSERT(analyser.ui_act("start", list(), blood_ui), "The operator could not start a corrected batch.")
	scan_deadline = world.time + 30 SECONDS
	UNTIL(!analyser.active_contract || world.time >= scan_deadline)
	TEST_ASSERT(blood_contract.check_completion() && length(blood_contract.samples) == 2, "Distinct vampire donors did not complete the two-donor contract.")
	TEST_ASSERT(sample.loc == get_turf(analyser) && other_sample.loc == sample.loc, "The scanner did not return the vials after a successful assay.")
	var/obj/item/clothing/glasses/night/spider_clan/visor = operator.glasses
	var/obj/item/mod/control/pre_equipped/ninja/suit = operator.back
	TEST_ASSERT(visor?.vampire_countermeasures && suit?.vampire_countermeasures, "The successful analysis did not upgrade both equipped items.")
	visor.ui_action_click(operator)
	visor.ui_action_click(operator)
	var/datum/action/cooldown/spell/aoe/vampire_glare/glare = allocate(__IMPLIED_TYPE__)
	glare.cast_on_thing_in_aoe(operator, second)
	TEST_ASSERT(!operator.has_status_effect(/datum/status_effect/confusion), "The upgraded flash filter let the vampire's glare through.")
	suit.quick_activation()
	second_vampire.subclass = allocate(/datum/vampire_subclass/dantalion)
	second.AddComponent(/datum/component/vampire_owner_abilities, second_vampire)
	var/datum/action/cooldown/spell/pointed/vampire_enthrall/enthrall = allocate(__IMPLIED_TYPE__)
	enthrall.Grant(second)
	enthrall.cast(operator)
	TEST_ASSERT(!operator.mind.has_antag_datum(/datum/antagonist/vampire_thrall) && operator.get_organ_loss(ORGAN_SLOT_BRAIN) == 20, "The active suit did not interrupt a real enthrall attempt at the cost of brain damage.")
	visor.ui_action_click(operator)
	glare.cast_on_thing_in_aoe(operator, second)
	TEST_ASSERT(operator.has_status_effect(/datum/status_effect/confusion), "The anti-glare filter worked outside flash-protection mode.")

/datum/unit_test/ninja_mission_scanners/proc/load_sample(obj/machinery/ninja_blood_scanner/analyser, mob/living/carbon/human/operator, mob/living/carbon/human/donor)
	var/obj/item/reagent_containers/syringe/vial = allocate(/obj/item/reagent_containers/syringe)
	donor.transfer_blood_to(vial, 5)
	operator.put_in_hands(vial)
	analyser.item_interaction(operator, vial)
	return vial

/datum/unit_test/ninja_contract_profiles/Run()
	var/mob/living/carbon/human/operator = spawn_space_ninja()
	var/datum/antagonist/ninja/operative = IS_SPACE_NINJA(operator)
	operative.mission_name = "Общий контракт"
	operative.assign_clan_mission()
	TEST_ASSERT((locate(/datum/objective/research_secrets) in operative.objectives) || (locate(/datum/objective/ninja_ai_corrupt) in operative.objectives), "Generic contracts need an AI or research target.")
	TEST_ASSERT(locate(/datum/objective/survive) in operative.objectives, "The generic contract did not require survival.")
	var/mob/living/carbon/human/client_body = allocate(/mob/living/carbon/human/consistent)
	client_body.mind_initialize()
	client_body.mind.set_assigned_role(SSjob.get_job_type(/datum/job/chemist))
	var/mob/living/carbon/human/hunter = allocate(/mob/living/carbon/human/consistent)
	hunter.mind_initialize()
	var/datum/antagonist/traitor/rival = allocate(__IMPLIED_TYPE__)
	rival.owner = hunter.mind
	LAZYADD(hunter.mind.antag_datums, rival)
	var/datum/objective/protect/ninja/protection = allocate(__IMPLIED_TYPE__)
	protection.owner = operative.owner
	protection.target = client_body.mind
	operative.assign_client_to_rivals(protection, list(rival), TRUE)
	var/datum/objective/maroon/ambush = locate() in rival.objectives
	TEST_ASSERT(ambush?.target == protection.target, "The recruited traitor did not receive the ninja's client as a target.")
	ambush.target = null
	operative.assign_client_to_rivals(protection, list(rival), FALSE)
	TEST_ASSERT_EQUAL(ambush.target, protection.target, "The existing maroon contract was not redirected to the client.")

/datum/client_interface/ninja_lobby/proc/get_remaining_days(days_needed)
	return 0

/datum/unit_test/ninja_roundstart_deployment/Run()
	var/datum/dynamic_ruleset/roundstart/space_ninja/ruleset = allocate(__IMPLIED_TYPE__)
	var/mob/dead/new_player/lobby = allocate(/mob/dead/new_player)
	lobby.mind_initialize()
	var/list/menu = SScentral.ui_static_data(lobby)
	var/ninja_role_type
	for(var/list/role as anything in menu["roles"])
		if(role["id"] == "space_ninja")
			ninja_role_type = SScentral.antag_token_roles[role["id"]]
			break
	TEST_ASSERT_EQUAL(ninja_role_type, /datum/dynamic_ruleset/roundstart/space_ninja, "The token menu did not offer the roundstart ninja role.")
	var/datum/job/space_ninja/job = SSjob.get_job_type(/datum/job/space_ninja)
	var/turf/landing = job.get_roundstart_spawn_point()
	var/turf/open/floor/test_landing
	var/area/original_area
	var/original_type
	if(!landing && SSmapping.current_map.map_name == "Minimal Runtime Station")
		var/list/candidates = list(lobby)
		TEST_ASSERT(!ruleset.can_be_selected() && !ruleset.prepare_execution(25, candidates), "Dynamic offered the roundstart role when the station was entirely vacuum.")
		TEST_ASSERT(ruleset.log_data == "Reason: Ruleset cannot be selected." && (lobby in candidates) && !LAZYACCESS(SSjob.forced_occupations, lobby.mind), "Dynamic consumed a lobby candidate or reserved a job before finding a safe station turf.")
		var/turf/site = locate(36, 36, SSmapping.levels_by_trait(ZTRAIT_STATION)[1])
		original_type = site.type
		original_area = get_area(site)
		var/area/station/maintenance/maintenance = new
		allocated += maintenance
		test_landing = site.ChangeTurf(/turf/open/floor/iron, flags = CHANGETURF_NO_AREA_CHANGE)
		test_landing.change_area(original_area, maintenance)
		test_landing.copy_air(SSair.parse_gas_string(OPENTURF_DEFAULT_ATMOS, /datum/gas_mixture/turf))
		GLOB.generic_maintenance_landmarks += test_landing
		landing = job.get_roundstart_spawn_point()
	TEST_ASSERT(is_safe_ninja_spawn(landing), "The roundstart job selected an unsafe tile outside the station or in vacuum.")
	TEST_ASSERT_NOTNULL(landing, "The ninja job did not supply a roundstart location.")
	TEST_ASSERT(ruleset.can_be_selected(), "Dynamic did not offer the role with a valid destination.")
	// A token buyer may opt out of ordinary rolls and still request this role explicitly.
	var/datum/client_interface/ninja_lobby/client = allocate(/datum/client_interface/ninja_lobby)
	var/datum/preferences/preferences = allocate(/datum/preferences, client)
	client.prefs = preferences
	preferences.be_special = list()
	preferences.value_cache[/datum/preference/toggle/antag_roll] = FALSE
	client.ban_cache = list()
	lobby.key = client.key
	lobby.mock_client = client
	client.mob = lobby
	var/datum/dynamic_ruleset/roundstart/purchased_ninja = allocate(ninja_role_type)
	purchased_ninja.antag_token_ckey = client.ckey
	var/token_prepared = purchased_ninja.prepare_execution(25, list(lobby))
	var/token_forced_job = LAZYACCESS(SSjob.forced_occupations, lobby.mind)
	SSdynamic.antag_token_rulesets += purchased_ninja
	var/ordinary_ninja_available = ruleset.can_be_selected()
	SSdynamic.antag_token_rulesets -= purchased_ninja
	preferences.be_special = list(ROLE_NINJA)
	preferences.value_cache[/datum/preference/toggle/antag_roll] = TRUE
	var/prepared = ruleset.prepare_execution(25, list(lobby))
	var/datum/job/forced_job = SSjob.get_job_type(LAZYACCESS(SSjob.forced_occupations, lobby.mind))
	LAZYREMOVE(SSjob.forced_occupations, lobby.mind)
	var/assigned = prepared && SSjob.assign_role(lobby, forced_job)
	LAZYREMOVE(SSjob.prevented_occupations, lobby.mind)
	lobby.key = null
	lobby.mock_client = null
	client.mob = null
	client.prefs = null
	preferences.parent = null
	if(assigned)
		job.current_positions--
	TEST_ASSERT(token_prepared && (lobby.mind in purchased_ninja.selected_minds), "An explicit token purchase did not reserve the buyer with ordinary antagonist rolls disabled.")
	TEST_ASSERT_NULL(token_forced_job, "The token reservation forced a ninja job before payment.")
	TEST_ASSERT(!ordinary_ninja_available, "Dynamic offered an ordinary ninja while a buyer held the only slot.")
	TEST_ASSERT(prepared && forced_job == job, "Dynamic did not reserve the ninja job for an eligible volunteer.")
	TEST_ASSERT(assigned && lobby.mind.assigned_role == job, "The job controller could not give the lobby player the ninja job.")
	var/mob/living/carbon/human/operative = landing.JoinPlayerHere(/mob/living/carbon/human/consistent, TRUE)
	allocated += operative
	lobby.mind.transfer_to(operative)
	var/original_name = operative.real_name
	var/obj/item/storage/backpack/crew_bag = allocate(/obj/item/storage/backpack)
	operative.equip_to_slot_or_del(crew_bag, ITEM_SLOT_BACK)
	TEST_ASSERT(!(job.job_flags & (JOB_EQUIP_RANK | JOB_CREW_MEMBER)), "The ticker would apply a crew loadout or add the ninja to the crew manifest.")
	job.after_roundstart_spawn(operative)
	ruleset.execute()
	var/deadline = world.time + 30 SECONDS
	UNTIL(operative.back || world.time >= deadline)
	var/correct_location = get_turf(operative) == landing
	TEST_ASSERT(operative.real_name != original_name && operative.mind.name == operative.real_name, "A ninja without a custom callsign retained their crew name.")
	TEST_ASSERT_EQUAL(crew_bag.loc, landing, "Joining the clan failed to return the operative's previous equipment to the floor.")
	if(test_landing)
		operative.forceMove(run_loc_floor_bottom_left)
		GLOB.generic_maintenance_landmarks -= test_landing
		test_landing.change_area(get_area(test_landing), original_area)
		test_landing.ChangeTurf(original_type)
	TEST_ASSERT(correct_location, "Role assignment moved the ninja away from their roundstart deployment.")
	TEST_ASSERT_EQUAL(operative.mind.assigned_role, job, "Role assignment replaced the reserved ninja job.")
	TEST_ASSERT(istype(operative.w_uniform, /obj/item/clothing/under/syndicate/ninja) && istype(operative.back, /obj/item/mod/control/pre_equipped/ninja) && !operative.wear_id, "The operative is missing clan equipment or is still wearing a crew ID.")

/datum/unit_test/ninja_mission_scanners/proc/unpack_scanner(mob/living/carbon/human/operator, kit_type, direction)
	var/obj/item/ninja_scanner_kit/kit = locate(kit_type) in operator.get_held_items()
	if(!kit)
		return null
	var/machine_type = kit.scanner_type
	operator.setDir(direction)
	kit.attack_self(operator)
	var/deadline = world.time + 10 SECONDS
	UNTIL(QDELETED(kit) || world.time >= deadline)
	return locate(machine_type) in get_step(operator, direction)
