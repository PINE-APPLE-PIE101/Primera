#define TTS_NUMBER_CACHE_MAX_LEN 18
#define TTS_NUMBER_CACHE_GEN_LIMIT 2048

/proc/num_in_words(n)
	return get_num_in_words(n)

/proc/dec_in_words(n)
	return get_num_in_words(n, TRUE)

/proc/get_num_in_words(n, decimal = FALSE)
	var/static/datum/number/num
	if(!num)
		num = new /datum/number

	var/key = "[n]"
	var/can_cache = length_char(key) <= TTS_NUMBER_CACHE_MAX_LEN
	if(can_cache)
		var/cached = num.cache[key]
		if(!cached && num.cold_cache[key])
			cached = num.cold_cache[key]
			if(length(num.cache) >= TTS_NUMBER_CACHE_GEN_LIMIT)
				num.cold_cache = num.cache
				num.cache = list()
			num.cache[key] = cached
		if(cached)
			return cached

	var/result = decimal ? num.decimal2words(n) : num.int2words(n)

	result = " [result] "
	if(can_cache)
		if(length(num.cache) >= TTS_NUMBER_CACHE_GEN_LIMIT)
			num.cold_cache = num.cache
			num.cache = list()
		num.cache[key] = result
	return result

/datum/number
	var/static/list/units = list(
		"ноль",

		list("один", "одна"),
		list("два", "две"),

		"три", "четыре", "пять",
		"шесть", "семь", "восемь", "девять"
		)

	var/static/list/teens = list(
		"десять", "одиннадцать",
		"двенадцать", "тринадцать",
		"четырнадцать", "пятнадцать",
		"шестнадцать", "семнадцать",
		"восемнадцать", "девятнадцать"
		)

	var/static/list/tens = list(
		"десять",
		"двадцать", "тридцать",
		"сорок", "пятьдесят",
		"шестьдесят", "семьдесят",
		"восемьдесят", "девяносто"
		)

	var/static/list/hundreds = list(
		"сто", "двести",
		"триста", "четыреста",
		"пятьсот", "шестьсот",
		"семьсот", "восемьсот",
		"девятьсот"
		)

	var/static/list/orders = list(
		list(list("тысяча", "тысячи", "тысяч"), "f"),
		list(list("миллион", "миллиона", "миллионов"), "m"),
		list(list("миллиард", "миллиарда", "миллиардов"), "m"),
		list(list("триллион", "триллиона", "триллионов"), "m"),
		list(list("квадриллион", "квадриллиона", "квадриллионов"), "m"),
		list(list("квинтиллион", "квинтиллиона", "квинтиллионов"), "m"),
	)

	var/static/list/decimal_int_units = list(list("целая", "целых", "целых"), "f")

	var/static/list/decimal_exp_units = list(
		list(list("десятая", "десятых", "десятых"), "f"),
		list(list("сотая", "сотых", "сотых"), "f"),
		list(list("тысячная", "тысячных", "тысячных"), "f"),
	)

	var/static/minus = "минус"

	var/static/list/cache = list()
	var/static/list/cold_cache = list()

/datum/number/proc/thousand(rest, sex)
//	"""Converts numbers from 19 to 999"""
	var/prev = 0
	var/plural = 3
	var/list/name = list()
	var/use_teens = (rest % 100 >= 10) && (rest % 100 <= 19)
	var/list/data = use_teens ? list(list(teens, 10), list(hundreds, 1000)) : list(list(units, 10), list(tens, 100), list(hundreds, 1000))
	for(var/list in data)

		var/names = list[1]
		var/x = list[2]

		var/cur = round(((rest - prev) % x) * 10 / x) + 1
		prev = rest % x

		if(x == 10 && use_teens)
			plural = 3
			name += teens[cur]
		else if(cur == 1)
			continue
		else if(x == 10)
			var/name_ = names[cur]
			if(islist(name_))
				name_ = name_[sex == "m" ? 1 : 2]
			name += name_
			if(cur >= 3 && cur <= 5)
				plural = 2
			else if(cur == 2)
				plural = 1
			else
				plural = 3
		else
			name += names[cur-1]

	return list(plural, name)

/datum/number/proc/int2words(textnum, list/main_units = list(list("", "", ""), "m"))
//	http://ru.wikipedia.org/wiki/Gettext#.D0.9C.D0.BD.D0.BE.D0.B6.D0.B5.D1.81.D1.82.D0.B2.D0.B5.D0.BD.D0.BD.D1.8B.D0.B5_.D1.87.D0.B8.D1.81.D0.BB.D0.B0_2

	var/list/_orders = list(main_units) + orders

	var/num = text2num(textnum)
	if(num == 0)
		return trim(jointext(list(units[1], _orders[1][1][3]), " "))

	var/negative = copytext_char(textnum, 1, 2) == "-"
	if(negative)
		textnum = copytext_char(textnum, 2, 0)

	var/ord = 1
	var/max_digits = length(_orders) * 3
	if(length_char(textnum) > max_digits)
		return negative ? "[minus] [textnum]" : textnum
	var/list/name = list()

	while(textnum)
		var/next_thousand = text2num(copytext_char(textnum, -3, 0))
		var/list/thousand_result = thousand(next_thousand, _orders[ord][2])
		var/plural = thousand_result[1]
		var/list/nme = thousand_result[2]

		if(length(nme) || ord == 1)
			name += _orders[ord][1][plural]

		name += nme
		textnum = copytext_char(textnum, 1, -3)
		ord += 1

	if(negative)
		name += minus

	var/temp_name = name
	name = list()
	for(var/i = length_char(temp_name), i >= 1, i--)
		name += temp_name[i]

	var/result = trim(jointext(name, " "))
	return result

/datum/number/proc/decimal2words(textvalue, places = 3)
	var/pieces = splittext_char(textvalue, ".")
	var/integral = pieces[1]
	var/exp = copytext_char(pieces[2], 1, places + 1)
	var/list/exp_units = decimal_exp_units[length_char(exp)]

	var/result = trim("[int2words(integral, decimal_int_units)] [int2words(exp, exp_units)]")
	return result

#undef TTS_NUMBER_CACHE_MAX_LEN
#undef TTS_NUMBER_CACHE_GEN_LIMIT
