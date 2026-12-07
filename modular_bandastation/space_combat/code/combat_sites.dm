/datum/overmap/sector/space
	/// Public stationary contacts, once per installation regardless of its number of berths.
	var/list/datum/overmap/site/space/docking_target/fixed_combat_sites = list()

/// A fixed site is charted while the receiver has at least one live published slot.
/datum/overmap/site/space/docking_target/proc/has_combat_territory(datum/overmap/sector/space/sector)
	return !failed && !host && territory && !QDELETED(sector) && sector.sites[id] == src && length(docking_service?.berths)

/datum/overmap/site/space/docking_target
	/// Shared by the gunnery chart and incoming rounds until the installation republishes its berths.
	var/datum/overmap/site_projection/combat_projection

/datum/overmap/site/space/docking_target/proc/get_combat_projection()
	RETURN_TYPE(/datum/overmap/site_projection)
	if(!combat_projection)
		combat_projection = new(src)
	return combat_projection

/** One north-up, uniformly scaled deck map. Docking and undocking leave every chart coordinate in place. */
/datum/overmap/site_projection
	/// Horizontal limits of the installation and its published berth envelopes, on the reference level.
	var/list/bounds
	/// Physical tiles per sector unit.
	var/tiles_per_unit
	/// Distance sufficient to cross the entire deck from its entry in vacuum.
	var/local_range
	/// Public berth rectangles in sector units relative to the charted centre.
	var/list/berths = list()

/datum/overmap/site_projection/New(datum/overmap/site/space/docking_target/site)
	bounds = site.territory.projection_bounds()?.Copy()
	var/list/port_corners = list()
	for(var/datum/overmap/site/space/berth as anything in site.docking_service.berths)
		if(QDELETED(berth.berth))
			continue
		var/list/corners = berth.berth.return_coords()
		port_corners += list(corners)
		if(!bounds)
			bounds = list(corners[1], corners[2], site.territory.level, corners[1], corners[2], site.territory.level)
		bounds[MAP_MINX] = min(bounds[MAP_MINX], corners[1], corners[3])
		bounds[MAP_MINY] = min(bounds[MAP_MINY], corners[2], corners[4])
		bounds[MAP_MAXX] = max(bounds[MAP_MAXX], corners[1], corners[3])
		bounds[MAP_MAXY] = max(bounds[MAP_MAXY], corners[2], corners[4])
	if(!bounds)
		return
	var/width = bounds[MAP_MAXX] - bounds[MAP_MINX] + 1
	var/height = bounds[MAP_MAXY] - bounds[MAP_MINY] + 1
	var/diagonal = sqrt(width ** 2 + height ** 2)
	tiles_per_unit = diagonal / (2 * site.radius)
	local_range = ceil(diagonal) + 6
	var/center_x = (bounds[MAP_MAXX] + bounds[MAP_MINX]) / 2
	var/center_y = (bounds[MAP_MAXY] + bounds[MAP_MINY]) / 2
	for(var/list/corners as anything in port_corners)
		berths += list(list(
			"x" = ((corners[1] + corners[3]) / 2 - center_x) / tiles_per_unit,
			"y" = ((corners[2] + corners[4]) / 2 - center_y) / tiles_per_unit,
			"width" = (abs(corners[3] - corners[1]) + 1) / tiles_per_unit,
			"height" = (abs(corners[4] - corners[2]) + 1) / tiles_per_unit,
		))

/** A standard slot fits a separate native port to the arriving ship's position and orientation. */
/datum/overmap/site/space/proc/berthed_hull()
	RETURN_TYPE(/obj/docking_port/mobile)
	var/obj/docking_port/stationary/overmap_berth/standard/slot = berth
	if(istype(slot))
		return slot.active_berth?.get_docked()
	return berth?.get_docked()

/** Recheck native occupancy at impact, as a ship may have cast off during local flight. */
/datum/overmap/site/space/docking_target/proc/combat_guest_at(turf/tile)
	RETURN_TYPE(/obj/docking_port/mobile)
	if(!istype(tile?.loc, /area/shuttle))
		return null
	for(var/datum/overmap/site/space/berth as anything in docking_service?.berths)
		var/obj/docking_port/mobile/hull = berth.berthed_hull()
		if(!QDELETED(hull) && hull.shuttle_areas[tile.loc] && hull.is_in_shuttle_bounds(tile))
			return hull

/** Only this installation and ships at its own physical berths participate in the local shot. */
/datum/overmap/site/space/docking_target/proc/contains_combat_turf(turf/tile)
	return territory?.contains(tile) || !!combat_guest_at(tile)

/** Use the chart's scale to carry the firing line into local coordinates. */
/datum/overmap/kinetic_shot/proc/site_entry(datum/overmap/site/space/docking_target/target, offset_x, offset_y, list/pixel_offsets, probe_only = FALSE)
	RETURN_TYPE(/turf)
	var/datum/overmap/site_projection/projection = target.get_combat_projection()
	if(!projection.bounds)
		return null
	if(isnull(pixel_offsets))
		pixel_offsets = list()
	var/lateral = (offset_x * direction_y - offset_y * direction_x) * projection.tiles_per_unit
	var/flight_angle = delta_to_angle(direction_x, direction_y)
	var/turf/entry = deck_entry(projection.bounds, flight_angle, lateral, pixel_offsets)
	return physical_deck_entry(entry, flight_angle, pixel_offsets, projection.local_range, site = target, probe_only = probe_only)

/// Enter the near edge and let actual cover on the receiving deck resolve the hit.
/datum/overmap/kinetic_shot/proc/project_into_site(datum/overmap/site/space/docking_target/target, offset_x, offset_y)
	var/list/pixel_offsets = list()
	var/turf/entry = site_entry(target, offset_x, offset_y, pixel_offsets)
	if(!entry || entry.is_transition_turf())
		return
	var/obj/projectile/bullet/overmap_kinetic/round = new projectile_type(entry)
	round.pixel_x = pixel_offsets[1]
	round.pixel_y = pixel_offsets[2]
	round.target_site_ref = WEAKREF(target)
	round.target_sector_ref = sector_ref
	fire_incoming(round, delta_to_angle(direction_x, direction_y), 1, target.combat_projection.local_range)

/**
 * The chart has no height. Walk the same tile boundaries as a native round before handing it to a deck.
 * A line through an empty part of the footprint stays in the sector. A line through a moored ship uses
 * that ship's deck and encounters all native cover on its way in. Other installation shots choose
 * uniformly among the occupied decks on the line. Sector probes only need to find one intersection.
 */
/datum/overmap/kinetic_shot/proc/physical_deck_entry(turf/entry, flight_angle, list/pixel_offsets, distance, obj/docking_port/mobile/overmap_ship/hull, datum/overmap/site/space/docking_target/site, probe_only = FALSE)
	RETURN_TYPE(/turf)
	if(!entry)
		return null
	var/list/levels
	var/list/guests
	if(hull)
		levels = length(hull.owned_z_levels) > 1 ? hull.owned_z_levels : list(hull.z)
	else
		levels = site.territory.get_levels()
		for(var/datum/overmap/site/space/berth as anything in site.docking_service.berths)
			var/obj/docking_port/mobile/guest = berth.berthed_hull()
			if(!QDELETED(guest))
				LAZYADD(guests, guest)
	var/x = entry.x
	var/y = entry.y
	var/dx = sin(flight_angle)
	var/dy = cos(flight_angle)
	var/step_x = sign(dx)
	var/step_y = sign(dy)
	var/stride_x = dx ? 1 / abs(dx) : INFINITY
	var/stride_y = dy ? 1 / abs(dy) : INFINITY
	// Match the native round's sub-tile start and cross both axes together at a corner.
	var/next_x = (0.5 - step_x * pixel_offsets[1] / ICON_SIZE_X) * stride_x
	var/next_y = (0.5 - step_y * pixel_offsets[2] / ICON_SIZE_Y) * stride_y
	var/list/crossed_site_levels
	while(min(next_x, next_y) <= distance)
		var/crossing = min(next_x, next_y)
		if(next_x == crossing)
			x += step_x
			next_x += stride_x
		if(next_y == crossing)
			y += step_y
			next_y += stride_y
		if(x < 1 || x > world.maxx || y < 1 || y > world.maxy)
			break
		for(var/obj/docking_port/mobile/guest as anything in guests)
			var/turf/tile = locate(x, y, guest.z)
			if(guest.shuttle_areas[tile.loc] && guest.is_in_shuttle_bounds(tile) && combat_tile_occupied(tile))
				return locate(entry.x, entry.y, guest.z)
		for(var/level in levels)
			if(level in crossed_site_levels)
				continue
			var/turf/tile = locate(x, y, level)
			if(hull)
				if(hull.shuttle_areas[tile.loc] && hull.is_in_shuttle_bounds(tile) && combat_tile_occupied(tile))
					return locate(entry.x, entry.y, level)
			else if(site.territory.contains(tile) && combat_tile_occupied(tile))
				if(probe_only)
					return locate(entry.x, entry.y, level)
				LAZYADD(crossed_site_levels, level)
		if(!length(guests) && length(crossed_site_levels) == length(levels))
			break
	if(length(crossed_site_levels))
		return locate(entry.x, entry.y, pick(crossed_site_levels))
	return null

/** Bare vacuum between decks is transparent. Exposed equipment or crew still makes that tile reachable. */
/datum/overmap/kinetic_shot/proc/combat_tile_occupied(turf/tile)
	if(!isspaceturf(tile) && !isopenspaceturf(tile))
		return TRUE
	for(var/atom/movable/obstacle as anything in tile)
		if(obstacle.density || isliving(obstacle))
			return TRUE
	return FALSE
