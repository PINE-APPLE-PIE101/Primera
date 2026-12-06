/// Programs are bound to the operative. A replacement suit restores the same five choices.
/datum/antagonist/ninja
	var/list/spider_programs = new/list(5)
	var/suit_skin

/datum/antagonist/ninja/roundend_report()
	. = ..()
	var/list/selected = list()
	for(var/program in spider_programs)
		if(program)
			selected += program
	if(length(selected))
		. += "<br>Программы SpiderOS: [jointext(selected, ", ")]."

/obj/item/mod/control/pre_equipped/ninja
	var/static/list/program_rows = list(
		list("Дымовая завеса" = /obj/item/mod/module/spider_clan/smoke, "Дзёхё" = /obj/item/mod/module/johyo, "Сюрикены" = /obj/item/mod/module/spider_clan/shuriken),
		list("Невидимость" = /obj/item/mod/module/stealth/ninja, "Автоинъектор" = /obj/item/mod/module/spider_clan/restoration, "Адреналин" = /obj/item/mod/module/adrenaline_boost),
		list("Энергетические клоны" = /obj/item/mod/module/spider_clan/clones, "Аварийный скачок" = /obj/item/mod/module/spider_clan/blink, "ЭМИ" = /obj/item/mod/module/emp_shield/pulse),
		list("Хамелеон" = /obj/item/mod/module/spider_clan/chameleon, "Макибиси" = /obj/item/mod/module/ninja_caltrops, "Энергосеть" = /obj/item/mod/module/energy_net),
		list("Форма духа" = /obj/item/mod/module/spider_clan/spirit_form, "Клонирование" = /obj/machinery/ninja_clonepod, "Ползучая вдова" = /obj/item/mod/module/creeping_widow),
	)

/obj/item/mod/control/pre_equipped/ninja/proc/operator(mob/user)
	if(!wearer || wearer != user)
		return null
	var/obj/item/mod/module/dna_lock/reinforced/lock = locate() in modules
	if(!lock || lock.dna != wearer.dna?.unique_enzymes)
		return null
	return IS_SPACE_NINJA(user)

/obj/item/mod/control/pre_equipped/ninja/ui_interact(mob/user, datum/tgui/ui)
	if(!operator(user))
		return ..()
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "SpiderOS", "SpiderOS")
		ui.open()

/obj/item/mod/control/pre_equipped/ninja/ui_static_data(mob/user)
	. = ..()
	var/list/rows = list()
	for(var/list/row as anything in program_rows)
		var/list/options = list()
		for(var/label in row)
			var/atom/ability = row[label]
			options += list(list("name" = label, "description" = initial(ability.desc), "icon" = initial(ability.icon), "state" = initial(ability.icon_state)))
		rows += list(options)
	.["program_rows"] = rows
	.["preview_icon"] = 'icons/mob/ninja_previews.dmi'

/obj/item/mod/control/pre_equipped/ninja/ui_data(mob/user)
	. = ..()
	var/datum/antagonist/ninja/operative = operator(user)
	if(!operative || interface_break)
		return
	.["selected_programs"] = operative.spider_programs
	.["can_configure"] = !active && !activating
	.["skin"] = skin
	var/obj/machinery/computer/shuttle/ninja/console = get_ombra_console()
	if(console)
		.["shuttle"] = console.ui_data(user)

/obj/item/mod/control/pre_equipped/ninja/proc/get_ombra_console()
	for(var/obj/machinery/computer/shuttle/ninja/console as anything in SSmachines.get_machines_by_type(/obj/machinery/computer/shuttle/ninja))
		if(console.is_operational && SSshuttle.getShuttle(console.shuttleId))
			return console
	return null

/obj/item/mod/control/pre_equipped/ninja/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	if(action != "choose_program" && action != "set_skin" && action != "move_ombra")
		return ..()
	var/datum/antagonist/ninja/operative = operator(ui.user)
	if(!operative || interface_break || wearer.incapacitated || ui.status < UI_INTERACTIVE)
		return FALSE
	if(action == "move_ombra")
		var/obj/machinery/computer/shuttle/ninja/console = get_ombra_console()
		if(!console || console.admin_controlled || console.locked)
			return FALSE
		return console.send_shuttle(params["destination"], wearer) == "success"
	if(active || activating)
		return FALSE
	if(action == "set_skin")
		var/new_skin = params["skin"]
		if(!istext(new_skin) || !(new_skin in theme.variants))
			return FALSE
		theme.set_skin(src, new_skin)
		operative.suit_skin = new_skin
		return TRUE
	return choose_program(operative, params["name"])

/obj/item/mod/control/pre_equipped/ninja/proc/choose_program(datum/antagonist/ninja/operative, choice)
	if(!istext(choice) || !operative || operator(wearer) != operative || active || activating)
		return FALSE
	for(var/index in 1 to length(program_rows))
		var/list/row = program_rows[index]
		if(!(choice in row))
			continue
		if(operative.spider_programs[index])
			return FALSE
		var/path = row[choice]
		if(path == /obj/machinery/ninja_clonepod)
			if(!operative.register_clone(wearer))
				balloon_alert(wearer, "капсула недоступна!")
				return FALSE
		else if(!install_program(path))
			balloon_alert(wearer, "модуль несовместим!")
			return FALSE
		operative.spider_programs[index] = choice
		balloon_alert(wearer, "программа записана")
		return TRUE
	return FALSE

/obj/item/mod/control/pre_equipped/ninja/proc/install_program(path)
	var/obj/item/mod/module/program = new path(src)
	install(program)
	if(program.mod != src)
		qdel(program)
		return FALSE
	program.removable = FALSE
	if(wearer)
		program.pin(wearer)
	return TRUE

/obj/item/mod/control/pre_equipped/ninja/proc/restore_programs(datum/antagonist/ninja/operative)
	if(!operative)
		return
	for(var/index in 1 to length(program_rows))
		var/list/row = program_rows[index]
		var/choice = operative.spider_programs[index]
		if(!choice)
			continue
		var/path = row[choice]
		if(ispath(path, /obj/item/mod/module) && !(locate(path) in modules))
			install_program(path)
	if(operative.suit_skin in theme.variants)
		theme.set_skin(src, operative.suit_skin)
