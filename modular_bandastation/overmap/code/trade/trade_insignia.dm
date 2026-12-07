/// Public wall plaques for trade outposts.
/obj/structure/sign/logo/trade_hub
	abstract_type = /obj/structure/sign/logo/trade_hub
	icon = 'modular_bandastation/overmap/icons/trade_insignia.dmi'

/// A complete 64x64 marking anchored on the southwest turf, like the four-piece NT floor logo.
/obj/effect/decal/trade_hub
	abstract_type = /obj/effect/decal/trade_hub
	icon = 'modular_bandastation/overmap/icons/trade_floor_logos.dmi'
	layer = MID_TURF_LAYER
	alpha = 180
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/obj/item/sticker/trade_hub
	abstract_type = /obj/item/sticker/trade_hub
	icon = 'modular_bandastation/overmap/icons/trade_insignia.dmi'
	exclude_from_random = TRUE

/obj/structure/sign/poster/trade_hub
	abstract_type = /obj/structure/sign/poster/trade_hub
	icon = 'modular_bandastation/overmap/icons/trade_insignia.dmi'
	never_random = TRUE
	poster_item_name = "свёрнутый плакат"
	poster_item_desc = "Печатный флаг с клейкой полосой для крепления на стену."

/obj/structure/sign/poster/trade_hub/Initialize(mapload)
	. = ..()
	// Rolling a directional map helper must discard its offsets before the player chooses another wall.
	var/obj/item/poster/roll = poster_item_type
	cutdown_type = initial(roll.poster_type)

/obj/item/poster/trade_hub
	abstract_type = /obj/item/poster/trade_hub
	icon_state = "rolled_poster"

/obj/structure/sign/flag/trade_hub
	abstract_type = /obj/structure/sign/flag/trade_hub
	icon = 'modular_bandastation/overmap/icons/trade_insignia.dmi'

/obj/item/sign/flag/trade_hub
	abstract_type = /obj/item/sign/flag/trade_hub
	icon = 'modular_bandastation/overmap/icons/trade_insignia.dmi'

/obj/item/banner/trade_hub
	abstract_type = /obj/item/banner/trade_hub
	icon = 'modular_bandastation/overmap/icons/trade_insignia.dmi'
	lefthand_file = 'modular_bandastation/overmap/icons/trade_standards_lefthand.dmi'
	righthand_file = 'modular_bandastation/overmap/icons/trade_standards_righthand.dmi'

/obj/structure/sign/logo/trade_hub/tsf
	name = "табличка Транс-Солнечной Федерации"
	desc = "Золотое солнце в серебряном венке на синем поле."
	icon_state = "sign_tsf"

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/logo/trade_hub/tsf, 32)

/obj/effect/decal/trade_hub/tsf
	name = "напольная эмблема Транс-Солнечной Федерации"
	desc = "На полу краской выведено солнце Федерации в серебряном венке."
	icon_state = "tsf"

/obj/item/sticker/trade_hub/tsf
	name = "наклейка Транс-Солнечной Федерации"
	desc = "Золотое солнце в серебряном венке на синем поле."
	icon_state = "sticker_tsf"
	examine_text = "Здесь наклеена эмблема Транс-Солнечной Федерации."

/obj/structure/sign/poster/trade_hub/tsf
	name = "Флаг Транс-Солнечной Федерации"
	desc = "Золотое солнце в серебряном венке на синем поле."
	icon_state = "poster_tsf"
	poster_item_type = /obj/item/poster/trade_hub/tsf

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/poster/trade_hub/tsf, 32)

/obj/item/poster/trade_hub/tsf
	poster_type = /obj/structure/sign/poster/trade_hub/tsf

/obj/structure/sign/flag/trade_hub/tsf
	name = "флаг Транс-Солнечной Федерации"
	desc = "Золотое солнце в серебряном венке на синем поле."
	icon_state = "flag_tsf"
	foldable_type = /obj/item/sign/flag/trade_hub/tsf

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/flag/trade_hub/tsf, 32)

/obj/item/sign/flag/trade_hub/tsf
	name = "сложенный флаг Транс-Солнечной Федерации"
	desc = "Аккуратно сложенное полотнище с эмблемой Транс-Солнечной Федерации."
	icon_state = "folded_tsf"
	sign_path = /obj/structure/sign/flag/trade_hub/tsf

/obj/item/banner/trade_hub/tsf
	name = "штандарт Транс-Солнечной Федерации"
	desc = "Золотое солнце в серебряном венке на синем поле. Полотнище висит на поперечине переносного древка."
	icon_state = "standard_tsf"
	inhand_icon_state = "banner_solgov"
	lefthand_file = 'modular_bandastation/objects/icons/mob/inhands/banners_lefthand.dmi'
	righthand_file = 'modular_bandastation/objects/icons/mob/inhands/banners_righthand.dmi'

/obj/item/banner/trade_hub/tsf/mundane
	inspiration_available = FALSE

/obj/structure/sign/logo/trade_hub/kssp
	name = "табличка КССП"
	desc = "На бордовом поле переплетены орбиты, звезда и зубчатое колесо."
	icon_state = "sign_kssp"

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/logo/trade_hub/kssp, 32)

/obj/effect/decal/trade_hub/kssp
	name = "напольная эмблема КССП"
	desc = "Золотой трафарет КССП со звездой, орбитами и зубчатым колесом."
	icon_state = "kssp"

/obj/item/sticker/trade_hub/kssp
	name = "наклейка КССП"
	desc = "На бордовом поле переплетены орбиты, звезда и зубчатое колесо."
	icon_state = "sticker_kssp"
	examine_text = "Здесь наклеена эмблема КССП."

/obj/structure/sign/poster/trade_hub/kssp
	name = "Флаг КССП"
	desc = "На бордовом поле переплетены орбиты, звезда и зубчатое колесо."
	icon_state = "poster_kssp"
	poster_item_type = /obj/item/poster/trade_hub/kssp

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/poster/trade_hub/kssp, 32)

/obj/item/poster/trade_hub/kssp
	poster_type = /obj/structure/sign/poster/trade_hub/kssp

/obj/structure/sign/flag/trade_hub/kssp
	name = "флаг КССП"
	desc = "На бордовом поле переплетены орбиты, звезда и зубчатое колесо."
	icon_state = "flag_kssp"
	foldable_type = /obj/item/sign/flag/trade_hub/kssp

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/flag/trade_hub/kssp, 32)

/obj/item/sign/flag/trade_hub/kssp
	name = "сложенный флаг КССП"
	desc = "Аккуратно сложенное полотнище с эмблемой КССП."
	icon_state = "folded_kssp"
	sign_path = /obj/structure/sign/flag/trade_hub/kssp

/obj/item/banner/trade_hub/kssp
	name = "штандарт КССП"
	desc = "На бордовом поле переплетены орбиты, звезда и зубчатое колесо. Полотнище висит на поперечине переносного древка."
	icon_state = "standard_kssp"
	inhand_icon_state = "standard_kssp"

/obj/item/banner/trade_hub/kssp/mundane
	inspiration_available = FALSE

/obj/structure/sign/logo/trade_hub/elysium
	name = "табличка Доминиона Элизиум"
	desc = "Серебряный ромб с золотой каймой венчают пять звёзд."
	icon_state = "sign_elysium"

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/logo/trade_hub/elysium, 32)

/obj/effect/decal/trade_hub/elysium
	name = "напольная эмблема Доминиона Элизиум"
	desc = "Серебряный ромб с золотой каймой венчают пять звёзд."
	icon_state = "elysium"

/obj/item/sticker/trade_hub/elysium
	name = "наклейка Доминиона Элизиум"
	desc = "Серебряный ромб с золотой каймой венчают пять звёзд."
	icon_state = "sticker_elysium"
	examine_text = "Здесь наклеена эмблема Доминиона Элизиум."

/obj/structure/sign/flag/trade_hub/elysium
	name = "флаг Доминиона Элизиум"
	desc = "Серебряный ромб с золотой каймой венчают пять звёзд."
	icon_state = "flag_elysium"
	foldable_type = /obj/item/sign/flag/trade_hub/elysium

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/flag/trade_hub/elysium, 32)

/obj/item/sign/flag/trade_hub/elysium
	name = "сложенный флаг Доминиона Элизиум"
	desc = "Аккуратно сложенное полотнище с эмблемой Доминиона Элизиум."
	icon_state = "folded_elysium"
	sign_path = /obj/structure/sign/flag/trade_hub/elysium

/obj/item/banner/trade_hub/elysium
	name = "штандарт Доминиона Элизиум"
	desc = "Серебряный ромб с золотой каймой венчают пять звёзд. Полотнище висит на поперечине переносного древка."
	icon_state = "standard_elysium"
	inhand_icon_state = "standard_elysium"

/obj/item/banner/trade_hub/elysium/mundane
	inspiration_available = FALSE

/obj/structure/sign/logo/trade_hub/free_sectors
	name = "табличка Вольных Секторов"
	desc = "Крылатый факел на тёмном поле с медной окантовкой."
	icon_state = "sign_free_sectors"

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/logo/trade_hub/free_sectors, 32)

/obj/effect/decal/trade_hub/free_sectors
	name = "напольная эмблема Вольных Секторов"
	desc = "На полу изображён крылатый факел Вольных Секторов."
	icon_state = "free_sectors"

/obj/item/sticker/trade_hub/free_sectors
	name = "наклейка Вольных Секторов"
	desc = "Крылатый факел на тёмном поле с медной окантовкой."
	icon_state = "sticker_free_sectors"
	examine_text = "Здесь наклеена эмблема Вольных Секторов."

/obj/structure/sign/flag/trade_hub/free_sectors
	name = "флаг Вольных Секторов"
	desc = "Крылатый факел на тёмном поле с медной окантовкой."
	icon_state = "flag_free_sectors"
	foldable_type = /obj/item/sign/flag/trade_hub/free_sectors

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/flag/trade_hub/free_sectors, 32)

/obj/item/sign/flag/trade_hub/free_sectors
	name = "сложенный флаг Вольных Секторов"
	desc = "Аккуратно сложенное полотнище с эмблемой Вольных Секторов."
	icon_state = "folded_free_sectors"
	sign_path = /obj/structure/sign/flag/trade_hub/free_sectors

/obj/item/banner/trade_hub/free_sectors
	name = "штандарт Вольных Секторов"
	desc = "Крылатый факел на тёмном поле с медной окантовкой. Полотнище висит на поперечине переносного древка."
	icon_state = "standard_free_sectors"
	inhand_icon_state = "standard_free_sectors"

/obj/item/banner/trade_hub/free_sectors/mundane
	inspiration_available = FALSE

/obj/structure/sign/logo/trade_hub/withervit
	name = "табличка WitherVit"
	desc = "Светлая монограмма WitherVit с золотым штрихом на бирюзовом поле."
	icon_state = "sign_withervit"

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/logo/trade_hub/withervit, 32)

/obj/effect/decal/trade_hub/withervit
	name = "напольная эмблема WitherVit"
	desc = "Бирюзовые уголки обрамляют светлую монограмму WitherVit с золотым штрихом."
	icon_state = "withervit"

/obj/item/sticker/trade_hub/withervit
	name = "наклейка WitherVit"
	desc = "Светлая монограмма WitherVit с золотым штрихом на бирюзовом поле."
	icon_state = "sticker_withervit"
	examine_text = "Здесь наклеена эмблема WitherVit."

/obj/structure/sign/flag/trade_hub/withervit
	name = "флаг WitherVit"
	desc = "Светлая монограмма WitherVit с золотым штрихом на бирюзовом поле."
	icon_state = "flag_withervit"
	foldable_type = /obj/item/sign/flag/trade_hub/withervit

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/flag/trade_hub/withervit, 32)

/obj/item/sign/flag/trade_hub/withervit
	name = "сложенный флаг WitherVit"
	desc = "Аккуратно сложенное полотнище с эмблемой WitherVit."
	icon_state = "folded_withervit"
	sign_path = /obj/structure/sign/flag/trade_hub/withervit

/obj/item/banner/trade_hub/withervit
	name = "штандарт WitherVit"
	desc = "Светлая монограмма WitherVit с золотым штрихом на бирюзовом поле. Полотнище висит на поперечине переносного древка."
	icon_state = "standard_withervit"
	inhand_icon_state = "standard_withervit"

/obj/item/banner/trade_hub/withervit/mundane
	inspiration_available = FALSE

/obj/structure/sign/logo/trade_hub/interdyne
	name = "табличка Interdyne Pharmaceutics"
	desc = "Фирменная красная диагональ Interdyne между двумя тёмными дугами."
	icon_state = "sign_interdyne"

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/logo/trade_hub/interdyne, 32)

/obj/effect/decal/trade_hub/interdyne
	name = "напольная эмблема Interdyne Pharmaceutics"
	desc = "Фирменная красная диагональ Interdyne между двумя тёмными дугами."
	icon_state = "interdyne"

/obj/item/sticker/trade_hub/interdyne
	name = "наклейка Interdyne Pharmaceutics"
	desc = "Фирменная красная диагональ Interdyne между двумя тёмными дугами."
	icon_state = "sticker_interdyne"
	examine_text = "Здесь наклеена эмблема Interdyne Pharmaceutics."

/obj/structure/sign/flag/trade_hub/interdyne
	name = "флаг Interdyne Pharmaceutics"
	desc = "Фирменная красная диагональ Interdyne между двумя тёмными дугами."
	icon_state = "flag_interdyne"
	foldable_type = /obj/item/sign/flag/trade_hub/interdyne

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/flag/trade_hub/interdyne, 32)

/obj/item/sign/flag/trade_hub/interdyne
	name = "сложенный флаг Interdyne Pharmaceutics"
	desc = "Аккуратно сложенное полотнище с эмблемой Interdyne Pharmaceutics."
	icon_state = "folded_interdyne"
	sign_path = /obj/structure/sign/flag/trade_hub/interdyne

/obj/item/banner/trade_hub/interdyne
	name = "штандарт Interdyne Pharmaceutics"
	desc = "Фирменная красная диагональ Interdyne между двумя тёмными дугами. Полотнище висит на поперечине переносного древка."
	icon_state = "standard_interdyne"
	inhand_icon_state = "standard_interdyne"

/obj/item/banner/trade_hub/interdyne/mundane
	inspiration_available = FALSE

/obj/structure/sign/logo/trade_hub/donk_co
	name = "табличка Donk Co."
	desc = "Золотая марка Donk Co. на красном поле знакома каждому, кто вскрывал их грузовые ящики."
	icon_state = "sign_donk_co"

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/logo/trade_hub/donk_co, 32)

/obj/effect/decal/trade_hub/donk_co
	name = "напольная эмблема Donk Co."
	desc = "Надпись DONK в золотой рамке, как на фирменных грузовых контейнерах."
	icon_state = "donk_co"

/obj/item/sticker/trade_hub/donk_co
	name = "наклейка Donk Co."
	desc = "Золотая марка Donk Co. на красном поле знакома каждому, кто вскрывал их грузовые ящики."
	icon_state = "sticker_donk_co"
	examine_text = "Здесь наклеена эмблема Donk Co.."

/obj/structure/sign/flag/trade_hub/donk_co
	name = "флаг Donk Co."
	desc = "Золотая марка Donk Co. на красном поле знакома каждому, кто вскрывал их грузовые ящики."
	icon_state = "flag_donk_co"
	foldable_type = /obj/item/sign/flag/trade_hub/donk_co

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/flag/trade_hub/donk_co, 32)

/obj/item/sign/flag/trade_hub/donk_co
	name = "сложенный флаг Donk Co."
	desc = "Аккуратно сложенное полотнище с эмблемой Donk Co.."
	icon_state = "folded_donk_co"
	sign_path = /obj/structure/sign/flag/trade_hub/donk_co

/obj/item/banner/trade_hub/donk_co
	name = "штандарт Donk Co."
	desc = "Золотая марка Donk Co. на красном поле знакома каждому, кто вскрывал их грузовые ящики. Полотнище висит на поперечине переносного древка."
	icon_state = "standard_donk_co"
	inhand_icon_state = "standard_donk_co"

/obj/item/banner/trade_hub/donk_co/mundane
	inspiration_available = FALSE

/obj/structure/sign/logo/trade_hub/skrell_imperium
	name = "табличка Скреллианского Империума"
	desc = "Синие и бирюзовые круги образуют эмблему Империума."
	icon_state = "sign_skrell_imperium"

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/logo/trade_hub/skrell_imperium, 32)

/obj/effect/decal/trade_hub/skrell_imperium
	name = "напольная эмблема Скреллианского Империума"
	desc = "Синие и бирюзовые круги образуют эмблему Империума."
	icon_state = "skrell_imperium"

/obj/item/sticker/trade_hub/skrell_imperium
	name = "наклейка Скреллианского Империума"
	desc = "Синие и бирюзовые круги образуют эмблему Империума."
	icon_state = "sticker_skrell_imperium"
	examine_text = "Здесь наклеена эмблема Скреллианского Империума."

/obj/structure/sign/flag/trade_hub/skrell_imperium
	name = "флаг Скреллианского Империума"
	desc = "Синие и бирюзовые круги образуют эмблему Империума."
	icon_state = "flag_skrell_imperium"
	foldable_type = /obj/item/sign/flag/trade_hub/skrell_imperium

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/flag/trade_hub/skrell_imperium, 32)

/obj/item/sign/flag/trade_hub/skrell_imperium
	name = "сложенный флаг Скреллианского Империума"
	desc = "Аккуратно сложенное полотнище с эмблемой Скреллианского Империума."
	icon_state = "folded_skrell_imperium"
	sign_path = /obj/structure/sign/flag/trade_hub/skrell_imperium

/obj/item/banner/trade_hub/skrell_imperium
	name = "штандарт Скреллианского Империума"
	desc = "Синие и бирюзовые круги образуют эмблему Империума. Полотнище висит на поперечине переносного древка."
	icon_state = "standard_skrell_imperium"
	inhand_icon_state = "banner_skrell"
	lefthand_file = 'modular_bandastation/objects/icons/mob/inhands/banners_lefthand.dmi'
	righthand_file = 'modular_bandastation/objects/icons/mob/inhands/banners_righthand.dmi'

/obj/item/banner/trade_hub/skrell_imperium/mundane
	inspiration_available = FALSE

/obj/structure/sign/logo/trade_hub/zuviyen_caravan
	name = "табличка Каравана Зувийена"
	desc = "Латунная моль с узорчатыми крыльями отмечает причалы Каравана на верфях Зувийена."
	icon_state = "sign_zuviyen_caravan"

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/logo/trade_hub/zuviyen_caravan, 32)

/obj/effect/decal/trade_hub/zuviyen_caravan
	name = "напольная эмблема Каравана Зувийена"
	desc = "Золотая розетка ниан отмечает стоянку Каравана."
	icon_state = "zuviyen_caravan"

/obj/item/sticker/trade_hub/zuviyen_caravan
	name = "наклейка Каравана Зувийена"
	desc = "Золотая розетка ниан на сине-сером поле. Такие знамёна встречают Караван на орбитальных верфях Зувийена."
	icon_state = "sticker_zuviyen_caravan"
	examine_text = "Здесь наклеена эмблема Каравана Зувийена."

/obj/structure/sign/flag/trade_hub/zuviyen_caravan
	name = "флаг Каравана Зувийена"
	desc = "Золотая розетка ниан на сине-сером поле. Такие знамёна встречают Караван на орбитальных верфях Зувийена."
	icon_state = "flag_zuviyen_caravan"
	foldable_type = /obj/item/sign/flag/trade_hub/zuviyen_caravan

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/sign/flag/trade_hub/zuviyen_caravan, 32)

/obj/item/sign/flag/trade_hub/zuviyen_caravan
	name = "сложенный флаг Каравана Зувийена"
	desc = "Аккуратно сложенное полотнище с эмблемой Каравана Зувийена."
	icon_state = "folded_zuviyen_caravan"
	sign_path = /obj/structure/sign/flag/trade_hub/zuviyen_caravan

/obj/item/banner/trade_hub/zuviyen_caravan
	name = "штандарт Каравана Зувийена"
	desc = "Золотая розетка ниан на сине-сером поле. Такие знамёна встречают Караван на орбитальных верфях Зувийена. Полотнище висит на поперечине переносного древка."
	icon_state = "standard_zuviyen_caravan"
	inhand_icon_state = "banner_nian"
	lefthand_file = 'modular_bandastation/objects/icons/mob/inhands/banners_lefthand.dmi'
	righthand_file = 'modular_bandastation/objects/icons/mob/inhands/banners_righthand.dmi'

/obj/item/banner/trade_hub/zuviyen_caravan/mundane
	inspiration_available = FALSE
