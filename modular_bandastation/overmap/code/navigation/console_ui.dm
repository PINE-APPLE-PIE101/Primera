/// A physical console closes when its user leaves reach. Silicons keep their native access rules.
/obj/machinery/proc/overmap_console_status(mob/user, current_status)
	if(isAdminGhostAI(user) || issilicon(user))
		return current_status
	if(isobserver(user))
		return z && z == user.z ? ui_status_only_living(user, src) : UI_CLOSE
	return Adjacent(user) ? current_status : UI_CLOSE

/// A chart window may cross sectors between its initial payload and the client's ready handshake.
/datum/tgui/overmap_chart
	/// A sector change still needs to reach this window with the next authorized data update.
	var/chart_refresh_pending = FALSE

/datum/tgui/overmap_chart/send_full_update(custom_data, force, always_instant)
	chart_refresh_pending = TRUE
	return ..()

/datum/tgui/overmap_chart/send_update(custom_data, force)
	if(chart_refresh_pending && initialized)
		return send_full_update(custom_data, force)
	return ..()

/// A new browser reports ready. A reused pooled browser acknowledges its ping instead.
/datum/tgui/overmap_chart/on_message(type, list/payload, list/href_list)
	if(type != "ready" && type != "ping/reply")
		return ..()
	process_status()
	if(status <= UI_CLOSE)
		close(can_be_suspended = FALSE)
		return TRUE
	var/first_handshake = !initialized
	. = ..()
	if(first_handshake && chart_refresh_pending)
		send_full_update(always_instant = TRUE)

/// A new page flushes queued messages before ready. A pooled page confirms its new user with a ping.
/datum/tgui/overmap_chart/get_payload(custom_data, with_data, with_static_data)
	if(custom_data || with_data || with_static_data)
		process_status()
		if(status < UI_UPDATE || !initialized)
			if(with_static_data)
				chart_refresh_pending = TRUE
			return ..(null, FALSE, FALSE)
		if(with_static_data)
			chart_refresh_pending = FALSE
			// Status may have recovered since the sender decided whether to request live data.
			return ..(custom_data, TRUE, TRUE)
	return ..()

/// Always update an existing window so TGUI can close it after a change in access.
/obj/machinery/proc/open_overmap_console(mob/user, datum/tgui/ui, interface, title, window_type = /datum/tgui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		if(ui_status(user, ui_state(user)) < UI_UPDATE)
			return null
		ui = new window_type(user, src, interface, title || name)
		if(!ui.open())
			qdel(ui)
			return null
	return ui

/// Interval between updates of an idle console.
#define OVERMAP_IDLE_REFRESH (1.5 SECONDS)

/// Use the normal TGUI cycle for active consoles and a timer for idle or fast updates.
/obj/machinery/proc/apply_overmap_console_refresh(datum/tgui/ui, fast_refresh = 0)
	var/refreshing = !fast_refresh && overmap_console_refreshing()
	ui.set_autoupdate(refreshing)
	if(!refreshing)
		addtimer(CALLBACK(src, PROC_REF(overmap_console_wake)), fast_refresh || OVERMAP_IDLE_REFRESH, TIMER_UNIQUE)

/** Refresh all viewers immediately when the console's update timer fires. */
/obj/machinery/proc/overmap_console_wake()
	// Processing can close a window and remove it from open_uis.
	for(var/datum/tgui/ui as anything in open_uis?.Copy())
		if(QDELETED(ui))
			continue
		// If a disabled window skips ui_interact, the normal cycle will resume it when access returns.
		ui.set_autoupdate(TRUE)
		INVOKE_ASYNC(ui, TYPE_PROC_REF(/datum/tgui, process), SStgui.wait * 0.1, TRUE)

/// Overridden by consoles whose values only change when something happens.
/obj/machinery/proc/overmap_console_refreshing()
	return TRUE

/// Access for a list or text prompt opened from a physical console.
/datum/ui_state/overmap_console_prompt
	/// The machine that opened the prompt.
	var/datum/weakref/console_ref

/datum/ui_state/overmap_console_prompt/New(obj/machinery/computer/console)
	console_ref = WEAKREF(console)
	return ..()

/datum/ui_state/overmap_console_prompt/can_use_topic(src_object, mob/user)
	var/obj/machinery/computer/console = console_ref?.resolve()
	if(!console?.can_interact(user) || console.panel_open)
		return UI_CLOSE
	return console.overmap_console_status(user, UI_INTERACTIVE)

#undef OVERMAP_IDLE_REFRESH
