#define EXPEDITION_WORN_ICON 'modular_bandastation/explorers/icons/mod_worn.dmi'
#define EXPEDITION_VULPKANIN_WORN_ICON 'modular_bandastation/explorers/icons/mod_worn_vulpkanin.dmi'
#define EXPEDITION_TAJARAN_WORN_ICON 'modular_bandastation/explorers/icons/mod_worn_tajaran.dmi'
#define EXPEDITION_MOTH_WORN_ICON 'modular_bandastation/explorers/icons/mod_worn_moth.dmi'
#define EXPEDITION_LIZARD_WORN_ICON 'modular_bandastation/explorers/icons/mod_worn_lizard.dmi'
#define EXPEDITION_VOX_WORN_ICON 'modular_bandastation/explorers/icons/mod_worn_vox.dmi'
#define EXPEDITION_RESOMI_WORN_ICON 'modular_bandastation/explorers/icons/mod_worn_resomi.dmi'
#define EXPEDITION_SKRELL_WORN_ICON 'modular_bandastation/explorers/icons/mod_worn_skrell.dmi'

/// Field suit of the expedition corps, the Exoplanet Exploration Unit voidsuit of SierraBay.
/datum/mod_theme/expedition
	name = "expedition"
	desc = "Громоздкий полевой скафандр экспедиционного корпуса с дополнительной набивкой и противорадиационной подкладкой."
	extended_desc = "Стандартный скафандр полевых операций экспедиционного корпуса Нанотрейзен. Тяжеловат, зато защищает от фауны, радиации и непогоды чужих планет."
	default_skin = "expedition"
	armor_type = /datum/armor/mod_theme_expedition
	slowdown_deployed = 0.75
	allowed_suit_storage = list(
		/obj/item/flashlight,
		/obj/item/tank/internals,
		/obj/item/gps,
		/obj/item/healthanalyzer,
		/obj/item/shovel,
	)
	variants = list(
		"expedition" = list(
			MOD_ICON_OVERRIDE = 'modular_bandastation/explorers/icons/mod.dmi',
			MOD_WORN_ICON_OVERRIDE = EXPEDITION_WORN_ICON,
			/obj/item/clothing/head/mod = list(
				UNSEALED_CLOTHING = SNUG_FIT|THICKMATERIAL,
				SEALED_CLOTHING = STOPSPRESSUREDAMAGE|HEADINTERNALS,
				// the open helmet is a frame round the head: hair and face show through
				UNSEALED_INVISIBILITY = HIDEEARS,
				SEALED_INVISIBILITY = HIDEMASK|HIDEEYES|HIDEFACE|HIDEHAIR,
				SEALED_COVER = HEADCOVERSMOUTH|HEADCOVERSEYES|PEPPERPROOF,
				UNSEALED_MESSAGE = HELMET_UNSEAL_MESSAGE,
				SEALED_MESSAGE = HELMET_SEAL_MESSAGE,
			),
			/obj/item/clothing/gloves/mod = list(
				MOD_PART_TRAITS = list(TRAIT_WORN_FULL_BODY_HEIGHT),
				UNSEALED_CLOTHING = THICKMATERIAL,
				SEALED_CLOTHING = STOPSPRESSUREDAMAGE,
				CAN_OVERSLOT = TRUE,
				UNSEALED_MESSAGE = GAUNTLET_UNSEAL_MESSAGE,
				SEALED_MESSAGE = GAUNTLET_SEAL_MESSAGE,
			),
			/obj/item/clothing/shoes/mod = list(
				MOD_PART_TRAITS = list(TRAIT_WORN_FULL_BODY_HEIGHT),
				UNSEALED_CLOTHING = THICKMATERIAL,
				SEALED_CLOTHING = STOPSPRESSUREDAMAGE,
				CAN_OVERSLOT = TRUE,
				UNSEALED_MESSAGE = BOOT_UNSEAL_MESSAGE,
				SEALED_MESSAGE = BOOT_SEAL_MESSAGE,
			),
			// the chestplate seals last: it hides the jumpsuit, which the gauntlets and boots must already cover
			/obj/item/clothing/suit/mod = list(
				UNSEALED_CLOTHING = THICKMATERIAL,
				SEALED_CLOTHING = STOPSPRESSUREDAMAGE,
				SEALED_INVISIBILITY = HIDEJUMPSUIT,
				UNSEALED_MESSAGE = CHESTPLATE_UNSEAL_MESSAGE,
				SEALED_MESSAGE = CHESTPLATE_SEAL_MESSAGE,
			),
		),
	)

/datum/mod_theme/expedition/set_up_parts(obj/item/mod/control/mod, skin)
	. = ..()
	mod.worn_icon_species = mod.worn_icon_species.Copy()
	mod.worn_icon_species[SPECIES_VOX] = EXPEDITION_VOX_WORN_ICON
	mod.worn_icon_species[SPECIES_RESOMI] = EXPEDITION_RESOMI_WORN_ICON
	for(var/obj/item/part as anything in mod.get_parts())
		part.worn_icon_species = part.worn_icon_species.Copy()
		part.worn_icon_species[SPECIES_VULPKANIN] = EXPEDITION_VULPKANIN_WORN_ICON
		// Both species fit the same chestplate, gauntlets and boots.
		part.worn_icon_species[SPECIES_TAJARAN] = part.slot_flags == ITEM_SLOT_HEAD ? EXPEDITION_TAJARAN_WORN_ICON : EXPEDITION_VULPKANIN_WORN_ICON
		part.worn_icon_species[SPECIES_MOTH] = EXPEDITION_MOTH_WORN_ICON
		part.worn_icon_species[SPECIES_LIZARD] = EXPEDITION_LIZARD_WORN_ICON
		part.worn_icon_species[SPECIES_VOX] = EXPEDITION_VOX_WORN_ICON
		part.worn_icon_species[SPECIES_RESOMI] = EXPEDITION_RESOMI_WORN_ICON
		part.worn_icon_species[SPECIES_SKRELL] = EXPEDITION_SKRELL_WORN_ICON
		if(part.slot_flags == ITEM_SLOT_FEET)
			part.digitigrade_worn_icon_species = list(
				SPECIES_LIZARD = 'modular_bandastation/explorers/icons/mod_worn_lizard_digitigrade.dmi',
				SPECIES_VOX = EXPEDITION_VOX_WORN_ICON,
			)

/// Find a deployed expedition part even during equip/drop signals, before the inventory slot is cleared.
/proc/get_worn_expedition_part(obj/item/bodypart/limb, slot, part_type)
	RETURN_TYPE(/obj/item/clothing)
	var/obj/item/clothing/part = limb?.owner?.get_item_by_slot(slot)
	if(istype(part, part_type) && (part.item_flags & IN_INVENTORY) && part.worn_icon == EXPEDITION_WORN_ICON)
		return part
	return null

/// Finds the deployed expedition chestplate that fits this limb and the tail actually attached to it.
/proc/get_expedition_tail_chestplate(obj/item/bodypart/limb)
	RETURN_TYPE(/obj/item/clothing/suit/mod)
	var/obj/item/clothing/suit/mod/chestplate = get_worn_expedition_part(limb, ITEM_SLOT_OCLOTHING, /obj/item/clothing/suit/mod)
	if(!chestplate)
		return null
	var/obj/item/organ/tail = limb.owner.get_organ_slot(ORGAN_SLOT_EXTERNAL_TAIL)
	var/datum/sprite_accessory/shape = tail?.bodypart_overlay?.sprite_datum
	switch(limb.limb_id)
		if(SPECIES_VULPKANIN)
			if(istype(shape, /datum/sprite_accessory/tails/vulpkanin/fluffy))
				return chestplate
		if(SPECIES_TAJARAN)
			if(istype(shape, /datum/sprite_accessory/tails/tajaran/wingertail))
				return chestplate
	return null

/// A rigid tail cover hides the underlying organ, including its markings, in either seal state.
/obj/item/bodypart/proc/wearing_expedition_tail_cover()
	if(!(limb_id in list(SPECIES_LIZARD, SPECIES_VOX, SPECIES_RESOMI)))
		return FALSE
	return !isnull(get_worn_expedition_part(src, ITEM_SLOT_OCLOTHING, /obj/item/clothing/suit/mod))

/// The fitted chestplate carries a rigid default tail, even without the corresponding organ.
/proc/get_expedition_suit_overlays(obj/item/bodypart/chest/chest, fitted_icon, mutable_appearance/suit_overlay)
	var/tail_shape
	switch(fitted_icon)
		if(EXPEDITION_LIZARD_WORN_ICON)
			tail_shape = "tail-smooth"
		if(EXPEDITION_VOX_WORN_ICON, EXPEDITION_RESOMI_WORN_ICON)
			tail_shape = "tail-default"
		else
			return suit_overlay
	var/obj/item/clothing/suit/mod/chestplate = get_worn_expedition_part(chest, ITEM_SLOT_OCLOTHING, /obj/item/clothing/suit/mod)
	if(!chestplate)
		return suit_overlay
	var/tail_state = replacetext(chestplate.icon_state, chestplate.base_icon_state, tail_shape)
	var/static/list/tail_layers = list(EXTERNAL_BEHIND = -BODY_BEHIND_LAYER, EXTERNAL_FRONT = -BODY_FRONT_LAYER)
	var/list/suit_overlays = list(suit_overlay)
	for(var/postfix, tail_layer in tail_layers)
		var/cover_state = "[tail_state]-[postfix]"
		if(!icon_exists(fitted_icon, cover_state))
			continue
		for(var/mutable_appearance/piece as anything in chestplate.expedition_cover_overlay(chest, fitted_icon, cover_state, tail_layer, suit_overlay.alpha))
			chest.owner.apply_height(piece, ENTIRE_BODY)
			chest.worn_suit_offset?.apply_offset(piece)
			suit_overlays += piece
	return suit_overlays

/// The fitted helmet has a full liner even when its visor is open.
/obj/item/bodypart/proc/wearing_expedition_helmet(species_id)
	if(body_zone != BODY_ZONE_HEAD || (species_id && limb_id != species_id))
		return FALSE
	if(!(limb_id in list(SPECIES_VULPKANIN, SPECIES_TAJARAN, SPECIES_MOTH, SPECIES_LIZARD, SPECIES_VOX, SPECIES_RESOMI, SPECIES_SKRELL)))
		return FALSE
	return !isnull(get_worn_expedition_part(src, ITEM_SLOT_HEAD, /obj/item/clothing/head/mod))

/// Draws the fitted sleeve on the tail's own front and rear layers.
/datum/bodypart_overlay/mutant/tail/expedition_fitted
	abstract_type = /datum/bodypart_overlay/mutant/tail/expedition_fitted

/datum/bodypart_overlay/mutant/tail/expedition_fitted/can_draw_on_bodypart(obj/item/bodypart/bodypart_owner, mob/living/carbon/owner)
	return ..() || !isnull(get_expedition_tail_chestplate(bodypart_owner))

/datum/bodypart_overlay/mutant/tail/expedition_fitted/icon_render_key(obj/item/bodypart/limb)
	var/obj/item/clothing/suit/mod/chestplate = get_expedition_tail_chestplate(limb)
	return chestplate?.expedition_cover_key() || ..()

/datum/bodypart_overlay/mutant/tail/expedition_fitted/get_overlay(obj/item/bodypart/limb, layer_index, layer_real)
	var/obj/item/clothing/suit/mod/chestplate = get_expedition_tail_chestplate(limb)
	if(!chestplate)
		return ..()
	var/cover_state = "[replacetext(chestplate.icon_state, chestplate.base_icon_state, "tail")]-[layer_index]"
	var/cover_icon = limb.limb_id == SPECIES_TAJARAN ? EXPEDITION_TAJARAN_WORN_ICON : EXPEDITION_VULPKANIN_WORN_ICON
	return chestplate.expedition_cover_overlay(limb, cover_icon, cover_state, layer_real)

/// Cache the cover with the worn part's current skin, seal and paint.
/obj/item/clothing/proc/expedition_cover_key()
	. = list(icon_state)
	if(color)
		. += json_encode(color)
	if(cached_color_filter)
		. += json_encode(cached_color_filter)

/// The fitted fabric replaces the appendage and its mesh, including its emissive blocker.
/obj/item/clothing/proc/expedition_cover_overlay(obj/item/bodypart/limb, cover_icon, cover_state, layer_real, opacity = 255)
	var/mutable_appearance/cover = mutable_appearance(cover_icon, cover_state, layer = layer_real, alpha = opacity)
	. = list()
	.[color_atom_overlay(cover)] = NONE
	.[emissive_blocker(cover.icon, cover_state, limb, layer_real, alpha = opacity)] = LIMB_OVERLAY_META

/// Only intact moth wings occupy a pair of wing cases.
/datum/bodypart_overlay/mutant/wings/moth/proc/get_expedition_wing_chestplate(obj/item/bodypart/limb)
	RETURN_TYPE(/obj/item/clothing)
	if(limb?.limb_id != SPECIES_MOTH || burnt || !sprite_datum || sprite_datum == burn_datum)
		return null
	return get_worn_expedition_part(limb, ITEM_SLOT_OCLOTHING, /obj/item/clothing/suit/mod)

/datum/bodypart_overlay/mutant/wings/moth/icon_render_key(obj/item/bodypart/limb)
	var/obj/item/clothing/chestplate = get_expedition_wing_chestplate(limb)
	return chestplate?.expedition_cover_key() || ..()

/datum/bodypart_overlay/mutant/wings/moth/get_overlay(obj/item/bodypart/limb, layer_index, layer_real)
	var/obj/item/clothing/chestplate = get_expedition_wing_chestplate(limb)
	if(!chestplate)
		return ..()
	var/cover_state = "[replacetext(chestplate.icon_state, chestplate.base_icon_state, "wings")]-[layer_index]"
	return chestplate.expedition_cover_overlay(limb, EXPEDITION_MOTH_WORN_ICON, cover_state, layer_real)

/// The two inner hands belong to the chest, but wear the same gauntlets as the outer hands.
/datum/bodypart_overlay/simple/moth_arms/proc/get_expedition_gauntlets(obj/item/bodypart/limb)
	RETURN_TYPE(/obj/item/clothing)
	var/mob/living/carbon/wearer = limb?.owner
	if(wearer?.dna?.species?.id != SPECIES_MOTH || (wearer.obscured_slots & HIDEGLOVES))
		return null
	var/obj/item/clothing/gauntlets = get_worn_expedition_part(limb, ITEM_SLOT_GLOVES, /obj/item/clothing/gloves/mod)
	if(gauntlets && !HAS_TRAIT(gauntlets, TRAIT_NO_WORN_ICON))
		return gauntlets
	return null

/datum/bodypart_overlay/simple/moth_arms/icon_render_key(obj/item/bodypart/limb)
	var/obj/item/clothing/gauntlets = get_expedition_gauntlets(limb)
	return gauntlets?.expedition_cover_key() || ..()

/datum/bodypart_overlay/simple/moth_arms/get_overlay(obj/item/bodypart/limb, layer_index, layer_real)
	var/obj/item/clothing/gauntlets = get_expedition_gauntlets(limb)
	if(!gauntlets)
		return ..()
	return gauntlets.expedition_cover_overlay(limb, EXPEDITION_MOTH_WORN_ICON, "[gauntlets.icon_state]-inner", layer_real)

#undef EXPEDITION_WORN_ICON
#undef EXPEDITION_VULPKANIN_WORN_ICON
#undef EXPEDITION_TAJARAN_WORN_ICON
#undef EXPEDITION_MOTH_WORN_ICON
#undef EXPEDITION_LIZARD_WORN_ICON
#undef EXPEDITION_VOX_WORN_ICON
#undef EXPEDITION_RESOMI_WORN_ICON
#undef EXPEDITION_SKRELL_WORN_ICON

/datum/armor/mod_theme_expedition
	melee = 30
	bullet = 15
	laser = 15
	energy = 15
	bomb = 50
	bio = 100
	fire = 75
	acid = 75
	wound = 15

/// The pilot's lighter voidsuit: less armour, less weight.
/datum/mod_theme/expedition/pilot
	name = "expedition pilot"
	desc = "Лёгкий герметичный скафандр пилота экспедиционного корпуса для космоса и планет."
	extended_desc = "Скафандр пилота экспедиционного корпуса. Брони почти нет, зато в нём легко двигаться и удобно сидеть за штурвалом."
	default_skin = "expedition_pilot"
	armor_type = /datum/armor/mod_theme_expedition_pilot
	slowdown_deployed = 0.5
	complexity_max = DEFAULT_MAX_COMPLEXITY - 3

/datum/mod_theme/expedition/pilot/New()
	variants = list("expedition_pilot" = variants["expedition"])
	// its helmet is a solid shell even open
	variants["expedition_pilot"][/obj/item/clothing/head/mod][UNSEALED_INVISIBILITY] = HIDEFACIALHAIR|HIDEEARS|HIDEHAIR|HIDESNOUT
	return ..()

/// The leader's heavy suit, the A-Unit hardsuit of SierraBay.
/datum/mod_theme/expedition/heavy
	name = "heavy expedition"
	desc = "Бронированный экзоскелет главы экспедиционного корпуса, «A-Unit»: для враждебных и голодных миров."
	extended_desc = "Бронированный блок исследования экзопланет экспедиционного корпуса, коротко «A-Unit». Дополнительная броня и силовой экзоскелет для самых враждебных миров."
	default_skin = "expedition_heavy"
	armor_type = /datum/armor/mod_theme_expedition_heavy
	slowdown_deployed = 0.5
	complexity_max = DEFAULT_MAX_COMPLEXITY + 3

/datum/mod_theme/expedition/heavy/New()
	variants = list("expedition_heavy" = variants["expedition"])
	// its helmet is a solid shell even open
	variants["expedition_heavy"][/obj/item/clothing/head/mod][UNSEALED_INVISIBILITY] = HIDEFACIALHAIR|HIDEEARS|HIDEHAIR|HIDESNOUT
	return ..()

/datum/armor/mod_theme_expedition_pilot
	melee = 20
	bullet = 10
	laser = 10
	energy = 10
	bomb = 25
	bio = 100
	fire = 50
	acid = 50
	wound = 10

/datum/armor/mod_theme_expedition_heavy
	melee = 45
	bullet = 25
	laser = 25
	energy = 30
	bomb = 50
	bio = 100
	fire = 90
	acid = 90
	wound = 25

/// The field medic's suit: the field suit's protection, with a medical kit built for carrying the wounded.
/datum/mod_theme/expedition/medic
	name = "expedition medic"
	desc = "Полевой МОД медика экспедиционного корпуса: чуть легче полевого скафандра, с медицинскими модулями."
	extended_desc = "Скафандр полевого медика экспедиционного корпуса. Брони чуть меньше, чем у полевого, зато он рассчитан на то, чтобы вытаскивать раненых с чужих планет."
	default_skin = "expedition_medic"
	armor_type = /datum/armor/mod_theme_expedition_medic

/datum/mod_theme/expedition/medic/New()
	variants = list("expedition_medic" = variants["expedition"])
	return ..()

/datum/armor/mod_theme_expedition_medic
	melee = 25
	bullet = 10
	laser = 10
	energy = 10
	bomb = 40
	bio = 100
	fire = 60
	acid = 60
	wound = 10

/// The field engineer's suit: the field suit's protection, with engineering modules.
/datum/mod_theme/expedition/engineer
	name = "expedition engineer"
	desc = "Полевой МОД инженера экспедиционного корпуса: защита полевого скафандра и место под инженерные модули."
	extended_desc = "Скафандр полевого инженера экспедиционного корпуса. Защищает не хуже полевого, изолирует от тока и держит сварку, сканер труб и защиту от радиации."
	default_skin = "expedition_engineer"
	// insulated like the station engineers' suit
	siemens_coefficient = 0

/datum/mod_theme/expedition/engineer/New()
	variants = list("expedition_engineer" = variants["expedition"])
	// its helmet is a solid shell even open
	variants["expedition_engineer"][/obj/item/clothing/head/mod][UNSEALED_INVISIBILITY] = HIDEFACIALHAIR|HIDEEARS|HIDEHAIR|HIDESNOUT
	return ..()

/obj/item/mod/control/pre_equipped/expedition
	theme = /datum/mod_theme/expedition
	applied_modules = list(
		/obj/item/mod/module/storage,
		/obj/item/mod/module/flashlight,
		/obj/item/mod/module/magboot,
		/obj/item/mod/module/rad_protection,
		/obj/item/mod/module/gps,
	)
	default_pins = list(
		/obj/item/mod/module/magboot,
		/obj/item/mod/module/flashlight,
	)

/obj/item/mod/control/pre_equipped/expedition_pilot
	theme = /datum/mod_theme/expedition/pilot
	applied_modules = list(
		/obj/item/mod/module/storage,
		/obj/item/mod/module/flashlight,
		/obj/item/mod/module/magboot,
	)
	default_pins = list(
		/obj/item/mod/module/magboot,
		/obj/item/mod/module/flashlight,
	)

/obj/item/mod/control/pre_equipped/expedition_heavy
	theme = /datum/mod_theme/expedition/heavy
	applied_modules = list(
		/obj/item/mod/module/storage/large_capacity,
		/obj/item/mod/module/jetpack,
		/obj/item/mod/module/flashlight,
		/obj/item/mod/module/thermal_regulator,
		/obj/item/mod/module/rad_protection,
		/obj/item/mod/module/gps,
	)
	default_pins = list(
		/obj/item/mod/module/jetpack,
		/obj/item/mod/module/flashlight,
	)

/obj/item/mod/control/pre_equipped/expedition_medic
	theme = /datum/mod_theme/expedition/medic
	applied_modules = list(
		/obj/item/mod/module/storage,
		/obj/item/mod/module/flashlight,
		/obj/item/mod/module/magboot,
		/obj/item/mod/module/health_analyzer,
		/obj/item/mod/module/quick_carry,
		/obj/item/mod/module/injector,
	)
	default_pins = list(
		/obj/item/mod/module/magboot,
		/obj/item/mod/module/health_analyzer,
	)

/obj/item/mod/control/pre_equipped/expedition_engineer
	theme = /datum/mod_theme/expedition/engineer
	applied_modules = list(
		/obj/item/mod/module/storage,
		/obj/item/mod/module/flashlight,
		/obj/item/mod/module/magboot,
		/obj/item/mod/module/welding,
		/obj/item/mod/module/t_ray,
		/obj/item/mod/module/rad_protection,
	)
	default_pins = list(
		/obj/item/mod/module/magboot,
		/obj/item/mod/module/t_ray,
	)

/obj/machinery/suit_storage_unit/expedition
	name = "хранилище скафандров экспедиционного корпуса"
	mask_type = /obj/item/clothing/mask/breath
	storage_type = /obj/item/tank/internals/oxygen
	mod_type = /obj/item/mod/control/pre_equipped/expedition
	locked = TRUE
	/// Access written into its airlock electronics on spawn; the unit takes its access from them.
	var/list/corps_access = list(ACCESS_EXPLORER)

/obj/machinery/suit_storage_unit/expedition/Initialize(mapload)
	. = ..()
	set_access(corps_access.Copy())

/obj/machinery/suit_storage_unit/expedition/pilot
	name = "хранилище скафандра пилота экспедиционного корпуса"
	mod_type = /obj/item/mod/control/pre_equipped/expedition_pilot

/obj/machinery/suit_storage_unit/expedition/heavy
	name = "хранилище скафандра главы экспедиционного корпуса"
	mod_type = /obj/item/mod/control/pre_equipped/expedition_heavy
	corps_access = list(ACCESS_EXPEDITION_LEADER)

/obj/machinery/suit_storage_unit/expedition/medic
	name = "хранилище скафандра полевого медика"
	mod_type = /obj/item/mod/control/pre_equipped/expedition_medic

/obj/machinery/suit_storage_unit/expedition/engineer
	name = "хранилище скафандра полевого инженера"
	mod_type = /obj/item/mod/control/pre_equipped/expedition_engineer
