/obj/machinery/ninja_clonepod
	name = "клон-капсула клана Паука"
	desc = "Записывает облик оперативника. Через 15 секунд после его гибели создаёт на базе одно новое тело с выбранным снаряжением."
	icon = 'icons/obj/machines/spider_clan.dmi'
	icon_state = "ninja_cloning_off"
	density = TRUE
	anchored = TRUE
	resistance_flags = INDESTRUCTIBLE | LAVA_PROOF | FIRE_PROOF | ACID_PROOF
	use_power = NO_POWER_USE
	processing_flags = START_PROCESSING_MANUALLY

/datum/antagonist/ninja
	var/datum/experimental_cloning_record/clone_record
	var/datum/weakref/clonepod_ref
	/// Runs only while a purchased imprint is waiting for its deceased player.
	var/reconstruction_timer

/datum/antagonist/ninja/proc/register_clone(mob/living/carbon/human/subject)
	if(subject != owner.current || !subject.dna || !subject.get_organ_slot(ORGAN_SLOT_BRAIN) || clone_record)
		return FALSE
	for(var/obj/machinery/ninja_clonepod/pod as anything in SSmachines.get_machines_by_type(/obj/machinery/ninja_clonepod))
		if(!pod.is_operational)
			continue
		clonepod_ref = WEAKREF(pod)
		clone_record = new()
		clone_record.create_profile(subject)
		// Native profiles share these lists with the body. A backup must survive later edits and deletion.
		var/datum/dna/imprint = clone_record.dna
		imprint.mutation_index = imprint.mutation_index.Copy()
		imprint.default_mutation_genes = imprint.default_mutation_genes.Copy()
		imprint.mutation_index.RemoveAll(null)
		imprint.default_mutation_genes.RemoveAll(null)
		if(!length(imprint.mutation_index))
			imprint.generate_dna_blocks(mutation_blacklist = list(/datum/mutation/headless))
		RegisterSignal(subject, COMSIG_LIVING_DEATH, PROC_REF(on_clone_subject_death))
		return TRUE
	return FALSE

/datum/antagonist/ninja/apply_innate_effects(mob/living/mob_override)
	. = ..()
	var/mob/living/subject = mob_override || owner.current
	subject.set_spider_clan_hud(TRUE)
	ADD_TRAIT(subject, TRAIT_NOGUNS, REF(src))
	if(clone_record)
		RegisterSignal(subject, COMSIG_LIVING_DEATH, PROC_REF(on_clone_subject_death))

/datum/antagonist/ninja/remove_innate_effects(mob/living/mob_override)
	. = ..()
	var/mob/living/subject = mob_override || owner.current
	if(subject)
		subject.set_spider_clan_hud(FALSE)
		REMOVE_TRAIT(subject, TRAIT_NOGUNS, REF(src))
		if(clone_record)
			UnregisterSignal(subject, COMSIG_LIVING_DEATH)
			stop_reconstruction()

/datum/antagonist/ninja/proc/on_clone_subject_death(mob/living/subject)
	SIGNAL_HANDLER
	stop_reconstruction()
	if(!HAS_TRAIT(subject, TRAIT_SUICIDED))
		reconstruction_timer = addtimer(CALLBACK(src, PROC_REF(reconstruct), WEAKREF(subject)), 15 SECONDS, TIMER_STOPPABLE | TIMER_LOOP)

/datum/antagonist/ninja/proc/stop_reconstruction()
	if(reconstruction_timer)
		deltimer(reconstruction_timer)
		reconstruction_timer = null

/datum/antagonist/ninja/proc/reconstruct(datum/weakref/subject_ref)
	var/obj/machinery/ninja_clonepod/pod = clonepod_ref?.resolve()
	if(!pod || !clone_record || !owner || !(src in owner.antag_datums))
		clear_clone_record()
		return
	var/mob/living/body = owner.current
	if(body && (body != subject_ref.resolve() || body.stat != DEAD || HAS_TRAIT(body, TRAIT_SUICIDED)))
		stop_reconstruction()
		return
	if(!pod.is_operational || (!body?.client && !owner.get_ghost(ghosts_with_clients = TRUE)))
		return
	var/mob/living/carbon/human/replacement = new(pod.drop_location())
	if(body)
		UnregisterSignal(body, COMSIG_LIVING_DEATH)
	clone_record.apply_profile(replacement)
	clear_clone_record()
	owner.transfer_to(replacement, force_key_move = TRUE)
	equip_space_ninja(replacement)
	flick("ninja_cloning_on", pod)
	playsound(pod, 'sound/machines/ping.ogg', 50, TRUE)
	to_chat(replacement, span_notice("Капсула открывается. Это было ваше последнее резервное тело."))
	owner.announce_objectives()

/datum/antagonist/ninja/proc/clear_clone_record()
	stop_reconstruction()
	if(clone_record)
		QDEL_NULL(clone_record.dna)
		QDEL_NULL(clone_record)
	clonepod_ref = null

/datum/antagonist/ninja/Destroy()
	clear_clone_record()
	return ..()
