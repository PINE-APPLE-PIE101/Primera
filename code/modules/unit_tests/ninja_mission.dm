/// Loading the role mid-round must produce a docked, controllable ship, with a way back.
/datum/unit_test/ninja_dojo_and_ombra/Run()
	var/turf/spawn_point = get_ninja_spawn()
	TEST_ASSERT(istype(get_area(spawn_point), /area/centcom/ninja_dojo), "No operative spawn in the dojo")
	var/obj/docking_port/stationary/home_port = SSshuttle.getDock("ombra_home")
	TEST_ASSERT_NOTNULL(home_port, "The dojo is missing its berth")
	var/deadline = world.time + 30 SECONDS
	UNTIL(istype(home_port.get_docked(), /obj/docking_port/mobile/ninja) || world.time >= deadline)
	var/obj/docking_port/mobile/ninja/ship = SSshuttle.getShuttle("ombra")
	TEST_ASSERT_NOTNULL(ship, "Loading the dojo did not load Ombra")
	TEST_ASSERT_EQUAL(home_port.get_docked(), ship, "Ombra did not arrive at the dojo")
	var/obj/machinery/computer/camera_advanced/shuttle_docker/ninja/nav = locate() in SSmachines.get_machines_by_type(/obj/machinery/computer/camera_advanced/shuttle_docker/ninja)
	var/obj/machinery/computer/shuttle/ninja/control = locate() in SSmachines.get_machines_by_type(/obj/machinery/computer/shuttle/ninja)
	TEST_ASSERT_NOTNULL(nav, "Missing navigation computer on Ombra")
	TEST_ASSERT_NOTNULL(control, "Missing flight console on Ombra")
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human/consistent, get_turf(control))
	var/obj/docking_port/stationary/ninja/away/approach = locate() in SSshuttle.stationary_docking_ports
	TEST_ASSERT_NOTNULL(approach, "No southwest approach was registered")
	TEST_ASSERT(approach.shuttle_id in splittext(control.possible_destinations, ";"), "The flight console cannot select the southwest approach")
	TEST_ASSERT(approach.x < world.maxx / 2 && approach.y < world.maxy / 2 && is_station_level(approach.z), "The approach is not southwest of the station")
	var/obj/structure/closet/crate/obstruction = allocate(__IMPLIED_TYPE__, get_turf(approach))
	TEST_ASSERT(ship.canDock(approach) != SHUTTLE_CAN_DOCK, "Ombra would land on a crate at its approach")
	qdel(obstruction)
	TEST_ASSERT_EQUAL(SSshuttle.moveShuttle("ombra", approach.shuttle_id, FALSE), DOCKING_SUCCESS, "Ombra could not reach its southwest approach")
	TEST_ASSERT_EQUAL(ship.get_docked(), approach, "Ombra did not reach the fixed berth")
	TEST_ASSERT_EQUAL(pilot.z, approach.z, "The pilot did not arrive aboard the ship")
	TEST_ASSERT_EQUAL(SSshuttle.moveShuttle("ombra", home_port.shuttle_id, FALSE), DOCKING_SUCCESS, "Ombra could not return from its fixed approach")
	TEST_ASSERT(nav.CreateEye(), "Navigation computer could not resolve the hull")
	nav.current_user = pilot
	// Use a patch of open space, well outside the station and its docking ports.
	// Ice Box has snow instead of open space; the round trip above exercises its mapped clearing.
	if(SSmapping.is_planetary())
		nav.current_user = null
		QDEL_NULL(nav.eyeobj)
		return
	var/placed = FALSE
	for(var/station_z in SSmapping.levels_by_trait(ZTRAIT_STATION))
		for(var/approach_x in list(35, world.maxx - 35))
			for(var/approach_y in list(35, world.maxy - 35))
				var/list/footprint = ship.return_ordered_turfs(approach_x, approach_y, station_z, ship.dir)
				var/clear = TRUE
				for(var/turf/tile as anything in footprint)
					if(!isspaceturf(tile) || (locate(/obj/structure) in tile) || (locate(/mob/living) in tile) || (locate(/obj/machinery) in tile))
						clear = FALSE
						break
				if(!clear)
					continue
				nav.eyeobj.forceMove(locate(approach_x + nav.x_offset, approach_y + nav.y_offset, station_z))
				if(nav.placeLandingSpot())
					placed = TRUE
					break
			if(placed)
				break
		if(placed)
			break
	nav.current_user = null
	QDEL_NULL(nav.eyeobj)
	TEST_ASSERT(placed, "Ombra could not designate a clear landing zone at the station")
	var/result = SSshuttle.moveShuttle("ombra", nav.my_port.shuttle_id, FALSE)
	var/arrived = ship.get_docked() == nav.my_port && SSshuttle.get_containing_shuttle(control) == ship && is_station_level(pilot.z)
	var/returned = SSshuttle.moveShuttle("ombra", home_port.shuttle_id, FALSE)
	if(ship.get_docked() != nav.my_port)
		qdel(nav.my_port, force = TRUE)
		nav.my_port = null
	TEST_ASSERT_EQUAL(result, DOCKING_SUCCESS, "Ombra failed its first departure")
	TEST_ASSERT(arrived, "The hull, pilot and console did not arrive together")
	TEST_ASSERT_EQUAL(returned, DOCKING_SUCCESS, "Ombra could not return to its berth")
	TEST_ASSERT_EQUAL(ship.get_docked(), home_port, "Ombra returned to the wrong berth")

/// Only contracted scans and unique vampire donors advance the operative's objectives.
/datum/unit_test/ninja_mission_scanners/Run()
	var/mob/living/carbon/human/operator = spawn_space_ninja()
	var/datum/antagonist/ninja/operative = IS_SPACE_NINJA(operator)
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
	var/obj/machinery/ninja_mind_scanner/scanner = allocate(/obj/machinery/ninja_mind_scanner)
	// Minimal Runtime Station is entirely space. Provide a breathable landing for this test.
	var/turf/open/floor/test_landing
	var/original_type
	if(!length(GLOB.generic_maintenance_landmarks) && !get_safe_random_station_turf_equal_weight())
		var/turf/site = locate(35, 35, SSmapping.levels_by_trait(ZTRAIT_STATION)[1])
		if(isspaceturf(site))
			original_type = site.type
			test_landing = site.ChangeTurf(/turf/open/floor/iron)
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
		test_landing.ChangeTurf(original_type)
	TEST_ASSERT(scan.check_completion(), "A live informant was not credited after the scan")
	TEST_ASSERT(returned, "The scanned informant was not returned to the station")

	var/datum/objective/ninja_blood/blood_contract = allocate(/datum/objective/ninja_blood)
	blood_contract.owner = operator.mind
	blood_contract.target_amount = 2
	operative.objectives += blood_contract
	var/obj/machinery/ninja_blood_scanner/analyser = allocate(/obj/machinery/ninja_blood_scanner)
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
	TEST_ASSERT(istype(get_area(landing), /area/centcom/ninja_dojo), "The roundstart job spawned outside the dojo.")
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
	TEST_ASSERT(correct_location, "Role assignment moved the ninja away from their roundstart deployment.")
	TEST_ASSERT_EQUAL(operative.mind.assigned_role, job, "Role assignment replaced the reserved ninja job.")
	TEST_ASSERT(istype(operative.w_uniform, /obj/item/clothing/under/syndicate/ninja) && istype(operative.back, /obj/item/mod/control/pre_equipped/ninja) && !operative.wear_id, "The operative is missing clan equipment or is still wearing a crew ID.")
