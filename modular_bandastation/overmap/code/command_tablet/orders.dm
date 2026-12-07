/// One requested item with its own quote, delivery and receipt under a shared order number.
/datum/command_tablet_order
	var/id
	/// Ordered line IDs shared by items in the same request; the first ID is the public order number.
	var/list/line_ids
	var/title
	var/count
	var/purchased = 0
	var/delivered = 0
	var/received = 0
	var/department_id
	/// Tablet role responsible for supplying the goods.
	var/supplier_role = ACCOUNT_CAR
	/// Cargo has committed to fulfilling this line with station supplies.
	var/station_stock = FALSE
	var/destination
	var/requester_ref
	var/requester_name
	var/recipient_ref
	var/recipient_name
	var/reason
	var/status = "submitted"
	var/datum/weakref/hub_ref
	var/pack_type
	var/pack_name
	var/unit_price
	var/expires
	var/reserved = 0
	var/expiry_timer
	var/offer_revision = 0
	/// Manifest references and names of cargo technicians authorized to collect this offer.
	var/list/pickup_assignees
	/// Undelivered crates grouped by the offer under which they were bought.
	var/list/pickups = list()
	var/pickup_revision = 0
	/// All lines share the chronological journal. Each remembers its most recent event for per-line decisions.
	var/list/history = list()
	var/last_event_index

/datum/command_tablet_order/Destroy()
	if(expiry_timer)
		deltimer(expiry_timer)
	release_reservation()
	return ..()

/datum/command_tablet_order/proc/release_reservation()
	var/datum/bank_account/department/account = SSeconomy.get_dep_account(department_id)
	if(reserved)
		account?.command_tablet_release(reserved)
		reserved = 0

/datum/command_tablet_order/proc/expire()
	expiry_timer = null
	if(status in list("proposed", "approved"))
		release_reservation()
		status = "submitted"
		append_event("Срок предложения истёк", null, "Резерв освобождён.")
		if(GLOB.command_tablets.orders[id] == src)
			GLOB.command_tablets.notify_role(ACCOUNT_CAR, "Срок предложения по заявке [label()] истёк. Подготовьте новое предложение.", tablet_alert = TRUE)

/datum/command_tablet_order/proc/group_id()
	return line_ids?[1] || id

/datum/command_tablet_order/proc/label()
	return "№[group_id()] · [title]"

/datum/command_tablet_order/proc/append_event(event, actor, detail, whole_order = FALSE)
	history += list(list(
		"time" = round_timestamp("hh:mm"),
		"type" = event,
		"reason" = detail,
		"actor" = actor,
		"reference" = group_id(),
		"to" = line_ids && !whole_order ? title : null,
		"account" = department_id,
	))
	last_event_index = length(history)

/datum/command_tablet_service
	/// Departments with a leadership role that can receive an order.
	var/static/list/order_suppliers = list(
		ACCOUNT_CAR = "Снабжение",
		ACCOUNT_SCI = "Научный отдел",
		ACCOUNT_ENG = "Инженерный отдел",
		ACCOUNT_MED = "Медицинский отдел",
		ACCOUNT_SEC = "Служба безопасности",
		ACCOUNT_SRV = "Сервисный отдел",
		ACCOUNT_EXP = "Экспедиционный отдел",
		COMMAND_TABLET_CAPTAIN = "Командование",
	)

/// Validate the source and supplier before publishing a request or returning its ID to the submitting UI.
/datum/command_tablet_service/proc/create_order(datum/record/crew/member, role, list/params, list/reply)
	var/employee_request = !role
	var/department = params["department"] || (role == COMMAND_TABLET_CAPTAIN ? ACCOUNT_COM : role)
	var/supplier = isnull(params["supplier"]) ? ACCOUNT_CAR : params["supplier"]
	var/destination = command_tablet_text(params["destination"], 120)
	if(!istext(department) || !(department in SSeconomy.department_accounts) || (employee_request ? !can_request_order(member, department) : !can_spend(role, department)))
		return employee_request ? "Выберите бюджет своего отдела." : "Выберите управляемый бюджет."
	if(!istext(supplier) || !(supplier in order_suppliers) || (supplier != ACCOUNT_CAR && supplier == department_role(department)))
		return "Выберите другой отдел для исполнения заявки."
	if(!length(destination))
		return "Укажите место выдачи."
	var/datum/record/crew/recipient = employee_request ? member : crew_member(params["recipient"])
	if(!employee_request && !isnull(params["recipient"]) && (!recipient || !allows_employee(role, recipient)))
		return "Выбранный получатель недоступен вашему отделу."
	var/list/items = ("items" in params) ? params["items"] : list(params)
	if(!islist(items) || !length(items) || length(items) > 20)
		return "Укажите от 1 до 20 позиций."
	var/list/validated_items = list()
	for(var/list/item as anything in items)
		if(!islist(item))
			return "Укажите товар и количество в каждой позиции."
		var/title = command_tablet_text(item["title"], 120)
		var/count = command_tablet_number(item["count"])
		if(!length(title) || !count || count > 100)
			return "Укажите товар и количество от 1 до 100 в каждой позиции."
		validated_items += list(list("title" = title, "count" = count))

	var/group_id = new_id()
	var/list/line_ids = length(validated_items) > 1 ? list() : null
	var/list/group_history
	var/reason = command_tablet_text(params["reason"], 400)
	for(var/index in 1 to length(validated_items))
		var/list/item = validated_items[index]
		var/datum/command_tablet_order/order = new
		order.id = index == 1 ? group_id : "[group_id].[index]"
		if(line_ids)
			line_ids += order.id
			order.line_ids = line_ids
			group_history ||= order.history
			order.history = group_history
		order.title = item["title"]
		order.count = item["count"]
		order.department_id = department
		order.supplier_role = supplier
		order.destination = destination
		if(recipient)
			order.recipient_ref = REF(recipient)
			order.recipient_name = recipient.name
		order.requester_ref = REF(member)
		order.requester_name = member.name
		order.reason = reason
		if(employee_request)
			order.status = "department_review"
		orders[order.id] = order
	var/datum/command_tablet_order/first = orders[group_id]
	if(reply)
		reply["orderId"] = group_id
	if(employee_request)
		first.append_event("Запрошено согласование отдела", member.name, reason, whole_order = TRUE)
		notify_role(department_role(department), "Заявка №[group_id] на согласование от [member.name]: [first.summary()].", tablet_alert = TRUE, exclude = member)
		return null
	first.append_event("Заявка отправлена", member.name, reason, whole_order = TRUE)
	submit_order(first)
	return null

/datum/command_tablet_order/proc/summary()
	return line_ids ? "[title] и ещё [length(line_ids) - 1] поз." : "[title], [count] шт."

/// Forward every line after one departmental decision and send the supplier a single notification.
/datum/command_tablet_service/proc/submit_order(datum/command_tablet_order/order)
	var/next_status = order.supplier_role == ACCOUNT_CAR ? "submitted" : "awaiting_supplier"
	for(var/line_id in order.line_ids || list(order.id))
		var/datum/command_tablet_order/line = orders[line_id]
		line.status = next_status
	notify_role(order.supplier_role, "Новая заявка №[order.id]: [order.summary()] · [order.destination].", tablet_alert = TRUE)

/// Notify both the current head of the requesting department and the individual concerned, once each.
/datum/command_tablet_service/proc/notify_order_source(datum/command_tablet_order/order, member_id, message, tablet_alert)
	var/datum/record/crew/member = crew_member(member_id)
	notify_role(department_role(order.department_id), message, tablet_alert, exclude = member)
	if(member)
		notify_member(member, message, tablet_alert)

/datum/command_tablet_service/proc/can_request_order(datum/record/crew/member, department_id)
	if(!istext(department_id) || !(department_id in SSeconomy.department_accounts))
		return FALSE
	if(department_id == ACCOUNT_CIV)
		var/datum/bank_account/account = member_account(member)
		if(account?.account_job?.paycheck_department != ACCOUNT_CIV)
			return FALSE
	return allows_employee(department_role(department_id), member)

/datum/command_tablet_order/proc/can_review(datum/record/crew/member, manages_budget)
	return status == "department_review" && manages_budget && requester_ref != REF(member) && id == group_id()

/// Once a crate has been purchased, all remaining deliveries use the existing purchase and receipt accounting.
/datum/command_tablet_order/proc/can_accept()
	if(supplier_role == ACCOUNT_CAR)
		return status == "submitted" && !purchased
	return status == "awaiting_supplier"

/// Cargo can revise a quote for the remaining unpurchased packages.
/datum/command_tablet_order/proc/can_quote()
	return supplier_role == ACCOUNT_CAR && purchased < count && (status in list("submitted", "proposed", "approved"))

/// Pickup assignments apply only to the boxes still available under a live approval.
/datum/command_tablet_order/proc/has_approved_pickup()
	return supplier_role == ACCOUNT_CAR && status == "approved" && expires > world.time && purchased < count && hub_ref?.resolve()

/// A requesting department can withdraw an internal order until its supplier marks it ready.
/datum/command_tablet_order/proc/can_cancel(role, manages_budget)
	if(supplier_role == ACCOUNT_CAR)
		return (manages_budget || role == ACCOUNT_CAR) && (can_quote() || (station_stock && status == "in_progress"))
	return manages_budget && (status in list("awaiting_supplier", "in_progress"))

/datum/command_tablet_service/proc/act_order(action, datum/record/crew/member, role, list/params, mob/user)
	var/order_id = params["id"]
	if(!istext(order_id))
		return "Заявка недоступна."
	var/datum/command_tablet_order/order = orders[order_id]
	if(!order)
		return "Заявка недоступна."
	var/manages_budget = can_spend(role, order.department_id)
	var/cargo_order = order.supplier_role == ACCOUNT_CAR
	var/approves_price = cargo_order && role && role == order_approval_role(order.department_id)
	var/is_cargo = cargo_order && role == ACCOUNT_CAR
	var/is_supplier = role == order.supplier_role
	var/comment = command_tablet_text(params["comment"], 400)
	var/datum/bank_account/department/account = SSeconomy.get_dep_account(order.department_id)
	switch(action)
		if("review_order")
			var/approve = params["approve"]
			if(!order.can_review(member, manages_budget) || !isnum(approve) || !(approve in list(TRUE, FALSE)))
				return "Рассмотрение заявки недоступно."
			if(!approve && !length(comment))
				return "Укажите причину отказа."
			var/event = approve ? "Глава согласовал заявку" : "Глава отклонил заявку"
			order.append_event(event, member.name, comment, whole_order = TRUE)
			if(approve)
				submit_order(order)
			else
				for(var/line_id in order.line_ids || list(order.id))
					var/datum/command_tablet_order/line = orders[line_id]
					line.status = "rejected"
			var/datum/record/crew/requester = crew_member(order.requester_ref)
			if(requester)
				notify_member(requester, approve ? "Заявка №[order.id] направлена в отдел «[order_suppliers[order.supplier_role]]»." : "Заявка №[order.id] отклонена. [comment]")
		if("accept_order", "decline_order")
			var/accepted = action == "accept_order"
			if(!is_supplier || (accepted ? !order.can_accept() : order.status != "awaiting_supplier"))
				return "Эту заявку может рассмотреть только руководитель отдела-исполнителя."
			if(!accepted && !length(comment))
				return "Укажите причину отказа."
			order.status = accepted ? "in_progress" : "supplier_declined"
			var/event = accepted ? "Заявка принята в работу" : "Отдел отказал в поставке"
			if(is_cargo && accepted)
				order.station_stock = TRUE
				event = "Снабжение выдаст со станции"
				if(order.expiry_timer)
					deltimer(order.expiry_timer)
					order.expiry_timer = null
				order.hub_ref = null
				order.pack_type = null
				order.pack_name = null
				order.unit_price = null
				order.expires = null
			order.append_event(event, member.name, comment)
			notify_order_source(order, order.requester_ref, "Заявка [order.label()] · [event]. [comment]", TRUE)
		if("fulfill_order")
			if(!is_supplier || order.status != "in_progress")
				return "Этот заказ недоступен для выдачи."
			order.delivered = order.count
			order.status = "ready"
			order.append_event("Заказ готов к выдаче", member.name, "[order.count] шт. · [order.destination]")
			notify_order_source(order, order.recipient_ref, "Заказ [order.label()] готов к выдаче: [order.count] шт. · [order.destination].", TRUE)
		if("propose_order")
			if(!is_cargo || !order.can_quote())
				return "Согласование недоступно."
			return propose_order(order, member, params, user)
		if("approve_order")
			if(!approves_price || order.status != "proposed" || order.expires <= world.time || !order.hub_ref?.resolve())
				return "Предложение уже недоступно."
			var/amount = order.unit_price * (order.count - order.purchased)
			if(!account?.command_tablet_reserve(amount))
				return "Недостаточно свободных средств для резерва."
			order.reserved = amount
			order.status = "approved"
			order.append_event("Лимит согласован", member.name, "[amount] кр. [comment]")
			notify_role(ACCOUNT_CAR, "Заявка [order.label()] согласована. Лимит [amount] кр.", tablet_alert = TRUE)
		if("assign_pickup", "revoke_pickup")
			var/expected_revision = params["offerRevision"]
			if(!is_cargo || !order.has_approved_pickup() || !isnum(expected_revision) || expected_revision != order.offer_revision)
				return "Назначение доступно только по действующему согласованию."
			return change_pickup_assignment(order, member, params["target"], revoke = action == "revoke_pickup")
		if("cancel_order")
			if(!order.can_cancel(role, manages_budget))
				return "Отмена недоступна."
			order.status = "canceled"
			if(cargo_order && !order.station_stock)
				order.release_reservation()
				order.append_event("Остаток отменён", member.name, comment)
			else
				order.append_event("Заказ отменён", member.name, comment)
				if(is_supplier)
					notify_order_source(order, order.requester_ref, "Заказ [order.label()] отменён исполнителем. [comment]", TRUE)
				else
					notify_role(order.supplier_role, "Заказ [order.label()] отменён заказчиком. [comment]", tablet_alert = TRUE)
		if("return_order")
			if(!approves_price || order.status != "proposed")
				return "Предложение недоступно для пересмотра."
			order.status = "submitted"
			order.append_event("Запрошен пересмотр", member.name, comment)
			notify_role(ACCOUNT_CAR, "Заявка [order.label()] возвращена на согласование. [comment]", tablet_alert = TRUE)
		if("dispatch_order")
			var/count = command_tablet_number(params["count"])
			if(!is_cargo || !count || count > order.purchased - order.delivered)
				return "Укажите количество закупленного груза."
			var/source = ""
			if(length(order.pickups))
				var/pickup_id = params["pickup"]
				var/list/pickup = istext(pickup_id) ? order.pickups[pickup_id] : null
				if(!pickup || count > pickup["remaining"] || params["expectedRevision"] != pickup["revision"])
					return "Партия изменилась. Уточните узел и количество доставленного груза."
				pickup["remaining"] -= count
				pickup["revision"] = ++order.pickup_revision
				source = " · [pickup["hub"]]"
				if(!pickup["remaining"])
					order.pickups -= pickup_id
			var/needs_receipt = order.delivered == order.received
			order.delivered += count
			if(order.delivered == order.count)
				order.status = "ready"
			order.append_event("Доставлен груз", member.name, "[count] шт.[source] · [order.destination]")
			notify_order_source(order, order.recipient_ref, "Груз заявки [order.label()] готов к выдаче: [count] шт. · [order.destination].", needs_receipt)
		if("receive_order")
			var/count = command_tablet_number(params["count"])
			if(role == COMMAND_TABLET_ADJUTANT || (!manages_budget && REF(member) != order.recipient_ref) || !count || count > order.delivered - order.received)
				return "Укажите количество доставленного груза."
			if(!isnum(params["expectedReceived"]) || params["expectedReceived"] != order.received)
				return "Часть груза уже получена. Проверьте остаток."
			order.received += count
			if(order.received == order.count)
				order.status = "received"
				if(!cargo_order || order.station_stock)
					notify_role(order.supplier_role, "Заказ [order.label()] получен.", tablet_alert = TRUE)
			order.append_event("Груз получен", member.name, "[count] шт. [comment]")
		else
			return "Неизвестное действие."
	return null

/datum/command_tablet_service/proc/propose_order(datum/command_tablet_order/order, datum/record/crew/member, list/params, mob/user)
	if(order.supplier_role != ACCOUNT_CAR)
		return "Для внутреннего заказа предложение цены недоступно."
	var/hub_id = params["hub"]
	var/pack_id = params["pack"]
	var/unit_price = command_tablet_number(params["unitPrice"])
	var/minutes = command_tablet_number(params["minutes"])
	if(!istext(hub_id) || !istext(pack_id) || !unit_price || !minutes || minutes > 60)
		return "Укажите узел, товар, цену и срок до 60 минут."
	var/obj/machinery/trade_hub_core/hub = find_trade_hub(hub_id)
	if(!hub?.ensure_catalog())
		return "Этот узел недоступен."
	var/pack_type = text2path(pack_id) || pack_id
	var/datum/supply_pack/pack = SSshuttle.trade_hub_supply_packs[pack_type]
	if(!hub.has_available_pack(pack_type, pack, hub.get_reputation(user)))
		return "Этот товар сейчас недоступен в выбранном узле."
	var/needs_approval = order.status != "proposed" || order.expires <= world.time
	order.release_reservation()
	if(order.expiry_timer)
		deltimer(order.expiry_timer)
	order.status = "proposed"
	order.offer_revision++
	order.pickup_assignees = null
	order.pack_type = pack_type
	order.pack_name = pack.name
	order.hub_ref = WEAKREF(hub)
	order.unit_price = unit_price
	order.expires = world.time + (minutes MINUTES)
	order.expiry_timer = addtimer(CALLBACK(order, TYPE_PROC_REF(/datum/command_tablet_order, expire)), minutes MINUTES, TIMER_STOPPABLE)
	order.append_event("Выставлено предложение", member.name, "[pack.name] · [hub.name] · до [unit_price] кр. за ящик")
	notify_role(order_approval_role(order.department_id), "Для заявки [order.label()] выставлено предложение.", tablet_alert = needs_approval)
	return null

/// Cargo prepares the prices, so the captain authorizes purchases on its account.
/datum/command_tablet_service/proc/order_approval_role(department_id)
	return department_id == ACCOUNT_CAR ? COMMAND_TABLET_CAPTAIN : department_role(department_id)

/datum/command_tablet_service/proc/department_role(department_id)
	if(department_id == ACCOUNT_COM)
		return COMMAND_TABLET_CAPTAIN
	if(department_id == ACCOUNT_CIV)
		return ACCOUNT_SRV
	return department_id

/// Use the actual payroll job, independent of the displayed assignment on an ID.
/datum/command_tablet_service/proc/is_pickup_worker(datum/record/crew/member)
	var/datum/bank_account/account = member_account(member)
	return istype(account?.account_job, /datum/job/cargo_technician)

/// Update one crew member's authority under the current offer.
/datum/command_tablet_service/proc/change_pickup_assignment(datum/command_tablet_order/order, datum/record/crew/actor, target_id, revoke)
	if(!istext(target_id))
		return "Выберите грузчика из манифеста."
	var/datum/record/crew/worker = crew_member(target_id)
	var/assigned_name = order.pickup_assignees?[target_id]
	if(revoke)
		if(!assigned_name)
			return "Назначение уже отозвано."
		order.pickup_assignees -= target_id
		order.append_event("Отозвана приёмка с узла", actor.name, assigned_name)
		if(worker)
			notify_member(worker, "Назначение на приёмку по заявке [order.label()] отозвано.")
		return null
	if(!worker || !is_pickup_worker(worker))
		return "Выберите грузчика из манифеста."
	if(assigned_name)
		return null
	LAZYSET(order.pickup_assignees, target_id, worker.name)
	order.append_event("Назначена приёмка с узла", actor.name, worker.name)
	var/obj/machinery/trade_hub_core/hub = order.hub_ref.resolve()
	notify_member(worker, "Заберите груз по заявке [order.label()] в узле «[hub.name]». Заявка доступна в разделе «Согласованные закупки» терминала узла.")
	return null

/// An assigned technician may collect only this order, without a tablet role.
/datum/command_tablet_service/proc/can_collect_order(datum/record/crew/member, datum/command_tablet_order/order)
	return member && (get_role(member) == ACCOUNT_CAR || (order.pickup_assignees?[REF(member)] && is_pickup_worker(member)))

/proc/command_tablet_get_purchase(mob/user, obj/machinery/trade_hub_core/core, pack_type, order_id, token) as /datum/command_tablet_order
	if(!istext(order_id) || !istext(token))
		return null
	var/datum/command_tablet_service/service = GLOB.command_tablets
	var/datum/command_tablet_order/order = service.orders[order_id]
	if(order?.status == "approved" && order.hub_ref?.resolve() == core && order.pack_type == pack_type && order.purchase_token() == token && service.can_collect_order(service.authenticated_member(user), order))
		return order
	return null

/proc/command_tablet_purchase_data(mob/user, obj/machinery/trade_hub_core/core)
	var/list/available_orders = list()
	var/datum/command_tablet_service/service = GLOB.command_tablets
	var/datum/record/crew/member = service.authenticated_member(user)
	if(!member)
		return available_orders
	for(var/order_id in service.orders)
		var/datum/command_tablet_order/order = service.orders[order_id]
		if(order.has_approved_pickup() && order.hub_ref?.resolve() == core && service.can_collect_order(member, order))
			available_orders += list(list(
				"id" = order.id,
				"groupId" = order.group_id(),
				"title" = order.title,
				"pack" = "[order.pack_type]",
				"token" = order.purchase_token(),
				"remaining" = order.count - order.purchased,
				"department" = SSeconomy.department_accounts[order.department_id],
				"destination" = order.destination,
				"recipientName" = order.recipient_name,
			))
	return available_orders

/datum/command_tablet_order/proc/purchase_token()
	return "[id]:[offer_revision]:[purchased]"

/datum/command_tablet_order/proc/validate_purchase(mob/user, obj/machinery/trade_hub_core/core, requested_pack_type, price, token)
	var/datum/command_tablet_service/service = GLOB.command_tablets
	if(status != "approved" || hub_ref?.resolve() != core || pack_type != requested_pack_type || !service.can_collect_order(service.authenticated_member(user), src))
		return "Нет действующего согласования для этой покупки."
	if(token != purchase_token())
		return "Заявка обновилась после предыдущей покупки или согласования."
	if(world.time >= expires || purchased >= count)
		return "Срок или количество по заявке исчерпаны."
	if(price <= 0 || price > unit_price || reserved < unit_price)
		return "Цена выше согласованной или резерв исчерпан."
	return null

/datum/command_tablet_order/proc/commit_purchase(mob/user, obj/machinery/trade_hub_core/core, requested_pack_type, price, atom/movable/shipment, token)
	if(QDELETED(shipment) || validate_purchase(user, core, requested_pack_type, price, token))
		return FALSE
	var/datum/bank_account/department/account = SSeconomy.get_dep_account(department_id)
	if(!account?.command_tablet_charge_reserved(price, "Закупка по заявке [label()]: [pack_name]"))
		return FALSE
	var/list/charge = account.command_tablet_history[length(account.command_tablet_history)]
	charge["reference"] = group_id()
	charge["actor"] = user.real_name
	charge["to"] = core.name
	if(unit_price > price)
		account.command_tablet_release(unit_price - price)
	reserved -= unit_price
	var/needs_dispatch = purchased == delivered
	purchased++
	var/pickup_id = "[offer_revision]"
	var/list/pickup = pickups[pickup_id]
	if(!pickup)
		pickup = list("id" = pickup_id, "hub" = core.name, "pack" = pack_name, "remaining" = 0)
		pickups[pickup_id] = pickup
	pickup["remaining"]++
	pickup["revision"] = ++pickup_revision
	if(purchased == count)
		status = "purchased"
		deltimer(expiry_timer)
		expiry_timer = null
	shipment.name = "[shipment.name] (заявка [label()])"
	append_event("Закуплен ящик", user.real_name, "[pack_name] · [price] кр. · [core.name]")
	if(needs_dispatch)
		GLOB.command_tablets.notify_role(ACCOUNT_CAR, "Груз заявки [label()] закуплен в узле «[core.name]». Заберите его и отметьте доставку.", tablet_alert = TRUE)
	return TRUE
