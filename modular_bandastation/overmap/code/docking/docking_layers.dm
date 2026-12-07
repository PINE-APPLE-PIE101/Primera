/obj/docking_port/mobile/overmap_ship
	/// Index of this hull's own native boundary, including while another hull covers it.
	var/list/docking_layer_indices = list()
	/// Floors hidden immediately below this hull's own boundary.
	var/list/docking_surfaces = list()

/datum/overmap/navigation/space
	/// Layer selection and surface restoration for the current native relocation.
	var/datum/overmap/docking_layers/docking_relocation

/** Record new native construction while retaining ownership records beneath damaged hull cells. */
/obj/docking_port/mobile/overmap_ship/proc/initialize_docking_layers()
	var/list/known_tiles = list()
	for(var/turf/known_tile as anything in docking_layer_indices)
		known_tiles[known_tile] = TRUE
	for(var/area/hull_area as anything in shuttle_areas)
		for(var/list/deck as anything in hull_area.get_zlevel_turf_lists())
			for(var/turf/tile as anything in deck)
				if(contains_deck(tile.z) && !isspaceturf(tile) && !known_tiles[tile] \
					&& !istype(tile, /turf/open/floor/plating/overmap_dock_gangway))
					var/index = tile.level_to_find_baseturf(/turf/baseturf_skipover/shuttle)
					if(index)
						docking_layer_indices[tile] = index

/** The recorded marker belongs to this vessel, unlike a marker in the floor below a hull cutout. */
/obj/docking_port/mobile/overmap_ship/proc/has_docking_layer(turf/tile)
	var/index = docking_layer_indices[tile]
	return tile && isnum(index) && islist(tile.baseturfs) && index >= 1 && index <= length(tile.baseturfs) \
		&& tile.baseturfs[index] == /turf/baseturf_skipover/shuttle

/obj/docking_port/mobile/overmap_ship/shuttle_layer_depth(turf/source)
	var/datum/overmap/navigation/space/navigation = overmap_ship?.navigation
	return navigation?.docking_relocation?.source_depth(source)

/obj/docking_port/mobile/overmap_ship/moving_ceiling_areas()
	var/datum/overmap/navigation/space/navigation = overmap_ship?.navigation
	return navigation?.docking_relocation?.areas || ..()

/obj/docking_port/mobile/overmap_ship/ceiling_area_for_tile(turf/source)
	var/datum/overmap/navigation/space/navigation = overmap_ship?.navigation
	var/datum/overmap/docking_layer_cell/cell = navigation?.docking_relocation?.cells[source]
	// The lowest hull stays roofed when a guest leaves. A temporary gangway over vacuum has no hull to roof.
	return cell ? cell.bottom_ship?.shuttle_areas[1] : ..()

/obj/docking_port/mobile/overmap_ship/transfer_shuttle_area(turf/source, turf/destination, area/fallback_area)
	if(source == destination)
		return ..()
	var/area/hull = get_area(source)
	var/area/receiver = get_area(destination)
	var/area/below = underlying_areas_by_turf[source] || fallback_area
	try
		..()
		if(get_area(source) == below && get_area(destination) == hull && underlying_areas_by_turf[destination] == receiver && !underlying_areas_by_turf[source])
			return
	catch(var/exception/failure)
		log_world("Shuttle [shuttle_id] area transfer at [COORD(source)] failed: [failure.file]:[failure.line]: [failure]\n[failure.desc]")
	// Either side of the area's callback may have committed before it failed.
	if(get_area(source) != below)
		source.apply_area_change(get_area(source), below, TRUE)
	if(get_area(destination) != hull)
		destination.apply_area_change(get_area(destination), hull, TRUE)
	underlying_areas_by_turf -= source
	underlying_areas_by_turf[destination] = receiver

/obj/docking_port/mobile/overmap_ship/finish_shuttle_turf(turf/source, turf/destination, rotation, source_depth)
	var/datum/overmap/navigation/space/navigation = overmap_ship?.navigation
	var/datum/overmap/docking_layers/layers = navigation?.docking_relocation
	var/datum/overmap/docking_layer_cell/cell = layers?.cells[source]
	if(!cell)
		return ..()
	// BYOND turf references follow coordinates. Only a fresh instance can discard the outgoing hull's state.
	if(source.type == cell.exposed_type)
		source.turf_flags |= SHUTTLE_SOURCE_INSTANCE
	try
		destination.afterShuttleMove(source, rotation, source_depth, defer_finish = TRUE)
	catch(var/exception/failure)
		log_world("Shuttle [shuttle_id] could not finish scraping [COORD(source)]: [failure.file]:[failure.line]: [failure]\n[failure.desc]")
	// The native scrape can throw before or after changing type. Never subtract the depth a second time.
	if(source.type != cell.exposed_type || source.baseturfs != cell.exposed_bases || (source.turf_flags & SHUTTLE_SOURCE_INSTANCE))
		source.restore_docking_geometry(cell.exposed_type, cell.exposed_bases)
	try
		destination.finish_shuttle_copy(source, rotation, isolate_rotation = TRUE)
	catch(var/exception/arrival_failure)
		log_world("Shuttle [shuttle_id] arrival effects at [COORD(destination)] failed: [arrival_failure.file]:[arrival_failure.line]: [arrival_failure]\n[arrival_failure.desc]")
	try
		layers.restore_source(source)
	catch(var/exception/surface_failure)
		log_world("Shuttle [shuttle_id] exposed its substrate at [COORD(source)] with a surface error: [surface_failure.file]:[surface_failure.line]: [surface_failure]\n[surface_failure.desc]")

/** One physical cell may contain independently owned layers from several moored vessels. */
/datum/overmap/docking_layer_cell
	/// Native source and paired destination.
	var/turf/source
	var/turf/destination
	/// Source layers are immutable between validation and copy.
	var/list/source_bases
	var/source_type
	/// Native CopyOnTop begins by retaining this target stack and its visible type.
	var/list/target_prefix
	/// Full stack expected when CopyOnTop has finished writing this cell.
	var/list/copied_bases
	var/target_type
	/// Exact substrate and owner before CopyOnTop mutates the destination, including a scalar baseturf.
	var/target_bases
	var/area/target_area
	/// An existing roof may be buried by a partial copy before recovery.
	var/datum/weakref/target_ceiling_owner
	/// Extra state for receivers which do not have a dock_surface (space or open terrain).
	var/target_appearance
	var/datum/gas_mixture/target_air
	/// Lowest boundary owned by the transported assembly.
	var/selected_index
	/// Validated source geometry to expose after the destination has committed.
	var/exposed_type
	var/exposed_bases
	/// Each participating hull retains its own boundary above selected_index.
	var/list/indices = list()
	/// Saved underlays are rekeyed rather than copied or regenerated.
	var/list/surfaces = list()
	/// The lowest participating hull receives the newly hidden destination floor.
	var/obj/docking_port/mobile/overmap_ship/bottom_ship
	/// An independent temporary passage can itself be the lowest transported layer.
	var/turf/open/floor/plating/overmap_dock_gangway/temporary_bridge
	/// The external floor left at the source when the assembly casts off.
	var/datum/overmap/dock_surface/old_surface
	/// The new receiver floor, concealed only immediately before native takeoff.
	var/datum/overmap/dock_surface/new_surface

/datum/overmap/docking_layer_cell/Destroy()
	source = null
	destination = null
	source_bases = null
	exposed_bases = null
	target_prefix = null
	copied_bases = null
	target_bases = null
	target_area = null
	target_ceiling_owner = null
	target_appearance = null
	QDEL_NULL(target_air)
	indices = null
	surfaces = null
	bottom_ship = null
	temporary_bridge = null
	QDEL_NULL(old_surface)
	QDEL_NULL(new_surface)
	return ..()

/** Scoped source boundaries preserve both an external landing floor and all internal carrier layers. */
/datum/overmap/docking_layers
	/// Native pipeline owner; other members keep their own areas and metadata.
	var/obj/docking_port/mobile/overmap_ship/root
	var/obj/docking_port/stationary/target
	var/datum/overmap/carrier_movement/carrier
	/// Participating hulls, ordered from the carrier towards its descendants.
	var/list/ships = list()
	/// Admission set used locally by native area callbacks.
	var/list/areas = list()
	/// Native source turf keys associated with one layer record each.
	var/list/cells = list()
	/// All native source cells, including intentional holes.
	var/list/source_tiles
	var/list/target_tiles
	var/rotation
	/// Original caller's final interlock, run before the last layer validation.
	var/datum/callback/before_takeoff
	/// Surface concealment has occurred and native takeoff is about to copy the cells.
	var/captured = FALSE
	/// Metadata has been transferred to the new coordinates.
	var/copied = FALSE

/datum/overmap/docking_layers/New(obj/docking_port/mobile/overmap_ship/ship, obj/docking_port/stationary/new_target, datum/callback/commit_callback)
	root = ship
	target = new_target
	before_takeoff = commit_callback
	carrier = ship.overmap_ship?.navigation?.carrier_relocation
	rotation = dir2angle(target.dir) - dir2angle(root.dir)
	if(carrier?.root.vessel == root)
		for(var/datum/overmap/navigation/space/navigation as anything in carrier.members)
			ships += navigation.vessel
	else
		ships += root
	for(var/obj/docking_port/mobile/overmap_ship/member as anything in ships)
		member.initialize_docking_layers()
		for(var/area/hull_area as anything in member.shuttle_areas)
			areas[hull_area] = TRUE

/** Reproduce only native's blacklist filtering when rebasing copied layer indices and hidden stacks. */
/datum/overmap/docking_layers/proc/rebased_stack(list/old_stack, selected_index, list/prefix)
	var/list/copied_stack = old_stack.Copy(selected_index)
	copied_stack -= prefix & GLOB.blacklisted_automated_baseturfs
	return prefix + copied_stack

/datum/overmap/docking_layers/proc/build()
	source_tiles = root.return_ordered_turfs(root.x, root.y, root.z, root.dir)
	target_tiles = root.return_ordered_turfs(target.x, target.y, target.z, target.dir)
	if(length(source_tiles) != length(target_tiles))
		return FALSE
	for(var/position in 1 to length(source_tiles))
		var/turf/source = source_tiles[position]
		var/turf/destination = target_tiles[position]
		if(!source || !destination)
			return FALSE
		var/datum/overmap/docking_layer_cell/cell = new
		cell.source = source
		cell.destination = destination
		for(var/obj/docking_port/mobile/overmap_ship/ship as anything in ships)
			if(!ship.has_docking_layer(source))
				continue
			var/index = ship.docking_layer_indices[source]
			cell.indices[ship] = index
			cell.surfaces[ship] = ship.docking_surfaces[source]
			if(!cell.selected_index || index < cell.selected_index)
				cell.selected_index = index
				cell.bottom_ship = ship
		if(istype(source, /turf/open/floor/plating/overmap_dock_gangway) && carrier?.bridge_baseturfs[source])
			cell.temporary_bridge = source
			if(!cell.selected_index)
				cell.selected_index = carrier.added_skipovers[source]
		if(!cell.selected_index)
			qdel(cell)
			if(carrier?.bridge_baseturfs[source])
				return FALSE
			continue
		if(!areas[get_area(source)] && !cell.temporary_bridge)
			qdel(cell)
			return FALSE
		cell.source_bases = source.baseturfs.Copy()
		cell.source_type = source.type
		var/list/exposed = source.scraped_layers(length(cell.source_bases) - cell.selected_index + 1)
		if(!exposed)
			qdel(cell)
			return FALSE
		cell.exposed_type = source.physical_baseturf_type(exposed[1])
		cell.exposed_bases = baseturfs_string_list(exposed[2], source)
		cell.target_type = destination.type
		cell.target_bases = destination.baseturfs
		cell.target_area = get_area(destination)
		cell.target_prefix = list()
		cell.target_prefix += destination.baseturfs
		cell.target_prefix += destination.type
		cells[source] = cell
		cell.copied_bases = rebased_stack(cell.source_bases, cell.selected_index, cell.target_prefix)
		if(length(cell.copied_bases) > 10)
			return FALSE
	return validate()

/** Reject incomplete hulls and stacks that would reach native's destructive overflow fallback. */
/datum/overmap/docking_layers/proc/validate()
	for(var/turf/source as anything in source_tiles)
		var/datum/overmap/docking_layer_cell/cell = cells[source]
		if(!cell)
			// Vacuum inside the hull rectangle can be a genuine opening. Solid tiles still in a ship area need an owned layer.
			if(!isspaceturf(source) && areas[get_area(source)])
				return FALSE
			continue
		if(cells[cell.destination] || get_area(cell.destination) != cell.target_area || source.type != cell.source_type || cell.destination.type != cell.target_type || !islist(source.baseturfs) \
			|| length(source.baseturfs) != length(cell.source_bases))
			return FALSE
		if(!areas[get_area(source)] && !cell.temporary_bridge)
			return FALSE
		for(var/obj/docking_port/mobile/overmap_ship/ship as anything in cell.indices)
			if(ship.docking_layer_indices[source] != cell.indices[ship] || !ship.has_docking_layer(source))
				return FALSE
		for(var/index in 1 to length(cell.source_bases))
			if(source.baseturfs[index] != cell.source_bases[index])
				return FALSE
		var/list/prefix = list()
		prefix += cell.destination.baseturfs
		prefix += cell.destination.type
		if(length(prefix) != length(cell.target_prefix))
			return FALSE
		for(var/index in 1 to length(prefix))
			if(prefix[index] != cell.target_prefix[index])
				return FALSE
	return TRUE

/** Recheck layers after the caller's final callback and before any floor or gas is concealed. */
/datum/overmap/docking_layers/proc/commit()
	return (!before_takeoff || before_takeoff.Invoke()) && validate()

/datum/overmap/docking_layers/proc/source_depth(turf/source)
	var/datum/overmap/docking_layer_cell/cell = cells[source]
	return cell ? length(cell.source_bases) - cell.selected_index + 1 : null

/** Only known owned layers may move; a hull hole cannot adopt the receiving floor or its contents. */
/datum/overmap/docking_layers/proc/preflight(list/old_turfs, list/new_turfs, list/areas_to_move, list/underlying_areas, native_rotation)
	for(var/index in 1 to length(old_turfs))
		CHECK_TICK
		var/turf/old_tile = old_turfs[index]
		var/turf/new_tile = new_turfs[index]
		if(!old_tile || !new_tile)
			return DOCKING_NULL_DESTINATION
		var/datum/overmap/docking_layer_cell/cell = cells[old_tile]
		if(!cell)
			old_turfs[old_tile] = NONE
			continue
		var/area/old_area = get_area(old_tile)
		var/move_mode = areas[old_area] ? old_area.beforeShuttleMove(areas) : NONE
		move_mode = root.preflight_contents(old_tile, new_tile, native_rotation, move_mode)
		move_mode = old_tile.fromShuttleMove(new_tile, move_mode)
		if(cell.temporary_bridge)
			move_mode |= MOVE_TURF | MOVE_CONTENTS
		move_mode = new_tile.toShuttleMove(old_tile, move_mode, root)
		if(move_mode & MOVE_AREA)
			var/area/below = root.underlying_areas_by_turf[old_tile]
			if(below)
				underlying_areas[below] = TRUE
			areas_to_move[old_area] = TRUE
		old_turfs[old_tile] = move_mode

/** This is called after the final non-sleeping movement callback and before the first native copy. */
/datum/overmap/docking_layers/proc/capture()
	root.overmap_ship?.navigation?.berth_operation?.planet_flight?.before_move(target)
	captured = TRUE
	for(var/turf/source as anything in cells)
		var/datum/overmap/docking_layer_cell/cell = cells[source]
		if(cell.bottom_ship)
			cell.old_surface = cell.surfaces[cell.bottom_ship]
		else if(cell.temporary_bridge)
			cell.old_surface = cell.temporary_bridge.docking_surface
		if(isfloorturf(cell.destination))
			cell.new_surface = new(cell.destination)
			cell.new_surface.conceal(cell.destination)

/** Stage the entire receiving footprint without releasing a single source tile, port or occupant. */
/datum/overmap/docking_layers/proc/copy_hull(list/move_modes, movement_direction, native_rotation)
	var/list/attempted = list()
	var/datum/overmap/docking_layer_cell/cell
	try
		capture()
		for(var/turf/source as anything in cells)
			cell = cells[source]
			var/mode = move_modes[source]
			if(!(mode & MOVE_TURF))
				throw EXCEPTION("Owned hull layer omitted by preflight")
			if(!cell.new_surface)
				cell.target_appearance = cell.destination.appearance
				if(isopenturf(cell.destination) && !isspaceturf(cell.destination))
					var/turf/open/terrain = cell.destination
					cell.target_air = terrain.air?.copy()
			// The failing call can already have replaced the destination when it throws.
			cell.target_ceiling_owner = cell.destination.current_shuttle_ceiling_owner()
			attempted += cell
			cell.copy_to_receiver(root, movement_direction, mode, source_depth(source), native_rotation)
		return TRUE
	catch(var/exception/failure)
		var/turf/failed_tile = cell?.source
		log_world("Shuttle [root.shuttle_id] to [target.shuttle_id] could not copy the hull at [COORD(failed_tile)]: [failure.file]:[failure.line]: [failure]\n[failure.desc]")
	var/exception/rollback_failure
	for(var/index in length(attempted) to 1 step -1)
		cell = attempted[index]
		var/turf/destination = cell.destination
		try
			destination.restore_docking_geometry(cell.target_type, cell.target_bases, cell.target_ceiling_owner)
			if(get_area(destination) != cell.target_area)
				destination.apply_area_change(get_area(destination), cell.target_area, TRUE)
			if(!cell.new_surface)
				destination.appearance = cell.target_appearance
				if(cell.target_air)
					var/turf/open/terrain = destination
					terrain.copy_air(cell.target_air)
		catch(var/exception/restore_failure)
			log_world("Shuttle [root.shuttle_id] could not restore [COORD(destination)]: [restore_failure.file]:[restore_failure.line]: [restore_failure]\n[restore_failure.desc]")
			rollback_failure = restore_failure
	restore_receivers()
	if(rollback_failure)
		throw rollback_failure
	return FALSE

/** Complete a failed cell directly from its validated layer plan while the source and journal are still intact. */
/datum/overmap/docking_layer_cell/proc/copy_to_receiver(obj/docking_port/mobile/ship, movement_direction, mode, depth, rotation)
	var/area/origin = get_area(source)
	try
		source.onShuttleMove(destination, ship.movement_force, movement_direction, mode & MOVE_AREA, depth, rotation, defer_departure = TRUE)
		if(destination.type == source_type && compare_list(destination.baseturfs, copied_bases) && (!(mode & MOVE_AREA) || get_area(destination) == target_area))
			return
		throw EXCEPTION("Incomplete hull layer copy")
	catch(var/exception/failure)
		log_world("Shuttle [ship.shuttle_id] recovering hull tile [COORD(source)] at [COORD(destination)]: [failure.file]:[failure.line]: [failure]\n[failure.desc]")

	if(source.type != source_type || !compare_list(source.baseturfs, source_bases) || get_area(source) != origin || get_area(destination) != target_area)
		throw EXCEPTION("Hull or receiving area changed during the failed copy")
	// CopyOnTop may have already written any prefix of this tile. Install the exact stack once.
	destination.restore_docking_geometry(source_type, baseturfs_string_list(copied_bases, destination), target_ceiling_owner)
	if(destination.type != source_type)
		throw EXCEPTION("Unable to install the source hull type")
	restore_hull_state()
	if(rotation && istype(source, /turf/closed/wall))
		var/turf/closed/wall/wall = source
		wall.rotate_copied_wall_icon(destination, rotation)
	if(destination.type != source_type || !compare_list(destination.baseturfs, copied_bases) || get_area(destination) != target_area \
		|| source.type != source_type || !compare_list(source.baseturfs, source_bases) || get_area(source) != origin)
		throw EXCEPTION("Unable to reconstruct the validated hull layer")

/** Rebuild from the still-owned source. The failed hook may have overwritten fields even on a tile of the right type. */
/datum/overmap/docking_layer_cell/proc/restore_hull_state()
	if(destination.custom_materials != source.custom_materials)
		try
			destination.install_shuttle_materials(source.custom_materials)
		catch(var/exception/material_failure)
			log_world("Shuttle material effects at [COORD(destination)] failed: [material_failure.file]:[material_failure.line]: [material_failure]\n[material_failure.desc]")
	destination.name = source.name
	destination.desc = source.desc
	destination.rust_resistance = source.rust_resistance
	if(destination.density != source.density)
		// Keep the resistance of the objects already at these coordinates.
		destination.density = source.density
		destination.explosive_resistance += destination.density ? destination.get_explosive_block() : -destination.get_explosive_block()
		SEND_SHUTTLE_SIGNAL(destination, COMSIG_ATOM_DENSITY_CHANGED)
	if(destination.opacity != source.opacity)
		SEND_SHUTTLE_SIGNAL(destination, COMSIG_ATOM_SET_OPACITY, source.opacity)
		destination.opacity = source.opacity
		try
			destination.recalculate_directional_opacity()
		catch(var/exception/lighting_failure)
			log_world("Shuttle lighting update at [COORD(destination)] failed: [lighting_failure.file]:[lighting_failure.line]: [lighting_failure]\n[lighting_failure.desc]")
	destination.icon = source.icon
	destination.base_icon_state = source.base_icon_state
	destination.icon_state = source.icon_state
	destination.transform = source.transform
	destination.pixel_x = source.pixel_x
	destination.pixel_y = source.pixel_y
	restore_colours()
	if(destination.dir != source.dir)
		destination.set_shuttle_dir(source.dir)
	// The smoothing queue belongs to the coordinates, even when both walls use the same sprite.
	var/smoothing = source.smoothing_flags & ~SMOOTH_QUEUED
	if(smoothing & USES_SMOOTHING)
		smoothing |= destination.smoothing_flags & SMOOTH_QUEUED
	destination.smoothing_flags = smoothing
	if(istype(source, /turf/closed/wall/r_wall))
		var/turf/closed/wall/r_wall/old_wall = source
		var/turf/closed/wall/r_wall/new_wall = destination
		new_wall.d_state = old_wall.d_state
	if(isopenturf(source))
		var/turf/open/old_deck = source
		var/turf/open/new_deck = destination
		new_deck.copy_air_with_tile(old_deck)
		if(new_deck.broken != old_deck.broken || new_deck.burnt != old_deck.burnt)
			new_deck.broken = old_deck.broken
			new_deck.burnt = old_deck.burnt
			try
				new_deck.update_appearance(UPDATE_OVERLAYS)
			catch(var/exception/overlay_failure)
				log_world("Shuttle floor damage overlays at [COORD(destination)] failed: [overlay_failure.file]:[overlay_failure.line]: [overlay_failure]\n[overlay_failure.desc]")

/// During recovery, repair the visible paint before movement observers see the destination.
/datum/overmap/docking_layer_cell/proc/restore_colours()
	destination.atom_colours = source.atom_colours?.Copy()
	var/list/source_colors = source.color
	destination.color = islist(source_colors) ? source_colors.Copy() : source.color
	destination.alpha = source.alpha

/** Undo concealment for all receivers, including those after the failing cell. The source still owns its snapshots. */
/datum/overmap/docking_layers/proc/restore_receivers()
	for(var/turf/source as anything in cells)
		var/datum/overmap/docking_layer_cell/cell = cells[source]
		cell.old_surface = null
		try
			cell.new_surface?.restore(cell.destination)
		catch(var/exception/failure)
			log_world("Shuttle [root.shuttle_id] restored geometry at [COORD(cell.destination)] with a surface error: [failure.file]:[failure.line]: [failure]\n[failure.desc]")
	captured = FALSE

/** Translate hidden floors with the internal assembly, replacing only the external substrate. */
/datum/overmap/docking_layers/proc/rebase_surface(datum/overmap/dock_surface/surface, datum/overmap/docking_layer_cell/cell)
	if(QDELETED(surface))
		return
	var/list/old_bases = list()
	old_bases += surface.baseturfs
	if(length(old_bases) >= cell.selected_index)
		surface.baseturfs = rebased_stack(old_bases, cell.selected_index, cell.target_prefix)
	surface.rotate(rotation)

/** Rebase every vessel before native cleanup can yield and expose the new assembly. */
/datum/overmap/docking_layers/proc/after_copy()
	copied = TRUE
	for(var/turf/source as anything in cells)
		var/datum/overmap/docking_layer_cell/cell = cells[source]
		cell.restore_colours()
		for(var/obj/docking_port/mobile/overmap_ship/ship as anything in cell.indices)
			var/old_index = cell.indices[ship]
			var/list/partial = cell.source_bases.Copy(cell.selected_index, old_index + 1)
			partial -= cell.target_prefix & GLOB.blacklisted_automated_baseturfs
			ship.docking_layer_indices -= source
			ship.docking_layer_indices[cell.destination] = length(cell.target_prefix) + length(partial)
			ship.docking_surfaces -= source
			if(ship == cell.bottom_ship)
				if(cell.new_surface)
					ship.docking_surfaces[cell.destination] = cell.new_surface
					cell.new_surface = null
			else
				var/datum/overmap/dock_surface/internal = cell.surfaces[ship]
				if(internal)
					rebase_surface(internal, cell)
					ship.docking_surfaces[cell.destination] = internal
		if(cell.temporary_bridge)
			var/turf/open/floor/plating/overmap_dock_gangway/new_bridge = cell.destination
			if(cell.bottom_ship)
				new_bridge.docking_surface = cell.temporary_bridge.docking_surface
				rebase_surface(new_bridge.docking_surface, cell)
			else
				new_bridge.docking_surface = cell.new_surface
				cell.new_surface = null
			cell.temporary_bridge.docking_surface = null
			if(carrier.added_skipovers[source])
				var/list/bases = new_bridge.baseturfs.Copy()
				var/temporary_index = length(cell.target_prefix) + 1
				bases.Cut(temporary_index, temporary_index + 1)
				new_bridge.baseturfs = baseturfs_string_list(bases, new_bridge)
	for(var/turf/source as anything in source_tiles)
		if(cells[source] || !isspaceturf(source) || !areas[get_area(source)])
			continue
		var/area/below = root.underlying_areas_by_turf[source] || root.overmap_ship.navigation.exterior
		if(!QDELETED(below))
			source.apply_area_change(get_area(source), below, TRUE)
		root.underlying_areas_by_turf -= source
	if(!carrier && get_turf(root) != get_turf(target))
		root.abstract_move(get_turf(target))

/** Restore the external substrate immediately after its old native source has been scraped. */
/datum/overmap/docking_layers/proc/restore_source(turf/source)
	var/datum/overmap/docking_layer_cell/cell = cells[source]
	if(!cell?.old_surface)
		return
	if(!QDELETED(cell.old_surface.surface_area) && get_area(source) != cell.old_surface.surface_area)
		source.apply_area_change(get_area(source), cell.old_surface.surface_area, TRUE)
	cell.old_surface.restore(source)
	QDEL_NULL(cell.old_surface)

/datum/overmap/docking_layers/Destroy()
	if(captured && !copied)
		restore_receivers()
	QDEL_LIST_ASSOC_VAL(cells)
	root = null
	target = null
	carrier = null
	before_takeoff = null
	ships = null
	areas = null
	source_tiles = null
	target_tiles = null
	return ..()
