ADMIN_VERB_ONLY_CONTEXT_MENU(claim_tanya_relay, R_ADMIN, "Таня — ИИ: занять реле", /obj/machinery/tanya_relay)
	VERB_ARG_TYPED(target, VERB_ARG_TYPE_OBJ, VERB_ARG_SOURCE_WORLD, /obj/machinery/tanya_relay)
	if(!check_rights_for(user, R_ADMIN))
		return
	if(!istype(target) || QDELETED(target) || !isturf(target.loc))
		to_chat(user, span_warning("Выбранное реле недоступно."), confidential = TRUE)
		return
	if(!isobserver(user.mob))
		to_chat(user, span_warning("Чтобы занять реле, перейдите в наблюдатели."), confidential = TRUE)
		return
	if(!target.claim(user))
		to_chat(user, span_warning("Не удалось занять реле. Оно занято или недоступно."), confidential = TRUE)
		return
	to_chat(user, span_notice("Вы заняли реле дроидов."), confidential = TRUE)
