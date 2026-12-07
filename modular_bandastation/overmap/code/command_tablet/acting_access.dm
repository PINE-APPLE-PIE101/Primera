#define COMMAND_TABLET_CODE_BYTES 6

/datum/command_tablet_service
	/// A single recovery code for the station's spare ID safes.
	var/acting_code
	var/acting_code_used = FALSE
	var/list/acting_code_retry = list()
	var/datum/weakref/acting_record
	var/datum/weakref/acting_account

/datum/command_tablet_service/proc/stock_acting_code(obj/structure/secure_safe/caps_spare/safe)
	if(!enabled() || !is_station_level(safe.z) || acting_code_used)
		return
	if(!acting_code)
		var/generated = rustg_csprng_chacha20(RUSTG_RNG_FORMAT_HEX, COMMAND_TABLET_CODE_BYTES)
		if(length(generated) != COMMAND_TABLET_CODE_BYTES * 2)
			stack_trace("Unable to generate the command tablet recovery code.")
			return
		acting_code = generated
	new /obj/item/paper/command_tablet_acting_code(safe, acting_code)

/datum/command_tablet_service/proc/can_use_acting_code()
	return enabled() && acting_code && !acting_code_used && !captain_record?.resolve() && !captain_mind?.resolve()

/datum/command_tablet_service/proc/is_acting_captain(datum/record/crew/member)
	if(!member || acting_record?.resolve() != member || captain_record?.resolve() || captain_mind?.resolve())
		return FALSE
	var/datum/bank_account/account = acting_account?.resolve()
	return account && member_account(member) == account

/// Redeem after the tablet has authenticated the holder's personal ID.
/datum/command_tablet_service/proc/redeem_acting_code(datum/record/crew/member, code)
	if(!can_use_acting_code())
		return "Временный доступ ИО капитана недоступен."
	var/member_id = REF(member)
	if(world.time < acting_code_retry[member_id])
		return "Слишком много попыток. Повторите через несколько секунд."
	if(!istext(code) || length(code) != COMMAND_TABLET_CODE_BYTES * 2 || LOWER_TEXT(code) != acting_code)
		acting_code_retry[member_id] = world.time + (5 SECONDS)
		return "Неверный код ИО капитана."
	var/datum/bank_account/account = member_account(member)
	if(!account)
		return "Личный счёт сотрудника недоступен."
	acting_code_used = TRUE
	acting_code = null
	acting_code_retry.Cut()
	acting_record = WEAKREF(member)
	acting_account = WEAKREF(account)
	record_event("Активированы полномочия ИО капитана", "Одноразовый код из сейфа", member.name)
	return null

/obj/item/paper/command_tablet_acting_code
	name = "код доступа ИО капитана"
	can_become_message_in_bottle = FALSE

/obj/item/paper/command_tablet_acting_code/Initialize(mapload, code)
	if(code)
		default_raw_text = "<b>Одноразовый код ИО капитана</b><br><br>[uppertext(code)]<br><br>Возьмите личную служебную ID и выберите вход как ИО капитана на командном планшете. Полномочия действуют до вступления штатного капитана или конца смены."
	return ..()

#undef COMMAND_TABLET_CODE_BYTES
