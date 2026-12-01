//MARK: ModSuit Type
//CentCom
/obj/item/mod/control/pre_equipped/corporate
	applied_modules = list(
		/obj/item/mod/module/storage/bluespace,
		/obj/item/mod/module/hat_stabilizer,
		/obj/item/mod/module/magnetic_harness,
		/obj/item/mod/module/emp_shield/advanced,
		/obj/item/mod/module/jetpack/advanced,
		/obj/item/mod/module/magboot/advanced,
		/obj/item/mod/module/jump_jet,
		/obj/item/mod/module/dna_lock,
	)
	default_pins = list(
		/obj/item/mod/module/magboot/advanced,
		/obj/item/mod/module/jetpack/advanced,
		/obj/item/mod/module/jump_jet,
	)

/// A captain-grade MODsuit configured for Central Command junior officers.
/obj/item/mod/control/pre_equipped/magnate/junior_officer
	theme = /datum/mod_theme/magnate/junior_officer
	starting_frequency = MODLINK_FREQ_CENTCOM
	req_access = list(ACCESS_CENT_GENERAL)
	activate_on_outfit_equip = FALSE

