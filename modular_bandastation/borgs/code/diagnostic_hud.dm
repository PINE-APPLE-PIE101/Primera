/mob/living/silicon/robot
	/// Offset before resizing. Null lets the stock chassis position its HUD normally.
	var/niko_diagnostic_hud_offset
	var/static/list/niko_diagnostic_hud_keys = list(DIAG_STAT_HUD, DIAG_HUD, DIAG_BATT_HUD, DIAG_TRACK_HUD)

/// Keep the four diagnostic indicators together when the visible chassis, pose or direction changes.
/mob/living/silicon/robot/proc/refresh_niko_diagnostic_hud()
	var/new_offset
	if(has_niko_chassis())
		// Visible height above the feet in the 32x64 NiKO DMI, including the antenna tips.
		var/chassis_height = 39
		switch(model.cyborg_base_icon)
			if("service_m")
				chassis_height = (dir & (EAST | WEST)) ? 40 : 41
			if("ninja_m")
				chassis_height = 37
		// hudstat occupies rows 26..32 from the bottom. Leave one clear pixel above the head.
		new_offset = chassis_height - niko_standby_step + 1 - (ICON_SIZE_Y - 7)
	if(new_offset == niko_diagnostic_hud_offset)
		return
	niko_diagnostic_hud_offset = new_offset
	for(var/hud_key in niko_diagnostic_hud_keys)
		var/image/indicator = hud_list?[hud_key]
		if(indicator)
			adjust_hud_position(indicator)

/mob/living/silicon/robot/get_hud_y_offset(image/holder)
	if(holder && !isnull(niko_diagnostic_hud_offset))
		for(var/hud_key in niko_diagnostic_hud_keys)
			if(holder == hud_list?[hud_key])
				// HUD images scale with the mob, while pixel_z is a map-space displacement.
				return round(niko_diagnostic_hud_offset * current_size, 1)
	return ..()
