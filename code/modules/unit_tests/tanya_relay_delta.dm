/// The real completion timer must print a free recipe without a silo or area power.
/datum/unit_test/tanya_relay_free_print/Run()
	var/obj/machinery/tanya_fabricator/factory = allocate(/obj/machinery/tanya_fabricator)
	factory.productivity = 45
	TEST_ASSERT_NULL(factory.connected_storage(), "The fixture must have no silo.")
	var/datum/tanya_fabrication_design/design = factory.designs[1]
	TEST_ASSERT(factory.print_chassis(design, null), "A free recipe must start without a silo.")
	factory.set_machine_stat(factory.machine_stat | NOPOWER)
	var/deadline = world.time + 3 SECONDS
	UNTIL(!factory.printing_design || world.time >= deadline)
	var/obj/item/tanya_chassis/printed = locate() in factory.drop_location()
	TEST_ASSERT_NOTNULL(printed, "A power loss must not cancel an unpowered printer's free recipe.")
	allocated += printed
	TEST_ASSERT_EQUAL(printed.droid_type, design.droid_type, "The selected class must survive printing.")

/// A total healing budget must span damage types and be enforced at the action boundary.
/datum/unit_test/tanya_relay_heal_budget/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/mob/living/basic/tanya_droid/medic/unit = allocate(/mob/living/basic/tanya_droid/medic, home)
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent, get_step(home, NORTH))
	patient.adjust_brute_loss(20, forced = TRUE)
	patient.adjust_fire_loss(40, forced = TRUE)
	var/datum/action/cooldown/tanya_heal/heal = locate() in unit.actions
	TEST_ASSERT(heal.Activate(patient), "A neighboring live patient must be treated in ordinary mode.")
	TEST_ASSERT_EQUAL(patient.get_total_damage(), 10, "The total healing budget is 50, not 50 per damage type.")
	TEST_ASSERT(heal.next_use_time > world.time, "An effective treatment must start cooldown.")
	TEST_ASSERT(!heal.Activate(patient), "Repeated submissions must not bypass cooldown.")
	TEST_ASSERT_EQUAL(patient.get_total_damage(), 10, "A rejected repeated click must leave damage intact.")

/// Full health, invalid range, and dead unsupported bodies must not create free cooldowns.
/datum/unit_test/tanya_relay_heal_admission/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/mob/living/basic/tanya_droid/medic/unit = allocate(/mob/living/basic/tanya_droid/medic, home)
	var/mob/living/basic/tanya_droid/assault/patient = allocate(/mob/living/basic/tanya_droid/assault, get_step(home, NORTH))
	var/datum/action/cooldown/tanya_heal/heal = locate() in unit.actions
	TEST_ASSERT(!heal.Activate(patient), "Full health must not consume the ability.")
	TEST_ASSERT_EQUAL(heal.next_use_time, 0, "No effect must mean no cooldown.")
	patient.adjust_brute_loss(20)
	patient.forceMove(get_step(get_step(home, NORTH), NORTH))
	TEST_ASSERT(!heal.Activate(patient), "Range is checked on the server at the effect.")
	TEST_ASSERT_EQUAL(patient.get_brute_loss(), 20, "An out-of-range body must remain damaged.")
	patient.forceMove(get_step(home, NORTH))
	TEST_ASSERT(heal.Activate(patient), "Living droids must be healable without changing maxHealth.")
	TEST_ASSERT_EQUAL(patient.health, patient.maxHealth, "Small amounts of damage must clamp at full health.")

/// Both medical chassis can target themselves through the medical action's click interception.
/datum/unit_test/tanya_relay_self_heal/Run()
	for(var/chassis in list(/mob/living/basic/tanya_droid/medic, /mob/living/basic/tanya_droid/commander))
		var/mob/living/basic/tanya_droid/unit = allocate(chassis, run_loc_floor_bottom_left)
		var/datum/action/cooldown/tanya_heal/heal = locate() in unit.actions
		TEST_ASSERT_NOTNULL(heal, "Both medical chassis must grant the healing action.")
		TEST_ASSERT(!heal.Activate(unit), "Self-treatment at full health must not consume the action.")
		unit.adjust_brute_loss(60, forced = TRUE)
		TEST_ASSERT(heal.Trigger(), "The pilot must be able to select the healing action.")
		unit.ClickOn(unit, "left=1")
		TEST_ASSERT_EQUAL(unit.get_brute_loss(), 10, "Clicking one's own chassis must restore up to fifty HP.")
		TEST_ASSERT_NULL(unit.click_intercept, "Successful self-treatment must end targeting mode.")
		TEST_ASSERT_EQUAL(heal.next_use_time - world.time, 20 SECONDS, "Self-treatment must use the ordinary cooldown.")
		TEST_ASSERT(!heal.Activate(unit), "A repeated click must respect the cooldown.")

/// Reanimation uses the same successful result as shockpaddles, not a generic revive/full heal.
/datum/unit_test/tanya_relay_resuscitate/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/mob/living/basic/tanya_droid/medic/unit = allocate(/mob/living/basic/tanya_droid/medic, home)
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent, get_step(home, NORTH))
	patient.adjust_oxy_loss(220)
	patient.death()
	TEST_ASSERT(patient.can_defib() & DEFIB_REVIVABLE_STATES, "The body must pass native defibrillation admission.")
	var/datum/action/cooldown/tanya_heal/heal = locate() in unit.actions
	TEST_ASSERT(heal.Activate(patient), "An eligible dead carbon must be resuscitated.")
	TEST_ASSERT(patient.stat != DEAD, "Successful treatment must revive the patient.")
	TEST_ASSERT(patient.health < 0, "The native result leaves a revived patient in critical condition.")

/// A failed defibrillation can treat tissue, but cannot bypass its rejection or revive droids.
/datum/unit_test/tanya_relay_failed_resuscitation/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/mob/living/basic/tanya_droid/medic/unit = allocate(/mob/living/basic/tanya_droid/medic, home)
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent, get_step(home, NORTH))
	patient.adjust_brute_loss(60, forced = TRUE)
	patient.death()
	ADD_TRAIT(patient, TRAIT_SUICIDED, TRAIT_GENERIC)
	var/datum/action/cooldown/tanya_heal/heal = locate() in unit.actions
	TEST_ASSERT(heal.Activate(patient), "Healing tissue after rejected reanimation is an effective use.")
	TEST_ASSERT_EQUAL(patient.stat, DEAD, "A failed native check must not revive the body.")
	TEST_ASSERT_EQUAL(patient.get_total_damage(), 10, "Rejected reanimation must still remove up to 50 damage.")
	var/mob/living/basic/tanya_droid/medic/second = allocate(/mob/living/basic/tanya_droid/medic, home)
	var/mob/living/basic/tanya_droid/assault/dead_unit = allocate(/mob/living/basic/tanya_droid/assault, get_step(home, EAST))
	dead_unit.death()
	heal = locate() in second.actions
	heal.Activate(dead_unit)
	TEST_ASSERT_EQUAL(dead_unit.stat, DEAD, "No amount of tissue treatment can revive a dead droid.")

/// Storage retains the actual module and every timer; normal mode denies both attack entry points.
/datum/unit_test/tanya_relay_delta_storage/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/obj/machinery/tanya_relay/relay = allocate(/obj/machinery/tanya_relay, home)
	var/obj/item/tanya_chassis/chassis = allocate(/obj/item/tanya_chassis, relay, /mob/living/basic/tanya_droid/commander)
	TEST_ASSERT(relay.launch(chassis, get_step(home, NORTH), null, null), "The commander must deploy.")
	var/mob/living/basic/tanya_droid/unit = relay.droids[1]
	allocated += unit
	var/obj/machinery/door/airlock/door = allocate(/obj/machinery/door/airlock, get_step(unit, EAST))
	TEST_ASSERT(!unit.receive_order("attack", door), "An ordinary autonomous body must reject attack orders.")
	var/integrity = door.get_integrity()
	unit.ClickOn(door, "")
	TEST_ASSERT_EQUAL(door.get_integrity(), integrity, "Normal-mode clicks cannot damage objects.")
	unit.set_combat_mode(TRUE)
	var/obj/item/gun/ballistic/automatic/carwo/auto/machinegun/top_fed/tanya/gun = locate() in unit.modules
	var/datum/component/tanya_weapon_reload/reload = gun.GetComponent(/datum/component/tanya_weapon_reload)
	TEST_ASSERT(unit.select_module(gun), "The commander can equip its gun.")
	qdel(gun.magazine.get_round())
	TEST_ASSERT(reload.start_reload(), "A partially spent magazine permits early reload.")
	var/timer = reload.reload_timer
	var/number = unit.network_number
	COOLDOWN_START(unit, grenade_cooldown, 15 SECONDS)
	var/grenade_deadline = COOLDOWN_TIMELEFT(unit, grenade_cooldown)
	TEST_ASSERT(relay.recover_unit(unit), "Recall must stow the body.")
	TEST_ASSERT_NULL(unit.selected_module, "Recall must holster active equipment.")
	var/obj/item/tanya_chassis/stock = unit.loc
	TEST_ASSERT(relay.launch(stock, get_step(home, NORTH), null, null), "The same stored body must redeploy.")
	TEST_ASSERT_EQUAL(unit.network_number, number, "Redeployment preserves its network identifier.")
	TEST_ASSERT_EQUAL(reload.reload_timer, timer, "Redeployment must not replace the reload timer.")
	TEST_ASSERT_EQUAL(COOLDOWN_TIMELEFT(unit, grenade_cooldown), grenade_deadline, "Recall must not reset cooldowns.")
	TEST_ASSERT_EQUAL(unit.type, /mob/living/basic/tanya_droid/commander, "The chassis class must be retained.")

/// Both weapons use their finite capacity and the same timed reload.
/datum/unit_test/tanya_relay_magazine
	var/chassis_type = /mob/living/basic/tanya_droid/assault
	var/weapon_type = /obj/item/gun/ballistic/automatic/carwo/auto/machinegun/top_fed/tanya
	var/capacity = 50

/datum/unit_test/tanya_relay_magazine/laser
	chassis_type = /mob/living/basic/tanya_droid/laser
	weapon_type = /obj/item/gun/ballistic/automatic/laser/tanya
	capacity = 30

/datum/unit_test/tanya_relay_magazine/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/mob/living/basic/tanya_droid/unit = allocate(chassis_type, home)
	unit.set_combat_mode(TRUE)
	var/obj/item/gun/ballistic/gun = locate(weapon_type) in unit.modules
	TEST_ASSERT_NOTNULL(gun, "The chassis must have its assigned gun.")
	var/datum/component/tanya_weapon_reload/reload = gun.GetComponent(/datum/component/tanya_weapon_reload)
	TEST_ASSERT_NOTNULL(reload, "The gun must use the shared reload.")
	TEST_ASSERT_EQUAL(reload.reload_duration, 15 SECONDS, "Reload must take fifteen seconds.")
	TEST_ASSERT_EQUAL(gun.magazine.ammo_count(FALSE), capacity, "The initial ammunition must match the magazine capacity.")
	TEST_ASSERT(unit.select_module(gun), "The gun must equip through the native hand path.")
	var/turf/target = locate(home.x, home.y + 4, home.z)
	for(var/shot in 1 to capacity)
		TEST_ASSERT(gun.try_fire_gun(target, unit, ""), "Shot [shot] must fire (ammo [gun.magazine.ammo_count()], ready [unit.module_ready(gun)], cooldown [gun.fire_cd]).")
		var/shot_deadline = world.time + 1 SECONDS
		UNTIL(!gun.fire_cd || reload.reload_timer || world.time >= shot_deadline)
	TEST_ASSERT(reload.reload_timer, "The last shot must start automatic reload.")
	TEST_ASSERT(has_reload_cog(unit), "Reload must display the stock animated cog above the droid.")
	TEST_ASSERT(!gun.can_shoot(), "No extra shot may escape during reload.")
	gun.try_fire_gun(target, unit, "")
	TEST_ASSERT_EQUAL(gun.magazine.ammo_count(), 0, "A click during reload cannot supply another round.")
	var/timer = reload.reload_timer
	unit.set_combat_mode(FALSE)
	unit.set_combat_mode(TRUE)
	TEST_ASSERT_EQUAL(reload.reload_timer, timer, "Mode changes must leave the existing reload timer intact.")
	var/deadline = world.time + reload.reload_duration + 1 SECONDS
	UNTIL(!reload.reload_timer || world.time >= deadline)
	TEST_ASSERT_NULL(reload.reload_timer, "Reload must complete while the gun is holstered.")
	TEST_ASSERT(!has_reload_cog(unit), "The cog must disappear when reload finishes.")
	TEST_ASSERT_EQUAL(gun.magazine.ammo_count(FALSE), capacity, "Reload must restore the full magazine.")
	TEST_ASSERT(unit.select_module(gun) && gun.try_fire_gun(target, unit, ""), "The reloaded gun must fire again.")

/datum/unit_test/tanya_relay_magazine/proc/has_reload_cog(mob/living/basic/tanya_droid/unit)
	for(var/mutable_appearance/overlay as anything in unit.overlays)
		if(overlay.icon == 'icons/effects/progressbar.dmi' && overlay.icon_state == "cog" && overlay.pixel_y == ICON_SIZE_Y)
			return TRUE
	return FALSE

/datum/unit_test/tanya_relay_magazine/autonomous/laser
	chassis_type = /mob/living/basic/tanya_droid/laser
	weapon_type = /obj/item/gun/ballistic/automatic/laser/tanya
	capacity = 30

/datum/unit_test/tanya_relay_magazine/autonomous/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/obj/machinery/tanya_relay/relay = allocate(/obj/machinery/tanya_relay, home)
	var/obj/item/tanya_chassis/stock = allocate(/obj/item/tanya_chassis, relay, chassis_type)
	var/turf/launch_tile = get_step(home, NORTH)
	TEST_ASSERT(relay.launch(stock, launch_tile), "The autonomous weapon fixture must deploy.")
	var/mob/living/basic/tanya_droid/unit = relay.droids[1]
	var/mob/living/basic/tanya_droid/target = allocate(/mob/living/basic/tanya_droid, locate(home.x + 3, launch_tile.y, home.z))
	target.setMaxHealth(100000)
	target.health = target.maxHealth
	var/obj/item/gun/ballistic/gun = locate(weapon_type) in unit.modules
	var/datum/component/tanya_weapon_reload/reload = gun.GetComponent(/datum/component/tanya_weapon_reload)
	TEST_ASSERT_EQUAL(gun.magazine.ammo_count(FALSE), capacity, "Autonomous fire must start from the configured magazine.")
	TEST_ASSERT(unit.set_autonomous_weapon(gun), "The relay must be able to assign this gun.")
	unit.set_combat_mode(TRUE)
	unit.setDir(EAST)
	TEST_ASSERT(relay.mark_hostile(target), "The relay must mark the visible target.")
	var/deadline = world.time + 3 SECONDS
	UNTIL(gun.magazine.ammo_count(FALSE) <= capacity - 6 || world.time >= deadline)
	TEST_ASSERT(gun.magazine.ammo_count(FALSE) <= capacity - 6, "The AI must keep firing between behavior ticks.")

	deadline = world.time + 12 SECONDS
	UNTIL(reload.reload_timer || world.time >= deadline)
	TEST_ASSERT(reload.reload_timer, "Exhausting the autonomous magazine must trigger reloading.")
	TEST_ASSERT_EQUAL(gun.magazine.ammo_count(FALSE), 0, "Autonomous fire must exhaust the finite magazine.")
	TEST_ASSERT(!gun.can_shoot() && has_reload_cog(unit), "Reloading must prevent fire and display the cog.")
	var/reload_observed_at = world.time
	sleep(1 SECONDS)
	TEST_ASSERT_EQUAL(gun.magazine.ammo_count(FALSE), 0, "The AI must stay empty while reloading.")
	deadline = reload_observed_at + 17 SECONDS
	UNTIL(!reload.reload_timer || world.time >= deadline)
	TEST_ASSERT(!reload.reload_timer && world.time >= reload_observed_at + 14 SECONDS, "The AI must wait for the full reload timer.")
	deadline = world.time + 3 SECONDS
	UNTIL(gun.magazine.ammo_count(FALSE) < capacity || world.time >= deadline)
	TEST_ASSERT(gun.magazine.ammo_count(FALSE) < capacity, "The AI must resume firing after reloading.")
	relay.unmark_hostile(WEAKREF(target))
	var/remaining_ammo = gun.magazine.ammo_count(FALSE)
	sleep(0.5 SECONDS)
	TEST_ASSERT_EQUAL(gun.magazine.ammo_count(FALSE), remaining_ammo, "A pending shot must stop when the operator removes the mark.")

/// Regeneration must heal damage, account for elapsed time, and stop on death.
/datum/unit_test/tanya_relay_regeneration/Run()
	var/mob/living/basic/tanya_droid/assault/unit = allocate(/mob/living/basic/tanya_droid/assault)
	unit.adjust_brute_loss(15)
	unit.Life(3)
	TEST_ASSERT_EQUAL(unit.get_brute_loss(), 12, "The assault droid must heal one point per second.")
	var/mob/living/basic/tanya_droid/laser/laser = allocate(/mob/living/basic/tanya_droid/laser)
	var/mob/living/basic/tanya_droid/medic/medic = allocate(/mob/living/basic/tanya_droid/medic)
	var/mob/living/basic/tanya_droid/commander/commander = allocate(/mob/living/basic/tanya_droid/commander)
	TEST_ASSERT_EQUAL(laser.regen_per_second, 1, "The laser droid must heal one point per second.")
	TEST_ASSERT_EQUAL(medic.regen_per_second, 1, "The medic must heal one point per second.")
	TEST_ASSERT_EQUAL(commander.regen_per_second, 2, "The commander must heal two points per second.")
	unit.death()
	unit.Life(2.5)
	TEST_ASSERT_EQUAL(unit.get_brute_loss(), 12, "Dead bodies cannot regenerate.")
	TEST_ASSERT_EQUAL(unit.stat, DEAD, "Regeneration cannot implicitly revive a body.")

/// Both integrated melee modules must respect the target's defense callbacks.
/datum/unit_test/tanya_relay_melee_block
	var/block_calls = 0

/datum/unit_test/tanya_relay_melee_block/proc/block_attack()
	SIGNAL_HANDLER
	block_calls++
	return SUCCESSFUL_BLOCK

/datum/unit_test/tanya_relay_melee_block/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/mob/living/basic/tanya_droid/assault/unit = allocate(/mob/living/basic/tanya_droid/assault, home)
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent, get_step(home, NORTH))
	RegisterSignal(patient, COMSIG_LIVING_CHECK_BLOCK, PROC_REF(block_attack))
	unit.set_combat_mode(TRUE)
	var/obj/item/blade = locate(/obj/item/melee/energy/blade/hardlight/tanya) in unit.modules
	TEST_ASSERT(unit.select_module(blade), "The blade must equip.")
	unit.ClickOn(patient, "")
	TEST_ASSERT_EQUAL(patient.get_total_damage(), 0, "A successful block must stop the blade's damage.")
	TEST_ASSERT_EQUAL(block_calls, 1, "The blade must reach the defense callback.")
	var/obj/item/borg/stun/shock_arm = locate(/obj/item/borg/stun/tanya) in unit.modules
	TEST_ASSERT(unit.select_module(shock_arm), "The shock arm must equip.")
	shock_arm.attack(patient, unit)
	TEST_ASSERT_EQUAL(patient.get_stamina_loss(), 0, "A successful block must stop the shock.")
	TEST_ASSERT_EQUAL(block_calls, 2, "The shock arm must reach the defense callback.")

/// A treatable corpse must pass can_defib before the effect, not only after healing its injuries.
/datum/unit_test/tanya_relay_tissue_reanimation/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/mob/living/basic/tanya_droid/medic/unit = allocate(/mob/living/basic/tanya_droid/medic, home)
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent, get_step(home, NORTH))
	patient.adjust_brute_loss(200, forced = TRUE)
	patient.death()
	TEST_ASSERT_EQUAL(patient.can_defib(), DEFIB_FAIL_TISSUE_DAMAGE, "The first application must fail native tissue admission.")
	var/datum/action/cooldown/tanya_heal/heal = locate() in unit.actions
	TEST_ASSERT(heal.Activate(patient), "Failed reanimation can still treat tissue.")
	TEST_ASSERT_EQUAL(patient.stat, DEAD, "Healing may prepare the body but must not revive it in the same use.")
	TEST_ASSERT_EQUAL(patient.get_brute_loss(), 150, "The failed application still has only fifty healing points.")
	var/mob/living/basic/tanya_droid/medic/second = allocate(/mob/living/basic/tanya_droid/medic, home)
	heal = locate() in second.actions
	TEST_ASSERT(heal.Activate(patient) && patient.stat != DEAD, "The now eligible corpse may be revived by the next application.")

/// A defibrillator signal may invalidate reach even when it vetoes revival and falls back to healing.
/datum/unit_test/tanya_relay_medical_revalidation

/datum/unit_test/tanya_relay_medical_revalidation/proc/move_patient(mob/living/carbon/patient)
	SIGNAL_HANDLER
	patient.forceMove(get_step(get_step(patient, NORTH), NORTH))
	return COMPONENT_DEFIB_STOP

/datum/unit_test/tanya_relay_medical_revalidation/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/mob/living/basic/tanya_droid/medic/unit = allocate(/mob/living/basic/tanya_droid/medic, home)
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent, get_step(home, NORTH))
	patient.adjust_brute_loss(40, forced = TRUE)
	patient.death()
	RegisterSignal(patient, COMSIG_DEFIBRILLATOR_PRE_HELP_ZAP, PROC_REF(move_patient))
	var/datum/action/cooldown/tanya_heal/heal = locate() in unit.actions
	TEST_ASSERT(!heal.Activate(patient), "A patient moved by a vetoing signal must not be healed remotely.")
	TEST_ASSERT_EQUAL(patient.get_brute_loss(), 40, "A stale medical click must leave damage intact.")
	TEST_ASSERT_EQUAL(heal.next_use_time, 0, "A vetoed, out-of-range application must not consume cooldown.")

/// Defibrillator Grasp still wakes the changeling when a medical drone supplies the shock.
/datum/unit_test/tanya_relay_defib_grasp/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/mob/living/basic/tanya_droid/medic/unit = allocate(/mob/living/basic/tanya_droid/medic, home)
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent, get_step(home, NORTH))
	var/datum/action/changeling/defib_grasp/grasp = allocate(/datum/action/changeling/defib_grasp)
	grasp.on_purchase(patient)
	patient.adjust_oxy_loss(220)
	patient.death()
	TEST_ASSERT(patient.can_defib() & DEFIB_REVIVABLE_STATES, "The corpse must pass the native defibrillation check.")
	var/datum/action/cooldown/tanya_heal/heal = locate() in unit.actions
	heal.Activate(patient)
	var/deadline = world.time + 2 SECONDS
	UNTIL(patient.stat != DEAD || world.time >= deadline)
	TEST_ASSERT(patient.stat != DEAD, "The grasp reaction must revive the changeling without paddles.")
	TEST_ASSERT_EQUAL(patient.get_total_damage(), 0, "The grasp must replace regular revival with full healing.")
	TEST_ASSERT(unit.IsStun(), "The grasp reaction must still retaliate against the drone.")

/// A lost private link must end the message before it reaches nearby listeners.
/datum/unit_test/tanya_relay_offline_network
	var/heard_count = 0

/datum/unit_test/tanya_relay_offline_network/proc/on_hear()
	SIGNAL_HANDLER
	heard_count++

/datum/unit_test/tanya_relay_offline_network/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/obj/machinery/tanya_relay/relay = allocate(/obj/machinery/tanya_relay, home)
	var/obj/item/tanya_chassis/chassis = allocate(/obj/item/tanya_chassis, relay)
	TEST_ASSERT(relay.launch(chassis, get_step(home, NORTH), null, null), "The test droid must deploy.")
	var/mob/living/basic/tanya_droid/unit = relay.droids[1]
	allocated += unit
	TEST_ASSERT(relay.reaches(unit), "The droid must start connected.")
	relay.moveToNullspace()
	TEST_ASSERT(!relay.reaches(unit), "Moving the relay off the map must sever the link.")
	var/mob/living/carbon/human/listener = allocate(/mob/living/carbon/human/consistent, get_step(unit, EAST))
	listener.mock_client = allocate(/datum/client_interface)
	RegisterSignal(listener, COMSIG_MOVABLE_HEAR, PROC_REF(on_hear))
	unit.say("Audible", ignore_spam = TRUE)
	TEST_ASSERT_EQUAL(heard_count, 1, "The nearby listener must hear ordinary speech.")
	unit.say(":f Private", ignore_spam = TRUE)
	unit.say(":а Private", ignore_spam = TRUE)
	TEST_ASSERT_EQUAL(heard_count, 1, "Both private prefixes must stay silent with no relay link.")
