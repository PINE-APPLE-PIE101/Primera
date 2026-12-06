#define CYBORG_ICON 'modular_bandastation/borgs/icons/robots.dmi'
#define HUMANOID_BORG_ICON 'modular_bandastation/borgs/icons/humanoid_borgs.dmi'
#define HUMANOID_HAT_OFFSET list("north" = list(0, 7), "south" = list(0, 7), "east" = list(2, 7), "west" = list(-2, 7))
#define HUMANOID_BORG_SKIN(state) list(SKIN_ICON_STATE = state, SKIN_ICON = HUMANOID_BORG_ICON, SKIN_HAT_OFFSET = HUMANOID_HAT_OFFSET, SKIN_DONATOR_LEVEL = DONATOR_TIER_3)

/obj/item/robot_model
	/// Minimum subscription tier for the currently equipped chassis appearance.
	var/selected_skin_donator_level = BASIC_DONATOR_LEVEL

/obj/item/robot_model/spider_clan
	borg_skins = list(
		"Ниндзя" = list(SKIN_ICON_STATE = "ninja", SKIN_ICON = 'icons/obj/antags/ninja/borg.dmi'),
		"Паук" = list(SKIN_ICON_STATE = "ninjaspider", SKIN_ICON = 'icons/obj/antags/ninja/borg.dmi', SKIN_DONATOR_LEVEL = DONATOR_TIER_1),
		"Тяжёлый" = list(SKIN_ICON_STATE = "ninjaheavy", SKIN_ICON = 'icons/obj/antags/ninja/borg.dmi', SKIN_DONATOR_LEVEL = DONATOR_TIER_1),
		"Охранный" = list(SKIN_ICON_STATE = "ninja_sec", SKIN_ICON = 'icons/obj/antags/ninja/borg.dmi', SKIN_DONATOR_LEVEL = DONATOR_TIER_1),
		"Инженерный" = list(SKIN_ICON_STATE = "ninja_engi", SKIN_ICON = 'icons/obj/antags/ninja/borg.dmi', SKIN_DONATOR_LEVEL = DONATOR_TIER_1),
		"Медицинский" = list(SKIN_ICON_STATE = "ninja_medical", SKIN_ICON = 'icons/obj/antags/ninja/borg.dmi', SKIN_DONATOR_LEVEL = DONATOR_TIER_1),
		"Ниндзя (мейл)" = HUMANOID_BORG_SKIN("ninja_m"),
		"Meka" = list(SKIN_ICON_STATE = "mekaninja", SKIN_ICON = 'icons/obj/antags/ninja/borg_tall.dmi', SKIN_DONATOR_LEVEL = DONATOR_TIER_4),
		"Meka F" = list(SKIN_ICON_STATE = "fmekaninja", SKIN_ICON = 'icons/obj/antags/ninja/borg_tall.dmi', SKIN_DONATOR_LEVEL = DONATOR_TIER_4),
		"Meka M" = list(SKIN_ICON_STATE = "mmekaninja", SKIN_ICON = 'icons/obj/antags/ninja/borg_tall.dmi', SKIN_DONATOR_LEVEL = DONATOR_TIER_4),
	)

///ENGINEERING
/obj/item/robot_model/engineering
	borg_skins = list(
		"Landmate" = list(SKIN_ICON_STATE = "engineer", SKIN_ICON = CYBORG_ICON),
		"Landmate - Treads" = list(SKIN_ICON_STATE = "engi-tread", SKIN_LIGHT_KEY = "engineer", SKIN_ICON = CYBORG_ICON),
		"Сhiefmate" = list(SKIN_ICON_STATE = "chiefmate", SKIN_LIGHT_KEY = "engineer", SKIN_ICON = CYBORG_ICON),
		"Can" = list(SKIN_ICON_STATE = "caneng", SKIN_ICON = CYBORG_ICON, SKIN_HAT_OFFSET = list("north" = list(0, 3), "south" = list(0, 3), "east" = list(0, 3), "west" = list(0, 3))),
		"Spider" = list(SKIN_ICON_STATE = "spidereng", SKIN_ICON = CYBORG_ICON),
		"EngBot" = list(SKIN_ICON_STATE = "engbot", SKIN_ICON = CYBORG_ICON, SKIN_HAT_OFFSET = list("north" = list(0, -1), "south" = list(0, -1), "east" = list(0, -1), "west" = list(0, -1))),
		"Инженер (мейл)" = HUMANOID_BORG_SKIN("engineering_m"),
	)

///MEDICAL
/obj/item/robot_model/medical
	borg_skins = list(
		"Machinified Doctor" = list(SKIN_ICON_STATE = "medical", SKIN_ICON = CYBORG_ICON, SKIN_HAT_OFFSET = list("north" = list(0, 3), "south" = list(0, 3), "east" = list(-1, 3), "west" = list(1, 3))),
		"Qualified Doctor" = list(SKIN_ICON_STATE = "qualified_doctor", SKIN_ICON = CYBORG_ICON, SKIN_HAT_OFFSET = list("north" = list(0, 3), "south" = list(0, 3), "east" = list(1, 3), "west" = list(-1, 3))),
		"СhiefDoctor" = list(SKIN_ICON_STATE = "chiefbot", SKIN_ICON = CYBORG_ICON, SKIN_HAT_OFFSET = list("north" = list(0, 3), "south" = list(0, 3), "east" = list(-1, 3), "west" = list(1, 3))),
		"Droid" = list(SKIN_ICON = CYBORG_ICON, SKIN_ICON_STATE = "droid", SKIN_HAT_OFFSET = list("north" = list(0, 4), "south" = list(0, 4), "east" = list(0, 4), "west" = list(0, 4))),
		"MedBot" = list(SKIN_ICON_STATE = "medbot", SKIN_ICON = CYBORG_ICON, SKIN_HAT_OFFSET = list("north" = list(0, -1), "south" = list(0, -1), "east" = list(0, -1), "west" = list(0, -1))),
		"Медик (мейл)" = HUMANOID_BORG_SKIN("medical_m"),
	)

///SECURITY
/obj/item/robot_model/security
	borg_skins = list(
		"Стандартный" = list(SKIN_ICON_STATE = "sec"),
		"СБ (мейл)" = HUMANOID_BORG_SKIN("security_m"),
	)

///JANITOR
/obj/item/robot_model/janitor
	borg_skins = list(
		"Mopgearrex" = list(SKIN_ICON_STATE = "janitor", SKIN_ICON = CYBORG_ICON, SKIN_HAT_OFFSET = list("north" = list(0, -1), "south" = list(0, -1), "east" = list(-4, -1), "west" = list(4, -1))),
		"Can" = list(SKIN_ICON_STATE = "canjan", SKIN_ICON = CYBORG_ICON, SKIN_HAT_OFFSET = list("north" = list(0, 3), "south" = list(0, 3), "east" = list(0, 3), "west" = list(0, 3))),
		"Spider" = list(SKIN_ICON_STATE = "spiderjan", SKIN_ICON = CYBORG_ICON),
		"JanBot" = list(SKIN_ICON_STATE = "janbot", SKIN_ICON = CYBORG_ICON, SKIN_HAT_OFFSET = list("north" = list(0, -1), "south" = list(0, -1), "east" = list(0, -1), "west" = list(0, -1)))
	)

///PEACEKEEPER
/obj/item/robot_model/peacekeeper
	borg_skins = list(
		"Peaceborg" = list(SKIN_ICON_STATE = "peace", SKIN_ICON = CYBORG_ICON),
		"Spider" = list(SKIN_ICON_STATE = "whitespider", SKIN_ICON = CYBORG_ICON),
		"PeaceBot" = list(SKIN_ICON_STATE = "peacebot", SKIN_ICON = CYBORG_ICON, SKIN_HAT_OFFSET = list("north" = list(0, -1), "south" = list(0, -1), "east" = list(0, -1), "west" = list(0, -1))),
		"Миротворец (мейл)" = HUMANOID_BORG_SKIN("peacekeeper_m"),
	)

///MINING
/obj/item/robot_model/miner
	special_light_key = null
	borg_skins = list(
		"Lavaland" = list(SKIN_ICON_STATE = "miner", SKIN_ICON = CYBORG_ICON, SKIN_LIGHT_KEY = "miner"),
		"Asteroid" = list(SKIN_ICON_STATE = "minerOLD", SKIN_ICON = CYBORG_ICON, SKIN_LIGHT_KEY = "miner"),
		"Spider Miner" = list(SKIN_ICON_STATE = "spidermin", SKIN_ICON = CYBORG_ICON),
		"Can" = list(SKIN_ICON_STATE = "canmin", SKIN_ICON = CYBORG_ICON, SKIN_HAT_OFFSET = list("north" = list(0, 3), "south" = list(0, 3), "east" = list(0, 3), "west" = list(0, 3))),
		"Шахтёр (мейл)" = HUMANOID_BORG_SKIN("miner_m"),
		"Карго (мейл)" = HUMANOID_BORG_SKIN("cargo_m"),
	)

///SERVICE
/obj/item/robot_model/service
	special_light_key = null
	borg_skins = list(
		"Waitress" = list(SKIN_ICON_STATE = "service_f", SKIN_ICON = CYBORG_ICON, SKIN_LIGHT_KEY = "service", SKIN_HAT_OFFSET = list("north" = list(0, -1), "south" = list(0, -1), "east" = list(0, -1), "west" = list(0, -1))),
		"Butler" = list(SKIN_ICON_STATE = "service_m", SKIN_ICON = CYBORG_ICON, SKIN_LIGHT_KEY = "service", SKIN_HAT_OFFSET = list("north" = list(0, -1), "south" = list(0, -1), "east" = list(0, -1), "west" = list(0, -1))),
		"Bro" = list(SKIN_ICON_STATE = "brobot", SKIN_ICON = CYBORG_ICON, SKIN_LIGHT_KEY = "service", SKIN_HAT_OFFSET = list("north" = list(0, -1), "south" = list(0, -1), "east" = list(0, -1), "west" = list(0, -1))),
		"Tophat" = list(SKIN_ICON_STATE = "tophat", SKIN_ICON = CYBORG_ICON, SKIN_HAT_OFFSET = INFINITY),
		"Kent" = list(SKIN_ICON_STATE = "kent", SKIN_ICON = CYBORG_ICON, SKIN_LIGHT_KEY = "medical", SKIN_HAT_OFFSET = list("north" = list(0, 3), "south" = list(0, 3), "east" = list(0, 3), "west" = list(0, 3))),
		"ARACHNE" = list(SKIN_ICON_STATE = "arachne_service", SKIN_ICON = CYBORG_ICON),
		"Handy" = list(SKIN_ICON_STATE = "handy-service", SKIN_ICON = CYBORG_ICON, SKIN_HAT_OFFSET = INFINITY),
		"Сервис (мейл)" = HUMANOID_BORG_SKIN("service_m"),
	)

/// Returns the skin name picked for the new or already installed chassis.
/obj/item/robot_model/proc/select_skin(obj/item/robot_model/installed_model)
	var/client/player = robot.client
	if(!check_menu(robot, installed_model, player))
		return
	var/list/skins = get_available_skins()
	var/list/previews = list()
	for(var/skin in skins)
		var/list/details = skins[skin]
		var/image/preview = image(icon = details[SKIN_ICON] || initial(robot.icon), icon_state = details[SKIN_ICON_STATE])
		if(details[SKIN_ICON] == HUMANOID_BORG_ICON)
			preview.overlays += image(icon = HUMANOID_BORG_ICON, icon_state = "[details[SKIN_ICON_STATE]]_e")
			// Fit the visible 37-41px chassis into the button, with one pixel below its feet.
			preview.transform = matrix().Scale(0.75)
			preview.pixel_y = -7
		previews[skin] = preview
	return show_radial_menu(robot, robot, previews, custom_check = CALLBACK(src, PROC_REF(check_menu), robot, installed_model, player), radius = 38, require_near = TRUE, tooltips = TRUE)

/obj/item/robot_model/proc/can_use_skin(required_level)
	if(!required_level)
		return TRUE
	var/client/player = GET_CLIENT(robot)
	return player?.get_donator_level() >= required_level

/obj/item/robot_model/proc/get_available_skins()
	var/list/catalog = get_skin_catalog()
	var/list/available = list()
	for(var/skin in catalog)
		var/list/details = catalog[skin]
		if(can_use_skin(details[SKIN_DONATOR_LEVEL]))
			available[skin] = details
	return available

/obj/item/robot_model/proc/apply_skin(skin)
	if(!istext(skin))
		return FALSE
	var/list/catalog = get_skin_catalog()
	var/list/details = catalog?[skin]
	if(!details || !can_use_skin(details[SKIN_DONATOR_LEVEL]))
		return FALSE
	set_skin_details(details)
	return TRUE

/obj/item/robot_model/proc/set_skin_details(list/details)
	PRIVATE_PROC(TRUE)
	selected_skin_donator_level = details[SKIN_DONATOR_LEVEL] || BASIC_DONATOR_LEVEL
	cyborg_base_icon = isnull(details[SKIN_ICON_STATE]) ? initial(cyborg_base_icon) : details[SKIN_ICON_STATE]
	cyborg_icon = details[SKIN_ICON]
	robot.base_pixel_x = isnull(details[SKIN_PIXEL_X]) ? initial(robot.base_pixel_x) : details[SKIN_PIXEL_X]
	robot.base_pixel_z = isnull(details[SKIN_PIXEL_Y]) ? initial(robot.base_pixel_z) : details[SKIN_PIXEL_Y]
	special_light_key = isnull(details[SKIN_LIGHT_KEY]) ? initial(special_light_key) : details[SKIN_LIGHT_KEY]
	hat_offset = isnull(details[SKIN_HAT_OFFSET]) ? default_hat_offset : details[SKIN_HAT_OFFSET]
	if(!isnull(details[SKIN_TRAITS]))
		model_traits += details[SKIN_TRAITS]

/// A new pilot can take control of a chassis whose previous owner equipped a subscription skin.
/obj/item/robot_model/proc/check_pilot_skin()
	if(can_use_skin(selected_skin_donator_level))
		return
	// Use the original chassis' stock preset, including its matching lights and hat position.
	var/list/catalog = get_skin_catalog()
	var/list/stock = list()
	for(var/skin in catalog)
		var/list/details = catalog[skin]
		if(!details[SKIN_DONATOR_LEVEL] && details[SKIN_ICON_STATE] == initial(cyborg_base_icon))
			stock = details
			break
	set_skin_details(stock)
	var/obj/item/borg_chameleon/projector = locate() in modules
	if(projector?.active)
		projector.saved_icon_state = cyborg_base_icon
		projector.saved_light_key = special_light_key
		projector.apply_disguise_model(robot)
	else
		robot.icon = cyborg_icon || initial(robot.icon)
		robot.hat_offset = hat_offset
	if(!(locate(/datum/action/choose_borg_skin) in robot.actions))
		offer_preset_skin_choice(TRUE)

/// Preconfigured borgs may have no player yet. Offer the cosmetic choice on the installed chassis.
/obj/item/robot_model/proc/offer_preset_skin_choice(forced)
	if((borg_skins && !forced) || !length(get_skin_catalog()))
		return
	var/datum/action/choose_borg_skin/action = new(src)
	action.Grant(robot)

/obj/item/robot_model/proc/get_skin_catalog()
	if(length(borg_skins))
		return borg_skins
	switch(type)
		if(/obj/item/robot_model/syndicate, /obj/item/robot_model/syndicate_medical, /obj/item/robot_model/saboteur)
			var/list/skins = list("Стандартный" = list(SKIN_ICON_STATE = initial(cyborg_base_icon)))
			if(robot.has_faction(ROLE_NINJA))
				skins["Ниндзя (мейл)"] = HUMANOID_BORG_SKIN("ninja_m")
			else if(robot.has_faction(ROLE_SYNDICATE))
				skins["Синдикат (мейл)"] = HUMANOID_BORG_SKIN("syndicate_m")
			else
				return
			return skins

/datum/action/choose_borg_skin
	name = "Выбрать облик"
	desc = "Один раз выбрать внешность этого корпуса."
	button_icon = 'icons/hud/screen_cyborg.dmi'
	button_icon_state = "nomod"
	check_flags = AB_CHECK_CONSCIOUS | AB_CHECK_INCAPACITATED
	can_be_shared = FALSE

/datum/action/choose_borg_skin/IsAvailable(feedback = FALSE)
	. = ..()
	if(!.)
		return FALSE
	var/obj/item/robot_model/model = target
	if(model?.robot != owner || model.robot.model != model || HAS_TRAIT(owner, TRAIT_NO_TRANSFORM))
		return FALSE
	var/obj/item/borg_chameleon/projector = locate() in model.modules
	if(projector?.active)
		if(feedback)
			owner.balloon_alert(owner, "сначала отключите маскировку")
		return FALSE
	return length(model.get_available_skins()) > 1

/datum/action/choose_borg_skin/Trigger(mob/clicker, trigger_flags)
	if(!..())
		return FALSE
	var/obj/item/robot_model/model = target
	var/skin = model.select_skin(model)
	if(!skin || QDELETED(src) || !IsAvailable() || !model.apply_skin(skin))
		return FALSE
	model.robot.icon = model.cyborg_icon || initial(model.robot.icon)
	model.robot.hat_offset = model.hat_offset
	model.robot.update_icons()
	qdel(src)
	return TRUE

#undef HUMANOID_HAT_OFFSET
#undef HUMANOID_BORG_SKIN
#undef HUMANOID_BORG_ICON
