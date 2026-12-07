/// Fraction of the temperature difference available to exchange with chamber air per second.
#define OVERMAP_CORE_CHAMBER_EXCHANGE 0.05
/// Additional passive heat loss above the working temperature while the drives are synchronized.
#define OVERMAP_CORE_CRUISE_HEAT_LOSS 0.04
/// Full-thrust seconds over which the loaded drive adds its extra casing heat.
#define OVERMAP_CORE_OVERDRIVE_HEAT_RAMP 50
/// Allow sustained flight before the drive starts transferring extra waste heat to the casing.
#define OVERMAP_CORE_OVERDRIVE_HEAT_DELAY 12
/// The three pre-countdown alarms are spaced just beyond the end of the source clip.
#define OVERMAP_CORE_FINAL_ALARM_STEP (4.2 SECONDS)
#define OVERMAP_CORE_FINAL_COUNT (10 SECONDS)
#define OVERMAP_CORE_FINAL_AUDIO (OVERMAP_CORE_FINAL_COUNT + 3 * OVERMAP_CORE_FINAL_ALARM_STEP)

/** Circuit board for the ship fusion core. */
/obj/item/circuitboard/machine/overmap_fusion_core
	name = "термоядерное ядро"
	greyscale_colors = CIRCUIT_COLOR_ENGINEERING
	build_path = /obj/machinery/atmospherics/components/binary/overmap_fusion_core
	req_components = list(
		/datum/stock_part/micro_laser = 4,
		/datum/stock_part/capacitor = 2,
		/obj/item/stack/sheet/plasteel = 5,
	)

/datum/design/board/overmap_fusion_core
	parent_type = /datum/design/board/stationtrauma_engine
	name = "Плата термоядерного ядра"
	desc = "Плата корабельного ядра с тритиевым питанием и гелиевым выходом."
	build_path = /obj/item/circuitboard/machine/overmap_fusion_core

/**
 * Ship fusion core: burns tritium from its inlet, feeds the cable grid beneath it in place of portable generators,
 * and pushes hot helium from its outlet to the engine converters.
 *
 * The reaction is a fixed rule, not native gas chemistry; only the tritium taken and the helium given are real gas.
 */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core
	name = "термоядерное ядро"
	desc = "Сжигает тритий в магнитной ловушке. Питает сеть корабля через кабель под собой и подаёт горячий гелий к преобразователям двигателей. Работающее ядро излучает нейтроны."
	icon = 'modular_bandastation/overmap/icons/fusion_core.dmi'
	icon_state = "core"
	SET_BASE_VISUAL_PIXEL(-ICON_SIZE_X, -ICON_SIZE_Y)
	bound_x = -32
	bound_y = -32
	bound_width = 96
	bound_height = 96
	density = TRUE
	layer = OBJ_LAYER
	resistance_flags = FIRE_PROOF
	max_integrity = 400
	integrity_failure = 0.5
	use_power = NO_POWER_USE
	circuit = /obj/item/circuitboard/machine/overmap_fusion_core
	/// Electrical heaters share the ship control contract, but consume rather than generate power.
	var/is_electric = FALSE
	/// Installation-specific hookup instructions shown by examination.
	var/connection_description = "Тритий подаётся во вход, горячий гелий уходит из выхода к преобразователям. Электричество идёт в кабель под ядром."
	/// Icon-space origin of pipe sleeves; the fusion casing uses a centred 96px image.
	var/sleeve_origin = ICON_SIZE_X
	/// Tiles from the centre to the pipe beyond each port: 2 past a three-tile casing, 1 for a single tile.
	var/port_reach = 2
	/// Local machine sound profiles; electrical heaters supply their own recordings.
	var/soundloop_type = /datum/looping_sound/overmap_fusion
	var/overdrive_sound_type = /datum/looping_sound/overmap_fusion/overdrive
	/// Engineer's manual output setting, in percent of the nominal reaction; above 100 is overload.
	var/level = 100
	/// Whether the core follows the grid and engine demand itself instead of the manual setting.
	var/auto = TRUE
	/// Whether the engineer has started the reaction.
	var/active = FALSE
	/// Helm afterburner: more fuel for more output, heating the core fast.
	var/overdrive = FALSE
	/// Enriched reaction requested for the current paid interval.
	var/overdrive_loaded = FALSE
	/// Additional ship-drive heat sent to the same thermal model.
	var/drive_heat_watts = 0
	/// Full-thrust time accumulated in overdrive and recovered while off boost.
	var/overdrive_load_seconds = 0
	/// Additional casing heat at the end of a sustained full-thrust burn.
	var/overdrive_waste_heat = 32 KILO WATTS
	/// Core temperature in degrees above the 20 °C reference point.
	var/heat = 0
	/// Reference power for casing heat, or input rating for an electrical heater.
	var/nominal_power = OVERMAP_CORE_POWER
	/// Electrical conversion limit regardless of fuel throughput or afterburner.
	var/electrical_rating = OVERMAP_CORE_ELECTRICAL_RATING
	/// Electrical power offered to the generation grid during the last interval, in watts.
	var/generated_power = 0
	/// Gas, temperature and flow per unit of nominal thrust on the outlet network.
	var/propellant_gas = /datum/gas/helium
	/// Input gas and gauge label used to combine fuel reserves without counting shared pipes twice.
	var/fuel_gas = /datum/gas/tritium
	var/fuel_name = "Тритий"
	var/propellant_temperature = SHIP_ENGINE_OPERATING_TEMPERATURE
	var/converter_flow_per_thrust = 0.52 / 8
	/// Thermal energy needed to raise the casing temperature one degree, in J/K.
	var/thermal_capacity = 8000
	/// Fraction of the excess heat dissipated per second independently of the chamber air.
	var/passive_heat_loss = 0.02
	/// Minimum heat for the core to supply propulsion.
	var/working_heat = 35
	/// Heat at which the console warns the crew.
	var/warning_heat = 100
	/// The interlock cuts power and propulsion at this heat.
	var/trip_heat = 130
	/// Heat at which an unprotected casing starts taking damage.
	var/damage_heat = 155
	/// Maximum safe heat for resetting a trip.
	var/restart_heat = 20
	/// Real time available to stop an unprotected reaction once warned.
	var/meltdown_grace = OVERMAP_CORE_MELTDOWN_DELAY
	/// Net heat transferred from the casing to the chamber air during the last tick, in watts.
	var/chamber_heat_watts = 0
	/// Actual electrical watts drawn by an electrical block during the last interval.
	var/power_draw = 0
	/// Emergency interlock: trips the core at the configured limit.
	var/interlock = TRUE
	/// Latched heat trip; the core cannot run again until below the reset threshold.
	var/tripped = FALSE
	/// Critical running time still owed before destruction, tracked as a deadline.
	var/meltdown_deadline = 0
	/// One cancellable reminder, present only during an armed unprotected critical burn.
	var/meltdown_audio_timer
	/// Keep the reactor siren audible without restarting it every machine tick.
	COOLDOWN_DECLARE(overheat_alarm)
	/// Engineer's cap on the tritium injector, in moles per second.
	var/injection_limit = OVERMAP_CORE_FUEL_RATE * OVERMAP_CORE_MAX_LEVEL / 100 * OVERMAP_CORE_OVERDRIVE_FUEL
	/// Output the reaction aimed for on the last tick, in percent.
	var/target = 0
	/// Share of nominal output delivered on the last tick, after any fuel shortage.
	var/output = 0
	/// Tritium injected on the last tick, in moles per second.
	var/fuel_flow = 0
	/// Hull this core powers and drives.
	var/datum/weakref/vessel_ref
	/// Optional mapper label displayed on engineering consoles.
	var/console_label
	/// Last applied audiovisual state; steady operation does not rebuild appearances or restart loops.
	var/effects_state
	/// Reactor-owned hum, including the ignition and shutdown sequence.
	var/datum/looping_sound/overmap_fusion/soundloop
	/// Additional stressed-reaction layer, heard only during overdrive.
	var/datum/looping_sound/overmap_fusion/overdrive/overdrive_sound

/obj/machinery/atmospherics/components/binary/overmap_fusion_core/Initialize(mapload)
	if(mapload && sleeve_origin)
		// Existing maps used absolute offsets to centre the old 96px sprite.
		if(pixel_x <= -ICON_SIZE_X / 2)
			pixel_x -= base_pixel_w
		if(pixel_y <= -ICON_SIZE_Y / 2)
			pixel_y -= base_pixel_z
	. = ..()
	soundloop = new soundloop_type(src)
	overdrive_sound = new overdrive_sound_type(src)
	refresh_effects()

/obj/machinery/atmospherics/components/binary/overmap_fusion_core/post_machine_initialize()
	. = ..()
	connect_to_shuttle(port = SSshuttle.get_containing_shuttle(src))

/obj/machinery/atmospherics/components/binary/overmap_fusion_core/connect_to_shuttle(mapload, obj/docking_port/mobile/port, obj/docking_port/stationary/dock)
	. = ..()
	var/obj/docking_port/mobile/overmap_ship/previous = vessel_ref?.resolve()
	if(previous && (previous != port || !previous.is_in_shuttle_bounds(src) || !previous.shuttle_areas[get_area(src)]))
		previous.fusion_cores -= src
		vessel_ref = null
		stop_ship_systems(previous)
	if(!istype(port, /obj/docking_port/mobile/overmap_ship) || !port.is_in_shuttle_bounds(src) || !port.shuttle_areas[get_area(src)])
		return
	var/obj/docking_port/mobile/overmap_ship/ship = port
	vessel_ref = WEAKREF(ship)
	ship.fusion_cores |= src
	ship.central_propulsion = TRUE
	bind_converters()

/obj/machinery/atmospherics/components/binary/overmap_fusion_core/Moved(atom/old_loc, movement_dir, forced, list/old_locs, momentum_change = TRUE)
	. = ..()
	if(momentum_change && old_loc != loc && !QDELETED(src))
		connect_to_shuttle(FALSE, isturf(loc) ? SSshuttle.get_containing_shuttle(src) : null)

/obj/machinery/atmospherics/components/binary/overmap_fusion_core/atom_break(damage_flag)
	. = ..()
	active = FALSE
	overdrive = FALSE
	output = 0
	fuel_flow = 0
	power_draw = 0
	generated_power = 0
	stop_ship_systems(vessel_ref?.resolve())
	refresh_effects()

/obj/machinery/atmospherics/components/binary/overmap_fusion_core/Destroy()
	cancel_meltdown_audio()
	QDEL_NULL(soundloop)
	QDEL_NULL(overdrive_sound)
	var/obj/docking_port/mobile/overmap_ship/ship = vessel_ref?.resolve()
	if(ship)
		ship.fusion_cores -= src
		stop_ship_systems(ship)
	vessel_ref = null
	return ..()

/obj/machinery/atmospherics/components/binary/overmap_fusion_core/update_icon_nopipes()
	icon_state = operating_state()

/** Draw the native connection sleeves at the two edges of the centred casing. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/update_icon()
	. = ..()
	underlays.Cut()
	if(!underfloor_state)
		return
	var/list/directions = get_node_connects()
	var/uncovered_turf = loc && HAS_TRAIT(loc, TRAIT_UNCOVERED_TURF)
	for(var/index in 1 to device_type)
		var/port_direction = directions[index]
		var/obj/machinery/atmospherics/node = nodes[index]
		var/connection = node ? "intact" : "exposed"
		var/mutable_appearance/sleeve = mutable_appearance('icons/obj/pipes_n_cables/pipe_underlays.dmi', "[connection]_[port_direction]_[piping_layer]", appearance_flags = RESET_COLOR|KEEP_APART)
		sleeve.color = node ? SELECT_ATMOS_NODE_COLOR(src, node) : pipe_color
		sleeve.pixel_x = sleeve_origin - pixel_x + ICON_SIZE_X * (port_reach - 1) * ((port_direction == EAST) - (port_direction == WEST))
		sleeve.pixel_y = sleeve_origin - pixel_y + ICON_SIZE_Y * (port_reach - 1) * ((port_direction == NORTH) - (port_direction == SOUTH))
		if(underfloor_state == UNDERFLOOR_VISIBLE || uncovered_turf)
			sleeve.layer = BELOW_CATWALK_LAYER + get_pipe_layer_offset()
			SET_PLANE_EXPLICIT(sleeve, FLOOR_PLANE, src)
		underlays += sleeve

/** Discover pipes outside the 3x3 footprint; the native pipe side finds this atom in its edge turf's contents. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/atmos_init(list/node_connects)
	if(!node_connects)
		node_connects = get_node_connects()
	for(var/index in 1 to device_type)
		for(var/obj/machinery/atmospherics/target in get_ranged_target_turf(src, node_connects[index], port_reach))
			if(can_be_node(target))
				nodes[index] = target
				break
	update_appearance()

/** Only the middle of each inlet/outlet edge is a port, even though this atom occupies nine turfs. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/is_connectable(obj/machinery/atmospherics/target, given_layer)
	var/turf/target_turf = get_turf(target)
	if(get_dist(get_turf(src), target_turf) != port_reach)
		return FALSE
	var/list/directions = get_node_connects()
	if(target_turf != get_ranged_target_turf(src, directions[1], port_reach) && target_turf != get_ranged_target_turf(src, directions[2], port_reach))
		return FALSE
	return ..()

/** Ventcrawl routing uses the same two exterior ports as gas network discovery. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/find_connecting(direction, prompted_layer)
	for(var/obj/machinery/atmospherics/target in get_ranged_target_turf(src, direction, port_reach))
		if(connection_check(target, prompted_layer))
			return target

/** The native one-tile adjacency check would disconnect both exterior ports after every hull move. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/lateShuttleMove(turf/oldT, list/movement_force, move_dir)
	if(pipe_vision_img)
		pipe_vision_img.loc = loc
	var/list/directions = get_node_connects()
	var/missing_nodes = FALSE
	for(var/index in 1 to device_type)
		var/obj/machinery/atmospherics/node = nodes[index]
		var/turf/port_turf = get_ranged_target_turf(src, directions[index], port_reach)
		if(node && (QDELETED(node) || get_turf(node) != port_turf || !(src in node.nodes) || !can_be_node(node)))
			var/datum/gas_mixture/stored = airs[index]
			nullify_node(index)
			// Disconnect the pipe without losing the core's internal tank.
			airs[index] = stored
		if(!nodes[index])
			missing_nodes = TRUE
	if(!missing_nodes)
		update_appearance()
		return
	atmos_init(directions)
	for(var/index in 1 to device_type)
		var/obj/machinery/atmospherics/node = nodes[index]
		if(!node)
			continue
		if(!(src in node.nodes))
			node.atmos_init()
		if(!(src in node.nodes))
			nodes[index] = null
			continue
		if(!parents[index] && node.return_pipenet(src))
			node.add_member(src)
	SSair.add_to_rebuild_queue(src)
	update_appearance()

/obj/machinery/atmospherics/components/binary/overmap_fusion_core/update_overlays()
	. = ..()
	if(is_electric || (icon_state in list("core", "core_open", "core_rotor")))
		return
	. += emissive_appearance(icon, "[icon_state]_glow", src)

/** Select the actual reaction's presentation, with a latched heat trip taking priority over all running modes. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/operating_state()
	if(tripped)
		return "core_emergency"
	if(panel_open)
		return "core_open"
	if(output <= 0)
		return "core"
	if(overdrive || output > 1)
		return "core_overdrive"
	if(output <= 0.25)
		return "core_quiet"
	return "core_normal"

/** Apply mode transitions once; ignition follows real output, while quiet/overdrive changes preserve the hum's playback. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/refresh_effects()
	var/next_state = operating_state()
	if(effects_state == next_state)
		return
	effects_state = next_state
	var/hum_volume = 0
	switch(next_state)
		if("core_normal")
			set_light(6, 2, "#ADFFE1")
			hum_volume = 24
		if("core_overdrive")
			set_light(7, 3, "#92FF52")
			hum_volume = 36
		if("core_quiet")
			set_light(3, 0.7, "#54A9BB")
			hum_volume = 10
		if("core_emergency")
			set_light(3, 1, "#FF4A36")
		else
			set_light(0)
	if(hum_volume)
		soundloop.volume = hum_volume
		soundloop.sound_token_instance?.set_volume(hum_volume)
		soundloop.start()
	else
		soundloop.stop()
	if(next_state == "core_overdrive")
		overdrive_sound.start()
	else
		overdrive_sound.stop()
	update_appearance()

/obj/machinery/atmospherics/components/binary/overmap_fusion_core/examine(mob/user)
	. = ..()
	. += span_notice(connection_description)
	. += span_notice("Охлаждение зависит от температуры и плотности воздуха в камере.")

/** Hand the outlet line's converters to this core and pair each with its nozzle; called on hookup and start, never per tick. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/bind_converters()
	var/obj/docking_port/mobile/overmap_ship/ship = vessel_ref?.resolve()
	var/datum/pipeline/line = parents[2]
	if(!ship || !line)
		return
	for(var/obj/machinery/atmospherics/components/unary/ship_engine_heater/converter in line.other_atmos_machines)
		if(!ship.shuttle_areas[get_area(converter)] || !ship.is_in_shuttle_bounds(converter))
			continue
		converter.bind_nozzle(ship)

/** Whether overdrive is actually raising the output. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/overdrive_active()
	return overdrive && active && output > 0

/** Thrust gain belongs to the supplying installation, not the interchangeable nozzle. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/thrust_multiplier()
	return overdrive_active() ? 1 + SHIP_AFTERBURNER_THRUST : 1

/** An installed core must be intact, running and warm before a converter can use its gas. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/thrust_block_reason()
	if(tripped)
		return "Аварийная остановка ядра"
	if(!active)
		return "Ядро остановлено"
	if(!anchored || panel_open || !is_operational)
		return "Ядро неисправно или разобрано"
	if(is_electric)
		var/obj/structure/cable/cable = locate() in loc
		if(power_draw <= 0 || !cable?.powernet?.avail)
			return "Блок не получает питание"
	else if(output <= 0)
		return "Нет реакции в ядре"
	if(heat < working_heat)
		return "Ядро прогревается"
	return null

/** Temperature follows the real reaction or paid heater work. Cooldown continues with power cut. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/process(seconds_per_tick)
	if(seconds_per_tick <= 0)
		return
	var/obj/docking_port/mobile/overmap_ship/ship = vessel_ref?.resolve()
	var/datum/overmap/navigation/space/navigation = ship?.get_navigation()
	overdrive_loaded = overdrive && (!navigation || navigation.manual_forward_order())
	output = 0
	fuel_flow = 0
	power_draw = 0
	generated_power = 0
	target = 0
	if(active && !tripped && anchored && !panel_open && is_operational)
		target = auto ? auto_level(ship) : level
		if(ship?.get_navigation()?.quiet_running.phase)
			target = OVERMAP_CORE_IDLE_LEVEL + (target - OVERMAP_CORE_IDLE_LEVEL) * ship.get_navigation().quiet_running.quiet_recovery()
		deliver(seconds_per_tick)
		if(!is_electric && output > 0)
			var/obj/structure/cable/cable = locate() in loc
			if(cable?.powernet)
				generated_power = electrical_rating * min(1, output)
				cable.add_avail(generated_power * seconds_per_tick)
	var/boost_load = overdrive_loaded && overdrive_active() ? (navigation?.applied_main_throttle || 0) : 0
	if(boost_load && !navigation.propulsion_available())
		boost_load = 0
	overdrive_load_seconds = clamp(overdrive_load_seconds + (boost_load || -1) * seconds_per_tick, 0, OVERMAP_CORE_OVERDRIVE_HEAT_RAMP)
	var/boost_heat = overdrive_waste_heat * boost_load * clamp((overdrive_load_seconds - OVERMAP_CORE_OVERDRIVE_HEAT_DELAY) / (OVERMAP_CORE_OVERDRIVE_HEAT_RAMP - OVERMAP_CORE_OVERDRIVE_HEAT_DELAY), 0, 1)
	var/heat_loss = passive_heat_loss
	var/heat_balance_watts = thermal_watts()
	drive_heat_watts = boost_heat
	if(output > 0 && navigation?.cruise_phase == OVERMAP_CRUISE_ACTIVE)
		var/rating = navigation.engine_fraction() * ship.initial_engine_power / (OVERMAP_SPACE_REFERENCE_THRUST * OVERMAP_SPACE_REFERENCE_MASS)
		// Synchronization still heats the casing while thrust tapers at the speed limit.
		drive_heat_watts = thermal_capacity * (0.4 + 0.4 * navigation.applied_main_throttle) * clamp(rating, 0, 2)
		if(heat > working_heat)
			// Accelerate heat rejection towards operating temperature while the cruise drive is synchronized.
			heat_loss += OVERMAP_CORE_CRUISE_HEAT_LOSS
			heat_balance_watts += thermal_capacity * OVERMAP_CORE_CRUISE_HEAT_LOSS * working_heat
	else if(output > 0 && navigation?.cruise_phase == OVERMAP_CRUISE_BRAKING)
		drive_heat_watts = thermal_capacity * 0.35 * (abs(navigation.forward_thrust) + abs(navigation.lateral_thrust)) / 100
	var/passive_fraction = 1 - ((1 - heat_loss) ** seconds_per_tick)
	var/equilibrium = (heat_balance_watts + drive_heat_watts) / (thermal_capacity * heat_loss)
	heat += (equilibrium - heat) * passive_fraction
	var/chamber_fraction = 1 - ((1 - OVERMAP_CORE_CHAMBER_EXCHANGE) ** seconds_per_tick)
	chamber_heat_watts = exchange_room_heat(chamber_fraction) / seconds_per_tick
	cool_casing(seconds_per_tick)
	heat = min(heat, OVERMAP_CORE_MELTDOWN_HEAT)

	if(interlock && is_electric && heat >= 100)
		overdrive = FALSE
	if(heat >= trip_heat && interlock && !tripped)
		trip()
	else if(tripped && heat <= restart_heat)
		tripped = FALSE

	var/burning_unsafe = !interlock && active && (output > 0 || power_draw > 0)
	if(heat < trip_heat || interlock)
		meltdown_deadline = 0
		cancel_meltdown_audio()
	else if(burning_unsafe && heat >= OVERMAP_CORE_MELTDOWN_HEAT)
		if(!meltdown_deadline)
			meltdown_deadline = world.time + meltdown_grace
			COOLDOWN_RESET(src, overheat_alarm)
		if(world.time >= meltdown_deadline)
			meltdown()
			return
		if(!meltdown_audio_timer)
			meltdown_audio_timer = addtimer(CALLBACK(src, PROC_REF(play_meltdown_audio), meltdown_deadline), max(1, meltdown_deadline - world.time - OVERMAP_CORE_FINAL_AUDIO), TIMER_STOPPABLE)
	else if(meltdown_deadline)
		// Interrupting a critical burn buys cooling time without refilling its countdown.
		meltdown_deadline += seconds_per_tick SECONDS
		cancel_meltdown_audio()
	if(burning_unsafe && heat >= damage_heat)
		overheat_damage(seconds_per_tick)
		if(QDELETED(src))
			return
	if(heat >= warning_heat && COOLDOWN_FINISHED(src, overheat_alarm))
		COOLDOWN_START(src, overheat_alarm, 10 SECONDS)
		if(!meltdown_audio_timer || meltdown_deadline - world.time > OVERMAP_CORE_FINAL_AUDIO)
			playsound(src, 'sound/machines/engine_alert/engine_alert1.ogg', 60, FALSE, pressure_affected = FALSE)

	var/radiation = radiation_range()
	if(radiation)
		radiation_pulse(src, max_range = radiation, threshold = RAD_MEDIUM_INSULATION, chance = DEFAULT_RADIATION_CHANCE * (1 + 2 * output), minimum_exposure_time = OVERMAP_CORE_RADIATION_EXPOSURE)
	refresh_effects()

/** The generator accounts for its own reaction once, including when recharging a loaded SMES. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/thermal_watts()
	var/boosting = overdrive_loaded && overdrive_active()
	// Separate the engineer's overload from the extra reaction already paid for by afterburner heat.
	var/reaction = output / (boosting ? OVERMAP_CORE_OVERDRIVE_OUTPUT : 1)
	var/overload = max(0, reaction - 1)
	return nominal_power * (0.042 * min(1, reaction / (OVERMAP_CORE_IDLE_LEVEL / 100)) + 0.006 * reaction + 0.16 * overload ** 3 + (boosting ? 0.004 * reaction : 0))

/** Unsafe operation wears down the existing machine integrity. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/overheat_damage(seconds_per_tick)
	take_damage(seconds_per_tick, BURN, sound_effect = FALSE)

/// Optional direct heat transfer after the casing has exchanged heat with chamber air.
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/cool_casing(seconds_per_tick)
	return

/** Neutron reach of the current reaction in tiles; an overheated core reaches further. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/radiation_range()
	return output > 0 ? CEILING(OVERMAP_CORE_RADIATION_RANGE * output, 1) + (heat > 100 ? 2 : 0) : 0

/**
 * Output the automatic mode aims for, in percent: enough helium for the commanded thrust and enough power for the batteries still charging.
 *
 * Arguments:
 * * ship - Hull whose helm demand the core follows
 */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/auto_level(obj/docking_port/mobile/overmap_ship/ship)
	var/need = OVERMAP_CORE_IDLE_LEVEL
	if(ship?.engines_running)
		// Running converters draw at least their idle share of gas.
		need = max(need, 100 * max(0.15, ship.get_navigation()?.commanded_thrust()))
	if(is_electric)
		return need
	var/charging = 0
	for(var/obj/machinery/power/smes/battery as anything in grid_batteries())
		if(battery.is_operational && battery.input_attempt && battery_fraction(battery) < 1)
			charging += battery.input_level
	return clamp(max(need, 100 * charging / electrical_rating), OVERMAP_CORE_IDLE_LEVEL, 100)

/** Generators see SMES input terminals, heaters see SMES output connections on their cable. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/grid_batteries()
	. = list()
	var/obj/structure/cable/cable = locate() in loc
	if(is_electric)
		for(var/obj/machinery/power/smes/supply in cable?.powernet?.nodes)
			. += supply
		return
	for(var/obj/machinery/power/terminal/terminal in cable?.powernet?.nodes)
		if(istype(terminal.master, /obj/machinery/power/smes))
			. |= terminal.master

/** Stored share of a battery, read from its cells. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/battery_fraction(obj/machinery/power/smes/battery)
	var/stored = 0
	var/capacity = 0
	for(var/obj/item/stock_parts/power_store/cell in battery.component_parts)
		stored += cell.charge()
		capacity += cell.max_charge()
	return capacity ? stored / capacity : 0

/** Exchange heat with the chamber air and return the signed energy released into it. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/exchange_room_heat(chamber_fraction)
	var/turf/open/room = loc
	var/datum/gas_mixture/air = istype(room) ? room.return_air() : null
	var/capacity = air?.heat_capacity()
	if(!capacity)
		return 0
	var/delta = air.temperature - T20C - heat
	var/energy = max(-heat * thermal_capacity, CALCULATE_CONDUCTION_ENERGY(delta * chamber_fraction, thermal_capacity, capacity))
	if(!energy)
		return 0
	heat += energy / thermal_capacity
	air.temperature -= energy / capacity
	room.air_update_turf(FALSE, FALSE)
	return -energy

/** An unprotected core past its limit tears itself apart. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/meltdown()
	var/turf/ground = get_turf(src)
	message_admins("Fusion core meltdown at [ADMIN_VERBOSEJMP(ground)].")
	log_game("Fusion core meltdown at [AREACOORD(ground)].")
	radiation_pulse(ground, max_range = 10, threshold = RAD_LIGHT_INSULATION, chance = 60)
	qdel(src)
	// A ship reactor catastrophe exceeds the ordinary bomb cap without changing caps for other explosives.
	explosion(ground, devastation_range = 10, heavy_impact_range = 14, light_impact_range = 18, flame_range = 12, ignorecap = TRUE)

/// Stop the reminder when the real deadline pauses or loses its armed state.
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/cancel_meltdown_audio()
	if(meltdown_audio_timer)
		deltimer(meltdown_audio_timer)
		meltdown_audio_timer = null

/// Read from the same deadline that gates the physical explosion.
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/play_meltdown_audio(deadline)
	meltdown_audio_timer = null
	var/remaining = deadline - world.time
	if(QDELETED(src) || deadline != meltdown_deadline || interlock || !active || heat < OVERMAP_CORE_MELTDOWN_HEAT || !(output > 0 || power_draw > 0) || remaining <= 0)
		return
	var/clip
	var/delay
	if(remaining > OVERMAP_CORE_FINAL_COUNT)
		var/alarm_time = remaining - OVERMAP_CORE_FINAL_COUNT
		var/alarm_index = ceil(alarm_time / OVERMAP_CORE_FINAL_ALARM_STEP)
		clip = 'sound/machines/engine_alert/engine_alert2.ogg'
		delay = alarm_time - (alarm_index - 1) * OVERMAP_CORE_FINAL_ALARM_STEP
	else
		var/static/list/numbers = list(
			'sound/announcer/vox_fem/one.ogg',
			'sound/announcer/vox_fem/two.ogg',
			'sound/announcer/vox_fem/three.ogg',
			'sound/announcer/vox_fem/four.ogg',
			'sound/announcer/vox_fem/five.ogg',
			'sound/announcer/vox_fem/six.ogg',
			'sound/announcer/vox_fem/seven.ogg',
			'sound/announcer/vox_fem/eight.ogg',
			'sound/announcer/vox_fem/nine.ogg',
			'sound/announcer/vox_fem/ten.ogg',
		)
		var/seconds = ceil(remaining / (1 SECONDS))
		clip = numbers[seconds]
		delay = remaining - (seconds - 1) SECONDS
	var/obj/docking_port/mobile/overmap_ship/ship = vessel_ref?.resolve()
	playsound(src, clip, 68, FALSE, extrarange = ship?.get_navigation()?.radius || 0, pressure_affected = FALSE)
	if(delay)
		meltdown_audio_timer = addtimer(CALLBACK(src, PROC_REF(play_meltdown_audio), deadline), max(1, delay), TIMER_STOPPABLE)

/**
 * Burn actual tritium, feed the cable beneath the core and push hot helium to the outlet line.
 *
 * Arguments:
 * * seconds_per_tick - Machine tick length
 */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/deliver(seconds_per_tick)
	// Overdrive spends a third more tritium per unit of output.
	var/fuel_per_output = OVERMAP_CORE_FUEL_RATE * (overdrive_loaded ? OVERMAP_CORE_OVERDRIVE_FUEL / OVERMAP_CORE_OVERDRIVE_OUTPUT : 1)
	var/needed = min(fuel_per_output * target / 100 * (overdrive_loaded ? OVERMAP_CORE_OVERDRIVE_OUTPUT : 1), injection_limit) * seconds_per_tick
	var/datum/gas_mixture/fuel_line = airs[1]
	var/datum/gas_mixture/burned = needed > 0 ? fuel_line.remove_specific(/datum/gas/tritium, needed) : null
	if(!burned)
		return
	fuel_flow = burned.moles[/datum/gas/tritium] / seconds_per_tick
	output = fuel_flow / fuel_per_output
	var/datum/gas_mixture/exhaust = airs[2]
	if(exhaust.return_pressure() >= OVERMAP_CORE_EXHAUST_PRESSURE)
		update_parents()
		return
	var/datum/gas_mixture/helium = new
	helium.temperature = OVERMAP_CORE_EXHAUST_TEMPERATURE
	helium.moles[/datum/gas/helium] = OVERMAP_CORE_FUEL_RATE * OVERMAP_CORE_HELIUM_YIELD * output * seconds_per_tick
	exhaust.merge(helium)
	update_parents()

/** A full core shuts itself down and stays cold-locked; the crew hears and sees it. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/trip()
	tripped = TRUE
	active = FALSE
	overdrive = FALSE
	output = 0
	fuel_flow = 0
	power_draw = 0
	generated_power = 0
	stop_ship_systems(vessel_ref?.resolve())
	COOLDOWN_RESET(src, overheat_alarm)
	say("Перегрев ядра: аварийная остановка.")

/** Preserve propulsion if an intact nozzle feed still has a working source. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/stop_ship_systems(obj/docking_port/mobile/overmap_ship/ship)
	if(!ship)
		return
	if(ship.engines_running)
		var/has_supply = FALSE
		for(var/obj/machinery/power/shuttle_engine/engine as anything in ship.engine_list)
			var/obj/machinery/atmospherics/components/unary/ship_engine_heater/feed = engine.combustion_feed?.resolve()
			var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/source = feed?.connected_core()
			if(source && !source.thrust_block_reason())
				has_supply = TRUE
				break
		if(!has_supply)
			ship.get_navigation()?.set_engines_running(FALSE)
	if(ship.propulsion_core(ready_only = TRUE))
		return
	for(var/obj/machinery/computer/overmap_stealth/device as anything in ship?.stealth_devices)
		if(!device.admin_cloak)
			device.disable_cloak()

/** Tritium gauge of the inlet supply, including canisters behind inlet pumps. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/fuel_reserve()
	var/list/gases = list()
	gases[fuel_gas] = fuel_name
	return overmap_fuel_gauges(list(parents[1]), gases)

/obj/machinery/atmospherics/components/binary/overmap_fusion_core/ui_interact(mob/user, datum/tgui/ui)
	open_overmap_console(user, ui, "OvermapFusionCore")

/obj/machinery/atmospherics/components/binary/overmap_fusion_core/ui_status(mob/user, datum/ui_state/state)
	return overmap_console_status(user, ..())

/** Show the current thermal phase and keep the propulsion veto visible separately. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/thermal_status()
	if(tripped)
		return "Аварийное отключение"
	if(heat >= damage_heat)
		return "Критическое состояние"
	if(heat >= warning_heat)
		return "Перегрев"
	if(!active)
		return heat > restart_heat ? "Охлаждение" : "Выключено"
	if(heat < working_heat)
		return output || power_draw ? "Прогрев" : "Холодное"
	return thrust_block_reason() ? "Ожидание подачи" : "Рабочее состояние"

/obj/machinery/atmospherics/components/binary/overmap_fusion_core/ui_data(mob/user)
	var/obj/docking_port/mobile/overmap_ship/ship = vessel_ref?.resolve()
	var/datum/overmap/navigation/space/map = ship?.get_navigation()
	. = reactor_data()
	if(map)
		. += map.fusion_console_data()

/// Telemetry common to every installation on this hull.
/datum/overmap/navigation/space/proc/fusion_console_data()
	return list(
		"quiet_phase" = quiet_running.phase,
		"quiet_available" = quiet_running.can_run_quiet(),
		"quiet_seconds" = max(0, (quiet_running.deadline - world.time) / (1 SECONDS)),
		"ship_systems" = engineering_system_data(),
		"cruise" = cruise_data(),
		"applied_drive" = round(applied_main_throttle * 100),
	)

/// Local readings for this installation, independent of shared ship telemetry.
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/reactor_data()
	var/list/batteries = list()
	for(var/obj/machinery/power/smes/battery as anything in grid_batteries())
		var/stored_energy = 0
		for(var/obj/item/stock_parts/power_store/cell in battery.component_parts)
			stored_energy += cell.charge()
		batteries += list(list(
			"charge" = round(100 * battery_fraction(battery)),
			"stored_kj" = round(stored_energy / 1000, 0.1),
			"input" = battery.is_operational && battery.inputting ? energy_to_power(battery.input_used) : 0,
			"output" = battery.is_operational && battery.outputting ? energy_to_power(battery.output_used) : 0,
			"fault" = !battery.is_operational,
		))
	var/datum/gas_mixture/exhaust = airs[2]
	var/datum/gas_mixture/room = isopenturf(loc) ? loc.return_air() : null
	var/obj/structure/cable/cable = locate() in loc
	var/core_fault = thrust_block_reason()
	return list(
		"label" = console_label,
		"electric" = is_electric,
		"active" = active, "tripped" = tripped, "overdrive" = overdrive, "interlock" = interlock,
		"auto" = auto, "level" = level, "max_level" = OVERMAP_CORE_MAX_LEVEL,
		"target" = round(target), "output" = round(output * 100), "heat" = round(heat),
		"thermal_status" = thermal_status(),
		"thrust_block_reason" = core_fault,
		"temperature" = round(heat + 20, 0.1),
		"working_temperature" = working_heat + 20,
		"warning_temperature" = warning_heat + 20,
		"trip_temperature" = trip_heat + 20,
		"restart_temperature" = restart_heat + 20,
		"damage_temperature" = damage_heat + 20,
		"critical_temperature" = OVERMAP_CORE_MELTDOWN_HEAT + 20,
		"meltdown_seconds" = meltdown_deadline && !interlock && active && heat >= OVERMAP_CORE_MELTDOWN_HEAT && (output > 0 || power_draw > 0) ? max(0, CEILING((meltdown_deadline - world.time) / (1 SECONDS), 1)) : null,
		"chamber_heat" = round(chamber_heat_watts / (1 KILO WATTS), 0.01),
		"power" = round((is_electric ? power_draw : generated_power) / (1 KILO WATTS), 0.1),
		"fuel_flow" = round(fuel_flow, 0.01),
		"injection_limit" = round(injection_limit, 0.1),
		"injection_max" = OVERMAP_CORE_FUEL_RATE * OVERMAP_CORE_MAX_LEVEL / 100 * OVERMAP_CORE_OVERDRIVE_FUEL,
		"grid" = !!cable?.powernet,
		"batteries" = batteries,
		"drive_heat_watts" = round(drive_heat_watts),
		"exhaust_pressure" = round(exhaust.return_pressure(), 0.1),
		"room_temperature" = room ? round(room.temperature - T0C, 0.1) : null,
		"radiation" = radiation_range(),
		"fuel" = fuel_reserve(),
	)

/obj/machinery/atmospherics/components/binary/overmap_fusion_core/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	if(action == "quiet_running" && ui_status(ui.user, state) != UI_INTERACTIVE)
		return FALSE
	return control(action, params, ui.user)

/**
 * Engineer's commands, shared by the core's own panel and the control console.
 *
 * Arguments:
 * * action - Command name
 * * params - Command arguments from the interface
 * * user - Engineer giving the command
 */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/control(action, list/params, mob/user)
	if(panel_open)
		return FALSE
	switch(action)
		if("quiet_running")
			var/obj/docking_port/mobile/overmap_ship/ship = vessel_ref?.resolve()
			var/enabled = params?["enabled"]
			if(!isnum(enabled) || !(enabled in list(FALSE, TRUE)))
				return FALSE
			return ship?.get_navigation()?.quiet_running.set_quiet_running(enabled)
		if("power")
			if(tripped || (!active && interlock && heat >= trip_heat))
				balloon_alert(user, "ядро перегрето!")
				return FALSE
			active = !active
			if(active)
				bind_converters()
			else
				overdrive = FALSE
				cancel_meltdown_audio()
				output = 0
				fuel_flow = 0
				power_draw = 0
				generated_power = 0
				stop_ship_systems(vessel_ref?.resolve())
				refresh_effects()
		if("auto")
			auto = !auto
		if("level")
			var/value = params["value"]
			if(!IS_FINITE(value))
				return FALSE
			level = clamp(round(value), 0, OVERMAP_CORE_MAX_LEVEL)
		if("injection")
			var/value = params["value"]
			if(!IS_FINITE(value))
				return FALSE
			injection_limit = clamp(value, 0, OVERMAP_CORE_FUEL_RATE * OVERMAP_CORE_MAX_LEVEL / 100 * OVERMAP_CORE_OVERDRIVE_FUEL)
		if("interlock")
			interlock = !interlock
			if(interlock)
				cancel_meltdown_audio()
			log_game("[key_name(user)] turned [name] interlock [interlock ? "on" : "off"] at [AREACOORD(src)].")
			if(!interlock)
				message_admins("[ADMIN_LOOKUPFLW(user)] turned off [name] interlock at [ADMIN_VERBOSEJMP(src)].")
			else if(active && heat >= trip_heat)
				trip()
				refresh_effects()
		else
			return FALSE
	return TRUE

/** Helm afterburner switch; the core must be running and not tripped. */
/obj/machinery/atmospherics/components/binary/overmap_fusion_core/proc/toggle_overdrive()
	var/obj/docking_port/mobile/overmap_ship/ship = vessel_ref?.resolve()
	var/datum/overmap/navigation/space/navigation = ship?.get_navigation()
	if(!overdrive && (navigation?.cruise_phase || navigation?.quiet_running.phase || thrust_block_reason() || (is_electric && interlock && heat >= 100)))
		return FALSE
	navigation?.advance()
	overdrive = !overdrive
	if(overdrive)
		var/obj/machinery/computer/overmap_stealth/cloak = navigation?.stealth_equipment(requested_only = TRUE)
		cloak?.disable_cloak()
	navigation?.update_stealth_field()
	return TRUE

/obj/machinery/atmospherics/components/binary/overmap_fusion_core/screwdriver_act(mob/living/user, obj/item/tool)
	if(active)
		balloon_alert(user, "остановите ядро!")
		return ITEM_INTERACT_BLOCKING
	. = default_deconstruction_screwdriver(user, tool)
	update_appearance()

/obj/machinery/atmospherics/components/binary/overmap_fusion_core/crowbar_act(mob/living/user, obj/item/tool)
	return crowbar_deconstruction_act(user, tool)

/** Circuit board for the fusion core control console. */
/obj/item/circuitboard/computer/overmap_fusion_monitor
	name = "пульт управления ядром"
	greyscale_colors = CIRCUIT_COLOR_ENGINEERING
	build_path = /obj/machinery/computer/overmap_fusion_monitor

/** Engineer's control post for the hull's reactors, outside the shielded core room. */
/obj/machinery/computer/overmap_fusion_monitor
	name = "пульт управления ядром"
	desc = "Управление термоядерным ядром корабля: пуск, мощность, впрыск трития, аварийная блокировка и электросеть."
	icon_state = MAP_SWITCH("computer", "/obj/machinery/computer/vaultcontroller")
	icon_screen = "power"
	icon_keyboard = "power_key"
	power_channel = AREA_USAGE_ENVIRON
	circuit = /obj/item/circuitboard/computer/overmap_fusion_monitor

/obj/machinery/computer/overmap_fusion_monitor/ui_interact(mob/user, datum/tgui/ui)
	. = ..()
	open_overmap_console(user, ui, "OvermapFusionCore")

/obj/machinery/computer/overmap_fusion_monitor/ui_status(mob/user, datum/ui_state/state)
	return overmap_console_status(user, ..())

/obj/machinery/computer/overmap_fusion_monitor/ui_data(mob/user)
	var/obj/docking_port/mobile/overmap_ship/ship = SSshuttle.get_containing_shuttle(src)
	var/list/reactors = list()
	. = list("reactors" = reactors)
	if(!istype(ship))
		return
	var/datum/overmap/navigation/space/map = ship.get_navigation()
	if(map)
		. += map.fusion_console_data()
	for(var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/core as anything in ship.fusion_cores)
		var/list/reading = core.reactor_data()
		reading["id"] = REF(core)
		reading["label"] = core.console_label || (length(ship.fusion_cores) > 1 ? "[core.name] №[length(reactors) + 1]" : core.name)
		reactors += list(reading)

/// Re-resolve the console's hull and the specific core for every incoming command.
/obj/machinery/computer/overmap_fusion_monitor/proc/reactor_command(action, list/params, mob/user)
	var/obj/docking_port/mobile/overmap_ship/ship = SSshuttle.get_containing_shuttle(src)
	if(!istype(ship))
		return FALSE
	if(action == "quiet_running")
		var/enabled = params?["enabled"]
		if(!isnum(enabled) || !(enabled in list(FALSE, TRUE)) || (enabled && !length(ship.fusion_cores)))
			return FALSE
		return ship.get_navigation()?.quiet_running.set_quiet_running(enabled)
	var/reactor_id = params?["reactor"]
	if(!istext(reactor_id))
		return FALSE
	var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/core = locate(reactor_id) in ship.fusion_cores
	if(QDELETED(core) || !(core in ship.fusion_cores))
		return FALSE
	return core.control(action, params, user)

/obj/machinery/computer/overmap_fusion_monitor/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	if(panel_open || !is_operational || ui_status(ui.user, state) != UI_INTERACTIVE)
		return FALSE
	return reactor_command(action, params, ui.user)

/** Local fusion-machine sequence, using the build's existing ignition, low hum and shutdown recordings. */
/datum/looping_sound/overmap_fusion
	start_sound = 'sound/machines/sm/loops/calm_start.ogg'
	start_length = 1.6 SECONDS
	mid_sounds = list('sound/machines/hypertorus/loops/hypertorus_nominal.ogg')
	mid_length = 6 SECONDS
	end_sound = 'sound/machines/sm/loops/calm_end.ogg'
	volume = 24
	// Heard about nine tiles out, around the engine room rather than across the ship.
	extra_range = -6
	falloff_exponent = 2
	falloff_distance = 2
	use_sound_tokens = TRUE

/** Stressed-reaction layer over the continuous hum; changing modes never plays a second ignition. */
/datum/looping_sound/overmap_fusion/overdrive
	start_sound = null
	end_sound = null
	mid_sounds = list('sound/machines/sm/loops/delamming.ogg')
	volume = 18

#undef OVERMAP_CORE_CHAMBER_EXCHANGE
#undef OVERMAP_CORE_CRUISE_HEAT_LOSS
#undef OVERMAP_CORE_OVERDRIVE_HEAT_RAMP
#undef OVERMAP_CORE_OVERDRIVE_HEAT_DELAY
#undef OVERMAP_CORE_FINAL_ALARM_STEP
#undef OVERMAP_CORE_FINAL_COUNT
#undef OVERMAP_CORE_FINAL_AUDIO
