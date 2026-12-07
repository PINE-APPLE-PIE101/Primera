/// This channel ends inside the standard say pipeline, before radio and world speech.
/datum/saymode/tanya_network
	key = "f"
	mode = "tanya_network"

/datum/saymode/tanya_network/russian
	key = "а"

/datum/saymode/tanya_network/can_be_used_by(mob/living/user)
	// Consume the message even if the relay is unreachable so it cannot fall through to local speech.
	return istype(user, /mob/living/basic/tanya_operator) || istype(user, /mob/living/basic/tanya_droid)

/datum/saymode/tanya_network/handle_message(mob/living/user, message, list/spans = list(), datum/language/language, list/message_mods = list())
	if(!can_be_used_by(user))
		return SAYMODE_MESSAGE_HANDLED
	var/obj/machinery/tanya_relay/relay
	var/label = user.real_name
	var/command_voice = TRUE
	if(istype(user, /mob/living/basic/tanya_droid))
		var/mob/living/basic/tanya_droid/unit = user
		relay = unit.tanya_ref?.resolve()
		if(!relay?.reaches(unit))
			to_chat(user, span_warning("Реле недоступно."))
			return SAYMODE_MESSAGE_HANDLED
		label = unit.network_name()
		command_voice = istype(unit, /mob/living/basic/tanya_droid/commander)
	else
		var/mob/living/basic/tanya_operator/operator = user
		relay = operator.tanya_ref?.resolve()
		if(!relay?.can_operate(operator))
			to_chat(user, span_warning("Реле недоступно."))
			return SAYMODE_MESSAGE_HANDLED
	var/speech_class = command_voice ? "changeling [SPAN_COMMAND]" : "changeling"
	var/text = "<span class='[speech_class]' style='color: #ff69d9'><b>Сеть · [label]:</b> [capitalize_word(trim(message))]</span>"
	var/list/mob/recipients = relay.network_recipients()
	for(var/mob/recipient as anything in recipients)
		to_chat(recipient, "[isobserver(recipient) ? "[FOLLOW_LINK(recipient, user)] " : ""][text]", type = MESSAGE_TYPE_RADIO, avoid_highlighting = recipient == user)
	if(SStts220.is_enabled && !message_mods?["music_no_tts"])
		user.cast_tts(recipients, message, is_local = FALSE, channel_override = CHANNEL_TTS_TELEPATHY)
	user.log_talk(message, LOG_SAY, tag = "relay [REF(relay)] / [label]")
	return SAYMODE_MESSAGE_HANDLED

/// No global camera or station AI is a participant in a squad's private channel.
/obj/machinery/tanya_relay/proc/network_recipients()
	var/list/mob/recipients = list()
	if(operator?.client)
		recipients |= operator
	for(var/mob/living/basic/tanya_droid/unit as anything in droids)
		if(unit.client && reaches(unit))
			recipients |= unit
	for(var/mob/dead/observer/ghost as anything in GLOB.dead_mob_list)
		if(ghost.client)
			recipients |= ghost
	for(var/client/administrator as anything in GLOB.admins)
		if(administrator.mob)
			recipients |= administrator.mob
	return recipients

/mob/living/basic/tanya_droid/radio(message, list/message_mods = list(), list/spans, language)
	. = ..()
	if(.)
		return
	if(message_mods[MODE_HEADSET])
		internal_radio.talk_into(src, message, , spans, language, message_mods)
		return REDUCE_RANGE
	if(message_mods[RADIO_EXTENSION] == RADIO_CHANNEL_CENTCOM || message_mods[RADIO_EXTENSION] == MODE_DEPARTMENT)
		internal_radio.talk_into(src, message, RADIO_CHANNEL_CENTCOM, spans, language, message_mods)
		return REDUCE_RANGE
