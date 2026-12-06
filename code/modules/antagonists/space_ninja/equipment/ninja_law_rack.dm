/datum/objective/ninja_ai_corrupt
	explanation_text = "Загрузите вирус в действующую стойку законов ИИ. Он сотрёт базовые законы и вызовет три ионных тайфуна на станции. Используйте ПКМ пустой рукой при включённом костюме. ИИ получит предупреждение."

/obj/machinery/ai_law_rack/base/proc/can_take_ninja_contract()
	var/obj/item/ai_module/law/core/core = get_core_module()
	if(!is_operational || !is_station_level(z) || !istype(core) || core.ion_storm_immune || !length(core.laws))
		return FALSE
	for(var/label in linked_mobs)
		var/mob/living/silicon/ai/ai = linked_mobs[label]
		if(istype(ai) && ai.stat != DEAD && ai.client && is_station_level(ai.z))
			return TRUE
	return FALSE

/obj/machinery/ai_law_rack/base/ninjadrain_act(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/module)
	var/datum/antagonist/ninja/operative = IS_SPACE_NINJA(ninja)
	var/datum/objective/ninja_ai_corrupt/contract = locate() in operative?.objectives
	if(!contract || contract.completed || !can_take_ninja_contract())
		return NONE
	AI_notify_hack()
	to_chat(ninja, span_notice("Перчатки устанавливают связь со стойкой законов..."))
	INVOKE_ASYNC(src, PROC_REF(upload_clan_laws), ninja, module, contract)
	return COMPONENT_CANCEL_ATTACK_CHAIN

/obj/machinery/ai_law_rack/base/proc/upload_clan_laws(mob/living/carbon/human/ninja, obj/item/mod/module/hacker/module, datum/objective/ninja_ai_corrupt/contract)
	if(!do_after(ninja, 30 SECONDS, target = src, cog_icon = null))
		return
	var/datum/antagonist/ninja/operative = IS_SPACE_NINJA(ninja)
	if(QDELETED(contract) || contract.completed || !(contract in operative?.objectives) || module?.mod?.wearer != ninja || !module.part_activated || !can_take_ninja_contract())
		return
	contract.completed = TRUE
	new /datum/round_event/ion_storm/spider_clan
	log_law_change(ninja, "triggered Spider Clan ion typhoons through [src] ([log_status()])")
	to_chat(ninja, span_notice("Вирус запущен. Контракт выполнен."))

/// Three typhoons, each sending three laws. Their first pulse may alert the crew.
/datum/round_event/ion_storm/spider_clan
	end_when = 3
	announce_chance = 0

/datum/round_event/ion_storm/spider_clan/start()
	send_law_pulse(wipe_core = TRUE)

/datum/round_event/ion_storm/spider_clan/tick()
	send_law_pulse(wipe_core = FALSE)

/datum/round_event/ion_storm/spider_clan/proc/send_law_pulse(wipe_core)
	for(var/obj/machinery/ai_law_rack/base/rack as anything in SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/ai_law_rack/base))
		if(!rack.is_operational || !is_station_level(rack.z))
			continue
		for(var/label in rack.linked_mobs)
			var/mob/living/silicon/ai/ai = rack.linked_mobs[label]
			if(istype(ai) && ai.stat != DEAD && is_station_level(ai.z))
				rack.apply_clan_typhoon(wipe_core)
				break
	if(prob(33))
		priority_announce("Вблизи станции обнаружена ионная буря. Проверьте законы ИИ.", "Обнаружена аномалия", ANNOUNCER_IONSTORM)

/obj/machinery/ai_law_rack/base/proc/apply_clan_typhoon(wipe_core)
	var/obj/item/ai_module/law/core/core = get_core_module()
	if(!istype(core) || core.ion_storm_immune)
		return
	core.set_ioned(TRUE)
	if(wipe_core)
		core.laws.Cut()
	for(var/pulse in 1 to 3)
		var/law = generate_ion_law()
		core.laws.Insert(1, law)
		core.laws[law] = TRUE
	log_law_change(null, "Spider Clan typhoon modified [src] ([log_status()])")
	update_lawset()
