/datum/unit_test/command_tablet_assignments/Run()
	var/datum/command_tablet_service/service = allocate(/datum/command_tablet_service)
	var/datum/record/crew/operator = allocate(/datum/record/crew)
	var/datum/record/crew/replacement = allocate(/datum/record/crew)
	var/datum/record/crew/adjutant = allocate(/datum/record/crew)
	var/datum/record/crew/captain = allocate(/datum/record/crew)
	service.captain_record = WEAKREF(captain)

	TEST_ASSERT(!service.set_assignment(operator, ACCOUNT_ENG, operator), "An unassigned crew member must not grant access.")
	TEST_ASSERT(service.set_assignment(captain, ACCOUNT_ENG, operator), "The captain must be able to appoint a manager.")
	TEST_ASSERT(service.can_spend(service.get_role(operator), ACCOUNT_ENG), "The appointment must grant the engineering budget even without a credential trim.")
	TEST_ASSERT(!service.can_spend(service.get_role(operator), ACCOUNT_MED), "An appointment must not grant a second department's budget.")
	TEST_ASSERT(service.set_assignment(captain, "adjunct", adjutant), "The captain must be able to appoint an adjutant.")
	TEST_ASSERT(!service.can_spend(service.get_role(adjutant), ACCOUNT_ENG), "Adjutants must remain read-only.")
	TEST_ASSERT(service.set_assignment(captain, ACCOUNT_ENG, replacement), "A vacant or occupied manager slot may be reassigned.")
	TEST_ASSERT_NULL(service.get_role(operator), "Replacing a manager must revoke the old permission.")
	TEST_ASSERT(service.can_spend(service.get_role(replacement), ACCOUNT_ENG), "The replacement must gain the budget.")
	TEST_ASSERT(service.set_assignment(captain, "adjunct", adjutant, revoke = TRUE), "The captain must be able to remove an adjutant.")
	TEST_ASSERT_NULL(service.get_role(adjutant), "A revoked adjutant must lose command access.")

/// A retry must not consume the next box of an order, including when a second operator is assigned to collect it.
/datum/unit_test/trade_hub/command_tablet_purchase_replay
	var/list/original_overmap
	var/datum/command_tablet_service/original_service
	var/datum/record/crew/operator_record
	var/datum/record/locked/operator_identity
	var/datum/record/crew/worker_record
	var/datum/record/locked/worker_identity

/datum/unit_test/trade_hub/command_tablet_purchase_replay/Run()
	original_overmap = SSmapping.current_map.overmap
	SSmapping.current_map.overmap = list("station_id" = "command-tablet-test")
	original_service = GLOB.command_tablets
	var/datum/command_tablet_service/service = allocate(/datum/command_tablet_service)
	GLOB.command_tablets = service

	var/mob/living/carbon/human/consistent/operator = allocate(/mob/living/carbon/human/consistent)
	var/datum/mind/mind = allocate(/datum/mind)
	mind.current = operator
	operator.mind = mind
	var/datum/job/quartermaster/job = SSjob.get_job_type(/datum/job/quartermaster)
	mind.assigned_role = job
	var/datum/bank_account/personal = allocate(/datum/bank_account, operator.real_name, job)
	operator.account_id = personal.account_id
	var/obj/item/card/id/advanced/card = allocate(/obj/item/card/id/advanced)
	card.registered_name = operator.real_name
	card.set_account(personal)
	operator.put_in_active_hand(card)
	GLOB.manifest.inject(operator, initial_join = TRUE)
	operator_record = service.find_member(mind)
	TEST_ASSERT_NOTNULL(operator_record, "The operator must have a real crew record.")
	operator_identity = locate(operator_record.lock_ref) in GLOB.manifest.locked
	service.assignments[REF(operator_record)] = ACCOUNT_CAR

	var/obj/machinery/computer/trade_hub/terminal = create_terminal(core)
	operator.forceMove(get_turf(terminal))
	var/mob/living/carbon/human/consistent/worker = allocate(/mob/living/carbon/human/consistent, get_turf(terminal))
	worker.real_name = "Cargo Worker"
	var/datum/mind/worker_mind = allocate(/datum/mind)
	worker_mind.current = worker
	worker.mind = worker_mind
	var/datum/job/worker_job = SSjob.get_job_type(/datum/job/cargo_technician)
	worker_mind.assigned_role = worker_job
	var/datum/bank_account/worker_account = allocate(/datum/bank_account, worker.real_name, worker_job)
	worker.account_id = worker_account.account_id
	var/obj/item/card/id/advanced/worker_card = allocate(/obj/item/card/id/advanced)
	worker_card.registered_name = worker.real_name
	worker_card.set_account(worker_account)
	worker.put_in_active_hand(worker_card)
	GLOB.manifest.inject(worker, initial_join = TRUE)
	worker_record = service.find_member(worker_mind)
	TEST_ASSERT_NOTNULL(worker_record, "The worker must have a real crew record.")
	worker_identity = locate(worker_record.lock_ref) in GLOB.manifest.locked
	var/pack_type = /datum/supply_pack/engineering/tools
	var/datum/supply_pack/pack = SSshuttle.trade_hub_supply_packs[pack_type]
	TEST_ASSERT_NOTNULL(pack, "The test pack must belong to the live catalogue.")
	var/price = core.purchase_price(pack.get_cost(), core.get_reputation(operator))
	core.stock[pack_type] = 2
	var/datum/bank_account/department/engineering = SSeconomy.get_dep_account(ACCOUNT_ENG)
	engineering.account_balance = price * 2
	var/datum/command_tablet_order/order = new
	order.id = service.new_id()
	service.orders[order.id] = order
	order.department_id = ACCOUNT_ENG
	order.count = 2
	order.pack_type = pack_type
	order.pack_name = pack.name
	order.hub_ref = WEAKREF(core)
	order.status = "approved"
	order.unit_price = price
	order.expires = world.time + (1 MINUTES)
	TEST_ASSERT(engineering.command_tablet_reserve(price * 2), "The two boxes must be covered by the same reserve.")
	order.reserved = price * 2

	var/confirmation = order.purchase_token()
	TEST_ASSERT(core.buy("[pack_type]", operator, list(), terminal, order_id = order.id, order_token = confirmation), "The authorized request must issue the first box.")
	var/obj/structure/closet/crate/shipment = locate() in get_turf(output_pad)
	TEST_ASSERT_NOTNULL(shipment, "The charge must produce a crate.")
	qdel(shipment)
	TEST_ASSERT(!core.buy("[pack_type]", operator, list(), terminal, order_id = order.id, order_token = confirmation), "A replay must not issue a second crate.")
	TEST_ASSERT_EQUAL(engineering.account_balance, price, "A replay must leave the remaining reserved funds untouched.")
	TEST_ASSERT_EQUAL(core.stock[pack_type], 1, "A replay must leave the remaining stock untouched.")
	confirmation = order.purchase_token()
	var/list/assignment = list("id" = order.id, "target" = REF(worker_record), "offerRevision" = order.offer_revision)
	TEST_ASSERT(!length(command_tablet_purchase_data(worker, core)), "An unassigned cargo worker must not see the purchase.")
	TEST_ASSERT_NOTNULL(service.act_order("assign_pickup", worker_record, null, assignment, worker), "A cargo worker cannot assign themselves.")
	TEST_ASSERT_NULL(service.act_order("assign_pickup", operator_record, ACCOUNT_CAR, assignment, operator), "The quartermaster can assign an approved pickup to a cargo worker.")
	TEST_ASSERT_EQUAL(length(command_tablet_purchase_data(worker, core)), 1, "The assigned worker must see the order at the terminal.")
	TEST_ASSERT_NULL(service.authenticated_role(worker), "The pickup must not grant a tablet role.")
	worker_card.registered_name = operator.real_name
	TEST_ASSERT(!core.buy("[pack_type]", worker, list(), terminal, order_id = order.id, order_token = confirmation), "An assigned worker must present their own credentials.")
	worker_card.registered_name = worker.real_name
	TEST_ASSERT_NULL(service.act_order("revoke_pickup", operator_record, ACCOUNT_CAR, assignment, operator), "The quartermaster can revoke a pickup assignment.")
	TEST_ASSERT(!core.buy("[pack_type]", worker, list(), terminal, order_id = order.id, order_token = confirmation), "Revocation must invalidate a previously visible purchase.")
	TEST_ASSERT_EQUAL(engineering.account_balance, price, "Rejected pickups must leave the reserve untouched.")
	TEST_ASSERT_NULL(service.act_order("assign_pickup", operator_record, ACCOUNT_CAR, assignment, operator), "The worker can be assigned again.")
	TEST_ASSERT(core.buy("[pack_type]", worker, list(), terminal, order_id = order.id, order_token = confirmation), "An assigned worker must be able to collect the next crate against the same reserve.")
	TEST_ASSERT_EQUAL(engineering.account_balance, 0, "Both successful issuances must be charged exactly once.")
	var/list/pickup = order.pickups["[order.offer_revision]"]
	TEST_ASSERT_EQUAL(pickup?["remaining"], 2, "Both crates must be listed under their issuing hub and offer.")
	TEST_ASSERT_EQUAL(pickup["hub"], core.name, "The pickup must point to the hub that issued the crates.")
	var/list/dispatch = list("id" = order.id, "count" = 1, "pickup" = pickup["id"], "expectedRevision" = pickup["revision"])
	TEST_ASSERT_NULL(service.act_order("dispatch_order", operator_record, ACCOUNT_CAR, dispatch, operator), "Cargo can record delivery from the issued batch.")
	TEST_ASSERT_NOTNULL(service.act_order("dispatch_order", operator_record, ACCOUNT_CAR, dispatch, operator), "Replaying the delivery must not remove another crate from the pickup list.")
	TEST_ASSERT_EQUAL(pickup["remaining"], 1, "The unshipped crate remains listed at the pickup hub.")
	dispatch["expectedRevision"] = pickup["revision"]
	TEST_ASSERT_NULL(service.act_order("dispatch_order", operator_record, ACCOUNT_CAR, dispatch, operator), "Cargo can deliver the last crate with fresh batch data.")
	TEST_ASSERT(!length(order.pickups) && order.status == "ready", "A fully delivered batch must be removed from pickup and ready for handover.")

/datum/unit_test/trade_hub/command_tablet_purchase_replay/Destroy()
	if(original_service)
		GLOB.command_tablets = original_service
		SSmapping.current_map.overmap = original_overmap
		original_service = null
	QDEL_NULL(operator_record)
	QDEL_NULL(operator_identity)
	QDEL_NULL(worker_record)
	QDEL_NULL(worker_identity)
	return ..()

/// A station goal paid by Cargo needs the captain's approval of the quoted purchase.
/datum/unit_test/trade_hub/command_tablet_cargo_approval
	var/list/original_overmap
	var/datum/command_tablet_service/original_service
	var/datum/record/crew/operator_record
	var/datum/record/locked/operator_identity

/datum/unit_test/trade_hub/command_tablet_cargo_approval/Run()
	original_overmap = SSmapping.current_map.overmap
	SSmapping.current_map.overmap = list("station_id" = "command-tablet-test")
	original_service = GLOB.command_tablets
	var/datum/command_tablet_service/service = allocate(/datum/command_tablet_service)
	GLOB.command_tablets = service

	var/obj/machinery/trade_hub_core/corporate/hub = allocate(/obj/machinery/trade_hub_core/corporate/trade_hub_credit_test)
	hub.hub_id = "cargo_approval_[REF(src)]"
	output_pad.hub_id = hub.hub_id
	hub.power_change()
	TEST_ASSERT(hub.ensure_catalog(), "The corporate hub needs its live catalogue.")
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(hub)
	var/mob/living/carbon/human/consistent/operator = allocate(/mob/living/carbon/human/consistent, get_turf(terminal))
	var/datum/mind/mind = allocate(/datum/mind)
	mind.current = operator
	operator.mind = mind
	var/datum/job/quartermaster/job = SSjob.get_job_type(/datum/job/quartermaster)
	mind.assigned_role = job
	var/datum/bank_account/personal = allocate(/datum/bank_account, operator.real_name, job)
	operator.account_id = personal.account_id
	var/obj/item/card/id/advanced/card = allocate(/obj/item/card/id/advanced)
	card.registered_name = operator.real_name
	card.set_account(personal)
	card.set_access(list(ACCESS_CARGO), FORCE_ADD_ALL)
	TEST_ASSERT(operator.put_in_active_hand(card), "The quartermaster must be able to present their ID.")
	GLOB.manifest.inject(operator, initial_join = TRUE)
	operator_record = service.find_member(mind)
	TEST_ASSERT_NOTNULL(operator_record, "The quartermaster needs a manifest entry for a department order.")
	operator_identity = locate(operator_record.lock_ref) in GLOB.manifest.locked
	service.assignments[REF(operator_record)] = ACCOUNT_CAR
	var/datum/record/crew/captain = allocate(/datum/record/crew)
	service.captain_record = WEAKREF(captain)
	var/captain_role = service.get_role(captain)
	var/datum/tgui/ui = create_session(operator, terminal)

	var/pack_type = /datum/supply_pack/engineering/dna_vault
	var/datum/supply_pack/pack = SSshuttle.trade_hub_supply_packs[pack_type]
	remember_pack_flags(pack)
	pack.order_flags |= ORDER_SPECIAL_ENABLED
	var/stock = hub.stock[pack_type]
	var/reputation = hub.get_reputation(operator)
	var/price = hub.purchase_price(pack.get_cost(), reputation)
	var/balance = price * 2
	cargo_account.account_balance = balance
	TEST_ASSERT(terminal.allowed(operator), "The quartermaster's ID must have Cargo access.")
	TEST_ASSERT(hub.has_available_pack(pack_type, pack, reputation), "The corporate supplier must carry the unlocked station goal.")

	var/list/purchase = list("id" = "[pack_type]", "payment" = "cargo")
	terminal.ui_act("buy", purchase, ui)
	TEST_ASSERT(!terminal.ui_data(operator)["receipt"]["success"], "The terminal must refuse to buy the goal directly from Cargo funds.")
	TEST_ASSERT(!hub.buy("[pack_type]", operator, list(), terminal), "Calling the core without an approved order must also fail.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, balance, "Refused purchases must leave the Cargo balance intact.")
	TEST_ASSERT_EQUAL(hub.stock[pack_type], stock, "Refused purchases must leave hub stock intact.")
	TEST_ASSERT_NULL(locate(/obj/structure/closet/crate) in get_turf(output_pad), "Refused purchases must not issue a crate.")

	var/list/request = list(
		"department" = ACCOUNT_CAR,
		"destination" = "Cargo bay",
		"items" = list(
			list("title" = "Cardboard boxes", "count" = 4),
			list("title" = "Station goal", "count" = 1),
			list("title" = "Backup goal package", "count" = 1),
		),
	)
	TEST_ASSERT_NULL(service.create_order(operator_record, service.get_role(operator_record), request), "Cargo must be able to request station supplies and a purchase together.")
	var/list/lines = service.order_data(operator_record, ACCOUNT_CAR)
	TEST_ASSERT_EQUAL(length(lines), 3, "All three lines must be offered to Cargo.")
	var/list/boxes = lines[1]
	var/datum/command_tablet_order/order = service.orders[lines[2]["id"]]
	TEST_ASSERT(boxes["groupId"] && boxes["groupId"] == lines[2]["groupId"], "Both lines must belong to the same visible order.")
	TEST_ASSERT(boxes["canAccept"] && boxes["canPropose"], "Cargo can choose station supplies or a hub quote for a new line.")
	var/list/handover = list("id" = boxes["id"])
	TEST_ASSERT_NOTNULL(service.act_order("accept_order", captain, captain_role, handover, null), "Only the supplier can choose station stock.")
	TEST_ASSERT_NULL(service.act_order("accept_order", operator_record, ACCOUNT_CAR, handover, operator), "Station stock can be accepted without specifying a trade hub.")
	TEST_ASSERT_NOTNULL(service.act_order("fulfill_order", captain, captain_role, handover, null), "Another role cannot hand out the stock.")
	TEST_ASSERT_NULL(service.act_order("fulfill_order", operator_record, ACCOUNT_CAR, handover, operator), "Cargo can mark the four boxes ready for collection.")
	TEST_ASSERT_NOTNULL(service.act_order("fulfill_order", operator_record, ACCOUNT_CAR, handover, operator), "Cargo cannot hand out the same stock twice.")
	handover["count"] = 4
	handover["expectedReceived"] = 0
	TEST_ASSERT_NULL(service.act_order("receive_order", operator_record, ACCOUNT_CAR, handover, operator), "The requesting department can collect all four boxes.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, balance, "Handing out station stock must not debit the budget.")
	TEST_ASSERT_EQUAL(cargo_account.command_tablet_reserved, 0, "Handing out station stock must not reserve money.")
	TEST_ASSERT_EQUAL(hub.stock[pack_type], stock, "The hub stock must be unchanged after a local handover.")
	var/list/quote = list("id" = order.id, "hub" = REF(hub), "pack" = "[pack_type]", "unitPrice" = price, "minutes" = 10)
	TEST_ASSERT_NULL(service.act_order("propose_order", operator_record, ACCOUNT_CAR, quote, operator), "The quartermaster must be able to quote the goal package.")
	TEST_ASSERT_NOTNULL(service.act_order("approve_order", operator_record, ACCOUNT_CAR, quote, operator), "The quartermaster must not approve a Cargo quote.")
	TEST_ASSERT_NOTNULL(service.act_order("approve_order", captain, "adjunct", quote, null), "A read-only role must not approve Cargo spending.")
	var/list/captain_orders = service.order_data(captain, captain_role)
	TEST_ASSERT(find_row(captain_orders, order.id)?["canApprove"], "The captain must see the Cargo offer as awaiting their approval.")
	TEST_ASSERT_EQUAL(cargo_account.command_tablet_reserved, 0, "A proposal does not reserve funds before approval.")
	purchase["payment"] = "department"
	purchase["order_id"] = order.id
	purchase["order_token"] = order.purchase_token()
	terminal.ui_act("buy", purchase, ui)
	TEST_ASSERT(!terminal.ui_data(operator)["receipt"]["success"], "An unapproved quote cannot be bought using its reference.")
	TEST_ASSERT_NULL(service.act_order("approve_order", captain, captain_role, quote, null), "The captain must be able to reserve the quoted cost from Cargo.")
	TEST_ASSERT_EQUAL(cargo_account.command_tablet_reserved, price, "The approval reserves the quoted cost on the Cargo account.")
	TEST_ASSERT(!hub.buy("[pack_type]", operator, list(), terminal, order_id = boxes["id"], order_token = order.purchase_token()), "The warehouse line cannot use its sibling's approved purchase token.")
	quote["id"] = lines[3]["id"]
	TEST_ASSERT_NULL(service.act_order("propose_order", operator_record, ACCOUNT_CAR, quote, operator), "Cargo can quote the same pack for another line.")
	TEST_ASSERT_NULL(service.act_order("approve_order", captain, captain_role, quote, null), "Both lines can have independent reserves for the same pack.")
	TEST_ASSERT(!hub.buy("[pack_type]", operator, list(), terminal, order_id = quote["id"], order_token = order.purchase_token()), "Two approved lines for the same pack must not accept each other's tokens.")
	TEST_ASSERT_NULL(service.act_order("cancel_order", operator_record, ACCOUNT_CAR, quote, operator), "Cargo can withdraw just the backup line.")
	TEST_ASSERT_EQUAL(cargo_account.command_tablet_reserved, price, "Withdrawing the backup must leave the original purchase funded.")
	terminal.ui_act("buy", purchase, ui)
	TEST_ASSERT(terminal.ui_data(operator)["receipt"]["success"], "The approved order must issue the goal package.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, balance - price, "The approved purchase must debit Cargo once.")
	TEST_ASSERT_EQUAL(cargo_account.command_tablet_reserved, 0, "Issuing the package consumes its reservation.")
	TEST_ASSERT_EQUAL(hub.stock[pack_type], stock - 1, "One approved purchase consumes one available package.")
	TEST_ASSERT_NOTNULL(locate(/obj/structure/closet/crate) in get_turf(output_pad), "The package must reach the hub output pad.")

/datum/unit_test/trade_hub/command_tablet_cargo_approval/Destroy()
	if(original_service)
		GLOB.command_tablets = original_service
		SSmapping.current_map.overmap = original_overmap
	QDEL_NULL(operator_record)
	QDEL_NULL(operator_identity)
	return ..()

/datum/unit_test/trade_hub/command_tablet_catalog/Run()
	var/datum/command_tablet_service/service = allocate(/datum/command_tablet_service)
	var/datum/record/crew/member = allocate(/datum/record/crew)
	var/datum/command_tablet_order/order = allocate(/datum/command_tablet_order)
	order.department_id = ACCOUNT_ENG
	order.count = 1
	var/private_pack = /datum/supply_pack/engineering/tools
	var/public_pack = /datum/supply_pack/engineering/portapump
	var/depleted_pack = /datum/supply_pack/engineering/space_heater
	var/foreign_pack = /datum/supply_pack/engineering/portascrubber
	core.catalogue_initialized = TRUE
	core.stock = list()
	core.stock[private_pack] = 2
	core.stock[public_pack] = 1
	core.stock[depleted_pack] = 0
	core.private_packs = list(private_pack)
	core.nt_reputation = 50
	var/mob/living/carbon/human/consistent/operator = allocate(/mob/living/carbon/human/consistent)
	var/datum/mind/mind = allocate(/datum/mind)
	mind.current = operator
	operator.mind = mind
	mind.assigned_role = SSjob.get_job_type(/datum/job/quartermaster)

	var/list/catalog = service.catalog_data(core, operator)
	TEST_ASSERT_EQUAL(length(catalog), 1, "Only in-stock local offers visible to the operator belong in the catalogue.")
	TEST_ASSERT_EQUAL(catalog[1]["id"], "[public_pack]", "A department can request a public pack that requires personal ID access for cash purchases.")
	var/list/params = list("hub" = REF(core), "pack" = "[private_pack]", "unitPrice" = 1000, "minutes" = 10)
	TEST_ASSERT_NOTNULL(service.propose_order(order, member, params, operator), "A quote must be refused below the hub's reputation threshold.")
	params["pack"] = "[depleted_pack]"
	TEST_ASSERT_NOTNULL(service.propose_order(order, member, params, operator), "A quote must be refused once the hub runs out of stock.")
	params["pack"] = "[foreign_pack]"
	TEST_ASSERT_NOTNULL(service.propose_order(order, member, params, operator), "A quote must be refused for a pack absent from the hub.")
	TEST_ASSERT_EQUAL(order.status, "submitted", "Rejected offers must leave the request untouched.")

	core.nt_reputation = 80
	catalog = service.catalog_data(core, operator)
	TEST_ASSERT_EQUAL(length(catalog), 2, "Meeting the reputation threshold must reveal the private pack.")
	params["pack"] = "[private_pack]"
	TEST_ASSERT_NULL(service.propose_order(order, member, params, operator), "The newly unlocked offer must be eligible for a quote.")
	TEST_ASSERT_EQUAL(order.pack_type, private_pack, "The quote must use the chosen pack.")

/datum/unit_test/command_tablet_employee_order/Run()
	var/datum/command_tablet_service/service = allocate(/datum/command_tablet_service)
	var/mob/living/carbon/human/consistent/employee = allocate(/mob/living/carbon/human/consistent)
	var/datum/mind/mind = allocate(/datum/mind)
	mind.current = employee
	employee.mind = mind
	var/datum/job/job = SSjob.get_job_type(/datum/job/station_engineer)
	mind.assigned_role = job
	var/datum/bank_account/personal = allocate(/datum/bank_account, employee.real_name, job)
	employee.account_id = personal.account_id
	GLOB.manifest.inject(employee, initial_join = TRUE)
	var/datum/record/crew/member = service.find_member(mind)
	TEST_ASSERT_NOTNULL(member, "The employee needs a manifest record.")
	allocated += member
	var/datum/record/locked/identity = locate(member.lock_ref) in GLOB.manifest.locked
	allocated += identity
	var/datum/record/crew/head = allocate(/datum/record/crew)
	var/datum/record/crew/cargo = allocate(/datum/record/crew)
	service.assignments[REF(head)] = ACCOUNT_ENG
	service.assignments[REF(cargo)] = ACCOUNT_CAR
	var/datum/bank_account/department/account = SSeconomy.get_dep_account(ACCOUNT_ENG)
	var/initial_reserve = account.command_tablet_reserved
	var/list/spares = list("title" = "Spare parts", "count" = 1)
	var/list/params = list(
		"department" = ACCOUNT_MED,
		"destination" = "Engineering storage",
		"items" = list(list("title" = "Tools", "count" = 2), spares),
	)
	TEST_ASSERT_NOTNULL(service.create_order(member, null, params), "An employee must not request supplies from another department.")
	params["department"] = ACCOUNT_ENG
	spares["count"] = 0
	TEST_ASSERT_NOTNULL(service.create_order(member, null, params), "One invalid line must reject the entire order.")
	TEST_ASSERT_EQUAL(length(service.orders), 0, "A valid first line must not survive validation of a bad second line.")
	spares["count"] = 1
	params["recipient"] = REF(cargo)
	var/list/reply = list()
	TEST_ASSERT_NULL(service.create_order(member, null, params, reply), "An employee must be able to request supplies from their own department.")
	var/datum/command_tablet_order/order = service.orders[reply["orderId"]]
	TEST_ASSERT_NOTNULL(order, "The PDA must receive the order reference it can use for review.")
	TEST_ASSERT_EQUAL(order.status, "department_review", "Employee orders must await their head's decision.")
	TEST_ASSERT_EQUAL(order.recipient_ref, REF(member), "An employee cannot nominate another recipient.")
	TEST_ASSERT_EQUAL(length(service.order_data(cargo, ACCOUNT_CAR)), 0, "Cargo must not see an Engineering request before it has been approved.")
	TEST_ASSERT_EQUAL(length(service.order_data(cargo, null, cargo_logistics = TRUE)), 0, "Cargo's logistics view must also hide pending requests.")
	var/list/decision = list("id" = order.id, "approve" = TRUE)
	TEST_ASSERT_NOTNULL(service.act_order("review_order", cargo, service.get_role(cargo), decision, null), "Cargo must not approve requests on an Engineering account.")
	TEST_ASSERT_NOTNULL(service.act_order("propose_order", cargo, service.get_role(cargo), decision, null), "A direct quote action cannot skip departmental review.")
	TEST_ASSERT_NULL(service.act_order("review_order", head, service.get_role(head), decision, null), "The department's appointed head can forward the request to Cargo.")
	TEST_ASSERT_EQUAL(order.status, "submitted", "Departmental approval must send the order to the quote stage.")
	TEST_ASSERT_EQUAL(account.command_tablet_reserved, initial_reserve, "The initial approval must leave the budget unreserved until there is an agreed quote.")
	var/list/forwarded = service.order_data(cargo, ACCOUNT_CAR)
	TEST_ASSERT_EQUAL(length(forwarded), 2, "One departmental approval must forward both lines.")
	TEST_ASSERT_EQUAL(forwarded[2]["groupId"], reply["orderId"], "The second line must share the original PDA order number.")
	TEST_ASSERT_EQUAL(forwarded[2]["status"], "submitted", "The second line must reach procurement without another review.")
	TEST_ASSERT_EQUAL(length(service.order_data(cargo, null, cargo_logistics = TRUE)), 2, "Cargo staff can see both lines of the approved request.")

	TEST_ASSERT_NULL(service.create_order(member, null, params, reply), "A second valid request must await a separate review.")
	var/datum/command_tablet_order/rejected = service.orders[reply["orderId"]]
	decision = list("id" = rejected.id, "approve" = FALSE, "comment" = "Already in stock")
	TEST_ASSERT_NULL(service.act_order("review_order", head, service.get_role(head), decision, null), "The head can reject a request with an explanation.")
	TEST_ASSERT_EQUAL(rejected.status, "rejected", "A rejected request must never enter procurement.")
	var/list/head_orders = service.order_data(head, ACCOUNT_ENG)
	TEST_ASSERT_EQUAL(head_orders[4]["status"], "rejected", "A rejection must close every line in its order.")
	TEST_ASSERT_EQUAL(length(service.order_data(cargo, ACCOUNT_CAR)), 2, "Cargo must not see rejected requests from other departments.")

/// A request for station-made parts goes from the ordering head to its supplier and back for receipt.
/datum/unit_test/command_tablet_department_order/Run()
	var/datum/command_tablet_service/service = allocate(/datum/command_tablet_service)
	var/datum/record/crew/quartermaster = allocate(/datum/record/crew)
	var/datum/record/crew/director = allocate(/datum/record/crew)
	var/datum/record/crew/outsider = allocate(/datum/record/crew)
	service.assignments[REF(quartermaster)] = ACCOUNT_CAR
	service.assignments[REF(director)] = ACCOUNT_SCI
	var/requester_role = service.get_role(quartermaster)
	var/supplier_role = service.get_role(director)
	var/datum/bank_account/department/account = SSeconomy.get_dep_account(ACCOUNT_CAR)
	var/initial_balance = account.account_balance
	var/initial_reserve = account.command_tablet_reserved

	var/list/request = list(
		"department" = ACCOUNT_CAR,
		"supplier" = ACCOUNT_SCI,
		"destination" = "Cargo bay",
		"items" = list(list("title" = "Capacitors", "count" = 2), list("title" = "Lasers", "count" = 1)),
	)
	TEST_ASSERT_NULL(service.create_order(quartermaster, requester_role, request), "The quartermaster can order parts from Science.")
	var/list/inbox = service.order_data(director, supplier_role)
	TEST_ASSERT_EQUAL(length(inbox), 2, "Both items must reach the science head's inbox.")
	TEST_ASSERT(inbox[1]["canAccept"], "Science must be able to take the order.")
	TEST_ASSERT_EQUAL(length(service.order_data(outsider, null, cargo_logistics = TRUE)), 0, "Cargo's logistics feed must not expose an internal order.")
	var/datum/command_tablet_order/order = service.orders[inbox[1]["id"]]
	var/list/action = list("id" = order.id)
	var/list/refusal = list("id" = inbox[2]["id"], "comment" = "No laser parts")
	TEST_ASSERT_NULL(service.act_order("decline_order", director, supplier_role, refusal, null), "The supplier can decline just the second line.")
	TEST_ASSERT_NOTNULL(service.act_order("accept_order", quartermaster, requester_role, action, null), "The requesting head cannot take the supplier's action.")
	TEST_ASSERT_NOTNULL(service.act_order("fulfill_order", director, supplier_role, action, null), "A supplier must accept the request before marking it ready.")
	TEST_ASSERT_NULL(service.act_order("accept_order", director, supplier_role, action, null), "Science can start preparing the parts.")
	var/list/reviewed = service.order_data(quartermaster, requester_role)
	TEST_ASSERT_EQUAL(reviewed[2]["rejectionComment"], refusal["comment"], "A later event on another line must not overwrite the reason for a refusal.")
	var/list/sources = list()
	service.order_data(quartermaster, requester_role, sources)
	TEST_ASSERT_EQUAL(length(sources), 1, "The order journal must include a grouped order only once.")
	var/list/history = sources[1]
	TEST_ASSERT_EQUAL(length(history), 3, "The shared history should contain one submission, one refusal and one acceptance.")
	TEST_ASSERT_EQUAL(history[2]["to"], "Lasers", "The earlier decision on the second line must come first in the journal.")
	TEST_ASSERT_EQUAL(history[3]["to"], "Capacitors", "The later decision on the first line must follow it in the journal.")
	TEST_ASSERT_NULL(service.act_order("fulfill_order", director, supplier_role, action, null), "Science can mark the requested parts ready.")
	TEST_ASSERT_NOTNULL(service.act_order("fulfill_order", director, supplier_role, action, null), "A second handover cannot deliver the parts again.")
	TEST_ASSERT_EQUAL(order.delivered, 2, "Exactly the requested number of parts should await collection.")

	action["count"] = 1
	action["expectedReceived"] = 0
	TEST_ASSERT_NOTNULL(service.act_order("receive_order", director, supplier_role, action, null), "The supplier cannot confirm receipt on the requesting department's behalf.")
	TEST_ASSERT_NULL(service.act_order("receive_order", quartermaster, requester_role, action, null), "Cargo can collect the first part.")
	TEST_ASSERT_NOTNULL(service.act_order("receive_order", quartermaster, requester_role, action, null), "Repeating the same confirmation cannot collect a different part.")
	TEST_ASSERT_EQUAL(order.received, 1, "The second part must still await collection.")
	action["expectedReceived"] = 1
	TEST_ASSERT_NULL(service.act_order("receive_order", quartermaster, requester_role, action, null), "Cargo can collect the remaining part with a fresh confirmation.")
	TEST_ASSERT_EQUAL(order.status, "received", "Receipt by the requesting head closes the order.")
	TEST_ASSERT_EQUAL(account.account_balance, initial_balance, "Station-made parts must not charge the ordering department.")
	TEST_ASSERT_EQUAL(account.command_tablet_reserved, initial_reserve, "Station-made parts must not reserve trade hub funds.")

/datum/unit_test/command_tablet_acting_access
	var/list/original_overmap
	var/datum/command_tablet_service/original_service
	var/original_assigned_captain

/datum/unit_test/command_tablet_acting_access/Destroy()
	if(original_service)
		GLOB.command_tablets = original_service
		SSmapping.current_map.overmap = original_overmap
		SSjob.assigned_captain = original_assigned_captain
	return ..()

/datum/unit_test/command_tablet_acting_access/Run()
	original_overmap = SSmapping.current_map.overmap
	original_service = GLOB.command_tablets
	original_assigned_captain = SSjob.assigned_captain
	SSmapping.current_map.overmap = list("station_id" = "command-tablet-test")
	var/datum/command_tablet_service/service = allocate(/datum/command_tablet_service)
	GLOB.command_tablets = service
	var/mob/living/carbon/human/consistent/employee = allocate(/mob/living/carbon/human/consistent)
	var/datum/mind/mind = allocate(/datum/mind)
	mind.current = employee
	employee.mind = mind
	var/datum/job/job = SSjob.get_job_type(/datum/job/assistant)
	mind.assigned_role = job
	var/datum/bank_account/personal = allocate(/datum/bank_account, employee.real_name, job)
	employee.account_id = personal.account_id
	var/obj/item/card/id/advanced/card = allocate(/obj/item/card/id/advanced)
	card.registered_name = employee.real_name
	card.set_account(personal)
	employee.put_in_active_hand(card)
	GLOB.manifest.inject(employee, initial_join = TRUE)
	var/datum/record/crew/member = service.find_member(mind)
	TEST_ASSERT_NOTNULL(member, "The operator needs a manifest record.")
	allocated += member
	var/datum/record/locked/identity = locate(member.lock_ref) in GLOB.manifest.locked
	allocated += identity

	SSjob.promote_to_captain(employee, acting_captain = TRUE)
	TEST_ASSERT_NULL(service.get_role(member), "The legacy acting captain appointment must not grant tablet permissions.")

	var/list/station_levels = SSmapping.levels_by_trait(ZTRAIT_STATION)
	TEST_ASSERT(length(station_levels), "Recovery codes require the station's spare ID safe.")
	var/obj/structure/secure_safe/caps_spare/safe = allocate(/obj/structure/secure_safe/caps_spare, locate(16, 16, station_levels[1]))
	safe.PopulateContents()
	TEST_ASSERT(locate(/obj/item/card/id/advanced/gold/captains_spare) in safe.contents, "The safe must still contain the spare ID.")
	var/obj/item/paper/command_tablet_acting_code/note = locate() in safe.contents
	TEST_ASSERT_NOTNULL(note, "The safe must contain the tablet code separately from the lock combination.")
	TEST_ASSERT(service.can_use_acting_code(), "The safe must issue a valid code while no regular captain has arrived.")
	var/code = service.acting_code
	TEST_ASSERT(findtext(note.get_raw_text(), code), "The paper must show the exact code accepted by the tablet.")
	var/obj/machinery/ntnet_relay/relay = allocate(/obj/machinery/ntnet_relay)
	relay.set_is_operational(TRUE)
	var/obj/item/command_tablet/tablet = allocate(/obj/item/command_tablet)
	var/datum/command_tablet_session/session = tablet.session
	TEST_ASSERT_NOTNULL(session.login(employee, null, code), "A PDA must not accept the acting captain code.")
	card.set_account(null)
	TEST_ASSERT_NOTNULL(session.login(employee, tablet, code), "A correct code is insufficient without matching personal credentials.")
	card.set_account(personal)
	TEST_ASSERT_NOTNULL(session.login(employee, tablet, "invalid-code"), "An invalid code must be refused.")
	TEST_ASSERT_NOTNULL(session.login(employee, tablet, code), "The cooldown must survive another login attempt.")
	TEST_ASSERT(service.can_use_acting_code(), "Failed attempts must leave the one-time code available.")
	service.acting_code_retry.Cut()
	TEST_ASSERT_NULL(session.login(employee, tablet, uppertext(code)), "A verified employee can redeem the code from the safe.")
	TEST_ASSERT_EQUAL(service.get_role(member), "captain", "The acting account must receive captain-level tablet permissions.")
	var/list/acting_data = session.get_data(employee, tablet)
	TEST_ASSERT_EQUAL(acting_data["roleLabel"], "ИО капитана", "The tablet must distinguish the acting officer from the regular captain.")
	var/datum/bank_account/other_account = allocate(/datum/bank_account, employee.real_name, job)
	employee.account_id = other_account.account_id
	card.set_account(other_account)
	TEST_ASSERT_NULL(service.get_role(member), "A replacement account must not inherit the temporary permissions.")
	employee.account_id = personal.account_id
	card.set_account(personal)
	TEST_ASSERT(!service.can_use_acting_code(), "The code must become unavailable after redemption.")
	var/obj/item/command_tablet/other_tablet = allocate(/obj/item/command_tablet)
	TEST_ASSERT_NOTNULL(other_tablet.session.login(employee, other_tablet, code), "An old code cannot be redeemed on another tablet.")
	TEST_ASSERT_NULL(other_tablet.session.login(employee, other_tablet), "The same personal account can reopen its acting role without another code.")
	var/obj/item/storage/backpack/bag = allocate(/obj/item/storage/backpack)
	TEST_ASSERT(employee.equip_to_slot_if_possible(bag, ITEM_SLOT_BACK), "The employee must be wearing the backpack.")
	var/obj/item/modular_computer/pda/pda = allocate(/obj/item/modular_computer/pda)
	TEST_ASSERT(pda.insert_id(card, employee), "The PDA must contain the same personal ID.")
	TEST_ASSERT(bag.atom_storage.attempt_insert(pda, messages = FALSE), "The PDA must fit into the worn backpack.")
	TEST_ASSERT_EQUAL(other_tablet.session.active_record(employee, other_tablet), member, "Putting the same ID into a carried PDA must keep the session valid.")
	TEST_ASSERT_NULL(other_tablet.session.login(employee, other_tablet), "The tablet must accept a personal ID inside the carried PDA.")
	TEST_ASSERT_EQUAL(service.authenticated_role(employee), "captain", "The same card must authorize a budget at external consoles.")
	card.set_account(other_account)
	TEST_ASSERT_NOTNULL(other_tablet.session.login(employee, other_tablet), "An ID in a carried PDA must still match the employee's personal account.")
	card.set_account(personal)
	TEST_ASSERT_NULL(other_tablet.session.login(employee, other_tablet), "Restoring the correct account must allow login again.")
	pda.forceMove(get_turf(employee))
	TEST_ASSERT_NULL(other_tablet.session.active_record(employee, other_tablet), "Dropping the PDA must revoke the open session.")
	TEST_ASSERT_NOTNULL(other_tablet.session.login(employee, other_tablet), "A PDA on the floor cannot be used to log in.")
	TEST_ASSERT(bag.atom_storage.attempt_insert(pda, messages = FALSE), "The PDA must fit into the backpack again.")
	TEST_ASSERT_NULL(other_tablet.session.login(employee, other_tablet), "Picking up the PDA must allow the verified user to log in again.")

	var/mob/living/carbon/human/consistent/captain = allocate(/mob/living/carbon/human/consistent)
	var/datum/mind/captain_mind = allocate(/datum/mind)
	captain_mind.current = captain
	captain.mind = captain_mind
	captain_mind.assigned_role = SSjob.get_job_type(/datum/job/captain)
	service.register_captain(captain)
	GLOB.manifest.inject(captain, initial_join = TRUE)
	var/datum/record/crew/captain_member = service.find_member(captain_mind)
	TEST_ASSERT_NOTNULL(captain_member, "The regular captain must join the manifest.")
	allocated += captain_member
	var/datum/record/locked/captain_identity = locate(captain_member.lock_ref) in GLOB.manifest.locked
	allocated += captain_identity
	TEST_ASSERT_EQUAL(service.get_role(captain_member), "captain", "The regular captain takes over even when entered in the manifest after registration.")
	TEST_ASSERT_NULL(other_tablet.session.active_record(employee, other_tablet), "The acting captain's open session must lose access on captain arrival.")

/// Observe the sound handed to the client without needing a connected player.
/mob/living/carbon/human/consistent/command_tablet_alert_listener
	var/order_alerts = 0

/mob/living/carbon/human/consistent/command_tablet_alert_listener/playsound_local(turf/turf_source, soundin, vol as num, vary, frequency, falloff_exponent = SOUND_FALLOFF_EXPONENT, channel = 0, pressure_affected = TRUE, sound/sound_to_use, max_distance, falloff_distance = SOUND_DEFAULT_FALLOFF_DISTANCE, distance_multiplier = 1, use_reverb = TRUE, wait = FALSE, datum/preference/numeric/volume/volume_preference = null, min_volume = 5, audible_description)
	. = ..()
	if(soundin == 'sound/machines/beep/twobeep_high.ogg')
		order_alerts++

/datum/unit_test/command_tablet_order_alert/Run()
	var/datum/command_tablet_service/service = allocate(/datum/command_tablet_service)
	var/mob/living/carbon/human/consistent/command_tablet_alert_listener/cargo = allocate(/mob/living/carbon/human/consistent/command_tablet_alert_listener)
	var/datum/mind/mind = allocate(/datum/mind)
	mind.current = cargo
	cargo.mind = mind
	mind.assigned_role = SSjob.get_job_type(/datum/job/quartermaster)
	GLOB.manifest.inject(cargo, initial_join = TRUE)
	var/datum/record/crew/member = service.find_member(mind)
	TEST_ASSERT_NOTNULL(member, "The notified quartermaster must be in the crew manifest.")
	allocated += member
	var/datum/record/locked/identity = locate(member.lock_ref) in GLOB.manifest.locked
	allocated += identity
	service.assignments[REF(member)] = ACCOUNT_CAR

	var/obj/machinery/ntnet_relay/relay = allocate(/obj/machinery/ntnet_relay)
	relay.set_is_operational(TRUE)
	var/obj/item/storage/backpack/bag = allocate(/obj/item/storage/backpack)
	TEST_ASSERT(cargo.equip_to_slot_if_possible(bag, ITEM_SLOT_BACK), "The quartermaster must be wearing the backpack.")
	var/obj/item/command_tablet/tablet = allocate(/obj/item/command_tablet)
	var/obj/item/command_tablet/other_tablet = allocate(/obj/item/command_tablet)
	TEST_ASSERT(bag.atom_storage.attempt_insert(tablet, messages = FALSE), "The first tablet must be in the backpack.")
	TEST_ASSERT(bag.atom_storage.attempt_insert(other_tablet, messages = FALSE), "The second tablet must be in the backpack.")
	var/datum/record/crew/head = allocate(/datum/record/crew)
	var/list/request = list("items" = list(list("title" = "Repair parts", "count" = 1), list("title" = "Boxes", "count" = 4)), "destination" = "Engineering")
	TEST_ASSERT_NULL(service.create_order(head, ACCOUNT_ENG, request), "An Engineering order should reach Cargo for a quote.")
	TEST_ASSERT_EQUAL(cargo.order_alerts, 1, "One order should play one local sound even with two lines, two tablets and no active session.")
	service.notify_role(ACCOUNT_CAR, "The applicant has been informed.")
	TEST_ASSERT_EQUAL(cargo.order_alerts, 1, "An informational notice must not play the order alert.")
	tablet.set_frozen(TRUE)
	other_tablet.set_frozen(TRUE)
	request = list("title" = "Repair parts", "count" = 1, "destination" = "Engineering")
	TEST_ASSERT_NULL(service.create_order(head, ACCOUNT_ENG, request), "Cargo should still receive requests when the devices are frozen.")
	TEST_ASSERT_EQUAL(cargo.order_alerts, 1, "Frozen tablets must not play an order alert.")

/datum/unit_test/command_tablet_task_assignees/Run()
	var/datum/command_tablet_service/service = allocate(/datum/command_tablet_service)
	var/datum/record/crew/captain = allocate(/datum/record/crew)
	var/datum/record/crew/engineer = allocate(/datum/record/crew)
	var/datum/record/crew/doctor = allocate(/datum/record/crew)
	var/datum/record/crew/scientist = allocate(/datum/record/crew)
	var/datum/record/crew/outsider = allocate(/datum/record/crew)
	engineer.name = "Engineer"
	doctor.name = "Doctor"
	scientist.name = "Scientist"
	service.captain_record = WEAKREF(captain)
	service.assignments[REF(engineer)] = ACCOUNT_ENG
	service.assignments[REF(doctor)] = ACCOUNT_MED
	service.assignments[REF(scientist)] = ACCOUNT_SCI
	var/captain_role = service.get_role(captain)
	var/list/params = list("title" = "Inspect the station", "targets" = list(REF(engineer), REF(outsider)))
	TEST_ASSERT_NOTNULL(service.create_task(captain, captain_role, params), "An ineligible member must invalidate the entire selection.")
	TEST_ASSERT_EQUAL(length(service.tasks), 0, "An invalid selection must not create even a partial task.")
	params["targets"] = list(REF(engineer), REF(doctor), REF(engineer))
	TEST_ASSERT_NULL(service.create_task(captain, captain_role, params), "One task must accept two eligible assignees.")
	var/datum/command_tablet_task/task = service.tasks[service.tasks[1]]
	TEST_ASSERT_EQUAL(length(task.assignees), 2, "Duplicate identifiers must not create additional assignments.")
	var/list/engineer_tasks = service.task_data(engineer, null)
	var/list/doctor_tasks = service.task_data(doctor, null)
	TEST_ASSERT_EQUAL(length(engineer_tasks), 1, "The first assignee can see the task in their PDA.")
	TEST_ASSERT_EQUAL(length(doctor_tasks), 1, "The second assignee can see the task in their PDA.")
	TEST_ASSERT_EQUAL(engineer_tasks[1]["id"], doctor_tasks[1]["id"], "Both assignees must see the same shared task.")
	TEST_ASSERT_EQUAL(length(service.task_data(outsider, null)), 0, "An unrelated crew member must not see the task.")

	var/list/report = list("id" = task.id, "status" = "working")
	TEST_ASSERT_NOTNULL(service.update_task(outsider, null, report), "An unrelated crew member must not change progress.")
	TEST_ASSERT_NULL(service.update_task(engineer, null, report), "The first assignee can start the shared task.")
	report["status"] = "review"
	TEST_ASSERT_NULL(service.update_task(doctor, null, report), "The second assignee can report the shared result.")
	var/list/last_report = task.history[length(task.history)]
	TEST_ASSERT_EQUAL(last_report["actor"], doctor.name, "The shared history must identify which assignee reported.")

	var/list/reassign = list("id" = task.id, "targets" = list(REF(doctor), REF(outsider)))
	TEST_ASSERT_NOTNULL(service.update_task(captain, captain_role, reassign), "An invalid group change must fail before editing the task.")
	TEST_ASSERT(task.is_assignee(engineer, null), "An invalid group change must leave the existing assignments intact.")
	reassign["targets"] = list(REF(doctor), REF(scientist))
	TEST_ASSERT_NOTNULL(service.update_task(doctor, ACCOUNT_MED, reassign), "An assignee cannot change the rest of the group.")
	TEST_ASSERT_NULL(service.update_task(captain, captain_role, reassign), "The manager can update the group on the same task.")
	TEST_ASSERT_EQUAL(task.status, "review", "Retaining an assignee must preserve the team's shared progress.")
	TEST_ASSERT_EQUAL(length(service.task_data(engineer, null)), 0, "A removed assignee loses access to the task.")
	TEST_ASSERT_EQUAL(length(service.task_data(scientist, null)), 1, "The added assignee sees the original task.")
	TEST_ASSERT_NOTNULL(service.update_task(captain, captain_role, reassign), "A repeated group update must not append another history entry.")

	params = list("title" = "Legacy task", "target" = REF(engineer))
	TEST_ASSERT_NULL(service.create_task(captain, captain_role, params), "A legacy request with one named assignee must still work.")
	TEST_ASSERT_EQUAL(length(service.task_data(engineer, null)), 1, "A single named assignee must still see their task.")
	params = list("title" = "Role task", "role" = ACCOUNT_ENG)
	TEST_ASSERT_NULL(service.create_task(captain, captain_role, params), "A captain can still create a task tied to a leadership role.")
	TEST_ASSERT_EQUAL(length(service.task_data(engineer, ACCOUNT_ENG)), 2, "The role holder can see the role-bound task as before.")

/// A journal page must stop exposing rows as soon as its visible ledger changes.
/datum/unit_test/command_tablet_history_visibility/Run()
	var/datum/command_tablet_session/session = allocate(/datum/command_tablet_session)
	var/datum/command_tablet_service/previous = allocate(/datum/command_tablet_service)
	var/datum/command_tablet_service/current = allocate(/datum/command_tablet_service)
	previous.record_event("order", "Первичное согласование", "Previous")
	current.record_event("order", "Первичное согласование", "Current")
	for(var/index in 1 to 50)
		previous.record_event("order", "Update [index]", "Previous")
		current.record_event("order", "Update [index]", "Current")

	var/list/data = session.history_data(list(previous.history))
	TEST_ASSERT_EQUAL(length(data["history"]), 50, "Only the first 50 operations should be sent.")
	session.history_page = 1
	data = session.history_data(list(previous.history))
	TEST_ASSERT_EQUAL(length(data["history"]), 1, "The remaining operation must be available on the second page.")
	TEST_ASSERT_EQUAL(data["history"][1]["actor"], "Previous", "The page must initially belong to the previous ledger.")

	data = session.history_data(list(current.history))
	TEST_ASSERT_EQUAL(data["history"][1]["actor"], "Current", "Replacing a visible ledger of the same size must drop the previous page.")
	session.history_page = 0
	session.history_query = "пЕРВИЧНОЕ"
	data = session.history_data(list(current.history))
	TEST_ASSERT_EQUAL(length(data["history"]), 1, "A search must find the oldest operation outside the unfiltered first page.")
	TEST_ASSERT_EQUAL(data["history"][1]["actor"], "Current", "Search must return only the currently visible operation.")
