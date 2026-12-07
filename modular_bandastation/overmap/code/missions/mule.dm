/// Compartments painted manually in SDMM.
/area/shuttle/overmap_ship/mule
	name = "Мул: корпус"
	icon = 'modular_bandastation/overmap/icons/mule_areas.dmi'
	icon_state = "hull"
	requires_power = TRUE

/area/shuttle/overmap_ship/mule/bridge
	name = "Мул: мостик"
	icon_state = "bridge"

/area/shuttle/overmap_ship/mule/mess
	name = "Мул: кают-компания"
	icon_state = "mess"

/area/shuttle/overmap_ship/mule/armory
	name = "Мул: оружейная"
	icon_state = "armory"

/area/shuttle/overmap_ship/mule/storage
	name = "Мул: склад"
	icon_state = "storage"

/area/shuttle/overmap_ship/mule/cargo
	name = "Мул: грузовой отсек"
	icon_state = "storage"

/area/shuttle/overmap_ship/mule/barracks
	name = "Мул: спальня"
	icon_state = "barracks"

/area/shuttle/overmap_ship/mule/passage
	name = "Мул: коридор"
	icon_state = "passage"

/area/shuttle/overmap_ship/mule/eva
	name = "Мул: шлюз"
	icon_state = "eva"

/area/shuttle/overmap_ship/mule/medbay
	name = "Мул: медотсек"
	icon_state = "medbay"

/area/shuttle/overmap_ship/mule/holding
	name = "Мул: камера содержания"
	icon_state = "holding"

/area/shuttle/overmap_ship/mule/engineering
	name = "Мул: машинное отделение"
	icon_state = "engineering"

/area/shuttle/overmap_ship/mule/reactor
	name = "Мул: реакторная"
	icon_state = "reactor"

/area/shuttle/overmap_ship/mule/exterior
	name = "Мул: наружная обшивка"
	icon_state = "exterior"
	requires_power = FALSE
	monitored_compartment = FALSE
	vacuum_by_design = TRUE

/// The Mule's lasers are recessed behind a one-tile shuttered deck.
/obj/machinery/overmap_autocannon/laser/mule/firing_muzzle()
	var/turf/shutter_tile = get_step(src, dir)
	if(!istype(shutter_tile, /turf/open/floor/engine/airless) || get_area(shutter_tile) != get_area(src))
		return ..()
	if(shutter_tile.is_blocked_turf())
		return null
	return clear_muzzle_ahead(shutter_tile)

/// The loader derives hull bounds from the mapped Mule areas around this port.
/obj/docking_port/mobile/overmap_ship/mule
	name = "Мул"
	shuttle_id = "merchant_mule"
	spawn_sector_x = -1800
	spawn_sector_y = 1100
	ship_class = OVERMAP_SHIP_MEDIUM
	area_type = /area/shuttle/overmap_ship/mule

/datum/roundstart_away_mission/mule
	name = "Пираты «Мула»"
	map_path = "_maps/map_files/overmap_ships/pirate_Mule.dmm"
	commander_job = /datum/job/away_mission/mule/captain
	ship_names = list("Мул", "Попутный ветер", "Караван", "Одиссей", "Горизонт", "Странник", "Меридиан", "Альбатрос")
	allow_latejoin_launch = FALSE
	crew_jobs = list(
		/datum/job/away_mission/mule/captain,
		/datum/job/away_mission/mule/pilot,
		/datum/job/away_mission/mule/engineer,
		/datum/job/away_mission/mule/gunner,
		/datum/job/away_mission/mule/crew,
	)

	/// Cache the chance across retries of the lobby assignment draw.
	var/roundstart_roll

/datum/roundstart_away_mission/mule/roll_roundstart()
	if(isnull(roundstart_roll))
		roundstart_roll = prob(20)
	return roundstart_roll

/datum/job/away_mission/mule
	abstract_type = /datum/job/away_mission/mule
	supervisors = "капитаном судна"
	outfit = /datum/outfit/job/mule
	policy_override = ROLE_SPACE_PIRATE

/datum/job/away_mission/mule/is_role_banned(player_key)
	return is_banned_from(player_key, list(title, ROLE_SPACE_PIRATE, ROLE_TRAITOR, ROLE_SYNDICATE))

/datum/job/away_mission/mule/after_spawn(mob/living/spawned, client/player_client)
	. = ..()
	spawned.add_faction(FACTION_PIRATE)
	to_chat(player_client || spawned, boxed_message(span_boldwarning("Вы — ПИРАТ, антагонист станции. Грабьте станцию и продавайте добычу через корабельную площадку.")))
	if(!spawned.mind || spawned.mind.has_antag_datum(/datum/antagonist/pirate))
		return
	var/obj/docking_port/mobile/overmap_ship/vessel = SSshuttle.get_containing_shuttle(spawned)
	if(!istype(vessel))
		return
	var/datum/team/pirate/crew
	for(var/datum/mind/crewmate as anything in vessel.away_crew)
		var/datum/antagonist/pirate/pirate = crewmate.has_antag_datum(/datum/antagonist/pirate)
		if(pirate?.crew)
			crew = pirate.crew
			break
	if(!crew)
		crew = new
		crew.forge_objectives(vessel)
	spawned.mind.add_antag_datum(/datum/antagonist/pirate, crew)


/datum/outfit/job/mule
	name = "Mule crew"
	uniform = /obj/item/clothing/under/costume/pirate
	shoes = /obj/item/clothing/shoes/pirate/armored
	head = /obj/item/clothing/head/costume/pirate/bandana/armored
	id = /obj/item/card/id/advanced/chameleon
	id_trim = /datum/id_trim/chameleon/mule
	belt = /obj/item/modular_computer/pda/crew/mule
	ear_right = /obj/item/radio/headset/mule
	back = /obj/item/storage/backpack

/datum/job/away_mission/mule/captain
	outfit = /datum/outfit/job/mule/captain
	title = "Капитан «Мула»"
	away_display_title = "Капитан пиратов «Мула»"
	description = "Командует пиратским экипажем и выбирает цели для налётов."
	spawn_positions = 1
	total_positions = 1

/obj/effect/landmark/away_mission/mule_captain
	name = "Мул: капитан"
	job_type = /datum/job/away_mission/mule/captain

/datum/job/away_mission/mule/engineer
	outfit = /datum/outfit/job/mule/engineer
	title = "Бортинженер «Мула»"
	away_display_title = "Пиратский бортинженер «Мула»"
	description = "Обслуживает энергосеть, двигатели и атмосферу."
	spawn_positions = 1
	total_positions = 1

/obj/effect/landmark/away_mission/mule_engineer
	name = "Мул: бортинженер"
	job_type = /datum/job/away_mission/mule/engineer

/datum/job/away_mission/mule/gunner
	outfit = /datum/outfit/job/mule/gunner
	title = "Оператор вооружения «Мула»"
	away_display_title = "Пиратский артиллерист «Мула»"
	description = "Управляет корабельным вооружением."
	spawn_positions = 1
	total_positions = 1

/obj/effect/landmark/away_mission/mule_gunner
	name = "Мул: оператор вооружения"
	job_type = /datum/job/away_mission/mule/gunner

/datum/job/away_mission/mule/crew
	outfit = /datum/outfit/job/mule/crew
	title = "Член экипажа «Мула»"
	away_display_title = "Пират-абордажник «Мула»"
	description = "Выполняет поручения капитана и участвует в абордаже."
	spawn_positions = 4
	total_positions = 4

/obj/effect/landmark/away_mission/mule_crew
	name = "Мул: член экипажа"
	job_type = /datum/job/away_mission/mule/crew

/// Neutral identity stored on the Mule's replaceable transponder board.
/obj/item/circuitboard/computer/overmap_transponder/mule
	callsign = "Мул"
	registration_faction = "Независимые торговцы"
	build_path = /obj/machinery/computer/overmap_transponder/mule

/obj/machinery/computer/overmap_transponder/mule
	circuit = /obj/item/circuitboard/computer/overmap_transponder/mule

/datum/job/away_mission/mule/pilot
	title = "Пилот «Мула»"
	away_display_title = "Пиратский пилот «Мула»"
	description = "Пилотирует судно и выполняет стыковку."
	outfit = /datum/outfit/job/mule/pilot
	spawn_positions = 1
	total_positions = 1

/obj/effect/landmark/away_mission/mule_pilot
	name = "Мул: пилот"
	job_type = /datum/job/away_mission/mule/pilot

/datum/outfit/job/mule/captain
	id_trim = /datum/id_trim/chameleon/mule/captain
	name = "Mule captain"
	uniform = /obj/item/clothing/under/costume/pirate
	head = /obj/item/clothing/head/costume/pirate/armored
	gloves = /obj/item/clothing/gloves/combat
	suit = /obj/item/clothing/suit/costume/pirate/captain/armored
	back = /obj/item/mod/control/pre_equipped/traitor/mule
	box = null
	glasses = /obj/item/clothing/glasses/sunglasses

/datum/outfit/job/mule/engineer
	id_trim = /datum/id_trim/chameleon/mule/engineer
	name = "Mule engineer"
	belt = /obj/item/storage/belt/utility/full
	l_pocket = /obj/item/modular_computer/pda/crew/mule
	pda_slot = ITEM_SLOT_LPOCKET
	gloves = /obj/item/clothing/gloves/color/yellow
	glasses = /obj/item/clothing/glasses/welding/up
	skillchips = list(/obj/item/skillchip/job/engineer)

/datum/outfit/job/mule/pilot
	id_trim = /datum/id_trim/chameleon/mule/pilot
	name = "Mule pilot"
	suit = /obj/item/clothing/suit/toggle/jacket/trenchcoat
	glasses = /obj/item/clothing/glasses/sunglasses
	gloves = /obj/item/clothing/gloves/fingerless

/datum/outfit/job/mule/gunner
	id_trim = /datum/id_trim/chameleon/mule/gunner
	name = "Mule gunner"
	suit = /obj/item/clothing/suit/armor/vest
	gloves = /obj/item/clothing/gloves/fingerless

/datum/outfit/job/mule/crew
	id_trim = /datum/id_trim/chameleon/mule/crew
	name = "Mule boarding crew"
	suit = /obj/item/clothing/suit/armor/vest
	gloves = /obj/item/clothing/gloves/fingerless

/// Crew communications use the same tunable frequency as the ship's intercoms.
/obj/item/radio/headset/mule
	freerange = TRUE

/obj/item/radio/headset/mule/Initialize(mapload)
	. = ..()
	set_frequency(1231)

/obj/item/radio/intercom/mule
	name = "интерком «Мула»"
	freerange = TRUE

/obj/item/radio/intercom/mule/Initialize(mapload)
	. = ..()
	set_frequency(1231)

/// Mortimer's internal radio cannot receive or transmit.
/mob/living/basic/bot/medbot/nukie/mule
	radio_key = null
	radio_channel = null

/mob/living/basic/bot/medbot/nukie/mule/Initialize(mapload, new_skin)
	. = ..()
	internal_radio.set_listening(FALSE)
	internal_radio.wires.cut(WIRE_TX)

/// Agent IDs keep their normal copying and disguise tools with a civilian cover.
/datum/id_trim/chameleon/mule
	assignment = "Член экипажа «Мула»"

/datum/id_trim/chameleon/mule/captain
	assignment = "Капитан «Мула»"

/datum/id_trim/chameleon/mule/engineer
	assignment = "Бортинженер «Мула»"

/datum/id_trim/chameleon/mule/pilot
	assignment = "Пилот «Мула»"

/datum/id_trim/chameleon/mule/gunner
	assignment = "Оператор вооружения «Мула»"

/datum/id_trim/chameleon/mule/crew
	assignment = "Член экипажа «Мула»"

/// The captain starts in pirate armor and deploys the MOD manually after removing it.
/obj/item/mod/control/pre_equipped/traitor/mule
	activate_on_outfit_equip = FALSE

/// Keep a plain equipment label when the crew's identity is imprinted or forged.
/obj/item/modular_computer/pda/crew/mule/UpdateDisplay()
	name = initial(name)

/// Print this hull's chosen registration without changing the shared trim or canonical job.
/datum/outfit/job/mule/post_equip(mob/living/carbon/human/equipped, visuals_only = FALSE)
	if(!visuals_only)
		var/obj/docking_port/mobile/overmap_ship/vessel = SSshuttle.get_containing_shuttle(equipped)
		var/ship_name = vessel?.overmap_ship?.away_ship_name
		var/obj/item/card/id/card = equipped.wear_id
		if(ship_name && istype(card))
			card.assignment = replacetext(card.assignment, "«Мула»", "«[ship_name]»")
	return ..()

/// Map-only bedding that selects the uppermost bed on its tile before normal tucking.
/obj/item/bedsheet/pirate/upper
	random_spawnable = FALSE

/obj/item/bedsheet/pirate/upper/Initialize(mapload)
	if(mapload)
		for(var/obj/structure/bed/bed in get_turf(src))
			if(bed.pixel_y > pixel_y)
				pixel_y = bed.pixel_y
	return ..()
