/datum/lazy_template/ninja_dojo
	key = LAZY_TEMPLATE_KEY_NINJA_DOJO
	map_name = "ninja_dojo"

/area/centcom/ninja_dojo
	name = "Додзё клана Паука"

/area/centcom/ninja_dojo/laboratory
	name = "Лаборатория клана Паука"

/area/centcom/ninja_dojo/outside
	name = "Сад клана Паука"
	static_lighting = FALSE
	base_lighting_alpha = 180

/turf/open/misc/asteroid/snow/ninja_dojo
	initial_gas_mix = OPENTURF_DEFAULT_ATMOS
	planetary_atmos = TRUE
	worm_chance = 0

/obj/effect/landmark/ninja_dojo
	name = "Spider Clan dojo"

/obj/effect/turf_decal/ninja_katanas
	name = "катаны клана Паука"
	icon = 'icons/obj/machines/spider_clan.dmi'
	icon_state = "wallkatana"

/proc/get_ninja_spawn()
	RETURN_TYPE(/turf)
	SSmapping.lazy_load_template(LAZY_TEMPLATE_KEY_NINJA_DOJO)
	var/obj/effect/landmark/ninja_dojo/landmark = locate() in GLOB.landmarks_list
	return get_turf(landmark)

/area/shuttle/ninja
	name = "Омбра"

/datum/map_template/shuttle/ninja
	port_id = "ninja"
	suffix = "ombra"
	name = "Spider Clan Ombra"
	who_can_purchase = null

/obj/docking_port/stationary/ninja
	name = "Додзё клана Паука"
	shuttle_id = "ombra_home"
	roundstart_template = /datum/map_template/shuttle/ninja
	dir = SOUTH
	width = 20
	height = 10
	dwidth = 3
	dheight = 2
	hidden = TRUE

/obj/docking_port/mobile/ninja
	name = "Омбра"
	shuttle_id = "ombra"
	dir = SOUTH
	port_direction = SOUTH
	hidden = TRUE

/obj/docking_port/stationary/ninja/away
	name = "К юго-западу от станции"
	shuttle_id = "ombra_away"
	roundstart_template = null

/// Ice Box maps its clearing before terrain generation. Space stations can use unoccupied open space.
/obj/docking_port/mobile/ninja/register(replace = FALSE, custom = FALSE)
	. = ..()
	if(shuttle_id != initial(shuttle_id) || (locate(/obj/docking_port/stationary/ninja/away) in SSshuttle.stationary_docking_ports))
		return
	var/list/station_levels = SSmapping.levels_by_trait(ZTRAIT_STATION)
	if(!length(station_levels))
		return
	var/main_floor = clamp(SSmapping.current_map.main_floor || 1, 1, length(station_levels))
	var/station_z = station_levels[main_floor]
	var/turf/destination = locate(round(world.maxx / 4), round(world.maxy / 4), station_z)
	if(clear_station_approach(destination))
		new /obj/docking_port/stationary/ninja/away(destination)
		return
	for(var/dock_x = round(world.maxx / 2) - width; dock_x > TRANSITIONEDGE + width; dock_x -= 4)
		for(var/dock_y = round(world.maxy / 2) - height; dock_y > TRANSITIONEDGE + height; dock_y -= 4)
			CHECK_TICK
			destination = locate(dock_x, dock_y, station_z)
			if(clear_station_approach(destination))
				new /obj/docking_port/stationary/ninja/away(destination)
				return

/obj/docking_port/mobile/ninja/canDock(obj/docking_port/stationary/dock)
	. = ..()
	if(. == SHUTTLE_CAN_DOCK && istype(dock, /obj/docking_port/stationary/ninja/away) && !clear_station_approach(get_turf(dock), dock))
		return "the station approach is obstructed"

/obj/docking_port/mobile/ninja/proc/clear_station_approach(turf/destination, obj/docking_port/stationary/own_port)
	if(!destination || !is_station_level(destination.z))
		return FALSE
	var/list/bounds = return_coords(destination.x, destination.y, SOUTH)
	// A south-facing berth projects from its northeast corner to its southwest corner.
	if(bounds[3] <= TRANSITIONEDGE || bounds[4] <= TRANSITIONEDGE || bounds[1] >= world.maxx - TRANSITIONEDGE || bounds[2] >= world.maxy - TRANSITIONEDGE)
		return FALSE
	var/list/footprint = block(bounds[1], bounds[2], destination.z, bounds[3], bounds[4], destination.z)
	for(var/turf/tile as anything in footprint)
		if(!isspaceturf(tile) && !(istype(tile, /turf/open/misc/asteroid/snow/icemoon) && istype(tile.loc, /area/icemoon/surface/outdoors)))
			return FALSE
		if(tile.is_transition_turf() || (locate(/obj/machinery) in tile) || (locate(/obj/structure) in tile) || (locate(/obj/item) in tile) || (locate(/mob/living) in tile) || istype(tile.loc, /area/shuttle))
			return FALSE
	var/list/overlaps = SSshuttle.get_dock_overlap(bounds[1], bounds[2], bounds[3], bounds[4], destination.z)
	if(own_port)
		overlaps -= own_port
	return !length(overlaps)

/obj/machinery/computer/shuttle/ninja
	name = "консоль управления «Омброй»"
	shuttleId = "ombra"
	possible_destinations = "ombra_home;ombra_away;ombra_custom"
	icon_screen = "syndishuttle"
	icon_keyboard = "syndie_key"

/obj/machinery/computer/camera_advanced/shuttle_docker/ninja
	name = "навигационный компьютер «Омбры»"
	shuttleId = "ombra"
	shuttlePortId = "ombra_custom"
	shuttlePortName = "Посадочная зона «Омбры»"
	lock_override = CAMERA_LOCK_STATION
	see_hidden = TRUE
	view_range = 13
	x_offset = -5
	y_offset = -1

/obj/machinery/ninja_teleporter
	name = "фазовый передатчик клана Паука"
	desc = "Перебрасывает одного оперативника прямо на станцию."
	icon = 'icons/obj/machines/spider_clan.dmi'
	icon_state = "teleconsole"
	density = TRUE

/obj/machinery/ninja_teleporter/interact(mob/user)
	if(!IS_SPACE_NINJA(user) || !is_operational)
		return
	if(tgui_alert(user, "Начать переброску на станцию?", name, list("Да", "Нет")) != "Да")
		return
	if(QDELETED(src) || !is_operational || !IS_SPACE_NINJA(user) || !user.can_perform_action(src))
		return
	var/turf/destination = find_maintenance_spawn(atmos_sensitive = TRUE) || get_safe_random_station_turf_equal_weight()
	if(!destination)
		balloon_alert(user, "точка высадки недоступна!")
		return
	do_teleport(user, destination, no_effects = FALSE, forced = TRUE)

/obj/machinery/ninja_mind_scanner
	name = "сканер памяти клана Паука"
	desc = "Перетащите живого человека в камеру, чтобы прочесть его память. Терминал позволяет изучить память пациента, открыть камеру или перебросить его на станцию."
	icon = 'icons/obj/machines/spider_clan.dmi'
	icon_state = "ninja_sleeper_open"
	density = FALSE
	state_open = TRUE
	interaction_flags_mouse_drop = NEED_DEXTERITY
	/// Serialize analyses on this machine.
	var/scanning = FALSE
	/// Capture the portrait once when the chamber closes.
	var/patient_portrait

/obj/machinery/ninja_mind_scanner/update_icon_state()
	icon_state = occupant ? "ninja_sleeper" : "ninja_sleeper_open"
	return ..()

/obj/machinery/ninja_mind_scanner/container_resist_act(mob/living/user)
	if(user == occupant)
		open_machine()

/obj/machinery/ninja_mind_scanner/proc/get_contract(mob/user)
	var/datum/antagonist/ninja/operative = IS_SPACE_NINJA(user)
	return locate(/datum/objective/ninja_mindscan) in operative?.objectives

/obj/machinery/ninja_mind_scanner/mouse_drop_receive(atom/movable/dropped, mob/living/user, params)
	var/mob/living/carbon/human/patient = dropped
	var/datum/objective/ninja_mindscan/contract = get_contract(user)
	if(!contract || contract.completed || !is_operational || scanning || occupant || !istype(patient) || patient == user || patient.stat == DEAD || !patient.mind)
		return
	if(!user.can_perform_action(src) || !user.Adjacent(patient) || !patient.Adjacent(src) || !isturf(patient.loc) || patient.buckled || length(patient.buckled_mobs))
		return
	if(!do_after(user, 2 SECONDS, target = patient) || QDELETED(patient) || patient.stat == DEAD || occupant || patient.buckled || length(patient.buckled_mobs) || !user.can_perform_action(src) || !patient.Adjacent(src))
		return
	close_machine(patient)
	if(occupant != patient)
		return
	patient.Sleeping(2 MINUTES)
	patient_portrait = icon2base64(getFlatIcon(patient, defdir = SOUTH, no_anim = TRUE))
	if(user.client)
		ui_interact(user)

/obj/machinery/ninja_mind_scanner/open_machine(drop = TRUE, density_to_set = FALSE)
	patient_portrait = null
	return ..()

/obj/machinery/ninja_mind_scanner/ui_interact(mob/user, datum/tgui/ui)
	if(!get_contract(user) || !is_operational)
		return
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "NinjaMindScan", name)
		ui.open()

/obj/machinery/ninja_mind_scanner/ui_data(mob/user)
	var/datum/objective/ninja_mindscan/contract = get_contract(user)
	if(!contract)
		return list()
	var/mob/living/carbon/human/patient = occupant
	var/list/records = list()
	for(var/datum/weakref/ref as anything in contract.scans)
		var/datum/mind/subject = ref.resolve()
		if(subject)
			records += subject.name
	return list("patient" = patient?.real_name, "health" = patient ? round(patient.health) : null, "portrait" = patient_portrait, "scanning" = scanning, "records" = records, "completed" = contract.completed)

/obj/machinery/ninja_mind_scanner/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(. || !ui.user.can_perform_action(src) || !is_operational || !get_contract(ui.user))
		return
	switch(action)
		if("scan")
			INVOKE_ASYNC(src, PROC_REF(scan_patient), ui.user)
		if("release")
			open_machine()
		if("return")
			return_patient()
		else
			return FALSE
	return TRUE

/obj/machinery/ninja_mind_scanner/proc/scan_patient(mob/living/user)
	var/mob/living/carbon/human/patient = occupant
	var/datum/objective/ninja_mindscan/contract = get_contract(user)
	if(scanning || !istype(patient) || patient.stat == DEAD || !contract || contract.completed)
		return
	var/datum/mind/subject = patient.mind
	if(!(subject?.assigned_role?.title in contract.roles) || (WEAKREF(subject) in contract.scans))
		balloon_alert(user, "этот разум клану не нужен")
		return
	scanning = TRUE
	say("Начат анализ памяти.")
	var/finished = do_after(user, 14 SECONDS, target = src)
	if(QDELETED(src))
		return
	scanning = FALSE
	if(!finished || !is_operational || QDELETED(patient) || patient.stat == DEAD || patient.mind != subject || occupant != patient || QDELETED(contract) || get_contract(user) != contract || contract.completed)
		return
	contract.scans |= WEAKREF(subject)
	contract.completed = subject == contract.target || length(contract.scans) >= contract.target_amount
	say(contract.completed ? "Сведения получены. Контракт выполнен." : "Обнаружен фрагмент сведений. Продолжайте поиск.")

/obj/machinery/ninja_mind_scanner/proc/return_patient()
	var/mob/living/patient = occupant
	if(!patient)
		return
	var/turf/destination = find_maintenance_spawn(atmos_sensitive = TRUE) || get_safe_random_station_turf_equal_weight()
	if(!destination)
		say("Точка возврата недоступна.")
		return
	open_machine()
	do_teleport(patient, destination, channel = TELEPORT_CHANNEL_QUANTUM, forced = TRUE)

/obj/machinery/ninja_blood_scanner
	name = "анализатор крови клана Паука"
	desc = "Загрузите по одному образцу чистой крови от каждого донора и запустите анализ на терминале."
	icon = 'icons/obj/machines/spider_clan.dmi'
	icon_state = "BSM_0"
	density = TRUE
	var/list/vials = list()
	/// Unique donor minds in the current batch, discarded whenever the analysis is interrupted.
	var/list/donors = list()
	var/datum/objective/ninja_blood/active_contract
	var/scan_timer
	var/status_message

/obj/machinery/ninja_blood_scanner/Destroy()
	if(scan_timer)
		deltimer(scan_timer)
	active_contract = null
	vials.Cut()
	donors.Cut()
	return ..()

/obj/machinery/ninja_blood_scanner/proc/get_contract(mob/user)
	RETURN_TYPE(/datum/objective/ninja_blood)
	var/datum/antagonist/ninja/operative = IS_SPACE_NINJA(user)
	return locate(/datum/objective/ninja_blood) in operative?.objectives

/obj/machinery/ninja_blood_scanner/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(!istype(tool, /obj/item/reagent_containers/syringe) && !istype(tool, /obj/item/reagent_containers/cup/beaker))
		return ..()
	var/datum/objective/ninja_blood/contract = get_contract(user)
	if(!contract || contract.completed || !is_operational)
		balloon_alert(user, "нет активного заказа!")
		return ITEM_INTERACT_BLOCKING
	if(active_contract || length(vials) >= contract.target_amount)
		balloon_alert(user, "ячейки заняты!")
		return ITEM_INTERACT_BLOCKING
	if(!(locate(/datum/reagent/blood) in tool.reagents?.reagent_list) || length(tool.reagents.reagent_list) != 1)
		balloon_alert(user, "нужна чистая кровь!")
		return ITEM_INTERACT_BLOCKING
	if(!user.transferItemToLoc(tool, src))
		return ITEM_INTERACT_BLOCKING
	vials += tool
	status_message = null
	SStgui.update_uis(src)
	return ITEM_INTERACT_SUCCESS

/obj/machinery/ninja_blood_scanner/Exited(atom/movable/gone, direction)
	. = ..()
	if(!(gone in vials))
		return
	vials -= gone
	if(active_contract)
		stop_scan("Образец извлечён. Анализ прерван.")
	SStgui.update_uis(src)

/obj/machinery/ninja_blood_scanner/on_set_is_operational(old_value)
	. = ..()
	if(active_contract && !is_operational)
		stop_scan("Питание прервано. Запустите анализ заново.")

/obj/machinery/ninja_blood_scanner/ui_interact(mob/user, datum/tgui/ui)
	if(!get_contract(user))
		balloon_alert(user, "нет активного заказа!")
		return
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "NinjaBloodScan", name)
		ui.open()

/obj/machinery/ninja_blood_scanner/ui_data(mob/user)
	var/datum/objective/ninja_blood/contract = get_contract(user)
	var/list/slots = list()
	for(var/obj/item/vial as anything in vials)
		var/datum/reagent/blood/blood = locate() in vial.reagents?.reagent_list
		slots += list(list("ref" = REF(vial), "donor" = blood?.data?["real_name"] || "Неизвестный донор"))
	return list(
		"samples" = slots,
		"required" = contract?.target_amount,
		"scanning" = !!active_contract,
		"processed" = length(donors),
		"complete" = contract?.completed,
		"message" = status_message,
	)

/obj/machinery/ninja_blood_scanner/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	if(..())
		return TRUE
	var/datum/objective/ninja_blood/contract = get_contract(ui.user)
	if(!contract || !is_operational || !ui.user.can_perform_action(src))
		return FALSE
	switch(action)
		if("start")
			if(active_contract || contract.completed || !length(vials) || length(vials) != contract.target_amount)
				return FALSE
			active_contract = contract
			status_message = null
			scan_timer = addtimer(CALLBACK(src, PROC_REF(scan_next_sample)), 3 SECONDS, TIMER_STOPPABLE)
		if("cancel")
			if(active_contract != contract)
				return FALSE
			stop_scan("Анализ прерван. Образцы сохранены.")
		if("eject")
			var/obj/item/vial = locate(params["ref"]) in vials
			if(active_contract || !vial)
				return FALSE
			vial.forceMove(drop_location())
			ui.user.put_in_hands(vial)
		else
			return FALSE
	return TRUE

/obj/machinery/ninja_blood_scanner/proc/scan_next_sample()
	scan_timer = null
	var/mob/living/carbon/human/operator = active_contract?.owner?.current
	if(!ishuman(operator) || active_contract != get_contract(operator) || active_contract.completed || !is_operational)
		stop_scan("Связь с заказчиком потеряна. Анализ прерван.")
		return
	var/slot = length(donors) + 1
	if(slot <= length(vials))
		var/obj/item/vial = vials[slot]
		var/datum/reagent/blood/blood = locate() in vial.reagents?.reagent_list
		var/datum/mind/donor = blood?.data?["mind"]
		if(!istype(donor) || length(vial.reagents.reagent_list) != 1 || (donor in donors))
			stop_scan("Замените образец №[slot]. Донор не распознан или уже встречался в этой серии.")
			return
		donors += donor
		scan_timer = addtimer(CALLBACK(src, PROC_REF(scan_next_sample)), 5 SECONDS, TIMER_STOPPABLE)
		SStgui.update_uis(src)
		return
	for(var/datum/mind/donor as anything in donors)
		if(!donor.has_antag_datum(/datum/antagonist/vampire))
			stop_scan("В серии обнаружена кровь без сигнатуры вампира. Проверьте набор образцов.")
			return
	for(var/datum/mind/donor as anything in donors)
		active_contract.samples += WEAKREF(donor)
	active_contract.finish_analysis(operator)
	stop_scan("Сигнатуры подтверждены. Контракт выполнен.")
	for(var/obj/item/vial as anything in vials.Copy())
		vial.forceMove(drop_location())

/obj/machinery/ninja_blood_scanner/proc/stop_scan(result)
	if(scan_timer)
		deltimer(scan_timer)
		scan_timer = null
	active_contract = null
	donors.Cut()
	status_message = result
	SStgui.update_uis(src)
