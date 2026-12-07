/// A task for named crew members or the current holder of a leadership role.
/datum/command_tablet_task
	var/id
	var/title
	var/description
	var/department
	var/author_name
	/// Manifest references keyed to the names recorded when the task was assigned.
	var/list/assignees = list()
	var/target_role
	var/status = "new"
	var/comment = ""
	var/priority
	var/deadline
	var/list/history = list()

/datum/command_tablet_task/proc/is_assignee(datum/record/crew/member, role)
	return target_role ? (role == target_role) : (REF(member) in assignees)

/datum/command_tablet_task/proc/assignee_names()
	var/list/names = list()
	for(var/assignee_id in assignees)
		names += assignees[assignee_id]
	return names.Join(", ")

/datum/command_tablet_task/proc/can_manage(datum/record/crew/member, role)
	if(role == COMMAND_TABLET_ADJUTANT)
		return FALSE
	return role && role == department

/datum/command_tablet_task/proc/record_change(datum/record/crew/member, new_status, detail)
	history += list(list(
		"time" = round_timestamp("hh:mm"),
		"type" = new_status,
		"reason" = detail,
		"actor" = member.name,
		"reference" = id,
	))

/// Validate the entire selection before creating or altering a task.
/datum/command_tablet_service/proc/task_assignees(role, targets, legacy_target)
	if(isnull(targets) && istext(legacy_target))
		targets = list(legacy_target)
	if(!islist(targets) || !length(targets) || length(targets) > length(GLOB.manifest.general))
		return null
	var/list/assignees = list()
	for(var/target_id in targets)
		var/datum/record/crew/target = crew_member(target_id)
		if(!target || !allows_employee(role, target))
			return null
		assignees[REF(target)] = target.name
	return assignees

/datum/command_tablet_service/proc/create_task(datum/record/crew/member, role, list/params)
	var/title = command_tablet_text(params["title"], 120)
	if(!length(title))
		return "Введите название поручения."
	var/target_role = params["role"]
	var/list/assignees
	if(target_role)
		if(role != COMMAND_TABLET_CAPTAIN || !istext(target_role) || !(target_role in role_names) || (target_role in list(COMMAND_TABLET_CAPTAIN, COMMAND_TABLET_ADJUTANT)))
			return "Выберите руководящую роль."
		if(!isnull(params["targets"]) || params["target"])
			return "Выберите сотрудников или одну руководящую роль."
	else
		assignees = task_assignees(role, params["targets"], params["target"])
		if(!assignees)
			return "Выберите доступных исполнителей."

	var/datum/command_tablet_task/task = new
	task.id = new_id()
	task.title = title
	task.description = command_tablet_text(params["description"], 1000)
	task.priority = command_tablet_text(params["priority"], 40)
	task.deadline = command_tablet_text(params["deadline"], 40)
	task.department = role
	task.author_name = member.name
	task.target_role = target_role
	if(assignees)
		task.assignees = assignees
	tasks[task.id] = task
	var/assigned_to = target_role ? role_names[target_role] : task.assignee_names()
	task.record_change(member, "new", "[title] · [assigned_to]")
	if(target_role)
		notify_role(target_role, "Новое поручение: [title].")
	else
		for(var/assignee_id in task.assignees)
			notify_member(crew_member(assignee_id), "Новое поручение: [title].")
	return null

/datum/command_tablet_service/proc/update_task(datum/record/crew/member, role, list/params)
	var/task_id = params["id"]
	if(!istext(task_id))
		return "Поручение недоступно."
	var/datum/command_tablet_task/task = tasks[task_id]
	if(!task || (task.status in list("closed", "canceled")) || role == COMMAND_TABLET_ADJUTANT)
		return "Поручение уже закрыто или недоступно."
	var/new_status = params["status"]
	var/comment = command_tablet_text(params["comment"], 600)
	var/can_manage = task.can_manage(member, role)
	if(!isnull(params["targets"]) || !isnull(params["target"]))
		if(!can_manage)
			return "Изменить исполнителей может руководитель."
		var/list/assignees = task_assignees(role, params["targets"], params["target"])
		if(!assignees)
			return "Выберите доступных исполнителей."
		var/list/added = assignees - task.assignees
		if(!task.target_role && !length(added) && length(assignees) == length(task.assignees))
			return "Состав исполнителей уже сохранён."
		task.target_role = null
		task.assignees = assignees
		var/replaced_all = length(added) == length(assignees)
		if(replaced_all)
			task.status = "new"
		if(replaced_all || length(comment))
			task.comment = comment
		task.record_change(member, task.status, "Обновлён состав исполнителей — [task.assignee_names()]. [comment]")
		for(var/assignee_id in added)
			notify_member(crew_member(assignee_id), "Вам передано поручение: [task.title].")
		return null
	if(new_status == task.status)
		return "Этот статус уже установлен."
	if(new_status in list("closed", "canceled"))
		if(!can_manage)
			return "Закрыть поручение может руководитель."
	else if(!(new_status in list("working", "blocked", "review")) || (!task.is_assignee(member, role) && !(can_manage && new_status == "working")))
		return "Действие недоступно для этого поручения."
	task.status = new_status
	task.comment = comment
	task.record_change(member, new_status, comment)
	if(new_status in list("review", "blocked"))
		notify_role(task.department, "Обновлено поручение: [task.title]. [comment]")
	return null

/// Job departments only help filter the staff roster. They never convey a tablet role.
/datum/command_tablet_service/proc/allows_employee(role, datum/record/crew/target)
	var/datum/bank_account/account = member_account(target)
	var/datum/job/job = account?.account_job
	if(role == COMMAND_TABLET_CAPTAIN)
		var/target_role = get_role(target)
		return (target_role && target_role != COMMAND_TABLET_CAPTAIN) || istype(job, /datum/job/bridge_assistant)
	if(role == ACCOUNT_SRV && istype(job, /datum/job/assistant))
		return TRUE
	var/department = staff_departments[role]
	return department && (department in job?.departments_list)

/datum/command_tablet_service/proc/notify_role(role, message, tablet_alert = FALSE, datum/record/crew/exclude)
	if(role == COMMAND_TABLET_CAPTAIN)
		var/datum/record/crew/captain = captain_record?.resolve() || find_member(captain_mind?.resolve())
		if(!captain && is_acting_captain(acting_record?.resolve()))
			captain = acting_record.resolve()
		if(captain && captain != exclude)
			notify_member(captain, message, tablet_alert)
		return
	for(var/record_ref in assignments)
		if(assignments[record_ref] == role)
			var/datum/record/crew/record = crew_member(record_ref)
			if(record && record != exclude)
				notify_member(record, message, tablet_alert)

/datum/command_tablet_service/proc/transfer(datum/record/crew/member, role, list/params, bonus)
	var/account_id = params["account"]
	var/amount = command_tablet_number(params["amount"])
	var/comment = command_tablet_text(params["comment"], 240)
	var/request_id = command_tablet_text(params["requestId"], 80)
	if(!istext(account_id) || !can_spend(role, account_id))
		return "Списание с этого счёта недоступно."
	if(!amount || !length(comment) || !length(request_id))
		return "Укажите сумму и основание платежа."
	var/payment_key = "[REF(member)]/[request_id]"
	if(processed_payments[payment_key])
		return "Этот перевод уже проведён."
	var/datum/bank_account/department/source = SSeconomy.get_dep_account(account_id)
	if(!source?.has_money(amount))
		return "Недостаточно свободных средств."
	var/datum/bank_account/recipient
	var/datum/record/crew/target
	if(!bonus && params["targetType"] == "department")
		var/department = params["target"]
		if(istext(department))
			recipient = SSeconomy.get_dep_account(department)
	else
		target = crew_member(params["target"])
		if(!target || target == member || (bonus && !allows_employee(role, target)))
			return "Выберите допустимого получателя."
		recipient = member_account(target)
	if(!recipient || recipient == source)
		return "Счёт получателя недоступен."
	var/transfer_id = new_id()
	var/event = bonus ? "Премия" : "Перевод"
	var/actor_name = "[member.name] ([role_names[role]])"
	if(!recipient.transfer_money(source, amount, comment, event, actor_name, transfer_id))
		return "Платёж отклонён банком."
	processed_payments[payment_key] = transfer_id
	if(target)
		notify_member(target, "[event] от [source.account_holder]: [amount] кр. [comment]")
	else
		var/datum/bank_account/department/receiving_department = recipient
		var/receiving_role = receiving_department.department_id
		if(receiving_role == ACCOUNT_CIV)
			receiving_role = ACCOUNT_SRV
		notify_role(receiving_role == ACCOUNT_COM ? COMMAND_TABLET_CAPTAIN : receiving_role, "[event] от [source.account_holder]: [amount] кр. [comment]")
	return null
