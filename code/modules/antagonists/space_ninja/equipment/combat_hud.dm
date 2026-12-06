/// The visor follows the suit's power source and its linked weapon, including replacements.
/obj/item/mod/control/pre_equipped/ninja
	var/show_energy_hud = TRUE
	var/show_focus_hud = TRUE
	/// Shared by the visor, clan weapon and smoke emitter.
	var/clan_color = "green"

/obj/item/mod/control/pre_equipped/ninja/process(seconds_per_tick)
	. = ..()
	refresh_combat_hud()

/obj/item/mod/control/pre_equipped/ninja/set_wearer(mob/living/carbon/human/user)
	. = ..()
	RegisterSignal(user, COMSIG_MOB_HUD_CREATED, PROC_REF(refresh_combat_hud))
	RegisterSignals(user, list(COMSIG_MOB_EQUIPPED_ITEM, COMSIG_MOB_UNEQUIPPED_ITEM), PROC_REF(on_optics_changed))
	update_clan_optics()
	refresh_combat_hud()

/obj/item/mod/control/pre_equipped/ninja/unset_wearer()
	UnregisterSignal(wearer, list(COMSIG_MOB_HUD_CREATED, COMSIG_MOB_EQUIPPED_ITEM, COMSIG_MOB_UNEQUIPPED_ITEM))
	clear_combat_hud()
	return ..()

/obj/item/mod/control/pre_equipped/ninja/proc/clear_combat_hud()
	var/datum/hud/hud = wearer?.hud_used
	hud?.remove_screen_object(/atom/movable/screen/spider_energy)
	hud?.remove_screen_object(/atom/movable/screen/spider_focus)
	hud?.remove_screen_object(/atom/movable/screen/spider_dash)

/obj/item/mod/control/pre_equipped/ninja/proc/refresh_combat_hud()
	SIGNAL_HANDLER
	var/datum/hud/hud = wearer?.hud_used
	if(!hud)
		return
	if(!operator(wearer))
		clear_combat_hud()
		return
	var/obj/item/mod/module/weapon_recall/recall = locate() in modules
	var/obj/item/energy_katana/blade = recall?.linked_weapon
	if(show_energy_hud)
		var/atom/movable/screen/energy = hud.screen_objects[/atom/movable/screen/spider_energy] || hud.add_screen_object(/atom/movable/screen/spider_energy, /atom/movable/screen/spider_energy, HUD_GROUP_INFO, update_screen = TRUE)
		energy.icon_state = "ninja_energy_display_[clan_color][get_charge_percent() < 20 ? "_warning" : ""]"
		energy.maptext = MAPTEXT("<center>[round(get_charge())]</center>")
	else
		hud.remove_screen_object(/atom/movable/screen/spider_energy)
	var/datum/martial_art/creeping_widow/style = GET_ACTIVE_MARTIAL_ART(wearer)
	if(show_focus_hud && istype(style))
		var/atom/movable/screen/focus = hud.screen_objects[/atom/movable/screen/spider_focus] || hud.add_screen_object(/atom/movable/screen/spider_focus, /atom/movable/screen/spider_focus, HUD_GROUP_INFO, update_screen = TRUE)
		focus.icon_state = COOLDOWN_FINISHED(style, focus) ? "focus_active_[clan_color]" : "focus"
	else
		hud.remove_screen_object(/atom/movable/screen/spider_focus)
	if(istype(blade) && wearer.is_holding(blade))
		var/atom/movable/screen/dash = hud.screen_objects[/atom/movable/screen/spider_dash] || hud.add_screen_object(/atom/movable/screen/spider_dash, /atom/movable/screen/spider_dash, HUD_GROUP_INFO, update_screen = TRUE)
		dash.icon_state = "arrows_[clamp(blade.jaunt.current_charges, 0, blade.jaunt.max_charges)]"
	else
		hud.remove_screen_object(/atom/movable/screen/spider_dash)

/atom/movable/screen/spider_energy
	name = "Заряд батареи"
	icon = 'icons/hud/ninja_energy.dmi'
	screen_loc = "CENTER:-16,SOUTH+1:16"
	maptext_width = 64
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/atom/movable/screen/spider_focus
	name = "Концентрация «Ползучей вдовы»"
	icon = 'icons/hud/ninja_focus.dmi'
	screen_loc = "EAST-2:23,CENTER-4:14"
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/atom/movable/screen/spider_dash
	name = "Заряды энергорывка"
	icon = 'icons/mob/actions/actions_ninja.dmi'
	screen_loc = "EAST-2:23,CENTER-3:14"
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/obj/item/mod/module/weapon_recall/get_configuration(mob/user)
	. = ..()
	var/obj/item/mod/control/pre_equipped/ninja/suit = mod
	if(istype(suit))
		.["energy_hud"] = add_ui_configuration("Индикатор энергии", "bool", suit.show_energy_hud)
		.["focus_hud"] = add_ui_configuration("Индикатор концентрации", "bool", suit.show_focus_hud)

/obj/item/mod/module/weapon_recall/configure_edit(key, value)
	var/obj/item/mod/control/pre_equipped/ninja/suit = mod
	if(!istype(suit))
		return ..()
	switch(key)
		if("energy_hud")
			suit.show_energy_hud = !!text2num(value)
		if("focus_hud")
			suit.show_focus_hud = !!text2num(value)
		else
			return ..()
	suit.refresh_combat_hud()
