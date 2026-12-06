/obj/item/mod/module/spider_clan/restoration
	name = "Восстановительный коктейль"
	desc = "Вводит 25 единиц чиюризина. При концентрации от 30 единиц начинается быстрое старение. Десять блюспейс-кристаллов восполняют одну дозу."
	icon_state = "chem_injector"
	allow_flags = MODULE_ALLOW_INCAPACITATED
	var/doses = 3

/obj/item/mod/module/spider_clan/restoration/on_install()
	. = ..()
	RegisterSignal(mod, COMSIG_ATOM_ITEM_INTERACTION, PROC_REF(refill))

/obj/item/mod/module/spider_clan/restoration/on_uninstall(deleting = FALSE)
	. = ..()
	UnregisterSignal(mod, COMSIG_ATOM_ITEM_INTERACTION)

/obj/item/mod/module/spider_clan/restoration/proc/refill(datum/source, mob/user, obj/item/stack/ore/bluespace_crystal/crystals)
	SIGNAL_HANDLER
	if(user != mod.wearer || !istype(crystals))
		return NONE
	if(doses == initial(doses))
		balloon_alert(user, "отсек полон!")
	else if(crystals.use(10))
		doses++
		balloon_alert(user, "доза восполнена")
	else
		balloon_alert(user, "нужно 10 кристаллов!")
	return ITEM_INTERACT_SUCCESS

/obj/item/mod/module/spider_clan/restoration/used(mob/activator)
	if(!doses)
		balloon_alert(activator, "нет доз!")
		return FALSE
	return ..()

/obj/item/mod/module/spider_clan/restoration/on_use(mob/activator)
	doses--
	mod.wearer.reagents.add_reagent(/datum/reagent/medicine/chiyurizine, 25)
	balloon_alert(mod.wearer, "чиюризин введён, осталось: [doses]")

/datum/reagent/medicine/chiyurizine
	name = "Чиюризин"
	description = "Восстанавливает организм до прежнего состояния. Передозировка обращает действие вспять."
	color = "#55ff63"
	taste_description = "течения времени"
	chemical_flags = NONE
	randomized_spawns = REAGENT_SPAWN_NO_RANDOM
	metabolization_rate = 0.25 * REAGENTS_METABOLISM
	overdose_threshold = 30
	/// A full initial dose is needed to start the repair sequence.
	var/primed = FALSE
	var/turf/last_position

/datum/reagent/medicine/chiyurizine/on_mob_life(mob/living/carbon/patient, seconds_per_tick, metabolization_ratio)
	. = ..()
	if(!primed)
		if(volume < 25)
			return
		primed = TRUE
	var/rate = seconds_per_tick * metabolization_ratio
	for(var/datum/reagent/other as anything in holder.reagent_list.Copy())
		if(other != src)
			holder.remove_reagent(other.type, 2.5 * rate)
	if(current_cycle <= 20)
		patient.heal_bodypart_damage(brute = 2.5 * rate, burn = 2.5 * rate, updating_health = FALSE)
		patient.adjust_oxy_loss(-2.5 * rate, updating_health = FALSE)
		patient.adjust_tox_loss(-2.5 * rate, updating_health = FALSE, forced = TRUE)
		patient.adjust_organ_loss(ORGAN_SLOT_BRAIN, -2.5 * rate)
		. |= UPDATE_MOB_HEALTH
	if(current_cycle == 30)
		patient.fully_heal(HEAL_LIMBS | HEAL_ORGANS | HEAL_BLOOD | HEAL_NEGATIVE_DISEASES | HEAL_NEGATIVE_MUTATIONS)
		patient.remove_all_embedded_objects()
	var/mob/living/carbon/human/human_patient = patient
	if(current_cycle > 40 && !overdosed && istype(human_patient) && human_patient.age > 20 && SPT_PROB(20, seconds_per_tick))
		human_patient.age--
	if(isturf(patient.loc) && SPT_PROB(2.5, seconds_per_tick))
		var/obj/effect/temp_visual/spider_rift/rift = new(patient.loc)
		patient.forceMove(rift)
		patient.Sleeping(rift.duration)
		to_chat(patient, span_warning("Время вокруг вас останавливается!"))
	if(isturf(patient.loc) && SPT_PROB(12, seconds_per_tick))
		last_position = patient.loc

/datum/reagent/medicine/chiyurizine/overdose_process(mob/living/carbon/human/patient, seconds_per_tick, metabolization_ratio)
	. = ..()
	if(!istype(patient))
		return
	if(SPT_PROB(35, seconds_per_tick))
		patient.age += rand(1, 3)
		patient.set_dizzy_if_lower(4 SECONDS)
		patient.adjust_confusion_up_to(4 SECONDS, 20 SECONDS)
	if(patient.age >= 100)
		var/outcome = rand(1, 6)
		if(outcome == 1)
			patient.adjust_oxy_loss(500)
			holder.remove_reagent(type, max(volume - 1, 0))
			return
		else if(outcome == 6)
			patient.age = 90
			holder.remove_reagent(type, max(volume - 5, 0))
	if(last_position && isturf(patient.loc) && patient.z == last_position.z && SPT_PROB(5, seconds_per_tick))
		do_teleport(patient, last_position, channel = TELEPORT_CHANNEL_QUANTUM)

/datum/reagent/medicine/chiyurizine/Destroy()
	last_position = null
	return ..()

/obj/effect/temp_visual/spider_rift
	name = "разлом времени"
	desc = "Мерцающая трещина в пространстве-времени."
	icon = 'icons/effects/effects.dmi'
	icon_state = "chronofield"
	randomdir = FALSE

/obj/effect/temp_visual/spider_rift/Initialize(mapload)
	duration = rand(5 SECONDS, 20 SECONDS)
	return ..()

/obj/effect/temp_visual/spider_rift/Destroy()
	var/turf/exit = get_turf(src)
	for(var/mob/living/occupant in contents)
		occupant.forceMove(exit)
	return ..()
