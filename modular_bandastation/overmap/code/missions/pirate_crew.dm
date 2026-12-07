/// Time shared by all selected pirates to rank their shipboard jobs.
#define PIRATE_CREW_SELECTION_TIME (30 SECONDS)

/** Private role ballots for one midround pirate crew, collected while its hull loads. */
/datum/pirate_crew_selection
	/// The existing Mule roster supplies the map, job capacities and crew landmarks.
	var/datum/roundstart_away_mission/mule/mission
	/// Selected observers mapped to their original ckeys, preventing possession changes during the wait.
	var/list/candidates = list()
	/// Each selected observer's complete ordered list of job typepaths; never sent to other players.
	var/list/preferences = list()
	/// Common deadline, set before loading starts.
	var/deadline = 0

/datum/pirate_crew_selection/New(list/volunteers)
	. = ..()
	mission = locate() in roundstart_away_missions()
	var/capacity = 0
	for(var/job_type in mission.crew_jobs)
		var/datum/job/job = SSjob.get_job_type(job_type)
		capacity += initial(job.total_positions)
	for(var/mob/dead/observer/volunteer in shuffle(volunteers))
		var/volunteer_ckey = volunteer.ckey
		if(!volunteer.client || is_banned_from(volunteer_ckey, list(ROLE_TRAITOR, ROLE_SPACE_PIRATE, ROLE_SYNDICATE)) || QDELETED(volunteer) || !volunteer.client || volunteer.ckey != volunteer_ckey)
			continue
		candidates[volunteer] = volunteer.ckey
		preferences[volunteer] = mission.crew_jobs.Copy()
		if(length(candidates) >= capacity)
			break

/datum/pirate_crew_selection/Destroy()
	SStgui.close_uis(src)
	candidates.Cut()
	preferences.Cut()
	mission = null
	return ..()

/// Recheck the observer and identity at every UI request and immediately before spawning.
/datum/pirate_crew_selection/proc/is_candidate(mob/user)
	return !QDELETED(user) && isobserver(user) && user.client && candidates[user] == user.ckey

/** Load a fresh event hull in the station's sector, then seat the surviving volunteers after the deadline. */
/datum/pirate_crew_selection/proc/recruit_crew()
	var/datum/overmap/sector/space/sector
	var/station_id = SSmapping.current_map.overmap?["station_id"]
	for(var/datum/overmap/sector/space/possible as anything in SSovermap.get_sectors())
		var/datum/overmap/site/space/station = possible.sites[station_id]
		if(possible.ready && !QDELETED(station?.berth) && is_station_level(station.berth.z))
			sector = possible
			break
	if(!sector)
		message_admins("Pirate Mule could not find the station's overmap sector.")
		return FALSE
	deadline = world.time + PIRATE_CREW_SELECTION_TIME
	for(var/mob/dead/observer/candidate as anything in candidates)
		to_chat(candidate, span_notice("ВЫ ПИРАТ! Вы антагонист: грабьте станцию и продавайте добычу через корабельную площадку. Расставьте приоритеты корабельных ролей в течение 30 секунд; изменения сохраняются сразу."))
		ui_interact(candidate)
	var/obj/docking_port/mobile/overmap_ship/vessel
	try
		UNTIL(!SSovermap.is_loading_ship())
		vessel = SSovermap.create_ship_from_template(mission.map_path, attach_to_sector = TRUE, place_ship = CALLBACK(src, PROC_REF(place_ship)), destination_sector_id = sector.id)
		if(vessel)
			vessel.draw_away_ship_name(mission.ship_names)
	catch(var/exception/failure)
		log_mapping("Pirate Mule failed to load: [failure] at [failure.file]:[failure.line]")
	if(!vessel)
		message_admins("Pirate Mule failed to load; recruited ghosts were not moved.")
		for(var/mob/dead/observer/candidate as anything in candidates)
			to_chat(candidate, span_warning("Не удалось загрузить пиратский корабль. Набор отменён."))
		return FALSE
	if(world.time < deadline)
		sleep(deadline - world.time)
	deadline = 0
	SStgui.close_uis(src)
	if(QDELETED(vessel) || !vessel.overmap_ship?.is_registered() || !(GLOB.ghost_role_flags & GHOSTROLE_MIDROUND_EVENT))
		return FALSE
	var/list/ballots = list()
	for(var/mob/dead/observer/candidate as anything in candidates)
		if(is_candidate(candidate) && !is_banned_from(candidates[candidate], list(ROLE_TRAITOR, ROLE_SPACE_PIRATE, ROLE_SYNDICATE)) && is_candidate(candidate))
			ballots[candidate] = preferences[candidate]
	var/list/assignments = assign_roles(ballots)
	var/list/spawns = mission.find_crew_spawns(vessel)
	var/datum/team/pirate/crew
	for(var/mob/dead/observer/candidate as anything in assignments)
		var/datum/job/job = SSjob.get_job_type(assignments[candidate])
		var/list/job_spawns = spawns[job.type]
		if(!length(job_spawns) || !is_candidate(candidate) || is_banned_from(candidates[candidate], list(ROLE_TRAITOR, ROLE_SPACE_PIRATE, ROLE_SYNDICATE)) || !is_candidate(candidate))
			continue
		if(QDELETED(vessel) || !vessel.overmap_ship?.is_registered() || !(GLOB.ghost_role_flags & GHOSTROLE_MIDROUND_EVENT))
			continue
		var/turf/destination = pick_n_take(job_spawns)
		if(!crew)
			crew = new
			crew.forge_objectives(vessel)
		var/obj/effect/mob_spawn/ghost_role/human/pirate/mule/spawner = new(destination)
		spawner.outfit = job.outfit
		spawner.spawner_job_path = job.type
		spawner.rank = replacetext(job.title, " «Мула»", "")
		spawner.pirate_team = crew
		var/mob/living/pirate = spawner.create_from_ghost(candidate)
		qdel(spawner)
		if(pirate)
			vessel.record_away_crew(pirate.mind)
			to_chat(pirate, span_notice("Ваша роль на борту: [job.title]. [job.description]"))
			notify_ghosts("На борту «Мула» появился [pirate]!", source = pirate, header = "Пираты!")
	if(crew && !length(crew.members))
		QDEL_LIST(crew.objectives)
		qdel(crew)
	return TRUE

/// Arrive at a random jump point on the sector's outer edge, facing inwards.
/datum/pirate_crew_selection/proc/place_ship(obj/docking_port/mobile/overmap_ship/vessel)
	// Placement runs under the registration lock, before public navigation is available.
	var/datum/overmap/navigation/space/navigation = vessel.overmap_ship?.navigation
	var/datum/overmap/sector/space/sector = navigation?.sector
	if(!sector?.ready)
		return FALSE
	if(!length(sector.jump_points))
		return FALSE
	var/datum/overmap/site/space/jump_point/entry = pick(sector.jump_points)
	var/heading = delta_to_angle(-entry.sector_x, -entry.sector_y)
	navigation.requested_heading = heading
	if(!sector.place_ship(navigation, entry.sector_x, entry.sector_y, heading))
		return FALSE
	navigation.encounter_x = navigation.motion.sector_x
	navigation.encounter_y = navigation.motion.sector_y
	return TRUE

/** Fill higher ranked requests first, rolling equal claims privately and respecting each job's seat count. */
/datum/pirate_crew_selection/proc/assign_roles(list/ballots)
	var/list/assignments = list()
	var/list/vacancies = list()
	for(var/job_type in mission.crew_jobs)
		var/datum/job/job = SSjob.get_job_type(job_type)
		vacancies[job_type] = initial(job.total_positions)
	for(var/priority in 1 to length(mission.crew_jobs))
		for(var/job_type in shuffle(mission.crew_jobs))
			var/list/contenders = list()
			for(var/mob/dead/observer/candidate as anything in ballots)
				var/list/ranking = ballots[candidate]
				if(!assignments[candidate] && ranking[priority] == job_type)
					contenders += candidate
			while(vacancies[job_type] > 0 && length(contenders))
				var/mob/dead/observer/winner = pick_n_take(contenders)
				assignments[winner] = job_type
				vacancies[job_type]--
	return assignments

/datum/pirate_crew_selection/ui_state(mob/user)
	return GLOB.always_state

/datum/pirate_crew_selection/ui_status(mob/user, datum/ui_state/state)
	return deadline > world.time && is_candidate(user) ? UI_INTERACTIVE : UI_CLOSE

/datum/pirate_crew_selection/ui_interact(mob/user, datum/tgui/ui)
	if(ui_status(user) != UI_INTERACTIVE)
		ui?.close()
		return
	var/had_ui = !isnull(ui) || !isnull(SStgui.get_open_ui(user, src))
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui && !had_ui)
		ui = new(user, src, "PirateCrew", "Роли экипажа «Мула»")
		ui.open()

/datum/pirate_crew_selection/ui_static_data(mob/user)
	var/list/jobs = list()
	for(var/job_type in mission.crew_jobs)
		var/datum/job/job = SSjob.get_job_type(job_type)
		jobs += list(list("id" = "[job_type]", "title" = job.title, "description" = job.description, "slots" = initial(job.total_positions)))
	return list("jobs" = jobs)

/datum/pirate_crew_selection/ui_data(mob/user)
	var/list/ranking = list()
	for(var/job_type in preferences[user])
		ranking += "[job_type]"
	return list("ranking" = ranking, "seconds_left" = max(0, CEILING((deadline - world.time) / (1 SECONDS), 1)))

/datum/pirate_crew_selection/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(. || ui_status(ui.user) != UI_INTERACTIVE || action != "move")
		return
	var/list/ranking = preferences[ui.user]
	var/index = params["index"]
	var/direction = params["direction"]
	if(!ISINTEGER(index) || !(direction in list(-1, 1)) || index < 1 || index > length(ranking))
		return FALSE
	var/target = index + direction
	if(target < 1 || target > length(ranking))
		return FALSE
	ranking.Swap(index, target)
	return TRUE

/** Temporary, event-owned spawner. Ghosts cannot bypass the private role draw by clicking it. */
/obj/effect/mob_spawn/ghost_role/human/pirate/mule
	name = "экипаж «Мула»"
	fluff_spawn = null
	faction = list(FACTION_PIRATE)

/obj/effect/mob_spawn/ghost_role/human/pirate/mule/attack_ghost(mob/dead/observer/user)
	return

#undef PIRATE_CREW_SELECTION_TIME
