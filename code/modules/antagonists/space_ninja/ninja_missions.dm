#define NINJA_CONTRACT_GENERIC "Общий контракт"
#define NINJA_CONTRACT_PROTECTOR "Защитник"
#define NINJA_CONTRACT_HACKER "Хакер"
#define NINJA_CONTRACT_KILLER "Ликвидатор"

/datum/antagonist/ninja
	/// Generic contracts never recruit rivals. Admins can also run the other profiles against existing antagonists.
	var/recruit_rivals = TRUE
	/// An administrator may supply a single bespoke order instead of rolling generic objectives.
	var/custom_order

/datum/antagonist/ninja/proc/choose_admin_contract(mob/admin)
	var/random_profile = "Случайная специализация"
	var/custom_profile = "Собственный приказ"
	var/choice = tgui_input_list(admin, "Какой контракт выдать ниндзя?", "Клан Паука", list(random_profile, NINJA_CONTRACT_GENERIC, NINJA_CONTRACT_PROTECTOR, NINJA_CONTRACT_HACKER, NINJA_CONTRACT_KILLER, custom_profile))
	if(!choice)
		return FALSE
	if(choice == custom_profile)
		custom_order = stripped_input(admin, "Какой приказ получил ниндзя?", "Клан Паука")
		if(!custom_order)
			return FALSE
		choice = NINJA_CONTRACT_GENERIC
	mission_name = choice == random_profile ? null : choice
	if(mission_name == NINJA_CONTRACT_GENERIC)
		recruit_rivals = FALSE
		return TRUE
	choice = tgui_alert(admin, "Назначить дополнительные роли подходящим игрокам с включённым предпочтением?", "Противники клана", list("Да", "Только существующие", "Отмена"))
	if(!choice || choice == "Отмена")
		return FALSE
	recruit_rivals = choice == "Да"
	return TRUE

/// Use Dynamic's opt-ins, bans, account age, protected jobs and round population cap.
/datum/antagonist/ninja/proc/recruit_clan_rivals()
	var/rule_type
	switch(mission_name)
		if(NINJA_CONTRACT_PROTECTOR)
			rule_type = /datum/dynamic_ruleset/roundstart/traitor
		if(NINJA_CONTRACT_HACKER)
			rule_type = /datum/dynamic_ruleset/roundstart/vampire
		if(NINJA_CONTRACT_KILLER)
			rule_type = /datum/dynamic_ruleset/roundstart/changeling
		else
			return list()
	var/datum/dynamic_ruleset/rule = new rule_type(SSdynamic.get_config())
	var/list/jobs = rule.get_blacklisted_roles()
	var/list/candidates = list()
	for(var/mob/living/carbon/human/crew in GLOB.alive_player_list)
		if(!crew.client || !crew.mind || crew.mind == owner || crew.stat == DEAD || !is_station_level(crew.z) || crew.is_antag())
			continue
		if(!(crew.mind.assigned_role?.job_flags & JOB_CREW_MEMBER) || (crew.mind.assigned_role.title in jobs))
			continue
		if(HAS_TRAIT(crew, TRAIT_TEMPORARY_BODY) || HAS_TRAIT(crew, TRAIT_MIND_TEMPORARILY_GONE) || (SEND_SIGNAL(crew, COMSIG_MOB_MIND_BEFORE_MIDROUND_ROLL, rule, rule.pref_flag) & CANCEL_ROLL))
			continue
		if(mission_name == NINJA_CONTRACT_HACKER && !crew.dna?.species.is_vampire_compatible())
			continue
		candidates += crew
	candidates = shuffle(rule.trim_candidates(candidates))
	var/cap = rule.get_antag_cap(length(GLOB.joined_player_list), rule.max_antag_cap || rule.min_antag_cap)
	var/list/recruits = list()
	for(var/mob/living/carbon/human/crew as anything in candidates)
		if(length(recruits) >= cap)
			break
		if(QDELETED(crew) || !crew.client || crew.is_antag() || crew.stat == DEAD)
			continue
		var/datum/antagonist/rival = crew.mind.add_antag_datum(rule.preview_antag_datum)
		if(rival)
			recruits += rival
	qdel(rule)
	return recruits

/datum/antagonist/ninja/proc/assign_clan_mission()
	if(mission_name == NINJA_CONTRACT_GENERIC && custom_order)
		var/datum/objective/custom/order = new
		order.owner = owner
		order.explanation_text = custom_order
		objectives += order
		return
	if(!mission_name)
		mission_name = pick(NINJA_CONTRACT_PROTECTOR, NINJA_CONTRACT_HACKER, NINJA_CONTRACT_KILLER)
	var/list/recruits = recruit_rivals ? recruit_clan_rivals() : list()
	var/list/hunters = recruits
	if(mission_name == NINJA_CONTRACT_PROTECTOR && !length(hunters))
		hunters = list()
		for(var/datum/antagonist/rival as anything in GLOB.antagonists)
			if((istype(rival, /datum/antagonist/traitor) || istype(rival, /datum/antagonist/vampire) || istype(rival, /datum/antagonist/changeling)) && (locate(/datum/objective/maroon) in rival.objectives))
				hunters += rival
	var/list/targeted_goals = list()
	switch(mission_name)
		if(NINJA_CONTRACT_GENERIC)
			var/goal_type = pick(/datum/objective/assassinate, /datum/objective/steal)
			targeted_goals = list(goal_type, goal_type)
			if(prob(50))
				targeted_goals += /datum/objective/ninja_frame
			else
				add_demolition_contract()
		if(NINJA_CONTRACT_PROTECTOR)
			targeted_goals = list(/datum/objective/protect/ninja, /datum/objective/ninja_frame, /datum/objective/steal, /datum/objective/steal, /datum/objective/ninja_lesson)
		if(NINJA_CONTRACT_HACKER)
			targeted_goals = list(/datum/objective/steal, /datum/objective/assassinate)
			var/donors = 0
			for(var/datum/mind/vampire as anything in get_antag_minds(/datum/antagonist/vampire))
				var/mob/living/body = vampire.current
				if(vampire == owner || !ishuman(body) || !considered_alive(vampire) || !is_station_level(body.z))
					continue
				if(ispath(body.get_blood_reagent(), /datum/reagent/blood) && (body.get_bloodtype()?.blood_flags & BLOOD_ADD_DNA))
					donors++
			if(donors)
				var/datum/objective/ninja_blood/blood = new
				blood.owner = owner
				blood.target_amount = min(donors, 3)
				blood.update_explanation_text()
				objectives += blood
		if(NINJA_CONTRACT_KILLER)
			targeted_goals = list(/datum/objective/ninja_mindscan, /datum/objective/assassinate, /datum/objective/assassinate)
			add_demolition_contract()
			var/list/quarry = list()
			for(var/datum/mind/changeling as anything in get_antag_minds(/datum/antagonist/changeling))
				if(changeling != owner && considered_alive(changeling) && is_station_level(changeling.current.z))
					quarry += WEAKREF(changeling)
			if(length(quarry) > 1)
				var/datum/objective/ninja_hunt/hunt = new
				hunt.owner = owner
				hunt.quarry = quarry
				hunt.target_amount = max(1, round(length(quarry) / 2))
				hunt.explanation_text = "Истребите генокрадов, проникших на станцию. Требуемое число целей — [hunt.target_amount]."
				objectives += hunt

	if(mission_name == NINJA_CONTRACT_GENERIC || mission_name == NINJA_CONTRACT_HACKER)
		var/hack_type = /datum/objective/research_secrets
		if(prob(50))
			for(var/obj/machinery/ai_law_rack/base/rack as anything in SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/ai_law_rack/base))
				if(rack.can_take_ninja_contract())
					hack_type = /datum/objective/ninja_ai_corrupt
					break
		var/datum/objective/hack = new hack_type()
		hack.owner = owner
		objectives += hack
		if(prob(50))
			targeted_goals += /datum/objective/ninja_mindscan
		else
			var/datum/objective/ninja_cash/cash = new
			cash.owner = owner
			objectives += cash
	var/list/assigned_targets = list()
	for(var/goal_type in targeted_goals)
		var/datum/objective/goal = new goal_type()
		goal.owner = owner
		var/list/blacklist = assigned_targets
		if(istype(goal, /datum/objective/protect/ninja))
			blacklist = assigned_targets.Copy()
			for(var/datum/antagonist/rival as anything in hunters)
				blacklist |= rival.owner
		if(!goal.find_target(list(src), blacklist))
			qdel(goal)
			continue
		objectives += goal
		if(goal.target)
			assigned_targets += goal.target
		if(istype(goal, /datum/objective/protect/ninja))
			assign_client_to_rivals(goal, hunters, length(recruits))

	if(prob(mission_name == NINJA_CONTRACT_HACKER ? 75 : 50))
		for(var/mob/living/silicon/robot/borg in GLOB.silicon_mobs)
			if(!borg.client || !borg.mind || borg.stat == DEAD || borg.shell || borg.has_faction(ROLE_NINJA) || !is_station_level(borg.z))
				continue
			var/datum/objective/cyborg_hijack/hijack = new
			hijack.owner = owner
			objectives += hijack
			break

	var/datum/objective/survive/survival = new
	survival.owner = owner
	objectives += survival

/datum/antagonist/ninja/proc/add_demolition_contract()
	var/list/areas = list()
	for(var/area/station/candidate in get_sorted_areas())
		if(is_station_level(candidate.z) && (candidate.area_flags & VALID_TERRITORY))
			areas += candidate
	if(!length(areas))
		return
	var/datum/objective/plant_explosive/charge = new
	charge.owner = owner
	charge.detonation_location = pick(areas)
	charge.explanation_text = "Установите и взорвите заряд клана в зоне «[charge.detonation_location]»."
	objectives += charge

/// Newly recruited traitors receive the client as a maroon target. Existing rivals only redirect a maroon contract they already hold.
/datum/antagonist/ninja/proc/assign_client_to_rivals(datum/objective/protect/ninja/protection, list/rivals, new_recruits)
	for(var/datum/antagonist/rival as anything in rivals)
		if(!rival.owner?.current || rival.owner == protection.target || rival.owner == owner)
			continue
		var/datum/objective/maroon/contract = locate() in rival.objectives
		if(!contract)
			if(!new_recruits)
				continue
			contract = new
			contract.owner = rival.owner
			rival.objectives += contract
		contract.target = protection.target
		contract.update_explanation_text()
		protection.hunter_contracts += WEAKREF(contract)
		rival.owner.announce_objectives()

/datum/objective/protect/ninja
	var/list/hunter_contracts = list()

/// Keep the linked antagonist goals together when the client enters cryosleep.
/datum/antagonist/ninja/replace_unavailable_objectives(datum/mind/old_target)
	var/datum/objective/protect/ninja/protection = locate() in objectives
	if(!protection || protection.target != old_target)
		return ..()
	var/list/linked_contracts = protection.hunter_contracts.Copy()
	var/list/blacklist = list(old_target)
	for(var/datum/weakref/ref as anything in linked_contracts)
		var/datum/objective/maroon/contract = ref.resolve()
		if(contract)
			blacklist |= contract.owner
	var/replaced = protection.replace_unavailable_target(old_target, blacklist)
	for(var/datum/weakref/ref as anything in linked_contracts)
		var/datum/objective/maroon/contract = ref.resolve()
		if(!contract || contract.target != old_target)
			continue
		if(replaced)
			contract.target = protection.target
			contract.update_explanation_text()
			contract.owner?.announce_objectives()
		else
			contract.cancel_unavailable_target()
	return TRUE

/// Field scanners are issued with the contract. A replacement body can still use the original machines.
/datum/antagonist/ninja/proc/issue_scanner_kits(mob/living/carbon/human/operative)
	if(locate(/datum/objective/ninja_mindscan) in objectives)
		operative.put_in_hands(new /obj/item/ninja_scanner_kit/memory(operative.drop_location()))
	if(locate(/datum/objective/ninja_blood) in objectives)
		operative.put_in_hands(new /obj/item/ninja_scanner_kit/blood(operative.drop_location()))
		// The consumables belong to the contract. Redeploying a machine or cloning the operative cannot issue them again.
		operative.put_in_hands(new /obj/item/storage/box/syringes(operative.drop_location()))

/obj/item/ninja_scanner_kit
	abstract_type = /obj/item/ninja_scanner_kit
	desc = "Складной прибор клана Паука. Для установки встаньте лицом к свободному месту и активируйте комплект в руке."
	icon = 'icons/obj/storage/medkit.dmi'
	lefthand_file = 'icons/mob/inhands/equipment/medical_lefthand.dmi'
	righthand_file = 'icons/mob/inhands/equipment/medical_righthand.dmi'
	w_class = WEIGHT_CLASS_SMALL
	/// Machine assembled when the operative unfolds the kit.
	var/scanner_type

/obj/item/ninja_scanner_kit/Initialize(mapload)
	. = ..()
	if(scanner_type)
		AddComponent(/datum/component/deployable, deploy_time = 3 SECONDS, thing_to_be_deployed = scanner_type, direction_setting = FALSE)

/obj/item/ninja_scanner_kit/memory
	name = "комплект сканера памяти"
	icon_state = "medkit_surgery"
	inhand_icon_state = "medkit-surgical"
	scanner_type = /obj/machinery/ninja_mind_scanner

/obj/item/ninja_scanner_kit/blood
	name = "комплект анализатора крови"
	icon_state = "medkit_brute"
	inhand_icon_state = "medkit-brute"
	scanner_type = /obj/machinery/ninja_blood_scanner

/// Prefer a crew member who is already the target of an assassination contract.
/datum/objective/protect/ninja/find_target(dupe_search_range, list/blacklist)
	var/list/priority = list()
	var/list/crew = get_crewmember_minds()
	for(var/datum/mind/traitor as anything in get_antag_minds(/datum/antagonist/traitor))
		for(var/datum/objective/assassinate/contract in traitor.get_all_objectives())
			if((contract.target in crew) && contract.target != owner && !(contract.target in blacklist) && is_valid_target(contract.target))
				priority |= contract.target
	if(!length(priority))
		return ..()
	target = pick(priority)
	update_explanation_text()
	return target

/datum/objective/ninja_frame/is_valid_target(datum/mind/possible_target)
	return ..() && !HAS_TRAIT(possible_target.current, TRAIT_MINDSHIELD)

/datum/objective/ninja_frame/update_explanation_text()
	if(target)
		explanation_text = "Подставьте [target.name], [job_title_ru(target.assigned_role.title)]. Добейтесь заключения цели под стражу и сохраните ей жизнь."

/datum/objective/ninja_frame/check_completion()
	if(!considered_alive(target, enforce_human = TRUE))
		return FALSE
	var/datum/record/crew/record = find_record(target.name)
	var/area/current_area = get_area(target.current)
	return (record?.wanted_status in list(WANTED_PRISONER, WANTED_PAROLE, WANTED_DISCHARGED)) || istype(current_area, /area/station/security/prison) || istype(current_area, /area/shuttle/escape/brig)

/datum/objective/ninja_cash/New()
	. = ..()
	target_amount = max(1000, FLOOR(SSeconomy.station_total * 0.6, 1000))
	explanation_text = "Добудьте для клана [target_amount] кредитов. Держите наличные или голочипы при себе до конца смены."

/datum/objective/ninja_cash/check_completion()
	if(!considered_alive(owner))
		return FALSE
	var/total = 0
	for(var/obj/item/money in owner.current.get_all_contents())
		total += money.get_item_credit_value()
	return total >= target_amount

/datum/objective/ninja_lesson
	/// Actual damage delivered with the operative's wielded weapon.
	var/damage_dealt = 0

/datum/objective/ninja_lesson/find_target(dupe_search_range, list/blacklist)
	. = ..()
	if(target)
		RegisterSignal(target, COMSIG_MIND_TRANSFERRED, PROC_REF(change_body))
		RegisterSignal(target.current, COMSIG_MOB_AFTER_APPLY_DAMAGE, PROC_REF(count_damage))

/datum/objective/ninja_lesson/proc/change_body(datum/mind/source, mob/previous)
	SIGNAL_HANDLER
	if(previous)
		UnregisterSignal(previous, COMSIG_MOB_AFTER_APPLY_DAMAGE)
	if(source.current)
		RegisterSignal(source.current, COMSIG_MOB_AFTER_APPLY_DAMAGE, PROC_REF(count_damage))

/datum/objective/ninja_lesson/proc/count_damage(mob/living/source, damage, damage_type, def_zone, blocked, wound_bonus, exposed_wound_bonus, sharpness, attack_direction, obj/item/weapon)
	SIGNAL_HANDLER
	if(!completed && damage_type == BRUTE && damage > 0 && weapon && owner?.current?.is_holding(weapon))
		damage_dealt += damage
		if(damage_dealt >= 100)
			completed = TRUE

/datum/objective/ninja_lesson/check_completion()
	return completed && considered_alive(target, enforce_human = TRUE)

/datum/objective/ninja_lesson/update_explanation_text()
	if(target)
		explanation_text = "Преподайте урок [target.name], [job_title_ru(target.assigned_role.title)]. Лично нанесите оружием в руке не менее 100 единиц физического урона. Цель должна выжить."

/datum/objective/ninja_hunt
	/// Minds active when the clan issued this contract.
	var/list/quarry

/datum/objective/ninja_hunt/check_completion()
	var/kills = 0
	for(var/datum/weakref/ref as anything in quarry)
		var/datum/mind/marked = ref.resolve()
		if(!marked || !considered_alive(marked))
			kills++
	return kills >= target_amount

/datum/objective/ninja_blood
	/// Donors whose blood was accepted by the laboratory.
	var/list/samples = list()

/obj/item/clothing/glasses/night/spider_clan
	/// Uploaded to these specific lenses after the clan has analysed the vampire samples.
	var/vampire_countermeasures = FALSE

/obj/item/mod/control/pre_equipped/ninja
	/// The implant defence is powered by the sealed, authenticated suit.
	var/vampire_countermeasures = FALSE

/datum/objective/ninja_blood/proc/finish_analysis(mob/living/carbon/human/operative)
	if(completed || length(samples) < target_amount)
		return
	completed = TRUE
	var/obj/item/clothing/glasses/night/spider_clan/visor = operative.glasses
	if(istype(visor))
		visor.vampire_countermeasures = TRUE
		to_chat(operative, span_notice("Анализатор обновил визор. В режиме защиты от вспышек он блокирует взгляд вампира."))
	var/obj/item/mod/control/pre_equipped/ninja/suit = operative.back
	if(istype(suit) && suit.operator(operative))
		suit.vampire_countermeasures = TRUE
		to_chat(operative, span_notice("Анализатор обновил костюм. При включённом питании он прерывает попытку подчинения ценой повреждения мозга."))

/datum/objective/ninja_blood/update_explanation_text()
	explanation_text = "Разверните выданный анализатор крови на станции. Поместите в него чистую кровь вампиров из шприцев или лабораторных стаканов. Требуемое число разных доноров — [target_amount]."

/datum/objective/ninja_mindscan
	/// Job titles given to the operative as leads.
	var/list/roles = list()
	/// Unique minds already scanned for this objective.
	var/list/scans = list()
	target_amount = 3

/datum/objective/ninja_mindscan/find_target(dupe_search_range, list/blacklist)
	. = ..()
	if(!target)
		return
	roles = list(target.assigned_role.title)
	var/list/other_roles = list()
	var/eligible_crew = 0
	for(var/datum/mind/crew as anything in get_crewmember_minds())
		if(crew == owner || (crew in blacklist) || !crew.assigned_role || !is_valid_target(crew))
			continue
		eligible_crew++
		if(crew.assigned_role != target.assigned_role)
			other_roles |= crew.assigned_role.title
	while(length(roles) < 3 && length(other_roles))
		roles += pick_n_take(other_roles)
	shuffle_inplace(roles)
	set_scan_quota(eligible_crew)

/datum/objective/ninja_mindscan/proc/set_scan_quota(eligible_crew)
	target_amount = clamp(round(eligible_crew / 10), initial(target_amount), 6)
	var/list/hints = list()
	for(var/role in roles)
		hints += job_title_ru(role)
	explanation_text = "Разверните выданный сканер памяти на станции. Клан сузил круг поиска до следующих профессий — [hints.Join(", ")]. Доставляйте сотрудников этих профессий к сканеру живыми. Найдите информатора либо соберите [target_amount] [declension_ru(target_amount, "отчёт", "отчёта", "отчётов")] от разных сотрудников."

#undef NINJA_CONTRACT_GENERIC
#undef NINJA_CONTRACT_PROTECTOR
#undef NINJA_CONTRACT_HACKER
#undef NINJA_CONTRACT_KILLER
