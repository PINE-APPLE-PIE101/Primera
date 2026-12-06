//Ninja modules for MODsuits

///Cloaking - Lowers the user's visibility, can be interrupted by being touched or attacked.
/obj/item/mod/module/stealth
	name = "\improper MOD prototype cloaking module"
	desc = "A complete retrofitting of the suit, this is a form of visual concealment tech employing esoteric technology \
		to bend light around the user, as well as mimetic materials to make the surface of the suit match the \
		surroundings based off sensor data. For some reason, this tech is rarely seen."
	icon_state = "cloak"
	module_type = MODULE_TOGGLE
	complexity = 4
	active_power_cost = DEFAULT_CHARGE_DRAIN * 2
	use_energy_cost = DEFAULT_CHARGE_DRAIN * 10
	incompatible_modules = list(/obj/item/mod/module/stealth)
	cooldown_time = 5 SECONDS
	required_slots = list(ITEM_SLOT_HEAD|ITEM_SLOT_MASK, ITEM_SLOT_OCLOTHING|ITEM_SLOT_ICLOTHING, ITEM_SLOT_GLOVES|ITEM_SLOT_FEET)
	custom_materials = list(/datum/material/iron = SMALL_MATERIAL_AMOUNT * 5, /datum/material/bluespace = SMALL_MATERIAL_AMOUNT * 5)
	/// Whether or not the cloak turns off on bumping.
	var/bumpoff = TRUE
	/// The alpha applied when the cloak is on.
	var/stealth_alpha = 50

/obj/item/mod/module/stealth/on_activation(mob/activator)
	if(bumpoff)
		RegisterSignal(mod.wearer, COMSIG_LIVING_MOB_BUMP, PROC_REF(unstealth))
	RegisterSignal(mod.wearer, COMSIG_LIVING_UNARMED_ATTACK, PROC_REF(on_unarmed_attack))
	RegisterSignal(mod.wearer, COMSIG_ATOM_BULLET_ACT, PROC_REF(on_bullet_act))
	RegisterSignals(mod.wearer, list(COMSIG_MOB_ITEM_ATTACK, COMSIG_ATOM_ATTACKBY, COMSIG_ATOM_ATTACK_HAND, COMSIG_ATOM_HITBY, COMSIG_ATOM_HULK_ATTACK, COMSIG_ATOM_ATTACK_PAW, COMSIG_CARBON_CUFF_ATTEMPTED), PROC_REF(unstealth))
	animate(mod.wearer, alpha = stealth_alpha, time = 1.5 SECONDS)
	drain_power(use_energy_cost)

/obj/item/mod/module/stealth/on_deactivation(mob/activator, display_message = TRUE, deleting = FALSE)
	if(bumpoff)
		UnregisterSignal(mod.wearer, COMSIG_LIVING_MOB_BUMP)
	UnregisterSignal(mod.wearer, list(COMSIG_LIVING_UNARMED_ATTACK, COMSIG_MOB_ITEM_ATTACK, COMSIG_ATOM_ATTACKBY, COMSIG_ATOM_ATTACK_HAND, COMSIG_ATOM_BULLET_ACT, COMSIG_ATOM_HITBY, COMSIG_ATOM_HULK_ATTACK, COMSIG_ATOM_ATTACK_PAW, COMSIG_CARBON_CUFF_ATTEMPTED))
	animate(mod.wearer, alpha = 255, time = 1.5 SECONDS)

/obj/item/mod/module/stealth/proc/unstealth(datum/source)
	SIGNAL_HANDLER

	to_chat(mod.wearer, span_warning("[capitalize(declent_ru(NOMINATIVE))] отключается от контакта!"))
	do_sparks(2, TRUE, src)
	drain_power(use_energy_cost)
	deactivate()

/obj/item/mod/module/stealth/proc/on_unarmed_attack(datum/source, atom/target)
	SIGNAL_HANDLER

	if(!isliving(target))
		return
	unstealth(source)

/obj/item/mod/module/stealth/proc/on_bullet_act(datum/source, obj/projectile/projectile)
	SIGNAL_HANDLER

	if(!projectile.is_hostile_projectile())
		return
	unstealth(source)

//Advanced Cloaking - Doesn't turf off on bump, less power drain, more stealthy.
/obj/item/mod/module/stealth/ninja
	name = "\improper MOD advanced cloaking module"
	desc = "Делает носителя почти невидимым. Простое столкновение не снимает маскировку, но атака или попадание снаряда нарушат поле."
	icon_state = "cloak_ninja"
	bumpoff = FALSE
	stealth_alpha = 20
	active_power_cost = DEFAULT_CHARGE_DRAIN
	use_energy_cost = DEFAULT_CHARGE_DRAIN * 5
	cooldown_time = 3 SECONDS


/obj/item/mod/module/stealth/ninja/on_activation(mob/activator)
	. = ..()
	ADD_TRAIT(mod.wearer, TRAIT_SILENT_FOOTSTEPS, REF(src))

/obj/item/mod/module/stealth/ninja/on_deactivation(mob/activator, display_message = TRUE, deleting = FALSE)
	. = ..()
	REMOVE_TRAIT(mod.wearer, TRAIT_SILENT_FOOTSTEPS, REF(src))

///Camera Vision - Prevents flashes, blocks tracking.
/obj/item/mod/module/welding/camera_vision
	name = "\improper MOD camera vision module"
	desc = "A module installed into the suit's helmet. This specialized piece of technology is built for subterfuge, \
		replacing the standard visor with a nanotech display; capable of displaying specialized imagery at \
		just the right frequency to jam all known forms of camera tracking and facial recognition, \
		as well as automatically dimming incoming flashes of light to protect the user's eyes. Become the unseen."
	icon_state = "welding_camera"
	removable = FALSE
	complexity = 0
	overlay_state_inactive = null
	required_slots = list(ITEM_SLOT_HEAD|ITEM_SLOT_EYES|ITEM_SLOT_MASK)
	/// Eye protection provided by the helmet screen while the suit is sealed.
	var/screen_protection = FLASH_PROTECTION_WELDER_HYPER_SENSITIVE

/obj/item/mod/module/welding/camera_vision/spider_clan
	name = "Модуль подавления слежения"
	desc = "Срывает слежение станционных камер. Защита от вспышек переключается на отдельном визоре клана."
	screen_protection = FLASH_PROTECTION_NONE

/obj/item/mod/module/welding/camera_vision/on_part_activation()
	RegisterSignal(mod.wearer, COMSIG_LIVING_CAN_TRACK, PROC_REF(can_track))
	var/obj/item/clothing/head_cover = mod.get_part_from_slot(ITEM_SLOT_HEAD) || mod.get_part_from_slot(ITEM_SLOT_MASK) || mod.get_part_from_slot(ITEM_SLOT_EYES)
	if(istype(head_cover))
		//this is a screen that displays an image, so flash sensitives can use this to protect against flashes.
		head_cover.flash_protect = screen_protection


/obj/item/mod/module/welding/camera_vision/on_part_deactivation(deleting = FALSE)
	if(deleting)
		return
	var/obj/item/clothing/head_cover = mod.get_part_from_slot(ITEM_SLOT_HEAD) || mod.get_part_from_slot(ITEM_SLOT_MASK) || mod.get_part_from_slot(ITEM_SLOT_EYES)
	if(istype(head_cover))
		head_cover.flash_protect = initial(head_cover.flash_protect)
	UnregisterSignal(mod.wearer, COMSIG_LIVING_CAN_TRACK)

/obj/item/mod/module/welding/camera_vision/proc/can_track(datum/source, mob/user)
	SIGNAL_HANDLER

	return COMPONENT_CANT_TRACK

//Ninja Star Dispenser - Dispenses ninja stars.
/obj/item/mod/module/dispenser/ninja
	name = "\improper MOD ninja star dispenser module"
	desc = "This piece of Spider Clan technology can exploit known energy-matter equivalence principles, \
		using the nanites already hosted in the wearer's suit to transmute into monomolecular shuriken. \
		While these lack the intense bleeding edge of conventional throwing stars, \
		they have been set to electrify fleeing targets; and branded with the Spider Clan symbol."
	dispense_type = /obj/item/throwing_star/stamina/ninja
	cooldown_time = 0.5 SECONDS

/obj/item/throwing_star/stamina/ninja
	name = "energy throwing star"
	desc = "An evolution of the traditional steel shuriken, commonly used by Spider Clan initiates. \
		When thrown or embedded, its internal energy emitter releases an electromagnetic pulse."
	icon_state = "eshuriken"
	force = 8
	throwforce = 12
	armour_penetration = 75
	item_flags = DROPDEL
	embed_type = /datum/embedding/throwing_star/stamina/energy
	custom_materials = null
	resistance_flags = FIRE_PROOF | ACID_PROOF | UNACIDABLE

/obj/item/throwing_star/stamina/ninja/Initialize(mapload)
	. = ..()
	ADD_TRAIT(src, TRAIT_UNCATCHABLE, INNATE_TRAIT)

/obj/item/throwing_star/stamina/ninja/on_thrown(mob/living/carbon/user, atom/target)
	item_flags &= ~DROPDEL // Throwing = dropping = dropdel, not ideal. Remove it before that happens
	return ..()

/obj/item/throwing_star/stamina/ninja/throw_impact(atom/hit_atom, datum/thrownthing/throwingdatum)
	. = ..()
	item_flags |= DROPDEL // Just in case, re-apply drop del now
	hit_atom.emp_act(EMP_HEAVY)
	new /obj/effect/temp_visual/emp/pulse(get_turf(src))
	new /obj/effect/temp_visual/emp(get_turf(hit_atom))
	playsound(src, 'sound/effects/empulse.ogg', 60, TRUE, MEDIUM_RANGE_SOUND_EXTRARANGE)
	visible_message("[src] emits an electromagnetic pulse upon impact!")
	if(isturf(loc)) // if we didn't embed in anything, go away
		qdel(src)

/datum/embedding/throwing_star/stamina/energy
	COOLDOWN_DECLARE(emp_cd)

/datum/embedding/throwing_star/stamina/energy/on_successful_embed(mob/living/carbon/victim, obj/item/bodypart/target_limb)
	COOLDOWN_START(src, emp_cd, 6 SECONDS)
	parent.item_flags |= DROPDEL // Just in case again, re-apply drop del now

/datum/embedding/throwing_star/stamina/energy/process_effect(seconds_per_tick)
	if(!COOLDOWN_FINISHED(src, emp_cd))
		return

	owner.emp_act(EMP_LIGHT)
	COOLDOWN_START(src, emp_cd, 6 SECONDS)
	playsound(owner, 'sound/effects/empulse.ogg', 30, TRUE, SHORT_RANGE_SOUND_EXTRARANGE)
	owner.show_message("[parent] flares brightly, releasing an electromagnetic pulse!", MSG_VISUAL)
	new /obj/effect/temp_visual/emp(get_turf(owner))

///Hacker - This module hooks onto your right-clicks with empty hands and causes ninja actions.
/obj/item/mod/module/hacker
	name = "Взломщик клана Паука"
	desc = "При запечатанных перчатках нажмите ПКМ пустой рукой на соседнюю цель. Перчатки забирают энергию из батарей и машин, обходят электронику и оглушают противников. ЛКМ сохраняет обычное взаимодействие."
	icon_state = "hacker"
	removable = FALSE
	incompatible_modules = list(/obj/item/mod/module/hacker)
	required_slots = list(ITEM_SLOT_GLOVES)
	/// Whether or not the communication console hack was used to summon another antagonist.
	var/communication_console_hack_success = FALSE
	/// How many times the module has been used to force open doors.
	var/door_hack_counter = 0

/// Minimum amount of energy we can drain in a single drain action
#define NINJA_MIN_DRAIN (0.2 * STANDARD_CELL_CHARGE)
/// Maximum amount of energy we can drain in a single drain action
#define NINJA_MAX_DRAIN (0.4 * STANDARD_CELL_CHARGE)

/atom/proc/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	return NONE

/obj/item/mod/module/hacker/on_part_activation()
	RegisterSignal(mod.wearer, COMSIG_LIVING_UNARMED_ATTACK, PROC_REF(hack))

/obj/item/mod/module/hacker/on_part_deactivation(deleting = FALSE)
	UnregisterSignal(mod.wearer, COMSIG_LIVING_UNARMED_ATTACK)

/obj/item/mod/module/hacker/proc/hack(mob/living/carbon/human/source, atom/target, proximity, modifiers)
	SIGNAL_HANDLER

	if(!LAZYACCESS(modifiers, RIGHT_CLICK) || !proximity || isturf(target) || target == source)
		return NONE
	target.add_fingerprint(mod.wearer)
	return target.ninjadrain_act(mod.wearer, src)

/obj/item/mod/module/hacker/proc/charge_message(atom/drained_atom, drain_amount)
	if(drain_amount)
		to_chat(mod.wearer, span_notice("Получено <B>[drain_amount]</B> единиц энергии из [drained_atom.declent_ru(GENITIVE)]."))
	else
		to_chat(mod.wearer, span_warning("У [drained_atom.declent_ru(GENITIVE)] закончилась энергия, вы должны найти другой источник!"))

//Security Records, Ninja objective This notifies the AI and sets everyone on arrest.
/obj/machinery/computer/records/security/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	if(!ninja || !hacking_module)
		return NONE
	if(!can_hack(ninja, feedback = TRUE))
		return NONE

	AI_notify_hack()
	INVOKE_ASYNC(src, PROC_REF(ninjadrain_charge), ninja, hacking_module)
	return COMPONENT_CANCEL_ATTACK_CHAIN

/obj/machinery/computer/records/security/proc/ninjadrain_charge(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	if(!do_after(ninja, 20 SECONDS, src, extra_checks = CALLBACK(src, PROC_REF(can_hack), ninja), cog_icon = null))
		return
	for(var/datum/record/crew/target in GLOB.manifest.general)
		target.wanted_status = WANTED_ARREST
	update_all_security_huds()

	var/datum/antagonist/ninja/ninja_antag = ninja.mind.has_antag_datum(/datum/antagonist/ninja)
	if(!ninja_antag)
		return
	var/datum/objective/security_scramble/objective = locate() in ninja_antag.objectives
	if(objective)
		objective.completed = TRUE

/obj/machinery/computer/records/security/proc/can_hack(mob/living/hacker, feedback = FALSE)
	if(machine_stat & (NOPOWER|BROKEN))
		if(feedback && hacker)
			balloon_alert(hacker, "can't hack!")
		return FALSE
	var/area/console_area = get_area(src)
	if(!console_area || !(console_area.area_flags & VALID_TERRITORY))
		if(feedback && hacker)
			balloon_alert(hacker, "signal too weak!")
		return FALSE
	return TRUE

//APC, this drains emaggs the apc and drains power to supply your modsuit
/obj/machinery/power/apc/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	if(!ninja || !hacking_module)
		return NONE
	INVOKE_ASYNC(src, PROC_REF(ninjadrain_charge), ninja, hacking_module)
	return COMPONENT_CANCEL_ATTACK_CHAIN

/obj/machinery/power/apc/proc/ninjadrain_charge(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	var/maxcapacity = FALSE //Safety check for batteries
	var/drain = 0 //Drain amount from batteries
	var/drain_total = 0
	if(!cell?.charge)
		hacking_module.charge_message(src, drain_total)
		return
	var/datum/effect_system/basic/spark_spread/spark_system = new(loc, 5, FALSE)
	while(cell.charge> 0 && !maxcapacity)
		drain = rand(NINJA_MIN_DRAIN, NINJA_MAX_DRAIN)
		if(cell.charge < drain)
			drain = cell.charge
		if(hacking_module.mod.get_charge() + drain > hacking_module.mod.get_max_charge())
			drain = hacking_module.mod.get_max_charge() - hacking_module.mod.get_charge()
			maxcapacity = TRUE//Reached maximum battery capacity.
		if (do_after(ninja, 1 SECONDS, target = src, cog_icon = null))
			spark_system.start()
			playsound(loc, SFX_SPARKS, 50, TRUE, SHORT_RANGE_SOUND_EXTRARANGE)
			cell.use(drain)
			hacking_module.mod.add_charge(drain)
			drain_total += drain
		else
			break
	if(!(obj_flags & EMAGGED))
		flick("apc-spark", hacking_module)
		playsound(loc, SFX_SPARKS, 50, TRUE, SHORT_RANGE_SOUND_EXTRARANGE)
		obj_flags |= EMAGGED
		locked = FALSE
		update_appearance()
	hacking_module.charge_message(src, drain_total)

//SMES, Drains power to supply your modsuit
/obj/machinery/power/smes/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	if(!ninja || !hacking_module)
		return NONE
	INVOKE_ASYNC(src, PROC_REF(ninjadrain_charge), ninja, hacking_module)
	return COMPONENT_CANCEL_ATTACK_CHAIN

/obj/machinery/power/smes/proc/ninjadrain_charge(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	var/maxcapacity = FALSE //Safety check for batteries
	var/drain = 0 //Drain amount from batteries
	var/drain_total = 0
	var/datum/effect_system/basic/spark_spread/spark_system = new(loc, 5, FALSE)
	while(charge > 0 && !maxcapacity)
		drain = rand(NINJA_MIN_DRAIN, NINJA_MAX_DRAIN)
		if(charge < drain)
			drain = charge
		if(hacking_module.mod.get_charge() + drain > hacking_module.mod.get_max_charge())
			drain = hacking_module.mod.get_max_charge() - hacking_module.mod.get_charge()
			maxcapacity = TRUE
		if (do_after(ninja, 1 SECONDS, target = src, cog_icon = null))
			spark_system.start()
			playsound(loc, SFX_SPARKS, 50, TRUE, SHORT_RANGE_SOUND_EXTRARANGE)
			charge -= drain
			hacking_module.mod.add_charge(drain)
			drain_total += drain
			maxcapacity = TRUE//Reached maximum battery capacity.
		else
			break
	hacking_module.charge_message(src, drain_total)

//CELL, Drains power, to supply your modsuit
/obj/item/stock_parts/power_store/cell/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	if(!ninja || !hacking_module)
		return NONE
	INVOKE_ASYNC(src, PROC_REF(ninjadrain_charge), ninja, hacking_module)
	return COMPONENT_CANCEL_ATTACK_CHAIN

/obj/item/stock_parts/power_store/cell/proc/ninjadrain_charge(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	var/drain_total = 0
	if(charge && !do_after(ninja, 3 SECONDS, target = src, cog_icon = null))
		drain_total = charge
		if(hacking_module.mod.get_charge() + charge > hacking_module.mod.get_max_charge())
			drain_total = hacking_module.mod.get_max_charge() - hacking_module.mod.get_charge()
		hacking_module.mod.add_charge(drain_total)
		use(drain_total)
		corrupt()
		update_appearance()
	hacking_module.charge_message(src, drain_total)

/// The clan virus requires a research contract and a working station server.
/obj/machinery/rnd/server/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	var/datum/antagonist/ninja/operative = IS_SPACE_NINJA(ninja)
	var/datum/objective/research_secrets/contract = locate() in operative?.objectives
	if(!contract || contract.completed || !stored_research || !is_operational || research_disabled || !is_station_level(z) || !istype(get_area(src), /area/station))
		return NONE
	AI_notify_hack()
	to_chat(ninja, span_notice("Перчатки устанавливают связь с сетью исследований станции..."))
	INVOKE_ASYNC(src, PROC_REF(ninjadrain_charge), ninja, hacking_module, contract)
	return COMPONENT_CANCEL_ATTACK_CHAIN

/obj/machinery/rnd/server/proc/ninjadrain_charge(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/module, datum/objective/research_secrets/contract)
	if(!do_after(ninja, 1 MINUTES, target = src, cog_icon = null))
		return
	var/datum/antagonist/ninja/operative = IS_SPACE_NINJA(ninja)
	if(QDELETED(contract) || contract.completed || !(contract in operative?.objectives) || module?.mod?.wearer != ninja || !module.part_activated)
		return
	if(!is_operational || research_disabled || !stored_research || !is_station_level(z) || !istype(get_area(src), /area/station))
		return
	// Consoles and fabricators normally share a web. A station can have independent servers too.
	var/list/affected_webs = list()
	for(var/obj/machinery/rnd/server/server as anything in SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/rnd/server))
		if(!server.research_disabled && server.stored_research && is_station_level(server.z) && istype(get_area(server), /area/station))
			affected_webs |= server.stored_research
	for(var/obj/machinery/computer/rdconsole/console as anything in SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/computer/rdconsole))
		if(console.stored_research && is_station_level(console.z) && istype(get_area(console), /area/station))
			affected_webs |= console.stored_research
	for(var/obj/machinery/mecha_part_fabricator/fabricator as anything in SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/mecha_part_fabricator))
		if(fabricator.stored_research && is_station_level(fabricator.z) && istype(get_area(fabricator), /area/station))
			affected_webs |= fabricator.stored_research
	contract.completed = TRUE
	for(var/datum/techweb/web as anything in affected_webs)
		web.erase_clan_research()
	log_research("[key_name(ninja)] erased the station's research through [src] at [AREACOORD(src)].")
	to_chat(ninja, span_notice("Вирус стёр изученные технологии и чертежи из сети станции. Контракт выполнен."))

/// Erase acquired technology while leaving the round-start designs needed to rebuild.
/datum/techweb/proc/erase_clan_research()
	var/list/starting_designs = list()
	for(var/node_path in SSresearch.techweb_nodes_starting)
		var/datum/techweb_node/node = SSresearch.techweb_nodes[node_path]
		starting_designs |= node.unlocked_designs
	research_queue_nodes.Cut()
	custom_designs.Cut()
	for(var/design_path in researched_designs - starting_designs)
		remove_design(design_path)
	for(var/node_path in researched_nodes - SSresearch.techweb_nodes_starting)
		node_removed(SSresearch.techweb_nodes[node_path])
		researched_nodes -= node_path
		visible_nodes[node_path] = TRUE
	adjust_all_points(-INFINITY)
	recalculate_nodes()

//COMMUNICATIONS CONSOLE, Ninja objective hacking it summons random threat.
/obj/machinery/computer/communications/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	if(!ninja || !hacking_module)
		return NONE
	if(hacking_module.communication_console_hack_success)
		return NONE
	INVOKE_ASYNC(src, PROC_REF(ninjadrain_charge), ninja, hacking_module)
	return COMPONENT_CANCEL_ATTACK_CHAIN

/obj/machinery/computer/communications/proc/ninjadrain_charge(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	if(!try_hack_console(ninja))
		return

	hacking_module.communication_console_hack_success = TRUE
	var/datum/antagonist/ninja/ninja_antag = ninja.mind.has_antag_datum(/datum/antagonist/ninja)
	if(!ninja_antag)
		return
	var/datum/objective/terror_message/objective = locate() in ninja_antag.objectives
	if(objective)
		objective.completed = TRUE

//AIRLOCK, Ninja objective. Hacking it forces the airlock open and emaggs it
/obj/machinery/door/airlock/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	if(!ninja || !hacking_module)
		return NONE
	if(!operating && density && hasPower() && !(obj_flags & EMAGGED) && hacking_module.mod.subtract_charge(DEFAULT_CHARGE_DRAIN * 5))
		INVOKE_ASYNC(src, TYPE_PROC_REF(/atom, emag_act))
		hacking_module.door_hack_counter++
		var/datum/antagonist/ninja/ninja_antag = ninja.mind.has_antag_datum(/datum/antagonist/ninja)
		if(!ninja_antag)
			return NONE
		var/datum/objective/door_jack/objective = locate() in ninja_antag.objectives
		if(objective && objective.doors_required == hacking_module.door_hack_counter)
			ninja.balloon_alert(ninja, "all doors hacked")
		if(objective && objective.doors_required <= hacking_module.door_hack_counter)
			objective.completed = TRUE
	return COMPONENT_CANCEL_ATTACK_CHAIN

//WIRE, Drains power from powernet and supplies your modsuit
/obj/structure/cable/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	if(!ninja || !hacking_module)
		return NONE
	INVOKE_ASYNC(src, PROC_REF(ninjadrain_charge), ninja, hacking_module)
	return COMPONENT_CANCEL_ATTACK_CHAIN

/obj/structure/cable/proc/ninjadrain_charge(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	var/maxcapacity = FALSE //Safety check
	var/drain = 0 //Drain amount
	var/drain_total = 0
	var/datum/powernet/wire_powernet = powernet
	while(!maxcapacity && src)
		drain = (round((rand(NINJA_MIN_DRAIN, NINJA_MAX_DRAIN))/2))
		var/drained = 0
		if(wire_powernet && do_after(ninja, 1 SECONDS, target = src, cog_icon = null))
			drained = min(drain, delayed_surplus())
			add_delayedload(drained)
			if(drained < drain)//if no power on net, drain apcs
				for(var/obj/machinery/power/terminal/affected_terminal in wire_powernet.nodes)
					if(istype(affected_terminal.master, /obj/machinery/power/apc))
						var/obj/machinery/power/apc/AP = affected_terminal.master
						if(AP.operating && AP.cell && AP.cell.charge > 0)
							AP.cell.charge = max(0, AP.cell.charge - 5)
							drained += 5
		else
			break
		if(hacking_module.mod.get_charge() + drain > hacking_module.mod.get_max_charge())
			drain = hacking_module.mod.get_max_charge() - hacking_module.mod.get_charge()
			maxcapacity = TRUE
		drain_total += drain
		hacking_module.mod.add_charge(drain)
		do_sparks(5, cardinal_only = FALSE, source = hacking_module.mod)
	hacking_module.charge_message(src, drain_total)

//MECH, Drains power from the mech to supply your modsuit.
/obj/vehicle/sealed/mecha/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	if(!ninja || !hacking_module)
		return NONE
	to_chat(occupants, "[icon2html(src, occupants)][span_danger("Warning: Unauthorized access through sub-route 4, block H, detected.")]")
	INVOKE_ASYNC(src, PROC_REF(ninjadrain_charge), ninja, hacking_module)
	return COMPONENT_CANCEL_ATTACK_CHAIN

/obj/vehicle/sealed/mecha/proc/ninjadrain_charge(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	var/maxcapacity = FALSE //Safety check
	var/drain = 0 //Drain amount
	var/drain_total = 0
	if(get_charge())
		while(cell.charge > 0 && !maxcapacity)
			drain = rand(NINJA_MIN_DRAIN, NINJA_MAX_DRAIN)
			if(cell.charge < drain)
				drain = cell.charge
			if(hacking_module.mod.get_charge() + drain > hacking_module.mod.get_max_charge())
				drain = hacking_module.mod.get_max_charge() - hacking_module.mod.get_charge()
				maxcapacity = TRUE
			if (do_after(ninja, 1 SECONDS, target = src, cog_icon = null))
				spark_system.start()
				playsound(loc, SFX_SPARKS, 50, TRUE, SHORT_RANGE_SOUND_EXTRARANGE)
				cell.use(drain)
				hacking_module.mod.add_charge(drain)
				drain_total += drain
			else
				break
	hacking_module.charge_message(src, drain_total)

// A Spider Patcher charge belongs to its contract, so changing suits cannot refill it.
/mob/living/silicon/robot/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	var/datum/antagonist/ninja/antag = IS_SPACE_NINJA(ninja)
	var/datum/objective/cyborg_hijack/contract = locate() in antag?.objectives
	if(!contract || !mind || stat == DEAD || shell || has_faction(ROLE_NINJA))
		return NONE
	if(contract.completed)
		ninja.balloon_alert(ninja, "заряд патчера израсходован")
		return COMPONENT_CANCEL_ATTACK_CHAIN
	to_chat(src, span_danger("ВНИМАНИЕ. Обнаружена загрузка Spider Patcher…"))
	INVOKE_ASYNC(src, PROC_REF(ninjadrain_charge), ninja, hacking_module, contract)
	return COMPONENT_CANCEL_ATTACK_CHAIN

/mob/living/silicon/robot/proc/ninjadrain_charge(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module, datum/objective/cyborg_hijack/contract)
	if(!do_after(ninja, 1 MINUTES, target = src, cog_icon = null))
		return
	var/datum/antagonist/ninja/antag = IS_SPACE_NINJA(ninja)
	if(QDELETED(contract) || !(contract in antag?.objectives) || contract.completed || QDELETED(model) || !mind || stat == DEAD || shell || has_faction(ROLE_NINJA))
		return
	if(QDELETED(hacking_module) || hacking_module.mod?.wearer != ninja || !hacking_module.part_activated || !ninja.Adjacent(src))
		return
	var/obj/item/robot_model/spider_clan/chassis = model.transform_to(/obj/item/robot_model/spider_clan, forced = TRUE, transform = FALSE)
	if(!chassis)
		return
	contract.completed = TRUE
	chassis.activate_clan_chassis()
	spark_system.start()
	playsound(loc, SFX_SPARKS, 50, TRUE, SHORT_RANGE_SOUND_EXTRARANGE)
	faction = list(ROLE_NINJA)
	bubble_icon = "syndibot"
	UnlinkSelf()
	ionpulse = TRUE
	QDEL_NULL(radio)
	radio = new /obj/item/radio/borg/spider_clan(src)
	replace_law_set(/datum/ai_laws/ninja_override)
	laws.set_zeroth_law("[ninja.real_name] — ваш куратор в клане Паука. Выполняйте приказы куратора.", force = TRUE)
	to_chat(src, span_boldnotice("Spider Patcher установлен. Вы диверсант клана Паука. Катана, эмиттер сюрикенов и проектор маскировки готовы."))
	show_laws()
	update_icons()
	log_combat(ninja, src, "converted to a Spider Clan cyborg")

/// The contact discharge costs 750 SpiderOS units and grounds an opponent for six seconds.
/mob/living/carbon/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	if(!ninja || src == ninja || !hacking_module?.mod?.active || hacking_module.mod.wearer != ninja)
		return NONE
	if(!hacking_module.drain_power(0.15 * STANDARD_CELL_CHARGE))
		ninja.balloon_alert(ninja, "недостаточно заряда!")
		return NONE
	var/obj/item/mod/module/stealth/ninja/cloak = locate() in hacking_module.mod.modules
	if(cloak?.active)
		cloak.deactivate()
	do_sparks(5, FALSE, loc)
	playsound(src, 'sound/machines/defib/defib_zap.ogg', 50, TRUE)
	visible_message(span_danger("[ninja] бьёт [declent_ru(ACCUSATIVE)] разрядом из перчатки!"), span_userdanger("[ninja] поражает вас разрядом!"))
	Paralyze(0.5 SECONDS)
	Knockdown(6 SECONDS)
	log_combat(ninja, src, "shocked with Spider Clan gloves")
	return COMPONENT_CANCEL_ATTACK_CHAIN

//CAMERAS, emps cameras disabling AI vision
/obj/machinery/camera/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	if(isEmpProof(TRUE))
		balloon_alert(ninja, "camera is shielded!")
		return COMPONENT_CANCEL_ATTACK_CHAIN

	if(!hacking_module.mod.subtract_charge(DEFAULT_CHARGE_DRAIN * 5))
		return

	emp_act(EMP_HEAVY)
	return COMPONENT_CANCEL_ATTACK_CHAIN

//BOTS, overloads them and causes a explosion
/mob/living/basic/bot/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	to_chat(src, span_boldwarning("Your circutry suddenly begins heating up!"))
	if(!do_after(ninja, 1.5 SECONDS, target = src, cog_icon = null))
		return COMPONENT_CANCEL_ATTACK_CHAIN

	if(!hacking_module.mod.subtract_charge(DEFAULT_CHARGE_DRAIN * 7))
		return COMPONENT_CANCEL_ATTACK_CHAIN

	do_sparks(number = 3, cardinal_only = FALSE, source = src)
	playsound(get_turf(src), 'sound/machines/warning-buzzer.ogg', 35, TRUE)
	balloon_alert(ninja, "stand back!")
	addtimer(CALLBACK(GLOBAL_PROC, GLOBAL_PROC_REF(explosion), src, 0, 1, 2, 3), 2.5 SECONDS)
	return COMPONENT_CANCEL_ATTACK_CHAIN

/mob/living/basic/bot/medbot/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	var/static/list/death_cry = list(
		MEDIBOT_VOICED_NO_SAD,
		MEDIBOT_VOICED_OH_FUCK,
	)
	speak(pick(death_cry))
	return ..()

//ENERGY WEAPONS, drains power from the weapon to supply your modsuit
/obj/item/gun/energy/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	if(cell.charge == 0)
		balloon_alert(ninja, "no energy!")
		return COMPONENT_CANCEL_ATTACK_CHAIN

	if(!do_after(ninja, 1.5 SECONDS, target = src, cog_icon = null))
		return COMPONENT_CANCEL_ATTACK_CHAIN

	hacking_module.mod.add_charge(cell.charge)
	hacking_module.charge_message(src, cell.charge)
	cell.charge = 0
	update_appearance()
	visible_message(span_warning("[ninja] drains the energy from the [src]!"))
	do_sparks(number = 3, cardinal_only = FALSE, source = src)
	return COMPONENT_CANCEL_ATTACK_CHAIN

//VENDING MACHINES, overload vending machines to throw its suppy at people
/obj/machinery/vending/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	if(shoot_inventory)
		balloon_alert(ninja, "already hacked!")
		return COMPONENT_CANCEL_ATTACK_CHAIN

	if(!do_after(ninja, 2 SECONDS, target = src, cog_icon = null))
		return COMPONENT_CANCEL_ATTACK_CHAIN

	if(!hacking_module.mod.subtract_charge(DEFAULT_CHARGE_DRAIN * 5))
		return COMPONENT_CANCEL_ATTACK_CHAIN

	do_sparks(number = 3, cardinal_only = FALSE, source = src)
	balloon_alert(ninja, "system overloaded!")
	wires.on_pulse(WIRE_THROW)
	return COMPONENT_CANCEL_ATTACK_CHAIN

//RECYCLER, emaggs the recycler disabling its safety
/obj/machinery/recycler/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	if(obj_flags & EMAGGED)
		balloon_alert(ninja, "already hacked!")
		return COMPONENT_CANCEL_ATTACK_CHAIN

	AI_notify_hack()
	if(!do_after(ninja, 30 SECONDS, target = src, cog_icon = null))
		return COMPONENT_CANCEL_ATTACK_CHAIN

	do_sparks(3, cardinal_only = FALSE, source = src)
	emag_act(ninja)

	return COMPONENT_CANCEL_ATTACK_CHAIN

//ELEVATOR CONTROLS//
/obj/machinery/elevator_control_panel/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	if(obj_flags & EMAGGED)
		balloon_alert(ninja, "already hacked!")
		return COMPONENT_CANCEL_ATTACK_CHAIN

	if(!do_after(ninja, 2 SECONDS, target = src, cog_icon = null))
		return COMPONENT_CANCEL_ATTACK_CHAIN

	do_sparks(3, cardinal_only = FALSE, source = src)
	emag_act(ninja)

	return COMPONENT_CANCEL_ATTACK_CHAIN

//TRAM CONTROLS, overloads the tram causing tram malfunction event only once per round
/obj/machinery/computer/tram_controls/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	var/datum/round_event/tram_malfunction/malfunction_event = locate(/datum/round_event/tram_malfunction) in SSevents.running
	if(malfunction_event)
		balloon_alert(ninja, "tram is already malfunctioning!")
		return COMPONENT_CANCEL_ATTACK_CHAIN

	if(specific_transport_id != TRAMSTATION_LINE_1)
		balloon_alert(ninja, "cannot hack this tram!")
		return COMPONENT_CANCEL_ATTACK_CHAIN

	AI_notify_hack()

	if(!do_after(ninja, 20 SECONDS, target = src, cog_icon = null)) //Shorter due to how incredibly easy it is for someone to (even accidentally) interrupt.
		return COMPONENT_CANCEL_ATTACK_CHAIN

	force_event(/datum/round_event_control/tram_malfunction, "ninja interference")
	malfunction_event = locate(/datum/round_event/tram_malfunction) in SSevents.running
	malfunction_event.end_when *= 2
	for(var/obj/machinery/transport/guideway_sensor/sensor as anything in SStransport.sensors)
		// Since faults are now used instead of straight event end_when var, we make a few of them malfunction
		if(prob(rand(15, 30)))
			sensor.local_fault()

	return COMPONENT_CANCEL_ATTACK_CHAIN

//WINDOOR, emaggs the door open
/obj/machinery/door/window/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	if(!operating && density && hasPower() && !(obj_flags & EMAGGED) && hacking_module.mod.subtract_charge(DEFAULT_CHARGE_DRAIN * 5))
		INVOKE_ASYNC(src, TYPE_PROC_REF(/atom, emag_act))
	return COMPONENT_CANCEL_ATTACK_CHAIN

//BUTTONS, emaggs the button removing access requirements
/obj/machinery/button/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	if(is_operational && !(obj_flags & EMAGGED))
		emag_act(ninja)
	return COMPONENT_CANCEL_ATTACK_CHAIN

//FIRELOCKS, forces the firelock open.
/obj/machinery/door/firedoor/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/hacking_module)
	crack_open()

#undef NINJA_MIN_DRAIN
#undef NINJA_MAX_DRAIN
///Weapon Recall - Teleports your katana to you, prevents gun use.
/obj/item/mod/module/weapon_recall
	name = "\improper MOD weapon recall module"
	desc = "The cornerstone of a clanmember's life as a blademaster, and a module symbolizing their eternal bond with their weapon. \
		This hooks to the micro bluespace drive inside an energy katana's handle, capable of recalling it to the user's \
		skilled hands wherever they are. However, those that make such a bond with their weapon are cursed to \
		fusing their existence with acts of combat, with a singular purpose; Cutting Down Their Opponent. \
		Their hand a hand that is cutting, their body a body that is cutting, their mind, a mind that is cutting. \
		Ranged weapons are forbidden."
	icon_state = "recall"
	removable = FALSE
	module_type = MODULE_USABLE
	use_energy_cost = DEFAULT_CHARGE_DRAIN * 2
	incompatible_modules = list(/obj/item/mod/module/weapon_recall)
	cooldown_time = 0.5 SECONDS
	required_slots = list(ITEM_SLOT_GLOVES, ITEM_SLOT_BACK|ITEM_SLOT_BELT)
	/// The item linked to the module that will get recalled.
	var/obj/item/linked_weapon
	/// The accepted typepath we can link to.
	var/accepted_type = /obj/item/energy_katana

/obj/item/mod/module/weapon_recall/on_part_activation()
	mod.wearer.add_traits(list(TRAIT_NOGUNS, TRAIT_TOSS_GUN_HARD), REF(src))

/obj/item/mod/module/weapon_recall/on_part_deactivation(deleting = FALSE)
	mod.wearer.remove_traits(list(TRAIT_NOGUNS, TRAIT_TOSS_GUN_HARD), REF(src))

/obj/item/mod/module/weapon_recall/on_use()
	if(!linked_weapon)
		var/obj/item/weapon_to_link = mod.wearer.is_holding_item_of_type(accepted_type)
		if(!weapon_to_link)
			balloon_alert(mod.wearer, "нет привязанного оружия!")
			return
		set_weapon(weapon_to_link)
		balloon_alert(mod.wearer, "связь с [linked_weapon.declent_ru(INSTRUMENTAL)] установлена")
		return
	if(linked_weapon in mod.wearer.get_all_contents())
		balloon_alert(mod.wearer, "уже у вас!")
		return
	var/distance = get_dist(mod.wearer, linked_weapon)
	var/in_view = (linked_weapon in view(mod.wearer)) && !(linked_weapon in get_turf(mod.wearer))
	if(!in_view && !drain_power(use_energy_cost * distance))
		balloon_alert(mod.wearer, "недостаточно заряда!")
		return
	linked_weapon.forceMove(linked_weapon.drop_location())
	if(in_view)
		do_sparks(5, FALSE, linked_weapon)
		mod.wearer.visible_message(span_danger("[capitalize(linked_weapon.declent_ru(NOMINATIVE))] летит в сторону [mod.wearer.declent_ru(GENITIVE)]!"), span_warning("Вы протягиваете руку, и [linked_weapon.declent_ru(NOMINATIVE)] летит к вам!"))
		linked_weapon.throw_at(mod.wearer, distance+1, linked_weapon.throw_speed, mod.wearer)
	else
		recall_weapon()

/obj/item/mod/module/weapon_recall/proc/set_weapon(obj/item/weapon)
	linked_weapon = weapon
	var/obj/item/mod/control/pre_equipped/ninja/suit = mod
	var/obj/item/energy_katana/spider_clan/blade = weapon
	if(istype(suit) && istype(blade))
		blade.set_blade_color(suit.clan_color)
	RegisterSignal(linked_weapon, COMSIG_MOVABLE_PRE_IMPACT, PROC_REF(catch_weapon))
	RegisterSignal(linked_weapon, COMSIG_QDELETING, PROC_REF(deleted_weapon))

/obj/item/mod/module/weapon_recall/proc/recall_weapon(caught = FALSE)
	linked_weapon.forceMove(get_turf(src))
	var/alert = ""
	if(mod.wearer.put_in_hands(linked_weapon))
		alert = "[linked_weapon.declent_ru(NOMINATIVE)] телепортируется в вашу руку"
	else if(mod.wearer.equip_to_slot_if_possible(linked_weapon, ITEM_SLOT_BELT, disable_warning = TRUE))
		alert = "[linked_weapon.declent_ru(NOMINATIVE)] закрепляется на вашем поясе"
	else
		alert = "[linked_weapon.declent_ru(NOMINATIVE)] телепортируется под вас"
	if(caught)
		if(mod.wearer.is_holding(linked_weapon))
			alert = "вы ловите [linked_weapon.declent_ru(ACCUSATIVE)]"
		else
			alert = "[linked_weapon.declent_ru(NOMINATIVE)] приземляется под вами"
	else
		do_sparks(5, FALSE, linked_weapon)
	if(alert)
		balloon_alert(mod.wearer, alert)

/obj/item/mod/module/weapon_recall/proc/catch_weapon(obj/item/source, atom/hit_atom, datum/thrownthing/thrownthing)
	SIGNAL_HANDLER

	if(!mod)
		return
	if(hit_atom != mod.wearer)
		return
	INVOKE_ASYNC(src, PROC_REF(recall_weapon), TRUE)
	return COMPONENT_MOVABLE_IMPACT_NEVERMIND

/obj/item/mod/module/weapon_recall/proc/deleted_weapon(obj/item/source)
	SIGNAL_HANDLER

	linked_weapon = null

//Reinforced DNA Lock - Gibs if wrong DNA, emp-proof.
/obj/item/mod/module/dna_lock/reinforced
	name = "\improper MOD reinforced DNA lock module"
	desc = "A module which engages with the various locks and seals tied to the suit's systems, \
		enabling it to only be worn by someone corresponding with the user's exact DNA profile. \
		Due to utilizing a skintight dampening shield, this one is entirely sealed against electromagnetic interference; \
		it also dutifully protects the secrets of the Spider Clan from unknowing outsiders."
	icon_state = "dnalock_ninja"
	use_energy_cost = DEFAULT_CHARGE_DRAIN * 0.5

/obj/item/mod/module/dna_lock/reinforced/on_mod_activation(datum/source, mob/user)
	. = ..()
	if(. != MOD_CANCEL_ACTIVATE || !isliving(user) || user != mod.wearer)
		return
	if(mod.ai_assistant == user)
		to_chat(mod.ai_assistant, span_danger("<B>фАТальНая ОШибкА</B>: 381200-*#00КОД <B>СИНИЙ</B>\nВМЕшАТЕльСТВО ИИ оБНаРуЖЕнно\nДЕЙСтВИе ОТМенЕно"))
		return
	var/mob/living/living_user = user
	to_chat(living_user, span_danger("<B>фАТальНая ОШибкА</B>: 382200-*#00КОД <B>КРАСНЫЙ</B>\nОБНАруЖЕно НЕАВТОРИЗИРОВАННОЕ ИСпОЛЬзоВанИе\nНаЧАЛО ПОДР0СиСТЕМы3 13...\nУНИчТОЖЕНИЕ П-П-ПОЛЬЗОВАТЕЛЯ..."))
	living_user.investigate_log("has been gibbed by using a MODsuit equipped with [src].", INVESTIGATE_DEATHS)
	living_user.gib(DROP_ALL_REMAINS)

/obj/item/mod/module/dna_lock/reinforced/on_emp(datum/source, severity)
	return

//EMP Pulse - In addition to normal shielding, can also launch an EMP itself.
/obj/item/mod/module/emp_shield/pulse
	name = "\improper MOD EMP pulse module"
	desc = "Защищает костюм от ЭМИ и выпускает собственный импульс. Сильный разряд достигает четырёх клеток, слабый — шести."
	icon_state = "emp_pulse"
	module_type = MODULE_USABLE
	use_energy_cost = STANDARD_CELL_CHARGE
	cooldown_time = 4 SECONDS

/obj/item/mod/module/emp_shield/pulse/on_use(mob/activator)
	drain_power(use_energy_cost)
	mod.cancel_clan_concealment()
	playsound(src, 'sound/effects/empulse.ogg', 60, TRUE)
	empulse(src, heavy_range = 4, light_range = 6, emp_source = src)
	var/obj/item/mod/module/spider_clan/smoke/smoke = locate() in mod.modules
	smoke?.auto_smoke()

/// Ninja Status Readout - Like the normal status display (see the base type), but with a clock.
/obj/item/mod/module/status_readout/ninja
	name = "\improper MOD Spider Clan status readout module"
	desc = "A once-common module, this technology unfortunately went out of fashion in the safer regions of space; \
		and, according to the extra markings on this particular unit's casing, right into the arachnid grip of the Spider Clan. \
		Like other similar units, this one hooks into the suit's spine, and is capable of capturing and displaying \
		all possible biometric data of the wearer; sleep, nutrition, fitness, fingerprints, \
		and even useful information such as their overall health and wellness. This one comes with a clock that calibrates to the \
		local system time, and an operational ID number display. The vital monitor's speaker has been removed."
	display_time = TRUE
	sensor_boost = FALSE
	death_sound = null
	death_sound_volume = null

///Energy Net - Ensnares enemies in a net that prevents movement.
/obj/item/mod/module/energy_net
	name = "\improper MOD energy net module"
	desc = "Сковывает цель энергетической сетью на 20 секунд. Сеть можно разбить и освободить пленника раньше."
	icon_state = "energy_net"
	removable = FALSE
	module_type = MODULE_ACTIVE
	use_energy_cost = 0.8 * STANDARD_CELL_CHARGE
	incompatible_modules = list(/obj/item/mod/module/energy_net)
	cooldown_time = 5 SECONDS
	required_slots = list(ITEM_SLOT_GLOVES)
	/// List of all energy nets this module made.
	var/list/energy_nets = list()

/obj/item/mod/module/energy_net/on_part_deactivation(deleting)
	for(var/obj/structure/energy_net/net as anything in energy_nets)
		net.atom_destruction(ENERGY)

/obj/item/mod/module/energy_net/on_select_use(atom/target)
	if(!isliving(target) || target == mod.wearer || !(target in view(mod.wearer)) || (locate(/obj/structure/energy_net) in get_turf(target)))
		return FALSE
	. = ..()
	if(!.)
		return
	var/obj/projectile/net = new /obj/projectile/energy_net(mod.wearer.loc, src)
	net.aim_projectile(target, mod.wearer)
	net.firer = mod.wearer
	playsound(src, 'sound/items/weapons/punchmiss.ogg', 25, TRUE)
	INVOKE_ASYNC(net, TYPE_PROC_REF(/obj/projectile, fire))
	drain_power(use_energy_cost)

/obj/item/mod/module/energy_net/proc/add_net(obj/structure/energy_net/net)
	energy_nets += net
	RegisterSignal(net, COMSIG_QDELETING, PROC_REF(remove_net))

/obj/item/mod/module/energy_net/proc/remove_net(obj/structure/energy_net/net)
	SIGNAL_HANDLER
	energy_nets -= net

/obj/projectile/energy_net
	name = "energy net"
	icon_state = "net_projectile"
	icon = 'icons/obj/clothing/modsuit/mod_modules.dmi'
	damage = 0
	range = 9
	hitsound = 'sound/items/fulton/fultext_deploy.ogg'
	hitsound_wall = 'sound/items/fulton/fultext_deploy.ogg'
	/// Reference to the beam following the projectile.
	var/line
	/// Reference to the energy net module.
	var/datum/weakref/net_module

/obj/projectile/energy_net/Initialize(mapload, net_module)
	. = ..()
	src.net_module = WEAKREF(net_module)

/obj/projectile/energy_net/fire(setAngle)
	if(firer)
		line = firer.Beam(src, "net_beam", 'icons/obj/clothing/modsuit/mod_modules.dmi')
	return ..()

/obj/projectile/energy_net/on_hit(mob/living/target, blocked = 0, pierce_hit)
	. = ..()
	if(!istype(target))
		return
	if(locate(/obj/structure/energy_net) in get_turf(target))
		return
	var/obj/structure/energy_net/net = new /obj/structure/energy_net(target.drop_location())
	QDEL_IN(net, 20 SECONDS)
	var/obj/item/mod/module/energy_net/module = net_module?.resolve()
	if(module)
		module.add_net(net)
		if(module.mod?.wearer == firer)
			module.mod.cancel_clan_concealment()
	firer?.visible_message(span_danger("[firer] поймал [target] с помощью энергосетки!"), span_notice("Вы поймали [target] с помощью энергосетки!"))
	if(target.buckled)
		target.buckled.unbuckle_mob(target, force = TRUE)
	net.buckle_mob(target, force = TRUE)

/obj/projectile/energy_net/Destroy()
	QDEL_NULL(line)
	return ..()

/obj/structure/energy_net
	name = "energy net"
	desc = "It's a net made of green energy."
	icon = 'icons/effects/effects.dmi'
	icon_state = "energynet"
	density = TRUE //Can't pass through.
	anchored = TRUE //Can't drag/grab the net.
	layer = ABOVE_ALL_MOB_LAYER
	plane = ABOVE_GAME_PLANE
	max_integrity = 200
	can_buckle = TRUE
	buckle_lying = 0
	buckle_prevents_pull = TRUE

/obj/structure/energy_net/Initialize(mapload)
	. = ..()
	var/image/underlay = image(icon, "energynet_underlay")
	underlay.layer = BELOW_MOB_LAYER
	SET_PLANE_EXPLICIT(underlay, GAME_PLANE, src)
	add_overlay(underlay)
	ADD_TRAIT(src, TRAIT_DANGEROUS_BUCKLE, INNATE_TRAIT)

/obj/structure/energy_net/play_attack_sound(damage, damage_type = BRUTE, damage_flag = 0)
	if(damage_type == BRUTE || damage_type == BURN)
		playsound(src, 'sound/items/weapons/slash.ogg', 80, TRUE)

/obj/structure/energy_net/atom_destruction(damage_flag)
	for(var/mob/recovered_mob as anything in buckled_mobs)
		recovered_mob.visible_message(span_notice("[recovered_mob] is recovered from the energy net!"), span_notice("You are recovered from the energy net!"), span_hear("You hear a grunt."))
	return ..()

/obj/structure/energy_net/attack_paw(mob/user, list/modifiers)
	return attack_hand(user, modifiers)

/obj/structure/energy_net/user_buckle_mob(mob/living/buckled_mob, mob/user, check_loc = TRUE)
	return//We only want our target to be buckled

/obj/structure/energy_net/user_unbuckle_mob(mob/living/buckled_mob, mob/living/user)
	return//The net must be destroyed to free the target

/// A single-use injector rearmed with ten sheets of uranium.
/obj/item/mod/module/adrenaline_boost
	name = "Адреналиновый заряд"
	desc = "Снимает оглушение, сон и паралич, восстанавливает выносливость. Через семь секунд стимуляторы вызывают отравление. Десять листов урана восполняют заряд."
	icon_state = "adrenaline_boost"
	removable = FALSE
	module_type = MODULE_USABLE
	allow_flags = MODULE_ALLOW_INCAPACITATED
	incompatible_modules = list(/obj/item/mod/module/adrenaline_boost)
	required_slots = list(ITEM_SLOT_BACK|ITEM_SLOT_BELT)
	var/charged = TRUE

/obj/item/mod/module/adrenaline_boost/used(mob/activator)
	if(!charged || !mod.wearer || mod.wearer.stat == DEAD)
		balloon_alert(activator, "инъекция недоступна!")
		return FALSE
	return ..()

/obj/item/mod/module/adrenaline_boost/on_use(mob/activator)
	charged = FALSE
	var/mob/living/carbon/human/wearer = mod.wearer
	wearer.SetAllImmobility(0)
	wearer.SetSleeping(0)
	wearer.adjust_stamina_loss(-75)
	wearer.set_resting(FALSE, instant = TRUE)
	wearer.get_up(instant = TRUE)
	wearer.remove_status_effect(/datum/status_effect/speech/stutter)
	wearer.reagents.add_reagent(/datum/reagent/medicine/synaptizine, 20)
	wearer.reagents.add_reagent(/datum/reagent/medicine/spider_clan_stimulant, 20)
	wearer.log_message("activated the Spider Clan adrenaline injector.", LOG_ATTACK)
	if(IS_SPACE_NINJA(wearer))
		INVOKE_ASYNC(wearer, TYPE_PROC_REF(/atom/movable, say), pick_list_replacements(NINJA_FILE, "lines"), forced = type)
	to_chat(wearer, span_notice("Вы чувствуете мощный прилив адреналина!"))
	addtimer(CALLBACK(wearer, TYPE_PROC_REF(/mob/living/carbon/human, spider_boost_aftereffects)), 7 SECONDS)

/mob/living/carbon/human/proc/spider_boost_aftereffects()
	adjust_tox_loss(30)
	to_chat(src, span_danger("Вы начинаете чувствовать побочные эффекты стимуляторов."))

/obj/item/mod/module/adrenaline_boost/on_install()
	. = ..()
	RegisterSignal(mod, COMSIG_ATOM_ITEM_INTERACTION, PROC_REF(refill))

/obj/item/mod/module/adrenaline_boost/on_uninstall(deleting = FALSE)
	. = ..()
	UnregisterSignal(mod, COMSIG_ATOM_ITEM_INTERACTION)

/obj/item/mod/module/adrenaline_boost/proc/refill(datum/source, mob/user, obj/item/stack/sheet/mineral/uranium/uranium)
	SIGNAL_HANDLER
	if(user != mod.wearer || !istype(uranium))
		return NONE
	if(charged)
		balloon_alert(user, "отсек полон!")
	else if(uranium.use(10))
		charged = TRUE
		balloon_alert(user, "заряд восполнен")
	else
		balloon_alert(user, "нужно 10 листов!")
	return ITEM_INTERACT_SUCCESS

/datum/reagent/medicine/spider_clan_stimulant
	name = "Стимулирующий агент"
	description = "Боевой стимулятор клана Паука. Ускоряет бег, восстанавливает выносливость и сокращает действие оглушения."
	color = "#c8a5dc"
	metabolization_rate = 0.5 * REAGENTS_METABOLISM
	overdose_threshold = 60
	chemical_flags = NONE
	randomized_spawns = REAGENT_SPAWN_NO_RANDOM

/datum/reagent/medicine/spider_clan_stimulant/on_mob_metabolize(mob/living/patient)
	. = ..()
	if(patient.mob_biotypes & MOB_ORGANIC)
		patient.add_movespeed_modifier(/datum/movespeed_modifier/reagent/spider_clan_stimulant)

/datum/reagent/medicine/spider_clan_stimulant/on_mob_end_metabolize(mob/living/patient)
	. = ..()
	patient.remove_movespeed_modifier(/datum/movespeed_modifier/reagent/spider_clan_stimulant)

/datum/movespeed_modifier/reagent/spider_clan_stimulant
	multiplicative_slowdown = -0.5

/datum/reagent/medicine/spider_clan_stimulant/on_mob_life(mob/living/carbon/patient, seconds_per_tick, metabolization_ratio)
	. = ..()
	var/rate = seconds_per_tick * metabolization_ratio
	patient.AdjustAllImmobility(-3 SECONDS * rate)
	patient.adjust_stamina_loss(-3.75 * rate)
	if(patient.health > 0 && patient.health < 50)
		patient.adjust_oxy_loss(-rate, updating_health = FALSE)
		patient.heal_bodypart_damage(brute = rate, burn = rate, updating_health = FALSE)
		. |= UPDATE_MOB_HEALTH

/datum/reagent/medicine/spider_clan_stimulant/overdose_process(mob/living/patient, seconds_per_tick, metabolization_ratio)
	. = ..()
	if(SPT_PROB(18, seconds_per_tick))
		patient.adjust_stamina_loss(2.5 * metabolization_ratio)
		patient.adjust_tox_loss(metabolization_ratio)
		patient.losebreath++
