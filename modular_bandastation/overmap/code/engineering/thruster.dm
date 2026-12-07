/** Light base for hull maneuvering thrusters; separate from the propulsion engine registry. */
/obj/machinery/ship_engine
	anchored = TRUE
	density = FALSE
	resistance_flags = FIRE_PROOF
	max_integrity = 300

/** Hull-mounted maneuvering thruster serviced from the cabin. */
/obj/machinery/ship_engine/thruster
	name = "маневровый двигатель"
	desc = "Панель маневрового двигателя, встроенного в обшивку корабля."
	icon = 'modular_bandastation/overmap/icons/ship_thruster.dmi'
	icon_state = "thruster"
	layer = ABOVE_WINDOW_LAYER
	use_power = IDLE_POWER_USE
	idle_power_usage = 0
	power_channel = AREA_USAGE_EQUIP
	processing_flags = START_PROCESSING_MANUALLY
	integrity_failure = 0.5
	interaction_flags_machine = INTERACT_MACHINE_OFFLINE | INTERACT_MACHINE_OPEN
	circuit = /obj/item/circuitboard/machine/maneuvering_thruster
	/// Native hull this nozzle is registered on, resolved on demand.
	var/datum/weakref/ship_ref
	/// Key of our mount on the navigation silhouette.
	var/mount_slot
	/// Offset from the service tile to the physical nozzle on the hull.
	var/nozzle_dx = 0
	var/nozzle_dy = 0
	/// Corner mounts may vent through a different face from the service panel.
	var/exhaust_angle = 0
	/// Cached cardinal exhaust direction for flight calculations.
	var/exhaust_dir = SOUTH
	/// Set once we have resolved the panel's orientation against a hull wall.
	var/wall_mounted = FALSE

MAPPING_DIRECTIONAL_HELPERS(/obj/machinery/ship_engine/thruster, APC_PIXEL_OFFSET)
MAPPING_DIAGONAL_HELPERS(/obj/machinery/ship_engine/thruster, APC_PIXEL_OFFSET)

// Corner mounts default to the north or south face. The angle keeps the nozzle aligned when the hull rotates.
/obj/machinery/ship_engine/thruster/directional/northeast
	exhaust_angle = -45

/obj/machinery/ship_engine/thruster/directional/northwest
	exhaust_angle = 45

/obj/machinery/ship_engine/thruster/directional/southeast
	exhaust_angle = 45

/obj/machinery/ship_engine/thruster/directional/southwest
	exhaust_angle = -45

/obj/machinery/ship_engine/thruster/Initialize(mapload)
	. = ..()
	if(!mapload)
		return
	var/mount_dir = dir
	if(isclosedturf(loc))
		// Older ship maps put the machinery directly on the nozzle tile.
		var/turf/cabin = legacy_service_turf()
		if(!cabin)
			return
		mount_dir = get_dir(cabin, src)
		exhaust_angle = dir2angle(dir) - dir2angle(mount_dir)
		forceMove(cabin)
	wall_mounted = TRUE
	setDir(mount_dir)
	find_and_mount_on_atom()

/obj/machinery/ship_engine/thruster/get_turfs_to_mount_on()
	return list(nozzle_turf())

/obj/machinery/ship_engine/thruster/proc/nozzle_turf()
	return locate(x + nozzle_dx, y + nozzle_dy, z)

/obj/machinery/ship_engine/thruster/setDir(newdir)
	. = ..()
	exhaust_dir = angle2dir(dir2angle(dir) + exhaust_angle)
	if(!wall_mounted)
		return
	var/list/offset = dir2offset(dir)
	nozzle_dx = offset[1]
	nozzle_dy = offset[2]
	pixel_x = APC_PIXEL_OFFSET * nozzle_dx
	pixel_y = APC_PIXEL_OFFSET * nozzle_dy

/obj/machinery/ship_engine/thruster/shuttleRotate(rotation, params = ROTATE_DIR|ROTATE_SMOOTH|ROTATE_OFFSET)
	// setDir already recomputes the offset from the new direction.
	return ..(rotation, params & ~ROTATE_OFFSET)

/// Corner mounts can face a diagonally adjacent cabin.
/obj/machinery/ship_engine/thruster/proc/legacy_service_turf()
	var/turf/cabin = get_step(src, turn(dir, 180))
	if(isfloorturf(cabin) && is_area_shuttle(get_area(cabin)))
		return cabin
	for(var/direction in GLOB.alldirs)
		cabin = get_step(src, direction)
		if(isfloorturf(cabin) && is_area_shuttle(get_area(cabin)))
			return cabin
	return null

/obj/machinery/ship_engine/thruster/update_icon_state()
	. = ..()
	icon_state = thrust_fraction() ? "thruster" : "thruster_off"

/obj/machinery/ship_engine/thruster/Destroy()
	unregister_ship()
	return ..()

/** Register on the hull at linkup, unregister on departure or dismantling. */
/obj/machinery/ship_engine/thruster/connect_to_shuttle(mapload, obj/docking_port/mobile/port, obj/docking_port/stationary/dock)
	. = ..()
	var/obj/docking_port/mobile/overmap_ship/ship = port
	var/turf/nozzle = nozzle_turf()
	if(!istype(ship) || !ship.is_in_shuttle_bounds(src) || (mapload && !wall_mounted) \
		|| (wall_mounted && (!is_mountable_turf(nozzle) || !ship.shuttle_areas[get_area(nozzle)])))
		unregister_ship()
		return
	if(ship_ref?.resolve() != ship)
		unregister_ship()
	ship_ref = WEAKREF(ship)
	ship.thruster_list |= src
	if(z == ship.z)
		var/list/offset = ship.rotated_offset(nozzle, NORTH)
		mount_slot = "[offset[1]],[offset[2]]"
		if(!ship.thruster_mounts[mount_slot])
			ship.thruster_mounts[mount_slot] = list("x" = offset[1], "y" = offset[2])
		var/list/mount = ship.thruster_mounts[mount_slot]
		mount["exhaust"] = turn_cardinal(exhaust_dir, -dir2angle(ship.dir))
	status_changed()

/obj/machinery/ship_engine/thruster/Moved(atom/old_loc, movement_dir, forced, list/old_locs, momentum_change = TRUE)
	. = ..()
	if(momentum_change && old_loc != loc)
		unregister_ship()

/obj/machinery/ship_engine/thruster/proc/unregister_ship()
	var/obj/docking_port/mobile/overmap_ship/ship = ship_ref?.resolve()
	if(ship)
		ship.thruster_list -= src
		if(mount_slot)
			var/list/mount = ship.thruster_mounts[mount_slot]
			mount["status"] = "missing"
			ship.thruster_map = null
	ship_ref = null
	mount_slot = null

/** The compartment this wall-mounted nozzle stands in pays for it; an unpowered compartment gives no thrust. */
/obj/machinery/ship_engine/thruster/proc/compartment()
	return get_area(src)

/** Fraction of rated thrust available right now; hardware faults and a dead equipment channel cancel it. */
/obj/machinery/ship_engine/thruster/proc/thrust_fraction()
	var/obj/docking_port/mobile/overmap_ship/ship = ship_ref?.resolve()
	if(!ship || !anchored || panel_open || (machine_stat & BROKEN) || get_integrity() <= 0)
		return 0
	var/area/room = compartment()
	if(!room || !room.powered(AREA_USAGE_EQUIP))
		return 0
	return 1

/// Current readiness, used for both the wall panel and its map marker.
/obj/machinery/ship_engine/thruster/proc/readiness()
	if(machine_stat & BROKEN)
		return "broken"
	if(panel_open)
		return "maintenance"
	if(!ship_ref?.resolve() || !anchored)
		return "unmounted"
	if(!thrust_fraction())
		return "unpowered"
	return "ready"

/// The navigation display only rebuilds its markers when hardware or hull orientation changes.
/obj/machinery/ship_engine/thruster/proc/status_changed()
	var/obj/docking_port/mobile/overmap_ship/ship = ship_ref?.resolve()
	var/list/mount = ship?.thruster_mounts?[mount_slot]
	if(mount)
		var/status = readiness()
		if(mount["status"] != status)
			mount["status"] = status
			ship.thruster_map = null
	update_icon(UPDATE_ICON_STATE)
	SStgui.update_uis(src)

/obj/machinery/ship_engine/thruster/on_set_machine_stat(old_value)
	. = ..()
	status_changed()

/obj/machinery/ship_engine/thruster/on_set_panel_open(old_value)
	. = ..()
	status_changed()

/obj/machinery/ship_engine/thruster/on_update_integrity(old_value, new_value)
	. = ..()
	SStgui.update_uis(src)

/obj/machinery/ship_engine/thruster/atom_fix()
	. = ..()
	if(!(machine_stat & BROKEN))
		return
	set_machine_stat(machine_stat & ~BROKEN)
	power_change()

/obj/machinery/ship_engine/thruster/welder_act(mob/living/user, obj/item/tool)
	if(get_integrity() >= max_integrity)
		return NONE
	if(tool.use_tool(src, user, 3 SECONDS, amount = 1, volume = 40) && !QDELETED(src) && IsReachableBy(user))
		repair_damage(max_integrity)
	return ITEM_INTERACT_SUCCESS

/obj/machinery/ship_engine/thruster/screwdriver_act(mob/living/user, obj/item/tool)
	return default_deconstruction_screwdriver(user, tool)

/obj/machinery/ship_engine/thruster/crowbar_act(mob/living/user, obj/item/tool)
	return default_deconstruction_crowbar(user, tool)

/obj/machinery/ship_engine/thruster/on_construction(mob/user)
	. = ..()
	var/turf/cabin = get_turf(src)
	var/turf/wall = get_step(cabin, user.dir)
	var/obj/docking_port/mobile/overmap_ship/ship = SSshuttle.get_containing_shuttle(cabin)
	var/exhaust = istype(ship) ? ship.thruster_exhaust(wall, user.dir) : NONE
	if(!exhaust)
		deconstruct(TRUE)
		return
	wall_mounted = TRUE
	exhaust_angle = dir2angle(exhaust) - dir2angle(user.dir)
	setDir(user.dir)
	set_anchored(TRUE)
	find_and_mount_on_atom()
	connect_to_shuttle(FALSE, ship)

/obj/machinery/ship_engine/thruster/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "ManeuveringThruster", name)
		ui.set_autoupdate(FALSE)
		ui.open()

/obj/machinery/ship_engine/thruster/ui_state(mob/user)
	return GLOB.physical_obscured_state

/obj/machinery/ship_engine/thruster/ui_status(mob/user, datum/ui_state/state)
	return IsReachableBy(user) ? ..() : UI_CLOSE

/obj/machinery/ship_engine/thruster/ui_data(mob/user)
	return list("status" = readiness(), "integrity" = get_integrity(), "max_integrity" = max_integrity, "direction" = exhaust_dir)

/obj/item/circuitboard/machine/maneuvering_thruster
	name = "маневровый двигатель"
	greyscale_colors = CIRCUIT_COLOR_ENGINEERING
	build_path = /obj/machinery/ship_engine/thruster
	req_components = list(/datum/stock_part/capacitor = 1, /datum/stock_part/servo = 1, /obj/item/stack/cable_coil = 2)

/obj/item/circuitboard/machine/maneuvering_thruster/completion_requirements(obj/structure/frame/install_frame, mob/living/user)
	var/turf/cabin = get_turf(install_frame)
	var/turf/wall = get_step(cabin, user.dir)
	var/obj/docking_port/mobile/overmap_ship/ship = SSshuttle.get_containing_shuttle(cabin)
	if(!istype(ship) || !isfloorturf(cabin) || !isclosedturf(wall) || !ship.thruster_exhaust(wall, user.dir))
		install_frame.balloon_alert(user, "нужна внешняя обшивка корабля")
		return FALSE
	for(var/obj/machinery/ship_engine/thruster/thruster as anything in ship.thruster_list)
		if(thruster.nozzle_turf() == wall)
			install_frame.balloon_alert(user, "двигатель уже установлен")
			return FALSE
	return TRUE

/datum/design/board/stationtrauma_maneuvering_thruster
	parent_type = /datum/design/board/stationtrauma_engine
	name = "Плата маневрового двигателя"
	desc = "Плата двигателя, который устанавливается на внешнюю обшивку корабля."
	build_path = /obj/item/circuitboard/machine/maneuvering_thruster

/obj/docking_port/mobile/overmap_ship
	/// Thruster mount positions in north-facing hull coordinates, retained after destruction.
	var/list/thruster_mounts = list()
	/// Cached markers projected onto the deck as shown in navigation.
	var/list/thruster_map
	/// Direction used to project the cached markers.
	var/thruster_map_dir

/// Preserve a replacement's mapped exhaust even if its panel is reached from the side.
/obj/docking_port/mobile/overmap_ship/proc/thruster_exhaust(turf/wall, preferred)
	if(!is_in_shuttle_bounds(wall) || !shuttle_areas[get_area(wall)])
		return NONE
	if(wall.z == z)
		var/list/offset = rotated_offset(wall, NORTH)
		var/list/mount = thruster_mounts["[offset[1]],[offset[2]]"]
		if(mount)
			return turn_cardinal(mount["exhaust"], dir2angle(dir))
	for(var/direction in list(preferred) | GLOB.cardinals)
		if(!ISDIAGONALDIR(direction) && direction && !shuttle_areas[get_area(get_step(wall, direction))])
			return direction
	return NONE

/obj/docking_port/mobile/overmap_ship/proc/thruster_display()
	if(thruster_map && thruster_map_dir == dir)
		return thruster_map
	thruster_map_dir = dir
	thruster_map = list()
	if(!length(thruster_mounts))
		return thruster_map
	var/list/rotation = overmap_port_rotation(dir)
	var/list/bounds = return_coords()
	var/min_x = min(bounds[1], bounds[3])
	var/max_y = max(bounds[2], bounds[4])
	for(var/key in thruster_mounts)
		var/list/mount = thruster_mounts[key]
		var/local_x = mount["x"]
		var/local_y = mount["y"]
		thruster_map += list(list(
			"x" = x + local_x * rotation[1] - local_y * rotation[2] - min_x,
			"y" = max_y - y - local_y * rotation[1] - local_x * rotation[2],
			"status" = mount["status"],
		))
	return thruster_map
