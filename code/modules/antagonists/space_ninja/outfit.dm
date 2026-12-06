/datum/outfit/ninja
	name = "Space Ninja"
	uniform = /obj/item/clothing/under/syndicate/ninja
	glasses = /obj/item/clothing/glasses/night/spider_clan
	mask = /obj/item/clothing/mask/gas/ninja
	ear_right = /obj/item/radio/headset/spider_clan
	shoes = /obj/item/clothing/shoes/jackboots
	belt = /obj/item/storage/belt/sheath/ninja
	r_pocket = /obj/item/tank/internals/emergency_oxygen
	internals_slot = ITEM_SLOT_RPOCKET
	back = /obj/item/mod/control/pre_equipped/ninja

/datum/outfit/ninja/post_equip(mob/living/carbon/human/ninja, visuals_only = FALSE)
	if(visuals_only)
		return
	var/datum/antagonist/ninja/antag = IS_SPACE_NINJA(ninja)
	var/datum/objective/plant_explosive/contract = locate() in antag?.objectives
	if(contract)
		var/obj/item/grenade/c4/ninja/charge = new(ninja.drop_location())
		charge.set_detonation_area(antag)
		ninja.equip_to_slot_if_possible(charge, ITEM_SLOT_LPOCKET, qdel_on_fail = FALSE)
	var/obj/item/mod/control/pre_equipped/ninja/mod = ninja.back
	if(!istype(mod))
		return
	var/obj/item/mod/module/dna_lock/reinforced/lock = locate() in mod.modules
	lock.dna = ninja.dna.unique_enzymes
	mod.restore_programs(antag)
	var/obj/item/mod/module/weapon_recall/recall = locate(/obj/item/mod/module/weapon_recall) in mod.modules
	var/obj/item/weapon = locate(recall.accepted_type) in ninja.get_all_contents()
	if(!weapon)
		return
	recall.set_weapon(weapon)

/datum/outfit/ninja_preview
	name = "Space Ninja (Preview only)"

	uniform = /obj/item/clothing/under/syndicate/ninja
	back = /obj/item/mod/control/pre_equipped/empty/ninja
	belt = /obj/item/storage/belt/sheath/ninja

/datum/outfit/ninja/plasmaman
	name = "Space Ninja (Plasmaman)"
	back = /obj/item/mod/control/pre_equipped/ninja/plasmaman
	uniform = /obj/item/clothing/under/plasmaman/syndicate
	gloves = /obj/item/clothing/gloves/color/black
	mask = /obj/item/clothing/mask/gas/ninja/plasmaman
	r_pocket = /obj/item/tank/internals/plasmaman/belt/full
