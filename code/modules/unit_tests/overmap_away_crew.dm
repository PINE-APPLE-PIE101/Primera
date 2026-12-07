/// Away crew do not belong in the station manifest, even if a record already exists.
/datum/unit_test/overmap_away_manifest/Run()
	var/mob/living/carbon/human/crew = allocate(/mob/living/carbon/human/consistent)
	crew.mind_initialize()
	crew.real_name = "Away manifest test"

	var/datum/record/crew/stale_record = allocate(/datum/record/crew)
	stale_record.name = "Away record test"
	var/datum/record/crew/manual_record = allocate(/datum/record/crew)
	manual_record.name = "Station records test"

	for(var/datum/roundstart_away_mission/mission as anything in roundstart_away_missions())
		for(var/job_type in mission.crew_jobs)
			var/datum/job/job = SSjob.get_job_type(job_type)
			TEST_ASSERT_NOTNULL(job, "The crew job [job_type] must be registered.")
			crew.mind.set_assigned_role(job)
			GLOB.manifest.inject(crew, initial_join = TRUE)
			var/datum/record/crew/crew_record = find_record(crew.real_name)
			var/datum/record/locked/locked_record = find_record(crew.real_name, locked_only = TRUE)
			allocated += crew_record
			allocated += locked_record
			TEST_ASSERT(isnull(crew_record) && isnull(locked_record), "Joining as [job.title] created a station record.")

		var/datum/job/commander = SSjob.get_job_type(mission.commander_job)
		stale_record.trim = commander.title
		stale_record.initial_rank = commander.title
		var/list/manifest = GLOB.manifest.get_manifest()
		var/list/unassigned = manifest[DEPARTMENT_UNASSIGNED]
		var/found_manual_record = FALSE
		for(var/list/entry as anything in unassigned)
			TEST_ASSERT_NOTEQUAL(entry["name"], stale_record.name, "[mission.name] appeared as unassigned station crew.")
			if(entry["name"] == manual_record.name)
				found_manual_record = TRUE
		TEST_ASSERT(found_manual_record, "The manifest lost an unassigned station record.")

/// Orbit groups crew by their mission even when they are away from their vessel or disconnected.
/datum/unit_test/overmap_away_orbit/Run()
	var/mob/dead/observer/observer = allocate(/mob/dead/observer)
	var/list/mission_crew = list()
	for(var/datum/roundstart_away_mission/mission as anything in roundstart_away_missions())
		var/mob/living/carbon/human/crew = allocate(/mob/living/carbon/human/consistent)
		crew.mind_initialize()
		crew.mind.set_assigned_role(SSjob.get_job_type(mission.commander_job))
		crew.player_logged = mission.type != /datum/roundstart_away_mission/mule
		mission_crew[mission.name] = REF(crew)

	var/list/orbit_data = GLOB.orbit_menu.ui_static_data(observer)
	var/list/away_crews = orbit_data["away_crews"]
	TEST_ASSERT_NOTNULL(away_crews, "Orbit did not return away crew categories.")
	for(var/mission_name in mission_crew)
		var/list/crew = away_crews[mission_name]
		TEST_ASSERT_EQUAL(length(crew), 1, "Orbit did not group the crew of [mission_name] separately.")
		var/list/member = crew[1]
		TEST_ASSERT_EQUAL(member["ref"], mission_crew[mission_name], "Orbit returned the wrong member for [mission_name].")
		TEST_ASSERT(member["mind_job"], "Orbit lost the crew member's role for display and search.")

	var/list/away_refs = assoc_to_values(mission_crew)
	for(var/list/member as anything in orbit_data["alive"])
		TEST_ASSERT(!(member["ref"] in away_refs), "Away crew also appeared in the station's Alive group.")
