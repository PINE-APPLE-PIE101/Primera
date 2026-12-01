
/mob/living/silicon/robot/Login()
	. = ..()
	if(!. || !client)
		return FALSE
	model?.check_pilot_skin()
	regenerate_icons()
	show_laws(0)
