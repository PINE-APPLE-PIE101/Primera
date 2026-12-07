/// The physical item is replaceable; privileges and work live in the shift roster.
/obj/item/command_tablet
	name = "command tablet"
	desc = "Командный планшет Нанотрейзен. Для входа предъявите личную служебную ID."
	icon = 'modular_bandastation/overmap/icons/command_tablet.dmi'
	icon_state = "command_tablet"
	inhand_icon_state = "electronic"
	lefthand_file = 'icons/mob/inhands/items/devices_lefthand.dmi'
	righthand_file = 'icons/mob/inhands/items/devices_righthand.dmi'
	w_class = WEIGHT_CLASS_SMALL
	var/serial
	var/last_owner
	var/frozen = FALSE
	var/datum/command_tablet_session/session

/obj/item/command_tablet/Initialize(mapload)
	. = ..()
	serial = GLOB.command_tablets.new_id()
	GLOB.command_tablets.tablets[serial] = WEAKREF(src)
	session = new

/obj/item/command_tablet/Destroy()
	GLOB.command_tablets.tablets -= serial
	SStgui.close_uis(src)
	QDEL_NULL(session)
	return ..()

/obj/item/command_tablet/dropped(mob/user, silent)
	session?.logout()
	return ..()

/obj/item/command_tablet/attack_self(mob/user)
	ui_interact(user)
	return TRUE

/obj/item/command_tablet/ui_state(mob/user)
	return GLOB.inventory_state

/obj/item/command_tablet/ui_interact(mob/user, datum/tgui/ui)
	ui ||= SStgui.get_open_ui(user, src)
	if(ui)
		// Let TGUI close the old window and release its pool slot when the tablet leaves the inventory.
		SStgui.try_update_ui(user, src, ui)
		return
	if(ui_status(user, ui_state(user)) < UI_UPDATE)
		return
	ui = new(user, src, "CommandTablet", "Командный планшет")
	if(!ui.open())
		qdel(ui)

/obj/item/command_tablet/ui_close(mob/user)
	if(session.user_ref?.resolve() == user)
		session.logout()

/obj/item/command_tablet/ui_data(mob/user)
	return session.get_data(user, src)

/obj/item/command_tablet/ui_static_data(mob/user)
	var/datum/command_tablet_service/service = GLOB.command_tablets
	var/is_cargo = session.active_record(user, src) && session.signed_role == ACCOUNT_CAR
	var/obj/machinery/trade_hub_core/hub = is_cargo ? session.catalog_hub_ref?.resolve() : null
	return list(
		"catalog" = hub ? service.catalog_data(hub, user) : list(),
		"catalogHub" = hub ? REF(hub) : null,
		"hubs" = is_cargo ? service.hub_data() : list(),
		"suppliers" = service.supplier_data(),
	)

/obj/item/command_tablet/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	. = session.act(action, params, ui.user, src)
	if(. && (action in list("sign_in", "sign_out", "select_catalog_hub")))
		update_static_data(ui.user, ui, always_instant = TRUE)

/obj/item/command_tablet/proc/set_frozen(state)
	frozen = state
	icon_state = frozen ? "command_tablet_frozen" : "command_tablet"
	session.logout()
	SStgui.update_uis(src)

/datum/computer_file/program/command_tasks
	filename = "command_tasks"
	filedesc = "Поручения"
	extended_desc = "Личные служебные поручения и заявки на снабжение."
	program_flags = PROGRAM_REQUIRES_NTNET
	program_icon = FA_ICON_CLIPBOARD_LIST
	tgui_id = "CommandTablet"
	can_run_on_flags = PROGRAM_PDA
	size = 0
	var/datum/command_tablet_session/session

/datum/computer_file/program/command_tasks/can_run(mob/user, loud, access_to_check, downloading, list/access)
	return GLOB.command_tablets.enabled() && ..()

/datum/computer_file/program/command_tasks/Destroy(force)
	QDEL_NULL(session)
	return ..()

/datum/computer_file/program/command_tasks/kill_program(mob/user)
	session?.logout()
	return ..()

/datum/computer_file/program/command_tasks/ui_data(mob/user)
	. = ..()
	if(!session)
		session = new
	. ||= list()
	return . + session.get_data(user, null)

/datum/computer_file/program/command_tasks/ui_static_data(mob/user)
	return list("suppliers" = GLOB.command_tablets.supplier_data())

/datum/computer_file/program/command_tasks/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	if(!computer?.get_ntnet_status() || !session)
		return FALSE
	return session.act(action, params, ui.user, null)

/// Every read and write verifies the user, card, manifest record and current roster assignment.
/datum/command_tablet_session
	var/datum/weakref/user_ref
	var/datum/weakref/card_ref
	var/datum/weakref/record_ref
	var/datum/weakref/catalog_hub_ref
	var/signed_role
	var/notice
	var/notice_kind
	/// Selects optional datasets for the open tablet page. Permissions are checked separately.
	var/view_page = "finance"
	/// Correlates a submitted form with its server response even when other orders arrive simultaneously.
	var/list/order_reply

/datum/command_tablet_session/proc/logout()
	user_ref = null
	card_ref = null
	record_ref = null
	catalog_hub_ref = null
	signed_role = null
	notice = null
	notice_kind = null
	view_page = "finance"
	reset_history()
	order_reply = null

/datum/command_tablet_session/proc/active_record(mob/living/carbon/human/user, obj/item/command_tablet/tablet) as /datum/record/crew
	if(!record_ref || user_ref?.resolve() != user)
		return null
	var/datum/record/crew/record = record_ref.resolve()
	var/datum/command_tablet_service/service = GLOB.command_tablets
	var/obj/item/card/id/card = card_ref?.resolve()
	if(!card || !service.identity_card(user, record, card) || (tablet && (tablet.frozen || !find_functional_ntnet_relay() || service.get_role(record) != signed_role)))
		logout()
		return null
	return record

/datum/command_tablet_session/proc/login(mob/living/carbon/human/user, obj/item/command_tablet/tablet, acting_code)
	logout()
	if(!istype(user) || !GLOB.command_tablets.enabled())
		return "Служебное приложение недоступно."
	if(tablet && (tablet.frozen || !find_functional_ntnet_relay()))
		return "Планшет заморожен или связи с NTNet нет."
	var/datum/command_tablet_service/service = GLOB.command_tablets
	var/datum/record/crew/record = service.find_member(user.mind)
	var/obj/item/card/id/card = service.identity_card(user, record)
	if(!card)
		return "Предъявите свою ID, зарегистрированную в манифесте."
	if(!isnull(acting_code))
		if(!tablet)
			return "Для активации кода нужен командный планшет."
		var/error = service.redeem_acting_code(record, acting_code)
		if(error)
			return error
	var/role = tablet ? service.get_role(record) : null
	if(tablet && !role)
		return "Для входа требуется назначение капитана."
	signed_role = role
	user_ref = WEAKREF(user)
	card_ref = WEAKREF(card)
	record_ref = WEAKREF(record)
	if(tablet)
		tablet.last_owner = record.name
	return null

/datum/command_tablet_session/proc/act(action, list/params, mob/user, obj/item/command_tablet/tablet)
	if(action == "sign_out")
		logout()
		return TRUE
	if(action == "sign_in")
		notice = login(user, tablet, params["actingCode"])
		notice_kind = notice ? "bad" : null
		return TRUE

	var/datum/record/crew/member = active_record(user, tablet)
	if(!member)
		notice = "Войдите с действующей служебной ID."
		notice_kind = "bad"
		return TRUE
	var/role = signed_role
	var/datum/command_tablet_service/service = GLOB.command_tablets
	if(action == "set_view")
		var/page = params["page"]
		if(!tablet || !(page in list("finance", "payment", "tasks", "orders", "history", "access")) || (page == "access" && role != COMMAND_TABLET_CAPTAIN))
			return FALSE
		if(view_page == "history" || page == "history")
			reset_history()
		if(page == "history" && istext(params["reference"]))
			history_reference = copytext_char(params["reference"], 1, MAX_NAME_LEN + 1)
		view_page = page
		return TRUE
	if(action == "history_filter")
		var/page = params["page"]
		if(!tablet || view_page != "history" || !isnum(page) || !IS_FINITE(page) || !ISINTEGER(page) || page < 0)
			return FALSE
		// A delayed filter from another order must not replace the current journal.
		if((params["reference"] || null) != (history_reference || null))
			return FALSE
		history_page = page
		history_type = istext(params["type"]) ? copytext_char(params["type"], 1, MAX_MESSAGE_LEN + 1) : null
		history_account = istext(params["account"]) ? copytext_char(params["account"], 1, MAX_NAME_LEN + 1) : null
		history_since = istext(params["since"]) && length(params["since"]) == 5 ? params["since"] : null
		history_query = istext(params["query"]) ? trim(params["query"], MAX_MESSAGE_LEN + 1) : null
		return TRUE
	if(action == "select_catalog_hub" && tablet && role == ACCOUNT_CAR)
		catalog_hub_ref = WEAKREF(service.find_trade_hub(params["hub"]))
		return TRUE
	var/error
	if(action == "update_task")
		error = service.update_task(member, role, params)
	else if(action == "receive_order")
		error = service.act_order(action, member, role, params, user)
	else if(action == "create_order" && (!tablet || (role && role != COMMAND_TABLET_ADJUTANT)))
		var/request_id = command_tablet_text(params["requestId"], 80)
		if(request_id && order_reply?["requestId"] == request_id && order_reply["orderId"])
			return TRUE
		order_reply = list("requestId" = request_id)
		error = service.create_order(member, role, params, order_reply)
	else if(tablet && role && role != COMMAND_TABLET_ADJUTANT)
		switch(action)
			if("grant", "revoke")
				var/datum/record/crew/target = service.crew_member(params["target"])
				if(!service.set_assignment(member, params["role"], target, revoke = action == "revoke"))
					error = "Назначение недоступно."
			if("freeze", "unfreeze")
				if(!service.change_freeze(member, params["id"], action == "freeze"))
					error = "Устройство недоступно."
			if("create_task")
				error = service.create_task(member, role, params)
			if("transfer", "bonus")
				error = service.transfer(member, role, params, action == "bonus")
			if("review_order", "propose_order", "approve_order", "return_order", "cancel_order", "dispatch_order", "accept_order", "decline_order", "fulfill_order", "assign_pickup", "revoke_pickup")
				error = service.act_order(action, member, role, params, user)
			else
				error = "Неизвестное действие."
	else
		error = "Действие недоступно в этой роли."
	notice = error || "Действие выполнено."
	notice_kind = error ? "bad" : "good"
	return TRUE

/datum/command_tablet_service/proc/change_freeze(datum/record/crew/member, serial, frozen)
	if(get_role(member) != COMMAND_TABLET_CAPTAIN || !istext(serial))
		return FALSE
	var/datum/weakref/entry = tablets[serial]
	var/obj/item/command_tablet/tablet = entry?.resolve()
	if(!tablet || tablet.frozen == frozen)
		return FALSE
	tablet.set_frozen(frozen)
	record_event(frozen ? "Планшет заморожен" : "Планшет разблокирован", "Устройство №[serial]", member.name, tablet.last_owner)
	return TRUE

/// Supply the current overview on every update and load detailed records only on the pages that use them.
/datum/command_tablet_session/proc/get_data(mob/user, obj/item/command_tablet/tablet)
	var/datum/command_tablet_service/service = GLOB.command_tablets
	var/datum/record/crew/member = active_record(user, tablet)
	var/role = member ? signed_role : null
	var/admin = role == COMMAND_TABLET_CAPTAIN
	var/adjunct = role == COMMAND_TABLET_ADJUTANT
	var/can_write = !!role && !adjunct
	var/list/data = list(
		"deviceId" = tablet?.serial,
		"portable" = !!tablet,
		"pda" = !tablet,
		"frozen" = tablet?.frozen || FALSE,
		"authenticated" = !!member,
		"canUseActingCode" = !!(tablet && !member && service.can_use_acting_code()),
		"memberId" = member ? REF(member) : null,
		"role" = role,
		"roleLabel" = admin && service.is_acting_captain(member) ? "ИО капитана" : (service.role_names[role] || "Сотрудник"),
		"canWrite" = can_write,
		"canAdmin" = admin,
		"canCargo" = role == ACCOUNT_CAR,
		"adjunct" = adjunct,
		"notice" = notice,
		"noticeKind" = notice_kind,
		"budgets" = list(),
		"transferBudgets" = list(),
		"crew" = list(),
		"roles" = list(),
		"devices" = list(),
		"tasks" = list(),
		"orders" = list(),
	)
	var/show_history = member && tablet && view_page == "history"
	if(!show_history)
		data["history"] = list()
	if(!member)
		return data

	data["viewPage"] = tablet ? view_page : null
	data["orderReply"] = order_reply
	var/list/task_histories = show_history ? list() : null
	var/list/history_sources = show_history ? list() : null
	data["tasks"] = service.task_data(member, role, include_history = !tablet || view_page == "tasks", history_sources = task_histories)
	var/cargo_logistics = !tablet && service.allows_employee(ACCOUNT_CAR, member)
	data["cargoLogistics"] = cargo_logistics
	data["orders"] = service.order_data(member, role, history_sources, cargo_logistics)
	if(!tablet)
		var/list/request_departments = list()
		for(var/department_id in SSeconomy.department_accounts)
			if(service.can_request_order(member, department_id))
				request_departments += list(list("id" = department_id, "name" = SSeconomy.department_accounts[department_id], "supplierRole" = service.department_role(department_id)))
		data["requestDepartments"] = request_departments
	if(!role)
		return data
	for(var/datum/bank_account/department/account as anything in SSeconomy.departmental_accounts)
		var/spend = service.can_spend(role, account.department_id)
		if(can_write && view_page == "payment")
			data["transferBudgets"] += list(list("id" = account.department_id, "name" = account.account_holder))
		if(!spend && !admin && !adjunct)
			continue
		data["budgets"] += list(list(
			"id" = account.department_id,
			"name" = account.account_holder,
			"supplierRole" = service.department_role(account.department_id),
			"balance" = account.account_balance,
			"reserved" = account.command_tablet_reserved,
			"available" = max(0, account.account_balance - account.command_tablet_reserved),
			"canSpend" = spend,
		))
		if(show_history)
			history_sources += list(account.command_tablet_history)
	if(can_write && (view_page in list("payment", "tasks", "orders", "access")))
		for(var/datum/record/crew/employee as anything in GLOB.manifest.general)
			data["crew"] += list(list(
				"id" = REF(employee),
				"name" = employee.name,
				"rank" = employee.rank,
				"canTask" = view_page != "access" && service.allows_employee(role, employee),
				"canPickup" = view_page == "orders" && role == ACCOUNT_CAR && service.is_pickup_worker(employee),
			))
	if(show_history)
		if(admin || adjunct)
			history_sources += list(service.history)
		history_sources += task_histories
		data += history_data(history_sources)
	if(admin && view_page == "access")
		data["devices"] = service.device_data()
	if(admin && (view_page == "access" || view_page == "tasks"))
		data["roles"] = service.assignment_data()
	return data

/datum/command_tablet_service/proc/assignment_data()
	var/list/result = list()
	for(var/role in role_names)
		if(role == COMMAND_TABLET_CAPTAIN)
			continue
		var/list/row = list("id" = role, "name" = role_names[role], "members" = list())
		for(var/record_ref in assignments)
			if(assignments[record_ref] != role)
				continue
			var/datum/record/crew/record = crew_member(record_ref)
			if(!record)
				continue
			row["holder"] = record_ref
			row["holderName"] = record.name
			row["members"] += list(list("id" = record_ref, "name" = record.name))
		result += list(row)
	return result

/datum/command_tablet_service/proc/device_data()
	var/list/result = list()
	for(var/serial in tablets)
		var/datum/weakref/entry = tablets[serial]
		var/obj/item/command_tablet/tablet = entry.resolve()
		if(tablet)
			result += list(list("id" = serial, "name" = "Планшет №[serial]", "owner" = tablet.last_owner, "frozen" = tablet.frozen))
	return result

/datum/command_tablet_service/proc/task_data(datum/record/crew/member, role, include_history = TRUE, list/history_sources)
	var/list/result = list()
	for(var/task_id in tasks)
		var/datum/command_tablet_task/task = tasks[task_id]
		var/manages_task = task.can_manage(member, role)
		var/is_assignee = task.is_assignee(member, role)
		if(!manages_task && !is_assignee && !(role in list(COMMAND_TABLET_CAPTAIN, COMMAND_TABLET_ADJUTANT)))
			continue
		var/is_open = !(task.status in list("closed", "canceled"))
		var/list/row = list(
			"id" = task_id,
			"status" = task.status,
			"canReport" = is_open && is_assignee && role != COMMAND_TABLET_ADJUTANT,
			"canClose" = is_open && manages_task,
		)
		result += list(row)
		if(!isnull(history_sources))
			history_sources += list(task.history)
			continue
		var/list/assignee_data = list()
		for(var/assignee_id in task.assignees)
			assignee_data += list(list("id" = assignee_id, "name" = task.assignees[assignee_id]))
		row += list(
			"title" = task.title,
			"description" = task.description,
			"author" = task.author_name,
			"target" = task.target_role ? role_names[task.target_role] : task.assignee_names(),
			"assignees" = assignee_data,
			"priority" = task.priority,
			"deadline" = task.deadline,
			"comment" = task.comment,
			"history" = include_history ? task.history : null,
		)
	return result

/datum/command_tablet_service/proc/order_data(datum/record/crew/member, role, list/history_sources, cargo_logistics = FALSE)
	var/list/result = list()
	for(var/order_id in orders)
		var/datum/command_tablet_order/order = orders[order_id]
		var/manages_budget = can_spend(role, order.department_id)
		var/cargo_order = order.supplier_role == ACCOUNT_CAR
		var/sent_to_supplier = !(order.status in list("department_review", "rejected"))
		var/is_supplier = role == order.supplier_role && sent_to_supplier
		var/is_cargo = role == ACCOUNT_CAR && cargo_order
		var/is_recipient = order.recipient_ref == REF(member)
		var/is_requester = order.requester_ref == REF(member)
		var/participant = manages_budget || is_recipient || is_requester || is_supplier || (role in list(COMMAND_TABLET_CAPTAIN, COMMAND_TABLET_ADJUTANT))
		var/cargo_queue = cargo_order && cargo_logistics && sent_to_supplier
		if(!participant && !cargo_queue)
			continue
		var/list/row = list(
			"id" = order_id,
			"groupId" = order.group_id(),
			"status" = order.status,
			"canReview" = order.can_review(member, manages_budget),
			"canPropose" = is_cargo && order.can_quote(),
			"canAccept" = is_supplier && order.can_accept(),
			"canDecline" = is_supplier && order.status == "awaiting_supplier",
			"canFulfill" = is_supplier && order.status == "in_progress",
			"canApprove" = role && role == order_approval_role(order.department_id) && order.status == "proposed" && order.expires > world.time,
			"canCancel" = order.can_cancel(role, manages_budget),
			"canDispatch" = is_cargo && order.delivered < order.purchased,
			"canReceive" = role != COMMAND_TABLET_ADJUTANT && (manages_budget || is_recipient) && order.received < order.delivered,
		)
		result += list(row)
		if(!isnull(history_sources))
			if(role && order.id == order.group_id())
				history_sources += list(order.history)
			continue
		var/obj/machinery/trade_hub_core/hub = order.hub_ref?.resolve()
		var/list/pickups = list()
		if(is_cargo || cargo_queue)
			for(var/pickup_id in order.pickups)
				pickups += list(order.pickups[pickup_id])
		if(is_cargo && order.has_approved_pickup())
			var/list/assignees = list()
			for(var/assignee_id in order.pickup_assignees)
				assignees += list(list("id" = assignee_id, "name" = order.pickup_assignees[assignee_id]))
			row["pickupAssignment"] = list("offerRevision" = order.offer_revision, "assignees" = assignees)
		var/list/rejection
		if(participant && (order.status in list("rejected", "supplier_declined")))
			var/datum/command_tablet_order/rejected = order.status == "rejected" ? orders[order.group_id()] : order
			if(length(rejected.history))
				rejection = rejected.history[rejected.last_event_index || length(rejected.history)]
		row += list(
			"title" = order.title,
			"count" = order.count,
			"purchased" = order.purchased,
			"delivered" = order.delivered,
			"received" = order.received,
			"department" = cargo_order ? SSeconomy.department_accounts[order.department_id] : order_suppliers[department_role(order.department_id)],
			"departmentId" = order.department_id,
			"supplier" = order.supplier_role,
			"supplierName" = order_suppliers[order.supplier_role],
			"stationStock" = order.station_stock,
			"destination" = order.destination,
			"recipient" = order.recipient_ref,
			"recipientName" = order.recipient_name,
			"requesterName" = order.requester_name,
			"reason" = participant ? order.reason : null,
			"rejectionComment" = rejection?["reason"],
			"hub" = hub?.name,
			"pack" = order.pack_name,
			"unitPrice" = participant ? order.unit_price : null,
			"total" = participant && order.unit_price ? order.unit_price * (order.count - order.purchased) : null,
			"expires" = order.expires ? round_timestamp("hh:mm", order.expires - SSticker.round_start_time) : null,
			"pickups" = pickups,
		)
	return result

/// Static catalog shared by the tablet and the employee PDA program.
/datum/command_tablet_service/proc/supplier_data()
	var/list/result = list()
	for(var/role in order_suppliers)
		result += list(list("id" = role, "name" = order_suppliers[role]))
	return result

/datum/command_tablet_service/proc/hub_data()
	var/list/result = list()
	for(var/obj/machinery/trade_hub_core/hub as anything in SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/trade_hub_core))
		result += list(list("id" = REF(hub), "name" = hub.name))
	return result

/datum/command_tablet_service/proc/find_trade_hub(hub_id) as /obj/machinery/trade_hub_core
	if(istext(hub_id))
		return locate(hub_id) in SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/trade_hub_core)
	return null

/datum/command_tablet_service/proc/catalog_data(obj/machinery/trade_hub_core/hub, mob/user)
	var/list/result = list()
	if(!hub.ensure_catalog())
		return result
	var/reputation = hub.get_reputation(user)
	for(var/pack_id in hub.stock)
		var/datum/supply_pack/pack = SSshuttle.trade_hub_supply_packs[pack_id]
		if(!hub.has_available_pack(pack_id, pack, reputation))
			continue
		result += list(list("id" = "[pack_id]", "name" = pack.name))
	return result

#undef COMMAND_TABLET_CAPTAIN
#undef COMMAND_TABLET_ADJUTANT
#undef COMMAND_TABLET_JUSTICE
#undef COMMAND_TABLET_REPRESENTATIVE
