/// Base timeout for creating mutation activators
#define MIN_ACTIVATOR_TIMEOUT 5 SECONDS
/// Base cooldown multiplier for activator upgrades
#define ACTIVATOR_COOLDOWN_MULTIPLIER 0.25
/// Base timeout for creating mutation injectors
#define MIN_INJECTOR_TIMEOUT 10 SECONDS
/// Base cooldown multiplier for injector upgrades
#define INJECTOR_COOLDOWN_MULTIPLIER 0.15

/// Base timeout for creating advanced injectors
#define MIN_ADVANCED_TIMEOUT 15 SECONDS
/// Base cooldown multiplier for advanced injector upgrades
#define ADVANCED_COOLDOWN_MULTIPLIER 0.1
/// Hard cap for advanced injector cooldown
#define ADVANCED_INJECTOR_MAX_COOLDOWN 90 SECONDS

/// Used for other things like UI/UE/Initial CD
#define MISC_INJECTOR_TIMEOUT 60 SECONDS

/// Maximum number of genetic makeup storage slots in DNA Console
#define NUMBER_OF_BUFFERS 3
/// Timeout for DNA Scramble in DNA Consoles
#define SCRAMBLE_TIMEOUT 600
/// Timeout for using the Joker feature to solve a gene in DNA Console
#define JOKER_TIMEOUT 12000
/// How much time DNA Scanner upgrade tiers remove from JOKER_TIMEOUT
#define JOKER_UPGRADE 3000

/// Maximum value for genetic damage strength when pulsing enzymes
#define GENETIC_DAMAGE_STRENGTH_MAX 15
/// Larger multipliers will affect the range of values when pulsing enzymes
#define GENETIC_DAMAGE_STRENGTH_MULTIPLIER 1

/// Maximum value for the genetic damage pulse duration when pulsing enzymes
#define GENETIC_DAMAGE_DURATION_MAX 30
/// Large values reduce pulse accuracy and may pulse other enzymes than selected
#define GENETIC_DAMAGE_ACCURACY_MULTIPLIER 3

/// Special status indicating a scanner occupant is transforming eg. from monkey to human
#define STATUS_TRANSFORMING 5

/// Multiplier for how much genetic damage received from DNA Console functionality
#define GENETIC_DAMAGE_IRGENETIC_DAMAGE_MULTIPLIER 1

/// Flag for the mutation ref search system. Search will include scanner occupant
#define SEARCH_OCCUPANT 1
/// Flag for the mutation ref search system. Search will include console storage
#define SEARCH_STORED 2
/// Flag for the mutation ref search system. Search will include diskette storage
#define SEARCH_DISKETTE 4
/// Flag for the mutation ref search system. Search will include advanced injector mutations
#define SEARCH_ADV_INJ 8

/// The base cooldown of the ability to copy enzymes and genetic makeup to people.
#define ENZYME_COPY_BASE_COOLDOWN (60 SECONDS)

#define GENETIC_DAMAGE_PULSE_UNIQUE_IDENTITY "ui"
#define GENETIC_DAMAGE_PULSE_UNIQUE_FEATURES "uf"

/// Input from tgui interface. X the gene out.
#define CLEAR_GENE 0
/// Input from tgui interface. Progress to the next gene.
#define NEXT_GENE 1
/// Input from tgui interface. Progress to previous gene.
#define PREV_GENE 2

///This mutation has been activated by an activator or by completing the sequence
#define SCANNER_MUTATION_CLASS_ACTIVATOR 1
///This mutation has been added via mutator or random mutations (eg. mutagen)
#define SCANNER_MUTATION_CLASS_MUTATOR 2
///This mutation has been added by other means that cannot be undone by the console (or mutadone)
#define SCANNER_MUTATION_CLASS_OTHER 3

/obj/machinery/computer/dna_console
	name = "DNA Console"
	desc = "Позволяет исследовать мутации и изменять ДНК подопытных."
	icon_state = MAP_SWITCH("computer", "/obj/machinery/computer/dna_console")
	icon_screen = "dna"
	icon_keyboard = "med_key"
	density = TRUE
	circuit = /obj/item/circuitboard/computer/scan_consolenew
	interaction_flags_click = ALLOW_SILICON_REACH
	light_color = LIGHT_COLOR_BLUE

	/// Link to the techweb's stored research. Used to retrieve stored mutations
	var/datum/techweb/stored_research
	/// Duration for enzyme genetic damage pulses
	var/pulse_duration = 2
	/// Strength for enzyme genetic damage pulses
	var/pulse_strength = 1
	/// Maximum number of enzymes we can store
	var/list/genetic_makeup_buffer[NUMBER_OF_BUFFERS]
	/// List of all mutations stored on the DNA Console
	var/list/stored_mutations = list()
	/// List of all chromosomes stored in the DNA Console
	var/list/stored_chromosomes = list()
	/// Assoc list of all advanced injectors. Keys are injector names. Values are lists of mutations.
	var/list/list/injector_selection = list()
	/// Maximum number of advanced injectors that DNA Consoles store
	var/max_injector_selections = 2
	/// Maximum number of mutation that an advanced injector can store
	var/max_injector_mutations = 10
	/// Maximum total instability of all combined mutations allowed on an advanced injector
	var/max_injector_instability = 50

	/// World time when injectors are ready to be printed
	var/injector_ready = 0
	/// World time when JOKER algorithm can be used in DNA Consoles
	var/joker_ready = 0
	/// World time when Scramble can be used in DNA Consoles
	var/scramble_ready = 0

	/// Currently stored genetic data diskette
	var/obj/item/disk/data/diskette = null

	/// Current delayed action, used for delayed enzyme transfer on scanner door close
	var/list/delayed_action = null

	/// Index of the enzyme being modified during delayed enzyme pulse operations
	var/genetic_damage_pulse_index = 0
	/// World time when the enzyme pulse should complete
	var/genetic_damage_pulse_timer = 0
	/// Which dna string to edit with the pulse
	var/genetic_damage_pulse_type
	/// Pending positions for one simultaneous pulse across both DNA strings.
	var/list/genetic_damage_pulse_queue
	/// The subject must still own the scanner when the pulse timer expires.
	var/datum/weakref/genetic_damage_pulse_subject
	/// Cooldown for the genetic makeup transfer actions.
	COOLDOWN_DECLARE(enzyme_copy_timer)

	/// Used for setting tgui data - Whether Scramble DNA is ready
	var/is_scramble_ready = FALSE
	/// Used for setting tgui data - Whether JOKER algorithm is ready
	var/is_joker_ready = FALSE
	/// Used for setting tgui data - Whether injectors are ready to be printed
	var/is_injector_ready = FALSE
	/// Used for setting tgui data - Is CRISPR ready?
	var/is_crispr_ready = FALSE
	/// Used for setting tgui data - Time until scramble is ready
	var/time_to_scramble = 0
	/// Used for setting tgui data - Time until joker is ready
	var/time_to_joker = 0
	/// Used for setting tgui data - Time until injectors are ready
	var/time_to_injector = 0

	/// Currently connected DNA Scanner
	var/obj/machinery/dna_scannernew/connected_scanner = null
	/// Current DNA Scanner occupant
	var/mob/living/carbon/scanner_occupant = null
	/// Immutable source appearance, used to avoid flattening the same portrait on every UI update.
	var/portrait_appearance
	/// Height changes on a dummy do not change its cached limb sprites.
	var/portrait_height
	/// Flattened PNG displayed inside the scrollable HTML panel.
	var/appearance_portrait
	/// Viewing direction of the isolated target portrait.
	var/appearance_direction = SOUTH
	/// Isolated body used to decode and render the desired DNA.
	var/mob/living/carbon/human/dummy/appearance_target
	/// Scanner subject that owns this draft; never keep the occupant alive through a draft.
	var/datum/weakref/appearance_subject
	/// Original values and hashes allow reverting a choice without randomizing its encoding.
	var/list/target_initial_values
	var/target_initial_identity
	var/target_initial_features

	/// Used for setting tgui data - List of occupant mutations
	var/list/tgui_occupant_mutations = list()
	/// Used for setting tgui data - List of DNA Console stored mutations
	var/list/tgui_console_mutations = list()
	/// Used for setting tgui data - List of diskette stored mutations
	var/list/tgui_diskette_mutations = list()
	/// Used for setting tgui data - List of DNA Console chromosomes
	var/list/tgui_console_chromosomes = list()
	/// Used for setting tgui data - List of occupant mutations
	var/list/tgui_genetic_makeup = list()
	/// Used for setting tgui data - List of occupant mutations
	var/list/tgui_advinjector_mutations = list()


	/// State of tgui view, i.e. which tab is currently active, or which genome we're currently looking at.
	var/list/list/tgui_view_state = list()

	///Counter for CRISPR charges
	var/crispr_charges = 0

/obj/machinery/computer/dna_console/process()
	. = ..()

	// This is for pulsing the UI element with genetic damage as part of genetic makeup
	// If genetic_damage_pulse_index > 0 then it means we're attempting a pulse
	if((genetic_damage_pulse_index > 0) && (genetic_damage_pulse_timer <= world.time) && (genetic_damage_pulse_type == GENETIC_DAMAGE_PULSE_UNIQUE_IDENTITY || genetic_damage_pulse_type == GENETIC_DAMAGE_PULSE_UNIQUE_FEATURES))
		genetic_damage_pulse()
		return

/obj/machinery/computer/dna_console/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	// Store chromosomes in the console if there's room
	if (istype(tool, /obj/item/chromosome))
		tool.forceMove(src)
		stored_chromosomes += tool
		var/list/chromosome_text = chromosome_display_catalog()[tool.name]
		to_chat(user, span_notice("Хромосома загружена: [chromosome_text?["name"] || tool.name]."))
		return ITEM_INTERACT_SUCCESS

	// Insert data disk if console disk slot is empty
	// Swap data disk if there is one already a disk in the console
	if (istype(tool, /obj/item/disk/data)) //INSERT SOME DISKETTES
		// Insert disk into DNA Console
		if (!user.transferItemToLoc(tool,src))
			return ITEM_INTERACT_BLOCKING
		// If insertion was successful and there's already a diskette in the console, eject the old one.
		if(diskette)
			eject_disk(user)
		// Set the new diskette.
		diskette = tool
		to_chat(user, span_notice("Предмет загружен: [tool]."))
		return ITEM_INTERACT_SUCCESS

	// Recycle non-activator used injectors
	// Turn activator used injectors (aka research injectors) to chromosomes
	if(istype(tool, /obj/item/dnainjector/activator))
		var/obj/item/dnainjector/activator/activator = tool
		if(!activator.used)
			//recycle unused activators
			qdel(tool)
			to_chat(user, span_notice("Неиспользованный предмет переработан: [tool]."))
			return ITEM_INTERACT_SUCCESS
		if(activator.research && activator.filled)
			if(prob(60))
				var/c_typepath = generate_chromosome()
				var/obj/item/chromosome/CM = new c_typepath (src)
				stored_chromosomes += CM
				var/list/chromosome_text = chromosome_display_catalog()[CM.name]
				to_chat(user,span_notice("[chromosome_text?["name"] || capitalize(CM.name)] добавлена в хранилище."))
			else
				to_chat(user, span_notice("Недостаточно генетических данных для извлечения пригодной хромосомы."))
		if(activator.crispr_charge)
			crispr_charges++
			to_chat(user, span_notice("Добавлен заряд CRISPR."))
		qdel(tool)
		to_chat(user,span_notice("Предмет переработан: [tool]."))
		return ITEM_INTERACT_SUCCESS

	return NONE

/obj/machinery/computer/dna_console/multitool_act(mob/living/user, obj/item/multitool/tool)
	if(!QDELETED(tool.buffer) && istype(tool.buffer, /datum/techweb))
		stored_research = tool.buffer
	return TRUE

/obj/machinery/computer/dna_console/click_alt(mob/user)
	eject_disk(user)
	return CLICK_ACTION_SUCCESS

/obj/machinery/computer/dna_console/Initialize(mapload)
	. = ..()

	// Connect with a nearby DNA Scanner on init
	connect_to_scanner()

	// Set appropriate ready timers and limits for machines functions
	injector_ready = world.time + MISC_INJECTOR_TIMEOUT
	scramble_ready = world.time + SCRAMBLE_TIMEOUT
	joker_ready = world.time + JOKER_TIMEOUT
	COOLDOWN_START(src, enzyme_copy_timer, ENZYME_COPY_BASE_COOLDOWN)

	// Set the default tgui state
	set_default_state()

/obj/machinery/computer/dna_console/post_machine_initialize()
	. = ..()
	// Link machine with research techweb. Used for discovering and accessing
	// already discovered mutations
	if(!CONFIG_GET(flag/no_default_techweb_link) && !stored_research)
		CONNECT_TO_RND_SERVER_ROUNDSTART(stored_research, src)

/obj/machinery/computer/dna_console/Destroy()
	set_connected_scanner(null)
	return ..()

/// Release the draft when the occupant, scanner or console goes away.
/obj/machinery/computer/dna_console/proc/clear_appearance_target()
	QDEL_NULL(appearance_target)
	appearance_subject = null
	target_initial_values = null
	target_initial_identity = null
	target_initial_features = null
	portrait_appearance = null
	portrait_height = null
	appearance_portrait = null
	appearance_direction = SOUTH

/// Find the existing DNA block that can actually encode this preference.
/obj/machinery/computer/dna_console/proc/appearance_block(datum/preference/preference)
	var/static/list/identity_blocks = list(
		/datum/preference/choiced/gender = /datum/dna_block/identity/gender,
		/datum/preference/choiced/hairstyle = /datum/dna_block/identity/hair_style,
		/datum/preference/color/hair_color = /datum/dna_block/identity/hair_color,
		/datum/preference/choiced/facial_hairstyle = /datum/dna_block/identity/facial_style,
		/datum/preference/color/facial_hair_color = /datum/dna_block/identity/facial_color,
		/datum/preference/color/eye_color = /datum/dna_block/identity/eye_colors,
		/datum/preference/color/heterochromatic = /datum/dna_block/identity/eye_colors,
		/datum/preference/choiced/skin_tone = /datum/dna_block/identity/skin_tone,
		/datum/preference/choiced/mob_height = /datum/dna_block/identity/height,
		/datum/preference/choiced/hair_gradient = /datum/dna_block/identity/hair_gradient,
		/datum/preference/color/hair_gradient = /datum/dna_block/identity/hair_gradient_color,
		/datum/preference/choiced/facial_hair_gradient = /datum/dna_block/identity/facial_gradient,
		/datum/preference/color/facial_hair_gradient = /datum/dna_block/identity/facial_gradient_color,
	)
	var/identity_block_type = identity_blocks[preference.type]
	if(identity_block_type)
		return GLOB.dna_identity_blocks[identity_block_type]

	var/static/list/feature_blocks_by_key
	if(isnull(feature_blocks_by_key))
		feature_blocks_by_key = list()
		for(var/block_type in GLOB.dna_feature_blocks)
			var/datum/dna_block/feature/block = GLOB.dna_feature_blocks[block_type]
			feature_blocks_by_key[block.feature_key] = block

	var/feature_key = preference.savefile_key
	if(istype(preference, /datum/preference/choiced/species_feature))
		var/datum/preference/choiced/species_feature/feature = preference
		feature_key = feature.feature_key
	else if(preference.type == /datum/preference/color/mutant_color)
		feature_key = FEATURE_MUTANT_COLOR
	else if(preference.type == /datum/preference/choiced/ethereal_color)
		feature_key = FEATURE_MUTANT_COLOR
	else if(preference.type == /datum/preference/color/fish_tail_color)
		feature_key = FEATURE_TAIL_FISH_COLOR
	else if(preference.relevant_body_markings && istype(preference, /datum/preference/color))
		feature_key = preference.relevant_body_markings::dna_color_feature_key
	return feature_blocks_by_key[feature_key]


/obj/machinery/computer/dna_console/ui_interact(mob/user, datum/tgui/ui)
	. = ..()
	// Most of ui_interact is spent setting variables for passing to the tgui
	//  interface.
	// We can also do some general state processing here too as it's a good
	//  indication that a player is using the console.

	build_mutation_list(can_modify_occupant())
	build_genetic_makeup_list()

	// Populate variables for passing to tgui interface
	is_scramble_ready = (scramble_ready < world.time)
	time_to_scramble = round((scramble_ready - world.time)/10)

	is_joker_ready = (joker_ready < world.time)
	time_to_joker = round((joker_ready - world.time)/10)

	is_injector_ready = (injector_ready < world.time)
	time_to_injector = round((injector_ready - world.time)/10)

	is_crispr_ready = (crispr_charges > 0)

	// Attempt to update tgui ui, open and update if needed.
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "DnaConsole")
		ui.open()

/// Include the existing appearance catalogs' spritesheet alongside genetics assets.
/obj/machinery/computer/dna_console/ui_assets()
	. = ..() || list()
	. += get_asset_datum(/datum/asset/simple/genetics)
	. += get_asset_datum(/datum/asset/spritesheet_batched/preferences)

/// Build the TGUI appearance panel for a viable human already resolved by ui_data.
/obj/machinery/computer/dna_console/proc/get_scanner_appearance()
	if(!appearance_target || appearance_subject?.resolve() != scanner_occupant || appearance_target.dna.species.type != scanner_occupant.dna.species.type)
		clear_appearance_target()
		appearance_subject = WEAKREF(scanner_occupant)
		appearance_target = new(null)
		scanner_occupant.dna.copy_dna(appearance_target.dna, COPY_DNA_SPECIES)
		var/mob/living/carbon/human/original = scanner_occupant
		// These rendering constraints are not encoded by the editable DNA blocks.
		appearance_target.physique = original.physique
		for(var/trait in list(TRAIT_BALD, TRAIT_SHAVED))
			if(HAS_TRAIT(original, trait))
				ADD_TRAIT(appearance_target, trait, INNATE_TRAIT)
		appearance_target.eye_color_heterochromatic = original.eye_color_heterochromatic
		target_initial_identity = appearance_target.dna.unique_identity
		target_initial_features = appearance_target.dna.unique_features
		appearance_target.updateappearance(mutcolor_update = TRUE)
	var/mob/living/carbon/human/subject = appearance_target
	if(portrait_appearance != subject.appearance || portrait_height != subject.mob_height)
		subject.apply_height(subject, ENTIRE_BODY)
		portrait_appearance = subject.appearance
		portrait_height = subject.mob_height
		var/mutable_appearance/portrait = new(subject.appearance)
		portrait.dir = appearance_direction
		portrait.transform = null
		portrait.pixel_x = 0
		portrait.pixel_y = 0
		appearance_portrait = icon2base64(render_appearance_portrait(portrait, subject))

	var/list/appearance_data = list(
		"subject_ref" = REF(scanner_occupant),
		"target_ref" = REF(appearance_target),
		"portrait" = appearance_portrait,
		"icon_source" = "asset",
		PREFERENCE_CATEGORY_FEATURES = list(),
		PREFERENCE_CATEGORY_SECONDARY_FEATURES = list(),
		PREFERENCE_CATEGORY_SUPPLEMENTAL_FEATURES = list(),
	)
	var/list/current_values = read_target_appearance_values()
	var/datum/preferences/dna_appearance/snapshot = new(current_values, scanner_occupant)
	// The catalog entries are immutable and shared between consoles.
	var/static/list/catalog_cache = list()
	var/list/catalog = list()
	for(var/preference_type in current_values)
		var/datum/preference/preference = GLOB.preference_entries[preference_type]
		var/value = current_values[preference_type]
		if(isnull(value) || !appearance_block(preference) || !preference.is_accessible(snapshot))
			continue

		var/category = preference.type == /datum/preference/choiced/gender ? PREFERENCE_CATEGORY_SECONDARY_FEATURES : preference.category
		appearance_data[category][preference.savefile_key] = preference.serialize(value)
		if(isnull(catalog_cache[preference.savefile_key]))
			var/list/entry = preference.compile_constant_data() || list()
			entry["kind"] = istype(preference, /datum/preference/color) ? "color" : "choice"
			if(preference.type == /datum/preference/choiced/gender)
				entry["name"] = "Пол"
				entry["choices"] = list(MALE, FEMALE)
				entry["display_names"] = list(MALE = "Мужской", FEMALE = "Женский")
			catalog_cache[preference.savefile_key] = entry
		catalog[preference.savefile_key] = catalog_cache[preference.savefile_key]
	qdel(snapshot)
	appearance_data["catalog"] = catalog
	return appearance_data

/// Decode the draft without building a catalog or rendering a portrait.
/obj/machinery/computer/dna_console/proc/read_target_appearance_values()
	var/static/list/appearance_categories = list(
		PREFERENCE_CATEGORY_FEATURES,
		PREFERENCE_CATEGORY_SECONDARY_FEATURES,
		PREFERENCE_CATEGORY_SUPPLEMENTAL_FEATURES,
	)
	var/mob/living/carbon/human/dummy/subject = appearance_target
	var/obj/item/bodypart/head/subject_head = subject.get_bodypart(BODY_ZONE_HEAD)
	var/list/current_values = list(
		/datum/preference/choiced/gender = (subject.dna.species.sexes && !HAS_TRAIT(scanner_occupant, TRAIT_AGENDER)) ? subject.gender : null,
		/datum/preference/choiced/hairstyle = subject_head?.hairstyle,
		/datum/preference/color/hair_color = subject_head?.hair_color,
		/datum/preference/choiced/facial_hairstyle = subject_head?.facial_hairstyle,
		/datum/preference/color/facial_hair_color = subject_head?.facial_hair_color,
		/datum/preference/color/eye_color = subject.eye_color_left,
		/datum/preference/color/heterochromatic = subject.eye_color_heterochromatic ? subject.eye_color_right : null,
		/datum/preference/choiced/skin_tone = subject.skin_tone,
		/datum/preference/choiced/body_type = subject.dna.species.sexes ? subject.physique : null,
		/datum/preference/choiced/hair_gradient = subject_head?.get_hair_gradient_style(GRADIENT_HAIR_KEY),
		/datum/preference/choiced/facial_hair_gradient = subject_head?.get_hair_gradient_style(GRADIENT_FACIAL_HAIR_KEY),
		/datum/preference/color/mutant_color = (TRAIT_FIXED_MUTANT_COLORS in subject.dna.species.inherent_traits) ? null : subject.dna.features[FEATURE_MUTANT_COLOR],
		/datum/preference/color/fish_tail_color = subject.dna.features[FEATURE_TAIL_FISH_COLOR],
		/datum/preference/choiced/lizard_legs = subject.dna.features[FEATURE_LEGS],
	)
	if(current_values[/datum/preference/choiced/hair_gradient] != SPRITE_ACCESSORY_NONE)
		current_values[/datum/preference/color/hair_gradient] = subject_head?.get_hair_gradient_color(GRADIENT_HAIR_KEY)
	if(current_values[/datum/preference/choiced/facial_hair_gradient] != SPRITE_ACCESSORY_NONE)
		current_values[/datum/preference/color/facial_hair_gradient] = subject_head?.get_hair_gradient_color(GRADIENT_FACIAL_HAIR_KEY)
	var/datum/preference/choiced/mob_height/height_preference = GLOB.preference_entries[/datum/preference/choiced/mob_height]
	for(var/height_choice in height_preference.height_to_actual)
		if(height_preference.height_to_actual[height_choice] == subject.mob_height)
			current_values[/datum/preference/choiced/mob_height] = height_choice
			break

	for(var/preference_type in GLOB.preference_entries)
		var/datum/preference/preference = GLOB.preference_entries[preference_type]
		if(!(preference.category in appearance_categories) && preference.type != /datum/preference/choiced/gender)
			continue

		var/value = current_values[preference_type]
		if(preference.type == /datum/preference/choiced/ethereal_color)
			value = subject.dna.features[FEATURE_MUTANT_COLOR]
			for(var/color_name in GLOB.color_list_ethereal)
				if(LOWER_TEXT(GLOB.color_list_ethereal[color_name]) == LOWER_TEXT(value))
					value = color_name
					break
		else if(istype(preference, /datum/preference/choiced/species_feature))
			var/datum/preference/choiced/species_feature/feature = preference
			value = subject.dna.features[feature.feature_key]
			if(isnull(value) && feature.relevant_body_markings)
				value = subject.dna.species.body_markings[feature.relevant_body_markings]
			if(isnull(value) && feature.relevant_organ)
				value = subject.dna.species.mutant_organs[feature.relevant_organ]
		else if(!(preference_type in current_values))
			value = subject.dna.features[preference.savefile_key]
			if(isnull(value) && istype(preference, /datum/preference/color) && preference.relevant_body_markings)
				value = subject.dna.features[preference.relevant_body_markings::dna_color_feature_key]
		current_values[preference_type] = value

	if(isnull(target_initial_values))
		target_initial_values = current_values.Copy()
	return current_values

/// Reject delayed UI actions when the scan, subject or draft has changed.
/obj/machinery/computer/dna_console/proc/matches_appearance_target(list/params)
	return can_modify_occupant() && ishuman(scanner_occupant) && appearance_target \
		&& appearance_subject?.resolve() == scanner_occupant \
		&& appearance_target.dna.species.type == scanner_occupant.dna.species.type \
		&& params["subject_ref"] == REF(scanner_occupant) && params["target_ref"] == REF(appearance_target)

/// Bake the dummy's height displacement maps, which getFlatIcon does not render, into its cached PNG.
/obj/machinery/computer/dna_console/proc/render_appearance_portrait(mutable_appearance/portrait, mob/living/carbon/human/dummy/subject)
	var/icon/flat = getFlatIcon(portrait, no_anim = TRUE)
	if(subject.mob_height == HUMAN_HEIGHT_MEDIUM)
		return flat
	for(var/list/height_filter as anything in subject.filter_data)
		if(height_filter["type"] != "displace" || !height_filter["icon"])
			continue
		var/icon/mask = height_filter["icon"]
		var/width = flat.Width()
		var/height = flat.Height()
		var/mask_width = mask.Width()
		var/mask_height = mask.Height()
		var/icon/displaced = icon('icons/blanks/32x32.dmi', "nothing")
		displaced.Crop(1, 1, width, height)
		var/mask_x_offset = round((width - mask_width) / 2)
		var/mask_y_offset = round((height - mask_height) / 2)
		for(var/x in 1 to width)
			for(var/y in 1 to height)
				var/source_x = x
				var/source_y = y
				var/mask_x = x - mask_x_offset
				var/mask_y = y - mask_y_offset
				var/mask_color
				if(mask_x >= 1 && mask_x <= mask_width && mask_y >= 1 && mask_y <= mask_height)
					mask_color = mask.GetPixel(mask_x, mask_y)
				if(mask_color)
					var/list/channels = rgb2num(mask_color, COLORSPACE_RGB)
					if(length(channels) < 4 || channels[4])
						// Height masks contain neutral or fully displaced pixels, without interpolated offsets.
						source_x -= clamp(channels[1] - 128, -1, 1) * height_filter["size"]
						source_y -= clamp(channels[2] - 128, -1, 1) * height_filter["size"]
				if(source_x >= 1 && source_x <= width && source_y >= 1 && source_y <= height)
					var/pixel = flat.GetPixel(source_x, source_y)
					if(pixel)
						displaced.DrawBox(pixel, x, y, x, y)
		flat = displaced
	return flat

/// Validate editor input against the current draft, then modify only its encoded DNA block.
/obj/machinery/computer/dna_console/proc/set_target_appearance(list/params)
	if(genetic_damage_pulse_index || !matches_appearance_target(params))
		return FALSE
	if(!istext(params["preference"]) || !istext(params["value"]))
		return FALSE
	var/datum/preference/preference = GLOB.preference_entries_by_key[params["preference"]]
	if(!preference)
		return FALSE

	var/datum/dna_block/block = appearance_block(preference)
	if(!block)
		return FALSE
	var/list/current_values = read_target_appearance_values()
	var/current_value = current_values[preference.type]
	if(isnull(current_value))
		return FALSE
	if(preference.type == /datum/preference/choiced/gender && !(params["value"] in list(MALE, FEMALE)))
		return FALSE
	var/datum/preferences/dna_appearance/snapshot = new(current_values, scanner_occupant)
	if(!preference.is_accessible(snapshot) || !preference.is_valid(params["value"], snapshot))
		qdel(snapshot)
		return FALSE
	var/value = preference.deserialize(params["value"], snapshot)
	if(preference.serialize(value) == preference.serialize(current_value))
		qdel(snapshot)
		return TRUE
	if(preference.type == /datum/preference/color/heterochromatic)
		appearance_target.set_eye_color(appearance_target.eye_color_left, value)
	else
		preference.apply_to_human(appearance_target, value, snapshot)
	qdel(snapshot)
	var/is_identity = istype(block, /datum/dna_block/identity)
	var/old_hash = is_identity ? appearance_target.dna.unique_identity : appearance_target.dna.unique_features
	var/new_block = block.unique_block(appearance_target)
	var/restore_initial = (value == target_initial_values[preference.type])
	if(block.type == /datum/dna_block/identity/eye_colors)
		restore_initial = appearance_target.eye_color_left == target_initial_values[/datum/preference/color/eye_color] && appearance_target.eye_color_right == (target_initial_values[/datum/preference/color/heterochromatic] || target_initial_values[/datum/preference/color/eye_color])
	if(restore_initial)
		new_block = block.get_block(is_identity ? target_initial_identity : target_initial_features)
	if(is_identity)
		appearance_target.dna.unique_identity = block.modified_hash(old_hash, new_block)
	else
		appearance_target.dna.unique_features = block.modified_hash(old_hash, new_block)
	appearance_target.updateappearance(mutcolor_update = TRUE)
	return TRUE

/// Read-only adapter for character creation's accessibility rules, using the scanned body's values.
/datum/preferences/dna_appearance
	load_and_save = FALSE

/// Deliberately skip the client/savefile constructor: no player preferences are loaded or changed.
/datum/preferences/dna_appearance/New(list/values, mob/living/carbon/human/subject)
	value_cache = values.Copy()
	value_cache[/datum/preference/choiced/species] = subject.dna.species.type
	for(var/datum/quirk/quirk as anything in subject.quirks)
		all_quirks += quirk.name

/// Missing body values stay missing instead of loading or generating saved defaults.
/datum/preferences/dna_appearance/read_preference(preference_type)
	return value_cache[preference_type]

/// Describe the current scanner occupant, genetic buffers and appearance to TGUI.
/obj/machinery/computer/dna_console/ui_data(mob/user)
	var/list/data = list()

	data["view"] = tgui_view_state
	data["storage"] = list()

	// This block of code generates the huge data structure passed to the tgui
	// interface for displaying all the various bits of console/scanner data
	// Should all be very self-explanatory
	data["isScannerConnected"] = scanner_operational()
	if(data["isScannerConnected"])
		data["scannerOpen"] = connected_scanner.state_open
		data["scannerLocked"] = connected_scanner.locked
		data["pulseStrength"] = pulse_strength
		data["pulseDuration"] = pulse_duration
		data["stdDevStr"] = pulse_strength * GENETIC_DAMAGE_STRENGTH_MULTIPLIER
		switch(GENETIC_DAMAGE_ACCURACY_MULTIPLIER / (pulse_duration + (connected_scanner.precision_coeff ** 2))) //hardcoded values from a z-table for a normal distribution
			if(0 to 0.25)
				data["stdDevAcc"] = ">95 %"
			if(0.25 to 0.5)
				data["stdDevAcc"] = "68-95 %"
			if(0.5 to 0.75)
				data["stdDevAcc"] = "55-68 %"
			else
				data["stdDevAcc"] = "<38 %"

	var/can_modify = can_modify_occupant()
	data["isViableSubject"] = can_modify
	if(can_modify && ishuman(scanner_occupant))
		data["appearance"] = get_scanner_appearance()
	else
		clear_appearance_target()
		data["appearance"] = null
	data["targetUNI"] = appearance_target?.dna.unique_identity
	data["targetUF"] = appearance_target?.dna.unique_features
	if(can_modify)
		data["subjectRef"] = REF(scanner_occupant)
		data["subjectName"] = scanner_occupant.name
		if(scanner_occupant.transformation_timer)
			data["subjectStatus"] = STATUS_TRANSFORMING
		else
			data["subjectStatus"] = scanner_occupant.stat
		data["subjectHealth"] = scanner_occupant.health
		data["subjectEnzymes"] = scanner_occupant.dna.unique_enzymes
		data["isMonkey"] = HAS_TRAIT(scanner_occupant, TRAIT_LESSER_HUMANOID)
		data["subjectUNI"] = scanner_occupant.dna.unique_identity
		data["subjectUF"] = scanner_occupant.dna.unique_features
		data["storage"]["occupant"] = tgui_occupant_mutations

		var/datum/status_effect/genetic_damage/genetic_damage = scanner_occupant.has_status_effect(/datum/status_effect/genetic_damage)
		data["subjectDamage"] = genetic_damage ? round((genetic_damage.total_damage / genetic_damage.minimum_before_tox_damage) * 100, 0.1) : 0
	else
		data["subjectRef"] = null
		data["subjectName"] = null
		data["subjectUNI"] = null
		data["subjectUF"] = null
		data["subjectStatus"] = null
		data["subjectHealth"] = null
		data["subjectDamage"] = null
		data["subjectEnzymes"] = null
		data["storage"]["occupant"] = null

	data["hasDelayedAction"] = (delayed_action != null)
	data["isScrambleReady"] = is_scramble_ready
	data["isJokerReady"] = is_joker_ready
	data["isInjectorReady"] = is_injector_ready
	data["isCrisprReady"] = is_crispr_ready
	data["crisprCharges"] = crispr_charges
	data["scrambleSeconds"] = time_to_scramble
	data["jokerSeconds"] = time_to_joker
	data["injectorSeconds"] = time_to_injector
	data["isPulsing"] = genetic_damage_pulse_index > 0
	data["timeToPulse"] = max(0, CEILING((genetic_damage_pulse_timer - world.time) / (1 SECONDS), 1))
	data["geneticMakeupCooldown"] = COOLDOWN_TIMELEFT(src, enzyme_copy_timer) / 10

	if(diskette != null)
		data["hasDisk"] = TRUE
		data["diskCapacity"] = diskette.max_mutations - LAZYLEN(diskette.mutations)
		data["diskReadOnly"] = diskette.read_only
		//data["diskMutations"] = tgui_diskette_mutations
		data["storage"]["disk"] = tgui_diskette_mutations
		data["diskHasMakeup"] = (LAZYLEN(diskette.genetic_makeup_buffer) > 0)
		data["diskMakeupBuffer"] = diskette.genetic_makeup_buffer.Copy()
	else
		data["hasDisk"] = FALSE
		data["diskCapacity"] = 0
		data["diskReadOnly"] = TRUE
		//data["diskMutations"] = null
		data["storage"]["disk"] = null
		data["diskHasMakeup"] = FALSE
		data["diskMakeupBuffer"] = null

	//data["mutationStorage"] = tgui_console_mutations
	data["storage"]["console"] = tgui_console_mutations
	data["chromoStorage"] = tgui_console_chromosomes
	data["chromosomeCatalog"] = chromosome_display_catalog()
	data["makeupCapacity"] = NUMBER_OF_BUFFERS
	data["makeupStorage"] = tgui_genetic_makeup

	//data["advInjectors"] = tgui_advinjector_mutations
	data["storage"]["injector"] = tgui_advinjector_mutations
	data["maxAdvInjectors"] = max_injector_selections

	data["heldScannerBuffer"] = null
	for(var/obj/item/sequence_scanner/scanner as anything in user.get_held_items_of_type(/obj/item/sequence_scanner)) //We got one or more scanners in our hands, lets get the data from them.
		if(!LAZYLEN(scanner.buffer))
			continue
		var/list/scanner_data = list()
		for(var/mutation_type in scanner.buffer)
			var/datum/mutation/mutation = GET_INITIALIZED_MUTATION(mutation_type)
			if(mutation)
				scanner_data[mutation.alias] = scanner.buffer[mutation_type]
		data["heldScannerBuffer"] = scanner_data

	return data

/obj/machinery/computer/dna_console/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	var/static/list/gene_letters = list("A", "T", "C", "G");
	var/static/gene_letter_count = length(gene_letters)

	. = ..()
	if(.)
		return

	. = TRUE

	add_fingerprint(usr)

	switch(action)
		if("rotate_appearance_target")
			if(!matches_appearance_target(params))
				return FALSE
			appearance_direction = turn(appearance_direction, -90)
			portrait_appearance = null
			return TRUE
		if("makeup_pulse_differences")
			if(genetic_damage_pulse_index)
				return FALSE
			if(!matches_appearance_target(params))
				return FALSE
			var/list/positions = list()
			for(var/type in list(GENETIC_DAMAGE_PULSE_UNIQUE_IDENTITY, GENETIC_DAMAGE_PULSE_UNIQUE_FEATURES))
				var/source = type == GENETIC_DAMAGE_PULSE_UNIQUE_IDENTITY ? scanner_occupant.dna.unique_identity : scanner_occupant.dna.unique_features
				var/target = type == GENETIC_DAMAGE_PULSE_UNIQUE_IDENTITY ? appearance_target.dna.unique_identity : appearance_target.dna.unique_features
				if(!length(source) || length(source) != length(target))
					return FALSE
				for(var/index in 1 to length(source))
					if(copytext(source, index, index + 1) != copytext(target, index, index + 1))
						positions += list(list("type" = type, "index" = index))
			if(!length(positions))
				return FALSE
			genetic_damage_pulse_queue = positions
			genetic_damage_pulse_subject = WEAKREF(scanner_occupant)
			genetic_damage_pulse_type = positions[1]["type"]
			genetic_damage_pulse_index = positions[1]["index"]
			genetic_damage_pulse_timer = world.time + pulse_duration SECONDS
			connected_scanner.use_energy(connected_scanner.active_power_usage * length(positions))
			begin_processing()
			return TRUE
		if("set_target_appearance")
			return set_target_appearance(params)
		// Connect this DNA Console to a nearby DNA Scanner
		// Usually only activate as an option if there is no connected scanner
		if("connect_scanner")
			connect_to_scanner()
			return

		// Toggle the door open/closed status on attached DNA Scanner
		if("toggle_door")
			// GUARD CHECK - Scanner still connected and operational?
			if(!scanner_operational())
				return

			connected_scanner.toggle_open(usr)
			return

		// Toggle the door bolts on the attached DNA Scanner
		if("toggle_lock")
			// GUARD CHECK - Scanner still connected and operational?
			if(!scanner_operational())
				return

			connected_scanner.locked = !connected_scanner.locked
			return

		// Scramble scanner occupant's DNA
		if("scramble_dna")
			// GUARD CHECK - Can we genetically modify the occupant? Includes scanner
			//  operational guard checks.
			// GUARD CHECK - Is scramble DNA actually ready?
			if(!can_modify_occupant() || !(scramble_ready < world.time) || HAS_TRAIT(scanner_occupant, TRAIT_NO_DNA_SCRAMBLE))
				return

			scanner_occupant.dna.remove_all_mutations()
			scanner_occupant.dna.generate_dna_blocks()
			scramble_ready = world.time + SCRAMBLE_TIMEOUT
			to_chat(usr,span_notice("Создан новый набор генов."))
			scanner_occupant.apply_status_effect(/datum/status_effect/genetic_damage, GENETIC_DAMAGE_STRENGTH_MULTIPLIER*50/(connected_scanner.damage_coeff ** 2))
			if(connected_scanner)
				connected_scanner.use_energy(connected_scanner.active_power_usage)
			else
				use_energy(active_power_usage)
			return

		// Check whether a specific mutation is eligible for discovery within the
		//  scanner occupant
		// This is additionally done when a mutation's tab is selected in the tgui
		//  interface. This is because some mutations, such as Monkified on monkeys,
		//  are infact completed by default but not yet discovered. Likewise, all
		//  mutations can have their sequence completed while Monkified is still an
		//  active mutation and thus won't immediately be discovered but could be
		//  discovered when Monkified is removed
		// ---------------------------------------------------------------------- //
		// params["alias"] - Alias of a mutation. The alias is the "hidden" name of
		//                   the mutation, for example "Mutation 5" or "Mutation 33"
		if("check_discovery")
			// GUARD CHECK - Can we genetically modify the occupant? Includes scanner
			//  operational guard checks.
			if(!can_modify_occupant())
				return

			// GUARD CHECK - Have we somehow cheekily swapped occupants? This is
			//  unexpected.
			if(!(scanner_occupant == connected_scanner.occupant))
				return

			check_discovery(params["alias"])
			return

		// Check all mutations of the occupant and check if any are discovered.
		// This is called when the Genetic Sequencer is selected. It'll do things
		//  like immediately discover Monkified without needing to click through
		//  the mutation tabs and handle cases where mutations are solved but not
		//  discovered due to the Monkified mutation being active then removed.
		if("all_check_discovery")
			// GUARD CHECK - Can we genetically modify the occupant? Includes scanner
			//  operational guard checks.
			if(!can_modify_occupant())
				return

			// GUARD CHECK - Have we somehow cheekily swapped occupants? This is
			//  unexpected.
			if(!(scanner_occupant == connected_scanner.occupant))
				return

			// Go over all standard mutations and check if they've been discovered.
			for(var/mutation_type in scanner_occupant.dna.mutation_index)
				var/datum/mutation/HM = GET_INITIALIZED_MUTATION(mutation_type)
				check_discovery(HM.alias)

			return

		// Set a gene in a mutation's genetic sequence. Will also check for mutations
		//  discovery as part of the process.
		// ---------------------------------------------------------------------- //
		// params["alias"] - Alias of a mutation. The alias is the "hidden" name of
		//  the mutation, for example "Mutation 5" or "Mutation 33"
		// params["pulseAction"] - The action to perform on this gene.
		// params["pos"] - The BYOND index of the letter in the gene sequence to be
		//  changed.
		if("pulse_gene")
			// GUARD CHECK - Can we genetically modify the occupant? Includes scanner
			//  operational guard checks.
			if(!can_modify_occupant())
				return

			// GUARD CHECK - Have we somehow cheekily swapped occupants? This is
			//  unexpected.
			if(!(scanner_occupant == connected_scanner.occupant))
				return

			// GUARD CHECK - Is the occupant currently undergoing some form of
			//  transformation? If so, we don't want to be pulsing genes.
			if(scanner_occupant.transformation_timer)
				to_chat(usr,span_warning("Облучение гена отменено: подопытный трансформируется."))
				return

			// Resolve mutation's BYOND path from the alias
			var/alias = params["alias"]
			var/path = GET_MUTATION_TYPE_FROM_ALIAS(alias)

			// Make sure the occupant still has this mutation
			if(!(path in scanner_occupant.dna.mutation_index))
				return

			// Resolve BYOND path to genome sequence of scanner occupant
			var/sequence = GET_GENE_STRING(path, scanner_occupant.dna)

			var/newgene
			var/pulse_action = params["pulseAction"]
			var/genepos = text2num(params["pos"])

			if(genepos > length(sequence))
				CRASH("Unexpected input for \[\"pos\"\] param sent to [type] tgui interface. Consult tgui logs for error.")

			switch(pulse_action)
				// X out the gene.
				if(CLEAR_GENE)
					newgene = "X"
					var/defaultseq = scanner_occupant.dna.default_mutation_genes[path]
					scanner_occupant.dna.default_mutation_genes[path] = copytext(defaultseq, 1, genepos) + "X" + copytext(defaultseq, genepos + 1)
				// Either try to apply a joker if selected in the interface, or iterate the next gene.
				if(NEXT_GENE)
					if((tgui_view_state["jokerActive"]) && (joker_ready < world.time))
						var/truegenes = GET_SEQUENCE(path)
						newgene = truegenes[genepos]
						joker_ready = world.time + JOKER_TIMEOUT - (JOKER_UPGRADE * (connected_scanner.precision_coeff-1))
						tgui_view_state["jokerActive"] = FALSE
					else
						var/current_letter = gene_letters.Find(sequence[genepos])
						newgene = (current_letter == gene_letter_count) ? gene_letters[1] : gene_letters[current_letter + 1]
				// Iterate previous gene.
				if(PREV_GENE)
					var/current_letter = gene_letters.Find(sequence[genepos]) || 1
					newgene = (current_letter == 1) ? gene_letters[gene_letter_count] : gene_letters[current_letter - 1]
				// Unknown input.
				else
					CRASH("Unexpected input for \[\"pulseAction\"\] param sent to [type] tgui interface. Consult tgui logs for error.")

			// Copy genome to scanner occupant and do some basic mutation checks as
			//  we've increased the occupant genetic damage
			scanner_occupant.dna.mutation_index[path] = copytext(sequence, 1, genepos) + newgene + copytext(sequence, genepos + 1)
			scanner_occupant.apply_status_effect(/datum/status_effect/genetic_damage, GENETIC_DAMAGE_STRENGTH_MULTIPLIER/connected_scanner.damage_coeff)
			scanner_occupant.domutcheck()

			// GUARD CHECK - Modifying genetics can lead to edge cases where the
			//  scanner occupant is qdel'd and replaced with a different entity.
			//  Examples of this include adding/removing the Monkified mutation which
			//  qdels the previous entity and creates a brand new one in its place.
			// We should redo all of our occupant modification checks again, although
			//  it is less than ideal.
			if(!can_modify_occupant())
				return

			// Check if we cracked a mutation
			check_discovery(alias)
			if(connected_scanner)
				connected_scanner.use_energy(connected_scanner.active_power_usage)
			else
				use_energy(active_power_usage)
			return

		// Apply a chromosome to a specific mutation.
		// ---------------------------------------------------------------------- //
		// params["mutref"] - ATOM Ref of specific mutation to apply the chromo to
		// params["chromo"] - Name of the chromosome to apply to the mutation
		if("apply_chromo")
			// GUARD CHECK - Can we genetically modify the occupant? Includes scanner
			//  operational guard checks.
			if(!can_modify_occupant())
				return

			// GUARD CHECK - Have we somehow cheekily swapped occupants? This is
			//  unexpected.
			if(!(scanner_occupant == connected_scanner.occupant))
				return

			var/bref = params["mutref"]

			// GUARD CHECK - Only search occupant for this specific ref, since your
			//  can only apply chromosomes to mutations occupants.
			var/datum/mutation/mutation = get_mut_by_ref(bref, SEARCH_OCCUPANT)

			// GUARD CHECK - This should not be possible. Unexpected result
			if(!mutation)
				return

			// Look through our stored chromos and compare names to find a
			// stored chromo we can apply.
			for(var/obj/item/chromosome/chromosome in stored_chromosomes)
				if(chromosome.can_apply(mutation) && (chromosome.name == params["chromo"]))
					stored_chromosomes -= mutation
					chromosome.apply(mutation)
			if(connected_scanner)
				connected_scanner.use_energy(connected_scanner.active_power_usage)
			else
				use_energy(active_power_usage)
			return

		// Attempt overwriting Base DNA : The pairs are instead the top row vs the top row of the new code.
		// So AA means the AT pair stays the same, AT means AT becomes TA. This requires both knowing the
		// solved full DNA of the subject mutation and the full DNA of the replacement genes. Applies probable disease
		// of probable strengths as well. If you mess it up, you might end up getting undesirable genes, including
		// unstable DNA. This could lead to permanent monkey. When you get it right, some will be swapped out, on a
		// probability scale.
		// ---------------------------------------------------------------------- //
		// params["mutref"] - ATOM Ref of specific mutation to swap out
		// params["source"] - The source the request came from.
		// Expected results:
		//   "occupant" - From genetic sequencer
		//   "console" - From DNA Console storage
		//   "disk" - From inserted diskette
		if("crispr")
			// GUARD CHECK - Can we genetically modify the occupant? Includes scanner
			//  operational guard checks.
			if(!can_modify_occupant())
				return

			// GUARD CHECK - Have we somehow cheekily swapped occupants? This is
			//  unexpected.
			if(scanner_occupant != connected_scanner.occupant)
				return

			//GUARD CHECK
			//Make sure there's charges available.
			if(crispr_charges < 1)
				return
			var/search_flags = 0

			// Only continue if applying to occupant - all replacements in-vitro.
			switch(params["source"])
				if("occupant")
					if(can_modify_occupant())
						search_flags |= SEARCH_OCCUPANT
				if("console")
					search_flags |= SEARCH_STORED
					return
				if("disk")
					search_flags |= SEARCH_DISKETTE
					return

			//Currently selected mutation
			var/bref = params["mutref"]

			//Valid gene-pairs
			var/at_str = "AT"
			var/cg_str = "CG"

			// GUARD CHECK - Only search occupant for this specific ref, since you
			//  can only CRISPR existing mutations in a target
			var/datum/mutation/target_mutation = get_mut_by_ref(bref, search_flags)

			// Prompt for modifier string
			var/new_sequence_input = tgui_input_text(usr, "Введите новую последовательность", "Замена врождённого гена", max_length = 32, encode = FALSE)
			// Drop out if the string is the wrong length
			if(length(new_sequence_input) != 32)
				return

			//Generate the original and new gene sequences from the CRISPR string
			//vars to hold the 2 sequences
			var/old_sequence
			var/new_sequence

			//Unzip the modification string
			for(var/i = 1 to length(new_sequence_input))
				var/char = new_sequence_input[i]
				var/pair_str
				var/new_pair
				//figure out which pair type the character belongs to
				pair_str = ((at_str[1] == char || at_str[2] == char) ? at_str : ((cg_str[1] == char || cg_str[2] == char) ? cg_str : null))
				//Valid pair from character
				new_pair = (pair_str ? char + (pair_str[1] == char ? pair_str[2] : pair_str[1]) : null)
				// every second letter in the sequence represents a valid pair of the new sequence, otherwise it belongs to old
				if(new_pair)
					if(i%2 == 0)
						new_sequence+=new_pair
					else
						old_sequence+=new_pair
				else
					return //drop out, no pair

			//decrement CRISPR charge
			crispr_charges--

			//Apply sequence
			if(new_sequence)
				//to hold the found mutation, if found
				var/datum/mutation/matched_mutation = null
				//Go through all sequences for matching gene, and set the mutation
				for (var/M in subtypesof(/datum/mutation))
					var/true_sequence = GET_SEQUENCE(M)
					if (new_sequence == true_sequence)
						matched_mutation = M
				//First check is for the more-likely, weaker random virus. Second is for a tougher one. There's a chance both checks fail and you get nothing.
				//This change was to bring it more in line with what I originally imagined, that the virus risk was from the virus misbehaving somehow - it
				//should be a "sometimes" thing, not an "always" thing, but risky enough to force the need for precautions to isolate the subject
				if(prob(60))
					var/datum/disease/advance/random/random_disease = new /datum/disease/advance/random(2,2)
					scanner_occupant.ContactContractDisease(random_disease)
				else if (prob(30))
					var/datum/disease/advance/random/random_disease = new /datum/disease/advance/random(3,4)
					scanner_occupant.ContactContractDisease(random_disease)
				//Instantiate list to hold resulting mutation_index
				var/mutation_data[0]
				//Start with the bad mutation, overwrite with the desired mutation if it passes the check
				//assures BAD END is the natural state if things go wrong
				//I think this should be like with viruses, probability cascade or switch/case on random?
				var/result_mutation = /datum/mutation/acidflesh
				//If we found the replacement mutation
				if(matched_mutation)
					//and the old sequence matches the real sequence of the old mutation
					if(old_sequence == GET_SEQUENCE(target_mutation.type))
						//Set the replacement mutation to the desired mutation
						result_mutation = matched_mutation
				//Remove the current active mutations - let's say doing this triggers DNA repair or something
				//This is admittedly because I couldn't figure out how to only remove the targeted mutation
				//Not touching MUTATION_SOURCE_MUTATOR will hopefully leave the added mutations alone
				scanner_occupant.dna.remove_all_mutations(list(MUTATION_SOURCE_ACTIVATED))
				//Add the resulting mutation to the active mutations
				scanner_occupant.dna.add_mutation(result_mutation, MUTATION_SOURCE_ACTIVATED)
				//Rebuild the mutation_index into mutation_data, replacing the sequence entry with the solved
				//entry for the result mutation
				for(var/mutation_type in scanner_occupant.dna.mutation_index)
					if(mutation_type == target_mutation.type)
						mutation_data[result_mutation] = new_sequence
					else
						mutation_data[mutation_type]=scanner_occupant.dna.mutation_index[mutation_type]
				//Overwrite the mutation_index list with the rebuild mutation_data
				scanner_occupant.dna.mutation_index = mutation_data
				//Not sure what this does but it seems to be a sanity check and this needs a sanity check
				scanner_occupant.domutcheck()

			if(connected_scanner)
				connected_scanner.use_energy(connected_scanner.active_power_usage)
			else
				use_energy(active_power_usage)

			return


		// Print any type of standard injector, limited right now to activators that
		//  activate a dormant mutation and mutators that forcibly create a new
		//  MUTATION_SOURCE_MUTATOR mutation
		// ---------------------------------------------------------------------- //
		// params["mutref"] - ATOM Ref of specific mutation to create an injector of
		// params["is_activator"] - Is this an "Activator" style injector, also
		//  referred to as a "Research" type. Expects a string with 0 or 1, which
		//  then gets converted to a number.
		// params["source"] - The source the request came from.
		// Expected results:
		//   "occupant" - From genetic sequencer
		//   "console" - From DNA Console storage
		//   "disk" - From inserted diskette
		if("print_injector")
			// Because printing mutators and activators share a bunch of code,
			//  it makes sense to keep them both together and set unique vars
			//  later in the code

			// As a side note, because mutations can contain unique metadata,
			//  this system uses BYOND Atom Refs to safely and accurately
			//  identify mutations from big ol' lists

			// GUARD CHECK - Is the injector actually ready?
			if(world.time < injector_ready)
				return

			var/search_flags = 0

			switch(params["source"])
				if("occupant")
					// GUARD CHECK - Make sure we can modify the occupant before we
					//  attempt to search them for any given mutation refs. This could
					//  lead to no search flags being passed to get_mut_by_ref and this
					//  is intended functionality to prevent any cheese or abuse
					if(can_modify_occupant())
						search_flags |= SEARCH_OCCUPANT
				if("console")
					search_flags |= SEARCH_STORED
				if("disk")
					search_flags |= SEARCH_DISKETTE

			var/bref = params["mutref"]
			var/datum/mutation/mutation = get_mut_by_ref(bref, search_flags)

			// GUARD CHECK - This should not be possible. Unexpected result
			if(!mutation)
				return

			if(length(mutation.sources) && get_mutation_class(mutation) == SCANNER_MUTATION_CLASS_OTHER)
				say("Ошибка: аномальную мутацию нельзя записать в инъектор.")
				return

			// Create a new DNA Injector and add the appropriate mutations to it
			var/obj/item/dnainjector/activator/injector = new /obj/item/dnainjector/activator(loc)
			LAZYADD(injector.add_mutations, mutation.make_copy())

			var/is_activator = text2num(params["is_activator"])

			// Activators are also called "research" injectors and are used to create
			//  chromosomes by recycling at the DNA Console
			if(is_activator)
				injector.name = "инъектор-активатор «[mutation_display_name(mutation.name)]»"
				injector.research = TRUE
				// If there's an operational connected scanner, we can use its upgrades
				//  to improve our injector's genetic damage generation
				var/cd_reduction_mult = 1 + ACTIVATOR_COOLDOWN_MULTIPLIER
				var/base_cd_time = max(MIN_ACTIVATOR_TIMEOUT, abs(mutation.instability) SECONDS)

				if(scanner_operational())
					injector.damage_coeff = connected_scanner.damage_coeff * 4
					// T1: 1.25 - 0.25: 1: 100%
					// T4: 1.25 - 1: 0.25 = 25%
					// 25% reduction per tier
					cd_reduction_mult -= ACTIVATOR_COOLDOWN_MULTIPLIER * (connected_scanner.precision_coeff)

				injector_ready = world.time + (base_cd_time * cd_reduction_mult)
			else
				injector.name = "инъектор-мутатор «[mutation_display_name(mutation.name)]»"
				injector.force_mutate = TRUE
				// If there's an operational connected scanner, we can use its upgrades
				//  to improve our injector's genetic damage generation
				var/cd_reduction_mult = 1 + INJECTOR_COOLDOWN_MULTIPLIER
				var/base_cd_time = max(MIN_INJECTOR_TIMEOUT, abs(mutation.instability) * 1 SECONDS)

				if(scanner_operational())
					injector.damage_coeff = connected_scanner.damage_coeff * 4
					// T1: 1.15 - 0.15: 1: 100%
					// T4: 1.15 - 0.60: 0.55: 55%
					// 15% reduction per tier
					cd_reduction_mult -= (INJECTOR_COOLDOWN_MULTIPLIER * connected_scanner.precision_coeff)

				injector_ready = world.time + (base_cd_time * cd_reduction_mult)
			if(connected_scanner)
				connected_scanner.use_energy(connected_scanner.active_power_usage)
			else
				use_energy(active_power_usage)
			return

		// Save a mutation to the console's storage buffer.
		// ---------------------------------------------------------------------- //
		// params["mutref"] - ATOM Ref of specific mutation to store
		// params["source"] - The source the request came from.
		// Expected results:
		//   "occupant" - From genetic sequencer
		//   "disk" - From inserted diskette
		if("save_console")
			var/search_flags = 0

			switch(params["source"])
				if("occupant")
					// GUARD CHECK - Make sure we can modify the occupant before we
					//  attempt to search them for any given mutation refs. This could
					//  lead to no search flags being passed to get_mut_by_ref and this
					//  is intended functionality to prevent any cheese or abuse
					if(can_modify_occupant())
						search_flags |= SEARCH_OCCUPANT
				if("disk")
					search_flags |= SEARCH_DISKETTE

			var/bref = params["mutref"]
			var/datum/mutation/mutation = get_mut_by_ref(bref, search_flags)

			// GUARD CHECK - This should not be possible. Unexpected result
			if(!mutation)
				return

			// Saving temporary or unobtainable mutations leads to gratuitous abuse
			if(length(mutation.sources) && get_mutation_class(mutation) == SCANNER_MUTATION_CLASS_OTHER)
				say("Ошибка: аномальную мутацию нельзя сохранить.")
				return

			var/datum/mutation/stored = mutation.make_copy()
			stored_mutations += stored
			to_chat(usr,span_notice("Мутация сохранена в консоль."))
			return

		// Save a mutation to the diskette's storage buffer.
		// ---------------------------------------------------------------------- //
		// params["mutref"] - ATOM Ref of specific mutation to store
		// params["source"] - The source the request came from
		// Expected results:
		//   "occupant" - From genetic sequencer
		//   "console" - From DNA Console storage
		if("save_disk")
			// GUARD CHECK - This code shouldn't even be callable without a diskette
			//  inserted. Unexpected result
			if(!diskette)
				return

			// GUARD CHECK - Make sure the disk is not full
			if(LAZYLEN(diskette.mutations) >= diskette.max_mutations)
				to_chat(usr,span_warning("На диске нет свободного места."))
				return

			// GUARD CHECK - Make sure the disk isn't set to read only, as we're
			//  attempting to write to it
			if(diskette.read_only)
				to_chat(usr,span_warning("Диск защищён от записи."))
				return

			var/search_flags = 0

			switch(params["source"])
				if("occupant")
					// GUARD CHECK - Make sure we can modify the occupant before we
					//  attempt to search them for any given mutation refs. This could
					//  lead to no search flags being passed to get_mut_by_ref and this
					//  is intended functionality to prevent any cheese or abuse
					if(can_modify_occupant())
						search_flags |= SEARCH_OCCUPANT
				if("console")
					search_flags |= SEARCH_STORED

			var/bref = params["mutref"]
			var/datum/mutation/original = get_mut_by_ref(bref, search_flags)

			// GUARD CHECK - This should not be possible. Unexpected result
			if(!original)
				return

			if(length(original.sources) && get_mutation_class(original) == SCANNER_MUTATION_CLASS_OTHER)
				say("Ошибка: аномальную мутацию нельзя сохранить.")
				return

			diskette.mutations += original.make_copy()
			to_chat(usr,span_notice("Мутация записана на диск."))
			return

		// Completely removes a MUTATION_SOURCE_MUTATOR mutation or mutation with corrupt gene
		//  sequence from the scanner occupant
		// ---------------------------------------------------------------------- //
		// params["mutref"] - ATOM Ref of specific mutation to nullify
		if("nullify")
			// GUARD CHECK - Can we genetically modify the occupant? Includes scanner
			//  operational guard checks.
			if(!can_modify_occupant())
				return

			var/bref = params["mutref"]
			var/datum/mutation/mutation = get_mut_by_ref(bref, SEARCH_OCCUPANT)

			// GUARD CHECK - This should not be possible. Unexpected result
			if(!mutation)
				return

			// GUARD CHECK - Nullify should only be used on scrambled or "extra"
			//  mutations.
			if(!mutation.scrambled && !(MUTATION_SOURCE_MUTATOR in mutation.sources))
				return

			var/list/types_to_remove = list(MUTATION_SOURCE_MUTATOR)
			if(mutation.scrambled)
				types_to_remove += MUTATION_SOURCE_ACTIVATED
			scanner_occupant.dna.remove_mutation(mutation.type, types_to_remove)
			if(!QDELETED(mutation))
				mutation.scrambled = FALSE
			return

		// Deletes saved mutation from console buffer.
		// ---------------------------------------------------------------------- //
		// params["mutref"] - ATOM Ref of specific mutation to delete
		if("delete_console_mut")
			var/bref = params["mutref"]
			var/datum/mutation/HM = get_mut_by_ref(bref, SEARCH_STORED)

			if(HM)
				stored_mutations.Remove(HM)
				qdel(HM)

			return

		// Deletes saved mutation from disk buffer.
		// ---------------------------------------------------------------------- //
		// params["mutref"] - ATOM Ref of specific mutation to delete
		if("delete_disk_mut")
			// GUARD CHECK - This code shouldn't even be callable without a diskette
			//  inserted. Unexpected result
			if(!diskette)
				return

			// GUARD CHECK - Make sure the disk isn't set to read only, as we're
			//  attempting to write to it (via deletion)
			if(diskette.read_only)
				to_chat(usr,span_warning("Диск защищён от записи."))
				return

			var/bref = params["mutref"]
			var/datum/mutation/HM = get_mut_by_ref(bref, SEARCH_DISKETTE)

			if(HM)
				diskette.mutations.Remove(HM)
				qdel(HM)

			return

		// Ejects a stored chromosome from the DNA Console
		// ---------------------------------------------------------------------- //
		// params["chromo"] - Text string of the chromosome name
		if("eject_chromo")
			var/chromname = params["chromo"]

			for(var/obj/item/chromosome/CM in stored_chromosomes)
				if(chromname == CM.name)
					CM.forceMove(drop_location())
					adjust_item_drop_location(CM)
					stored_chromosomes -= CM
					return

			return

		// Combines two mutations from the console to try and create a new mutation
		// ---------------------------------------------------------------------- //
		// params["firstref"] - ATOM Ref of first mutation for combination
		// params["secondref"] - ATOM Ref of second mutation for combination
		//  mutation
		if("combine_console")
			// GUARD CHECK - We're running a research-type operation. If, for some
			//  reason, somehow the DNA Console has been disconnected from the research
			//  network - Or was never in it to begin with - don't proceed
			if(!stored_research)
				return

			var/first_bref = params["firstref"]
			var/second_bref = params["secondref"]

			// GUARD CHECK - Find the source and destination mutations on the console
			// and make sure they actually exist.
			var/datum/mutation/source_mut = get_mut_by_ref(first_bref, SEARCH_STORED | SEARCH_DISKETTE)
			if(!source_mut)
				return

			var/datum/mutation/dest_mut = get_mut_by_ref(second_bref, SEARCH_STORED | SEARCH_DISKETTE)
			if(!dest_mut)
				return

			// Attempt to mix the two mutations to get a new type
			var/result_path = get_mixed_mutation(source_mut.type, dest_mut.type)

			if(!result_path)
				return

			// If we got a new type, add it to our storage
			stored_mutations += new result_path()
			to_chat(usr, span_boldnotice("Новая мутация сохранена в консоль."))

			// If it's already discovered, end here. Otherwise, add it to the list of
			//  discovered mutations.
			// We've already checked for stored_research earlier
			if(result_path in stored_research.discovered_mutations)
				return

			var/datum/mutation/HM = GET_INITIALIZED_MUTATION(result_path)
			stored_research.discovered_mutations += result_path
			say("Получена мутация: [mutation_display_name(HM.name)].")
			if(connected_scanner)
				connected_scanner.use_energy(connected_scanner.active_power_usage)
			else
				use_energy(active_power_usage)
			return

		// Combines two mutations from the disk to try and create a new mutation
		// ---------------------------------------------------------------------- //
		// params["firstref"] - ATOM Ref of first mutation for combination
		// params["secondref"] - ATOM Ref of second mutation for combination
		//  mutation
		if("combine_disk")
			// GUARD CHECK - This code shouldn't even be callable without a diskette
			//  inserted. Unexpected result
			if(!diskette)
				return

			// GUARD CHECK - Make sure the disk is not full.
			if(LAZYLEN(diskette.mutations) >= diskette.max_mutations)
				to_chat(usr,span_warning("На диске нет свободного места."))
				return

			// GUARD CHECK - Make sure the disk isn't set to read only, as we're
			//  attempting to write to it
			if(diskette.read_only)
				to_chat(usr,span_warning("Диск защищён от записи."))
				return

			// GUARD CHECK - We're running a research-type operation. If, for some
			// reason, somehow the DNA Console has been disconnected from the research
			// network - Or was never in it to begin with - don't proceed
			if(!stored_research)
				return

			var/first_bref = params["firstref"]
			var/second_bref = params["secondref"]

			// GUARD CHECK - Find the source and destination mutations on the console
			// and make sure they actually exist.
			var/datum/mutation/source_mut = get_mut_by_ref(first_bref, SEARCH_STORED | SEARCH_DISKETTE)
			if(!source_mut)
				return

			var/datum/mutation/dest_mut = get_mut_by_ref(second_bref, SEARCH_STORED | SEARCH_DISKETTE)
			if(!dest_mut)
				return

			// Attempt to mix the two mutations to get a new type
			var/result_path = get_mixed_mutation(source_mut.type, dest_mut.type)

			if(!result_path)
				return

			// If we got a new type, add it to our storage
			diskette.mutations += new result_path()
			to_chat(usr, span_boldnotice("Новая мутация записана на диск."))

			// If it's already discovered, end here. Otherwise, add it to the list of
			//  discovered mutations
			// We've already checked for stored_research earlier
			if(result_path in stored_research.discovered_mutations)
				return

			var/datum/mutation/HM = GET_INITIALIZED_MUTATION(result_path)
			stored_research.discovered_mutations += result_path
			say("Получена мутация: [mutation_display_name(HM.name)].")
			if(connected_scanner)
				connected_scanner.use_energy(connected_scanner.active_power_usage)
			else
				use_energy(active_power_usage)
			return

		// Sets the Genetic Makeup pulse strength.
		// ---------------------------------------------------------------------- //
		// params["val"] - New strength value as text string, converted to number
		//  later on in code
		if("set_pulse_strength")
			if(genetic_damage_pulse_index)
				return FALSE
			var/value = round(text2num(params["val"]))
			pulse_strength = WRAP(value, 1, GENETIC_DAMAGE_STRENGTH_MAX+1)
			return

		// Sets the Genetic Makeup pulse duration
		// ---------------------------------------------------------------------- //
		// params["val"] - New strength value as text string, converted to number
		//  later on in code
		if("set_pulse_duration")
			if(genetic_damage_pulse_index)
				return FALSE
			var/value = round(text2num(params["val"]))
			pulse_duration = WRAP(value, 1, GENETIC_DAMAGE_DURATION_MAX+1)
			return

		// Saves Genetic Makeup information to disk
		// ---------------------------------------------------------------------- //
		// params["index"] - The BYOND index of the console genetic makeup buffer to
		//  copy to disk
		if("save_makeup_disk")
			// GUARD CHECK - This code shouldn't even be callable without a diskette
			//  inserted. Unexpected result
			if(!diskette)
				return

			// GUARD CHECK - Make sure the disk isn't set to read only, as we're
			//  attempting to write to it
			if(diskette.read_only)
				to_chat(usr,span_warning("Диск защищён от записи."))
				return

			// Convert the index to a number and clamp within the array range
			var/buffer_index = text2num(params["index"])
			buffer_index = clamp(buffer_index, 1, NUMBER_OF_BUFFERS)

			var/list/buffer_slot = genetic_makeup_buffer[buffer_index]

			// GUARD CHECK - This should not be possible to activate on a buffer slot
			//  that doesn't have any genetic data. Unexpected result
			if(!istype(buffer_slot))
				return

			diskette.genetic_makeup_buffer = buffer_slot.Copy()
			return

		// Loads Genetic Makeup from disk to a console buffer
		// ---------------------------------------------------------------------- //
		// params["index"] - The BYOND index of the console genetic makeup buffer to
		//  copy to. Expected as text string, converted to number later
		if("load_makeup_disk")
			// GUARD CHECK - This code shouldn't even be callable without a diskette
			//  inserted. Unexpected result
			if(!diskette)
				return

			// GUARD CHECK - This should not be possible to activate on a diskette
			//  that doesn't have any genetic data. Unexpected result
			if(LAZYLEN(diskette.genetic_makeup_buffer) == 0)
				return

			// Convert the index to a number and clamp within the array range, then
			//  copy the data from the disk to that buffer
			var/buffer_index = text2num(params["index"])
			buffer_index = clamp(buffer_index, 1, NUMBER_OF_BUFFERS)
			genetic_makeup_buffer[buffer_index] = diskette.genetic_makeup_buffer.Copy()
			return

		// Deletes genetic makeup buffer from the inserted diskette
		if("del_makeup_disk")
			// GUARD CHECK - This code shouldn't even be callable without a diskette
			//  inserted. Unexpected result
			if(!diskette)
				return

			// GUARD CHECK - Make sure the disk isn't set to read only, as we're
			//  attempting to write (via deletion) to it
			if(diskette.read_only)
				to_chat(usr,span_warning("Диск защищён от записи."))
				return

			diskette.genetic_makeup_buffer.Cut()
			return

		// Saves the scanner occupant's genetic makeup to a given console buffer
		// ---------------------------------------------------------------------- //
		// params["index"] - The BYOND index of the console genetic makeup buffer to
		//  save the new genetic data to. Expected as text string, converted to
		//  number later
		if("save_makeup_console")
			// GUARD CHECK - Can we genetically modify the occupant? Includes scanner
			//  operational guard checks.
			if(!can_modify_occupant())
				return

			// Convert the index to a number and clamp within the array range, then
			//  copy the data from the disk to that buffer
			var/buffer_index = text2num(params["index"])
			buffer_index = clamp(buffer_index, 1, NUMBER_OF_BUFFERS)

			// Set the new information
			genetic_makeup_buffer[buffer_index] = list(
				"label"="Образец [buffer_index]: [scanner_occupant.real_name]",
				"UI"=scanner_occupant.dna.unique_identity,
				"UE"=scanner_occupant.dna.unique_enzymes,
				"UF"=scanner_occupant.dna.unique_features,
				"name"=scanner_occupant.real_name,
				"blood_type"=scanner_occupant.get_bloodtype()?.name)

			return

		// Deleted genetic makeup data from a console buffer slot
		// ---------------------------------------------------------------------- //
		// params["index"] - The BYOND index of the console genetic makeup buffer to
		//  delete the genetic data from. Expected as text string, converted to
		//  number later
		if("del_makeup_console")
			// Convert the index to a number and clamp within the array range, then
			//  copy the data from the disk to that buffer
			var/buffer_index = text2num(params["index"])
			buffer_index = clamp(buffer_index, 1, NUMBER_OF_BUFFERS)
			var/list/buffer_slot = genetic_makeup_buffer[buffer_index]

			// GUARD CHECK - This shouldn't be possible to execute this on a null
			//  buffer. Unexpected resut
			if(!istype(buffer_slot))
				return

			genetic_makeup_buffer[buffer_index] = null
			return

		// Eject stored diskette from console
		if("eject_disk")
			eject_disk(usr)
			return

		// Create a Genetic Makeup injector. These injectors are timed and thus are
		//  only temporary
		// ---------------------------------------------------------------------- //
		// params["index"] - The BYOND index of the console genetic makeup buffer to
		//  create the makeup injector from. Expected as text string, converted to
		//  number later
		// params["type"] - Type of injector to create
		//  Expected results:
		//  "ue" - Unique Enzyme, changes name and blood type
		//  "ui" - Unique Identity, changes looks
		//  "uf" - Unique Features, changes mutant bodyparts and mutcolors
		//  "mixed" - Combination of both ue and ui
		if("makeup_injector")
			if(!COOLDOWN_FINISHED(src, enzyme_copy_timer))
				return
			// Convert the index to a number and clamp within the array range, then copy the data from the disk to that buffer
			var/buffer_index = clamp(text2num(params["index"]), 1, NUMBER_OF_BUFFERS)
			if(!make_cosmetic_dna_injector(dna_injector_type_to_flag(params["type"]), genetic_makeup_buffer[buffer_index]))
				to_chat(usr, span_warning("Генетические данные повреждены. Создание инъектора невозможно."))
				return
			injector_ready = world.time + MISC_INJECTOR_TIMEOUT
			if(connected_scanner)
				connected_scanner.use_energy(connected_scanner.active_power_usage)
			else
				use_energy(active_power_usage)
			return

		// Applies a genetic makeup buffer to the scanner occupant
		// ---------------------------------------------------------------------- //
		// params["index"] - The BYOND index of the console genetic makeup buffer to
		//  apply to the scanner occupant. Expected as text string, converted to
		//  number later
		// params["type"] - Type of genetic makeup copy to implement
		//  Expected results:
		//   "ue" - Unique Enzyme, changes name and blood type
		//  "ui" - Unique Identity, changes looks
		//  "uf" - Unique Features, changes mutant bodyparts and mutcolors
		//  "mixed" - Combination of ue, ui, and uf
		if("makeup_apply")
			// GUARD CHECK - Can we genetically modify the occupant? Includes scanner
			//  operational guard checks.
			if(!can_modify_occupant())
				return

			if(!COOLDOWN_FINISHED(src, enzyme_copy_timer))
				return

			// Convert the index to a number and clamp within the array range, then
			//  copy the data from the disk to that buffer
			var/buffer_index = text2num(params["index"])
			buffer_index = clamp(buffer_index, 1, NUMBER_OF_BUFFERS)
			var/list/buffer_slot = genetic_makeup_buffer[buffer_index]

			// GUARD CHECK - This shouldn't be possible to execute this on a null
			//  buffer. Unexpected resut
			if(!istype(buffer_slot))
				return

			var/type = params["type"]

			apply_genetic_makeup(type, buffer_slot)
			if(connected_scanner)
				connected_scanner.use_energy(connected_scanner.active_power_usage)
			else
				use_energy(active_power_usage)
			return

		// Applies a genetic makeup buffer to the next scanner occupant. This sets
		//  some code that will run when the connected DNA Scanner door is next
		//  closed
		// This allows people to self-modify their genetic makeup, as tgui
		//  interfaces can not be accessed while inside the DNA Scanner and genetic
		//  makeup injectors are only temporary
		// ---------------------------------------------------------------------- //
		// params["index"] - The BYOND index of the console genetic makeup buffer to
		//  apply to the scanner occupant. Expected as text string, converted to
		//  number later
		// params["type"] - Type of genetic makeup copy to implement
		//  Expected results:
		//   "ue" - Unique Enzyme, changes name and blood type
		//  "ui" - Unique Identity, changes looks
		//  "uf" - Unique Features, changes mutant bodyparts and mutcolors
		//  "mixed" - Combination of ue, ui, and uf
		if("makeup_delay")
			// Convert the index to a number and clamp within the array range, then
			//  copy the data from the disk to that buffer
			var/buffer_index = text2num(params["index"])
			buffer_index = clamp(buffer_index, 1, NUMBER_OF_BUFFERS)
			var/list/buffer_slot = genetic_makeup_buffer[buffer_index]

			// GUARD CHECK - This shouldn't be possible to execute this on a null
			//  buffer. Unexpected resut
			if(!istype(buffer_slot))
				return

			var/type = params["type"]

			// Set the delayed action. The next time the scanner door is closed,
			//  unless this is cancelled in the UI, the action will happen
			delayed_action = list("type" = type, "buffer_slot" = buffer_slot)
			return

		// Attempts to modify the indexed element of the Unique Identity string
		// This is a time delayed action that is handled in process()
		// ---------------------------------------------------------------------- //
		// params["type"] - Type of genetic makeup string to edit
		//  Expected results:
		//  "ui" - Unique Identity, changes looks
		//  "uf" - Unique Features, changes mutant bodyparts and mutcolors
		// params["index"] - The BYOND index of the Unique Identity string to
		//  attempt to modify
		if("makeup_pulse")
			if(genetic_damage_pulse_index || !can_modify_occupant() || params["subject_ref"] != REF(scanner_occupant))
				return FALSE

			var/type = params["type"]
			if(type != GENETIC_DAMAGE_PULSE_UNIQUE_IDENTITY && type != GENETIC_DAMAGE_PULSE_UNIQUE_FEATURES)
				return FALSE
			var/len = length(type == GENETIC_DAMAGE_PULSE_UNIQUE_IDENTITY ? scanner_occupant.dna.unique_identity : scanner_occupant.dna.unique_features)
			var/index = isnum(params["index"]) ? params["index"] : text2num(params["index"])
			if(!isnum(index) || index != round(index) || index < 1 || index > len)
				return FALSE

			genetic_damage_pulse_subject = WEAKREF(scanner_occupant)
			genetic_damage_pulse_type = type
			genetic_damage_pulse_timer = world.time + pulse_duration SECONDS
			genetic_damage_pulse_index = index
			connected_scanner.use_energy(connected_scanner.active_power_usage)
			begin_processing()
			return TRUE

		// Cancels the delayed action - In this context it is not the genetic damage
		//  pulse from "makeup_pulse", which can not be cancelled. It is instead
		//  the delayed genetic transfer from "makeup_delay"
		if("cancel_delay")
			delayed_action = null
			return

		// Creates a new advanced injector storage buffer in the console
		// ---------------------------------------------------------------------- //
		// params["name"] - The name to apply to the new injector
		if("new_adv_inj")
			// GUARD CHECK - Make sure we can make a new injector. This code should
			//  not be called if we're already maxed out and this is an Unexpected
			//  result
			if(!(LAZYLEN(injector_selection) < max_injector_selections))
				return

			// GUARD CHECK - Sanitise and trim the proposed name. This prevents HTML
			//  injection and equivalent as tgui input is not stripped
			var/inj_name = params["name"]
			inj_name = trim(sanitize(inj_name, apply_ic_filter = TRUE)) // BANDASTATION EDIT - Sanitize emotes

			// GUARD CHECK - If the name is null or blank, or the name is already in
			//  the list of advanced injectors, we want to reject it as we can't have
			//  duplicate named advanced injectors
			if(!inj_name || (inj_name in injector_selection))
				return

			injector_selection[inj_name] = list()
			return

		// Deleted an advanced injector storage buffer from the console
		// ---------------------------------------------------------------------- //
		// params["name"] - The name of the injector to delete
		if("del_adv_inj")
			var/inj_name = params["name"]

			// GUARD CHECK - If the name is null or blank, reject.
			// GUARD CHECK - If the name isn't in the list of advanced injectors, we
			//  want to reject this as it shouldn't be possible ever do this.
			// Unexpected result
			if(!inj_name || !(inj_name in injector_selection))
				return

			injector_selection.Remove(inj_name)
			return

		// Creates an injector from an advanced injector buffer
		// ---------------------------------------------------------------------- //
		// params["name"] - The name of the injector to print
		if("print_adv_inj")
			// As a side note, because mutations can contain unique metadata,
			// this system uses BYOND Atom Refs to safely and accurately
			// identify mutations from big ol' lists.

				// GUARD CHECK - Is the injector actually ready?
			if(world.time < injector_ready)
				return

			var/inj_name = params["name"]

			// GUARD CHECK - If the name is null or blank, reject.
			// GUARD CHECK - If the name isn't in the list of advanced injectors, we
			//  want to reject this as it shouldn't be possible ever do this.
			// Unexpected result
			if(!inj_name || !(inj_name in injector_selection))
				return

			var/obj/item/dnainjector/activator/injector = new /obj/item/dnainjector/activator(loc)

			// Run through each mutation in our Advanced Injector and add them to a
			//  new injector
			var/total_stability = 0
			for(var/datum/mutation/mutation as anything in injector_selection[inj_name])
				LAZYADD(injector.add_mutations, mutation.make_copy())
				total_stability += mutation.instability

			// Force apply any mutations, this is functionality similar to mutators
			injector.force_mutate = TRUE
			injector.name = "составной инъектор «[inj_name]»"

			// If there's an operational connected scanner, we can use its upgrades
			//  to improve our injector's genetic damage generation
			var/cd_reduction_mult = 1 + ADVANCED_COOLDOWN_MULTIPLIER
			var/base_cd_time = max(MIN_ADVANCED_TIMEOUT, abs(total_stability) SECONDS)

			if(scanner_operational())
				injector.damage_coeff = connected_scanner.damage_coeff*4
				// T1: 1.1 - 0.1: 1: 100%
				// T4: 1.1 - 0.4: 0.7 = 70%
				// 10% reduction per tier
				cd_reduction_mult -= ADVANCED_COOLDOWN_MULTIPLIER * (connected_scanner.precision_coeff)

			// Applies a hard cap to advanced injector cooldowns to avoid excessive wait times
			var/adv_cd_time = min(ADVANCED_INJECTOR_MAX_COOLDOWN, (base_cd_time * cd_reduction_mult))
			injector_ready = world.time + adv_cd_time
			return

		// Adds a mutation to an advanced injector
		// ---------------------------------------------------------------------- //
		// params["mutref"] - ATOM Ref of specific mutation to add to the injector
		// params["advinj"] - Name of the advanced injector to add the mutation to
		if("add_advinj_mut")
			if(!scanner_operational())
				return
			var/adv_inj = params["advinj"]

			// GUARD CHECK - Make sure our advanced injector actually exists. This
			//  should not be possible. Unexpected result
			if(!(adv_inj in injector_selection))
				return

			// GUARD CHECK - Make sure we limit the number of mutations appropriately
			if(LAZYLEN(injector_selection[adv_inj]) >= max_injector_mutations)
				to_chat(usr,span_warning("Достигнут предел мутаций в составном инъекторе."))
				return

			var/mut_source = params["source"]
			var/search_flag = 0

			switch(mut_source)
				if("disk")
					search_flag = SEARCH_DISKETTE
				if("occupant")
					search_flag = SEARCH_OCCUPANT
				if("console")
					search_flag = SEARCH_STORED

			if(!search_flag)
				return

			var/bref = params["mutref"]
			if(search_flag & SEARCH_OCCUPANT)
				if(!can_modify_occupant())
					return
			// We've already made sure we can modify the occupant, so this is safe to
			//  call
			var/datum/mutation/original = get_mut_by_ref(bref, search_flag)

			// GUARD CHECK - This should not be possible. Unexpected result
			if(!original)
				return

			// We want to make sure we stick within the instability limit.
			// We start with the instability of the mutation we're intending to add.
			var/instability_total = original.instability

			// We then add the instabilities of all other mutations in the injector,
			//  remembering to apply the Stabilizer chromosome modifiers
			for(var/datum/mutation/mutation in injector_selection[adv_inj])
				instability_total += mutation.instability * GET_MUTATION_STABILIZER(mutation)

			// If this would take us over the max instability, we inform the user.
			if(instability_total > max_injector_instability)
				to_chat(usr,span_warning("Добавление этой мутации превысит допустимую нестабильность составного инъектора."))
				return

			// If we've got here, all our checks are passed and we can successfully
			// add the mutation to the advanced injector.
			injector_selection[adv_inj] += original.make_copy()
			to_chat(usr,span_notice("Мутация добавлена в составной инъектор."))
			if(connected_scanner)
				connected_scanner.use_energy(connected_scanner.active_power_usage)
			else
				use_energy(active_power_usage)
			return

		// Deletes a mutation from an advanced injector
		// ---------------------------------------------------------------------- //
		// params["mutref"] - ATOM Ref of specific mutation to del from the injector
		if("delete_injector_mut")
			var/bref = params["mutref"]

			var/datum/mutation/HM = get_mut_by_ref(bref, SEARCH_ADV_INJ)

			// GUARD CHECK - This should not be possible. Unexpected result
			if(!HM)
				return

			// Check Advanced Injectors to find and remove the mutation
			for(var/I in injector_selection)
				if(injector_selection["[I]"].Remove(HM))
					qdel(HM)
					return

			return

		// Sets a new tgui view state
		// ---------------------------------------------------------------------- //
		// params["id"] - Key for the state to set
		// params[...] - Every other element is used to set state variables
		if("set_view")
			for (var/key in params)
				if(key == "src")
					continue
				tgui_view_state[key] = params[key]
			return TRUE
	return FALSE

/**
 * Applies the enzyme buffer to the current scanner occupant
 *
 * Applies the type of a specific genetic makeup buffer to the current scanner
	* occupant
	*
 * Arguments:
 * * type - "ui"/"ue"/"mixed" - Which part of the enzyme buffer to apply
 * * buffer_slot - Index of the enzyme buffer to apply
 */
/obj/machinery/computer/dna_console/proc/apply_genetic_makeup(type, buffer_slot)
	// Note - This proc is only called from code that has already performed the
	//  necessary occupant guard checks. If you call this code yourself, please
	//  apply can_modify_occupant() or equivalent checks first.

	// Pre-calc the damage increase since we'll be using it in all the possible
	//  operations
	var/damage_increase = rand(100/(connected_scanner.damage_coeff ** 2),250/(connected_scanner.damage_coeff ** 2))

	switch(type)
		if("ui")
			// GUARD CHECK - There's currently no way to save partial genetic data.
			//  However, if this is the case, we can't make a complete injector and
			//  this catches that edge case
			if(!buffer_slot["UI"])
				to_chat(usr,span_warning("Генетические данные повреждены. Применение образца невозможно."))
				return FALSE
			COOLDOWN_START(src, enzyme_copy_timer, ENZYME_COPY_BASE_COOLDOWN)
			scanner_occupant.dna.unique_identity = buffer_slot["UI"]
			scanner_occupant.updateappearance(mutations_overlay_update=1)
			scanner_occupant.apply_status_effect(/datum/status_effect/genetic_damage, damage_increase)
			scanner_occupant.domutcheck()
			return TRUE
		if("uf")
			// GUARD CHECK - There's currently no way to save partial genetic data.
			//  However, if this is the case, we can't make a complete injector and
			//  this catches that edge case
			if(!buffer_slot["UF"])
				to_chat(usr,span_warning("Генетические данные повреждены. Применение образца невозможно."))
				return FALSE
			COOLDOWN_START(src, enzyme_copy_timer, ENZYME_COPY_BASE_COOLDOWN)
			scanner_occupant.dna.unique_features = buffer_slot["UF"]
			scanner_occupant.updateappearance(mutcolor_update=1, mutations_overlay_update=1)
			scanner_occupant.apply_status_effect(/datum/status_effect/genetic_damage, damage_increase)
			scanner_occupant.domutcheck()
			return TRUE
		if("ue")
			// GUARD CHECK - There's currently no way to save partial genetic data.
			//  However, if this is the case, we can't make a complete injector and
			//  this catches that edge case
			if(!buffer_slot["name"] || !buffer_slot["UE"] || !buffer_slot["blood_type"])
				to_chat(usr,span_warning("Генетические данные повреждены. Применение образца невозможно."))
				return FALSE
			COOLDOWN_START(src, enzyme_copy_timer, ENZYME_COPY_BASE_COOLDOWN)
			scanner_occupant.real_name = buffer_slot["name"]
			scanner_occupant.name = buffer_slot["name"]
			scanner_occupant.dna.unique_enzymes = buffer_slot["UE"]
			scanner_occupant.set_blood_type(buffer_slot["blood_type"])
			scanner_occupant.apply_status_effect(/datum/status_effect/genetic_damage, damage_increase)
			scanner_occupant.domutcheck()
			return TRUE
		if("mixed")
			// GUARD CHECK - There's currently no way to save partial genetic data.
			//  However, if this is the case, we can't make a complete injector and
			//  this catches that edge case
			if(!buffer_slot["UI"] || !buffer_slot["name"] || !buffer_slot["UE"] || !buffer_slot["UF"] || !buffer_slot["blood_type"])
				to_chat(usr,span_warning("Генетические данные повреждены. Применение образца невозможно."))
				return FALSE
			COOLDOWN_START(src, enzyme_copy_timer, ENZYME_COPY_BASE_COOLDOWN)
			scanner_occupant.dna.unique_identity = buffer_slot["UI"]
			scanner_occupant.dna.unique_features = buffer_slot["UF"]
			scanner_occupant.updateappearance(mutcolor_update=1, mutations_overlay_update=1)
			scanner_occupant.real_name = buffer_slot["name"]
			scanner_occupant.name = buffer_slot["name"]
			scanner_occupant.dna.unique_enzymes = buffer_slot["UE"]
			scanner_occupant.set_blood_type(buffer_slot["blood_type"])
			scanner_occupant.apply_status_effect(/datum/status_effect/genetic_damage, damage_increase)
			scanner_occupant.domutcheck()
			return TRUE

	return FALSE

/**
 * Checks if there is a connected DNA Scanner that is operational
 */
/obj/machinery/computer/dna_console/proc/scanner_operational()
	return connected_scanner?.is_operational

/**
 * Gets the damage coefficient of the connected DNA Scanner, or 1 if there isn't an operational one
 */
/obj/machinery/computer/dna_console/proc/get_injector_damage_coeff()
	if(scanner_operational())
		return connected_scanner.damage_coeff
	return 1

/// Copy UI to the dna injector
#define DNA_INJECTOR_FLAG_UI (1<<0)
/// Copy UE to the dna injector
#define DNA_INJECTOR_FLAG_UE (1<<1)
/// Copy UF to the dna injector
#define DNA_INJECTOR_FLAG_UF (1<<2)
/// Copy name to the dna injector
#define DNA_INJECTOR_FLAG_NAME (1<<3)
/// Copy blood type to the dna injector
#define DNA_INJECTOR_FLAG_BLOOD (1<<4)

/**
 * Converts a string (from tgui) to a series of flags determine what we should put in a DNA Injector
 */
/obj/machinery/computer/dna_console/proc/dna_injector_type_to_flag(injector_type)
	switch(injector_type)
		if("ui")
			return DNA_INJECTOR_FLAG_UI
		if("ue")
			return DNA_INJECTOR_FLAG_UE | DNA_INJECTOR_FLAG_NAME | DNA_INJECTOR_FLAG_BLOOD
		if("uf")
			return DNA_INJECTOR_FLAG_UF | DNA_INJECTOR_FLAG_NAME
		if("mixed")
			return ALL
	return NONE

/**
 * Pass an injector flag and a genetic makeup buffer slot to create a DNA Injector
 */
/obj/machinery/computer/dna_console/proc/make_cosmetic_dna_injector(dna_flag, list/buffer_slot = list())
	if(!dna_flag || !length(buffer_slot))
		return FALSE

	var/datum/dna/stored_dna = new()

	if(dna_flag & DNA_INJECTOR_FLAG_NAME)
		if(!buffer_slot["name"])
			return FALSE
		stored_dna.real_name = buffer_slot["name"]

	if(dna_flag & DNA_INJECTOR_FLAG_BLOOD)
		if(!buffer_slot["blood_type"])
			return FALSE
		stored_dna.blood_type = buffer_slot["blood_type"]

	if(dna_flag & DNA_INJECTOR_FLAG_UI)
		if(!buffer_slot["UI"])
			return FALSE
		stored_dna.unique_identity = buffer_slot["UI"]

	if(dna_flag & DNA_INJECTOR_FLAG_UE)
		if(!buffer_slot["UE"])
			return FALSE
		stored_dna.unique_enzymes = buffer_slot["UE"]

	if(dna_flag & DNA_INJECTOR_FLAG_UF)
		if(!buffer_slot["UF"])
			return FALSE
		stored_dna.unique_features = buffer_slot["UF"]

	new /obj/item/dnainjector/timed(loc, stored_dna, get_injector_damage_coeff())
	return TRUE

#undef DNA_INJECTOR_FLAG_UI
#undef DNA_INJECTOR_FLAG_UE
#undef DNA_INJECTOR_FLAG_UF
#undef DNA_INJECTOR_FLAG_NAME
#undef DNA_INJECTOR_FLAG_BLOOD

/// Resolve the current living carbon and check whether the scanner can modify its DNA.
/obj/machinery/computer/dna_console/proc/can_modify_occupant()
	var/mob/living/carbon/occupant = connected_scanner?.occupant
	if(!scanner_operational() || !istype(occupant) || QDELETED(occupant))
		scanner_occupant = null
		return FALSE

	scanner_occupant = occupant
	if(!occupant.has_dna())
		return FALSE
	return connected_scanner.scan_level == 3 || (!HAS_TRAIT(occupant, TRAIT_GENELESS) && !HAS_TRAIT(occupant, TRAIT_BADDNA))

/**
 * Checks for adjacent DNA scanners and connects when it finds a viable one
 *
	* Seearches cardinal directions in order. Stops when it finds a viable DNA Scanner.
	* Will connect to a broken scanner if no functional scanner is available.
	* Links itself to the DNA Scanner to receive door open and close events.
 */
/obj/machinery/computer/dna_console/proc/connect_to_scanner()
	var/obj/machinery/dna_scannernew/test_scanner = null
	var/obj/machinery/dna_scannernew/broken_scanner = null

	// Look in each cardinal direction and try and find a DNA Scanner
	//   If you find a DNA Scanner, check to see if it broken or working
	//   If it's working, set the current scanner and return early
	//   If it's not working, remember it anyway as a broken scanner
	for(var/direction in GLOB.cardinals)
		test_scanner = locate(/obj/machinery/dna_scannernew, get_step(src, direction))
		if(!isnull(test_scanner))
			if(test_scanner.is_operational)
				set_connected_scanner(test_scanner)
				return
			else
				broken_scanner = test_scanner

	// Ultimately, if we have a broken scanner, we'll attempt to connect to it as
	// a fallback case, but the code above will prefer a working scanner
	if(!isnull(broken_scanner))
		set_connected_scanner(broken_scanner)

/**
 * Called by connected DNA Scanners when their doors close.
 *
	* Sets the new scanner occupant and completes delayed enzyme transfer if one
	* is queued.
 */
/obj/machinery/computer/dna_console/proc/on_scanner_close()
	// Set the appropriate occupant now the scanner is closed
	if(connected_scanner.occupant)
		scanner_occupant = connected_scanner.occupant
	else
		scanner_occupant = null

	// If we have a delayed action - In this case the only delayed action is
	//  applying a genetic makeup buffer the next time the DNA Scanner is closed -
	//  we want to perform it.
	// GUARD CHECK - Make sure we can modify the occupant, apply_genetic_makeup()
	//  assumes we've already done this.
	if(delayed_action && can_modify_occupant() && COOLDOWN_FINISHED(src, enzyme_copy_timer))
		var/type = delayed_action["type"]
		var/buffer_slot = delayed_action["buffer_slot"]
		if(apply_genetic_makeup(type, buffer_slot))
			to_chat(connected_scanner.occupant, span_notice("Начинается перенос ДНК!"))
		delayed_action = null

/// Discard subject-specific work when the scanner opens or its occupant changes.
/obj/machinery/computer/dna_console/proc/reset_scanner_subject()
	scanner_occupant = null
	cancel_genetic_damage_pulse()
	clear_appearance_target()

/obj/machinery/computer/dna_console/proc/on_scanner_occupant_changed(obj/machinery/dna_scannernew/scanner, atom/movable/new_occupant)
	SIGNAL_HANDLER

	if(scanner.occupant != new_occupant)
		reset_scanner_subject()

/**
 * Builds the genetic makeup list which will be sent to tgui interface.
 */
/obj/machinery/computer/dna_console/proc/build_genetic_makeup_list()
	// No code will ever null this list, we can safely Cut it.
	tgui_genetic_makeup.Cut()

	for(var/i in 1 to NUMBER_OF_BUFFERS)
		if(genetic_makeup_buffer[i])
			tgui_genetic_makeup["[i]"] = genetic_makeup_buffer[i].Copy()
		else
			tgui_genetic_makeup["[i]"] = null

/**
 * Builds the genetic makeup list which will be sent to tgui interface.
	*
	* Will iterate over the connected scanner occupant, DNA Console, inserted
	* diskette and chromosomes and any advanced injectors, building the main data
	* structures which get passed to the tgui interface.
 */
/obj/machinery/computer/dna_console/proc/build_mutation_list(can_modify_occ)
	// No code will ever null these lists. We can safely Cut them.
	tgui_occupant_mutations.Cut()
	tgui_diskette_mutations.Cut()
	tgui_console_mutations.Cut()
	tgui_console_chromosomes.Cut()
	tgui_advinjector_mutations.Cut()

	// ------------------------------------------------------------------------ //
	// GUARD CHECK - Can we genetically modify the occupant? This check will have
	//  previously included checks to make sure the DNA Scanner is still
	//  operational
	if(can_modify_occ)
		// ---------------------------------------------------------------------- //
		// Start cataloguing all mutations that the occupant has by default
		for(var/mutation_type in scanner_occupant.dna.mutation_index)
			var/datum/mutation/mutation = GET_INITIALIZED_MUTATION(mutation_type)

			var/list/mutation_data = list()
			var/text_sequence = scanner_occupant.dna.mutation_index[mutation_type]
			var/default_sequence = scanner_occupant.dna.default_mutation_genes[mutation_type]
			var/discovered = (stored_research && (mutation_type in stored_research.discovered_mutations))

			mutation_data["Alias"] = mutation.alias
			mutation_data["Sequence"] = text_sequence
			mutation_data["DefaultSeq"] = default_sequence
			mutation_data["Discovered"] = discovered
			mutation_data["Source"] = "occupant"

			// We only want to pass this information along to the tgui interface if
			//  the mutation has been discovered. Prevents people being able to cheese
			//  or "hack" their way to figuring out what undiscovered mutations are
			if(discovered)
				mutation_data["Name"] = mutation.name
				mutation_data["DisplayName"] = mutation_display_name(mutation.name)
				mutation_data["Description"] = mutation_display_description(mutation)
				mutation_data["Instability"] = mutation.instability * GET_MUTATION_STABILIZER(mutation)
				mutation_data["Quality"] = mutation.quality

			// Assume the mutation is normal unless assigned otherwise.
			var/mut_class = SCANNER_MUTATION_CLASS_ACTIVATOR

			// Check if the mutation is currently activated. If it is, we can add even
			//  MORE information to send to tgui.
			var/datum/mutation/stored = scanner_occupant.dna.get_mutation(mutation_type)
			if(stored)
				mutation_data["Active"] = TRUE
				mutation_data["Scrambled"] = stored.scrambled
				mut_class = get_mutation_class(stored)
				mutation_data["CanChromo"] = stored.can_chromosome
				mutation_data["ByondRef"] = REF(stored)
				mutation_data["Type"] = stored.type
				if(stored.can_chromosome)
					mutation_data["ValidChromos"] = jointext(stored.valid_chrom_list, ", ")
					mutation_data["AppliedChromo"] = stored.chromosome_name
					mutation_data["ValidStoredChromos"] = build_chrom_list(stored)
			else
				mutation_data["Active"] = FALSE
				mutation_data["Scrambled"] = FALSE
			mutation_data["Class"] = mut_class

			// Technically NONE of these mutations should be MUTATION_SOURCE_MUTATOR but this will
			//  catch any weird edge cases
			// Assign icons by priority - MUTATION_SOURCE_MUTATOR will ALSO be discovered, so it
			//  has a higher priority for icon/image assignment
			if (mut_class == SCANNER_MUTATION_CLASS_MUTATOR)
				mutation_data["Image"] = "dna_extra.gif"
			else if(discovered)
				mutation_data["Image"] = "dna_discovered.gif"
			else
				mutation_data["Image"] = "dna_undiscovered.gif"

			tgui_occupant_mutations += list(mutation_data)

		// ---------------------------------------------------------------------- //
		// Now get additional/"extra" mutations that they shouldn't have by default
		for(var/datum/mutation/mutation in scanner_occupant.dna.mutations)
			// If it's in the mutation index array, we've already catalogued this
			//  mutation and can safely skip over it. It really shouldn't be, but this
			//  will catch any weird edge cases
			if(mutation.type in scanner_occupant.dna.mutation_index)
				continue

			var/list/mutation_data = list()
			var/text_sequence = GET_SEQUENCE(mutation.type)

			// These will all be active mutations. They're added by injector and their
			//  sequencing code can't be changed. They can only be nullified, which
			//  completely removes them.
			var/datum/mutation/initialized = GET_INITIALIZED_MUTATION(mutation.type)
			var/mut_class = get_mutation_class(mutation)

			mutation_data["Alias"] = initialized.alias
			mutation_data["Sequence"] = text_sequence
			mutation_data["Discovered"] = TRUE
			mutation_data["Quality"] = mutation.quality
			mutation_data["Source"] = "occupant"

			mutation_data["Name"] = mutation.name
			mutation_data["DisplayName"] = mutation_display_name(mutation.name)
			mutation_data["Description"] = mutation_display_description(mutation)
			mutation_data["Instability"] = mutation.instability * GET_MUTATION_STABILIZER(mutation)

			mutation_data["Active"] = TRUE
			mutation_data["Scrambled"] = mutation.scrambled
			mutation_data["Class"] = mut_class
			mutation_data["CanChromo"] = mutation.can_chromosome
			mutation_data["ByondRef"] = REF(mutation)
			mutation_data["Type"] = mutation.type

			if(mutation.can_chromosome)
				mutation_data["ValidChromos"] = jointext(mutation.valid_chrom_list, ", ")
				mutation_data["AppliedChromo"] = mutation.chromosome_name
				mutation_data["ValidStoredChromos"] = build_chrom_list(mutation)

			// Nothing in this list should be undiscovered. Technically nothing
			// should be anything but EXTRA. But we're just handling some edge cases.
			if (mut_class == SCANNER_MUTATION_CLASS_MUTATOR)
				mutation_data["Image"] = "dna_extra.gif"
			else
				mutation_data["Image"] = "dna_discovered.gif"

			tgui_occupant_mutations += list(mutation_data)

	// ------------------------------------------------------------------------ //
	// Build the list of mutations stored within the DNA Console
	for(var/datum/mutation/mutation in stored_mutations)
		var/list/mutation_data = list()

		var/datum/mutation/active = GET_INITIALIZED_MUTATION(mutation.type)

		mutation_data["Alias"] = active.alias
		mutation_data["Name"] = mutation.name
		mutation_data["DisplayName"] = mutation_display_name(mutation.name)
		mutation_data["Source"] = "console"
		mutation_data["Active"] = TRUE
		mutation_data["Description"] = mutation_display_description(mutation)
		mutation_data["Instability"] = mutation.instability * GET_MUTATION_STABILIZER(mutation)
		mutation_data["ByondRef"] = REF(mutation)
		mutation_data["Type"] = mutation.type

		mutation_data["CanChromo"] = mutation.can_chromosome
		if(mutation.can_chromosome)
			mutation_data["ValidChromos"] = jointext(mutation.valid_chrom_list, ", ")
			mutation_data["AppliedChromo"] = mutation.chromosome_name
			mutation_data["ValidStoredChromos"] = build_chrom_list(mutation)

		tgui_console_mutations += list(mutation_data)

	// ------------------------------------------------------------------------ //
	// Build the list of chromosomes stored within the DNA Console
	var/chrom_index = 1
	for(var/obj/item/chromosome/CM in stored_chromosomes)
		var/list/chromo_data = list()

		chromo_data["Name"] = CM.name
		chromo_data["Description"] = CM.desc
		chromo_data["Index"] = chrom_index

		tgui_console_chromosomes += list(chromo_data)
		++chrom_index

	// ------------------------------------------------------------------------ //
	// Build the list of mutations stored on any inserted diskettes
	if(diskette)
		for(var/datum/mutation/HM in diskette.mutations)
			var/list/mutation_data = list()

			var/datum/mutation/A = GET_INITIALIZED_MUTATION(HM.type)

			mutation_data["Alias"] = A.alias
			mutation_data["Name"] = HM.name
			mutation_data["DisplayName"] = mutation_display_name(HM.name)
			mutation_data["Active"] = TRUE
			//mutation_data["Sequence"] = GET_SEQUENCE(HM.type)
			mutation_data["Source"] = "disk"
			mutation_data["Description"] = mutation_display_description(HM)
			mutation_data["Instability"] = HM.instability * GET_MUTATION_STABILIZER(HM)
			mutation_data["ByondRef"] = REF(HM)
			mutation_data["Type"] = HM.type

			mutation_data["CanChromo"] = HM.can_chromosome
			if(HM.can_chromosome)
				mutation_data["ValidChromos"] = jointext(HM.valid_chrom_list, ", ")
				mutation_data["AppliedChromo"] = HM.chromosome_name
				mutation_data["ValidStoredChromos"] = build_chrom_list(HM)

			tgui_diskette_mutations += list(mutation_data)

	// ------------------------------------------------------------------------ //
	// Build the list of mutations stored within any Advanced Injectors
	if(LAZYLEN(injector_selection))
		for(var/I in injector_selection)
			var/list/mutations = list()
			for(var/datum/mutation/HM in injector_selection[I])
				var/list/mutation_data = list()

				var/datum/mutation/A = GET_INITIALIZED_MUTATION(HM.type)

				mutation_data["Alias"] = A.alias
				mutation_data["Name"] = HM.name
				mutation_data["DisplayName"] = mutation_display_name(HM.name)
				mutation_data["Active"] = TRUE
				//mutation_data["Sequence"] = GET_SEQUENCE(HM.type)
				mutation_data["Source"] = "injector"
				mutation_data["Description"] = mutation_display_description(HM)
				mutation_data["Instability"] = HM.instability * GET_MUTATION_STABILIZER(HM)
				mutation_data["ByondRef"] = REF(HM)
				mutation_data["Type"] = HM.type

				if(HM.can_chromosome)
					mutation_data["AppliedChromo"] = HM.chromosome_name

				mutations += list(mutation_data)
			tgui_advinjector_mutations += list(list(
				"name" = "[I]",
				"mutations" = mutations,
			))

/**
 * Takes any given chromosome and calculates chromosome compatibility
	*
	* Will iterate over the stored chromosomes in the DNA Console and will check
	* whether it can be applied to the supplied mutation. Then returns a list of
	* names of chromosomes that were compatible.
	*
	* Arguments:
 * * mutation - The mutation to check chromosome compatibility with
 */
/obj/machinery/computer/dna_console/proc/build_chrom_list(mutation)
	var/list/chromosomes = list()

	for(var/obj/item/chromosome/CM in stored_chromosomes)
		if(CM.can_apply(mutation))
			chromosomes += CM.name

	return chromosomes

/// Returns a class declarations based on what sources the mutation has
/obj/machinery/computer/dna_console/proc/get_mutation_class(datum/mutation/mutation)
	if(length(mutation.sources - list(MUTATION_SOURCE_MUTATOR, MUTATION_SOURCE_ACTIVATED))) //It has other sources as well...
		return SCANNER_MUTATION_CLASS_OTHER
	if(MUTATION_SOURCE_ACTIVATED in mutation.sources) //activated mutation priority over added ones.
		return SCANNER_MUTATION_CLASS_ACTIVATOR
	if(MUTATION_SOURCE_MUTATOR in mutation.sources)
		return SCANNER_MUTATION_CLASS_MUTATOR
	return null

/**
 * Checks whether a mutation alias has been discovered
	*
	* Checks whether a given mutation's genetic sequence has been completed and
	* discovers it if appropriate
	*
	* Arguments:
 * * alias - Alias of the mutation to check (ie "Mutation 51" or "Mutation 12")
 */
/obj/machinery/computer/dna_console/proc/check_discovery(alias)
	// Note - All code paths that call this have already done checks on the
	//  current occupant to prevent cheese and other abuses. If you call this
	//  proc please also do the following checks first:
	// if(!can_modify_occupant())
	//   return
	// if(!(scanner_occupant == connected_scanner.occupant))
	//   return

	// Turn the alias ("Mutation 1", "Mutation 35") into a mutation path
	var/path = GET_MUTATION_TYPE_FROM_ALIAS(alias)

	// Check to see if this mutation is in the active mutation list. If it isn't,
	//  then the mutation isn't eligible for discovery. If it is but is scrambled,
	//  then the mutation isn't eligible for discovery. Finally, check if the
	//  mutation is in discovered mutations - If it isn't, add it to discover.
	var/datum/mutation/M = scanner_occupant.dna.get_mutation(path)
	if(!M)
		return FALSE
	if(M.scrambled)
		return FALSE
	if(stored_research && !(path in stored_research.discovered_mutations))
		var/datum/mutation/HM = GET_INITIALIZED_MUTATION(path)
		stored_research.discovered_mutations += path
		say("Открыта мутация: [mutation_display_name(HM.name)].")
		return TRUE

	return FALSE

/**
 * Find a mutation from various storage locations via ATOM ref
	*
	* Takes an ATOM Ref and searches the appropriate mutation buffers and storage
	* vars to try and find the associated mutation.
	*
	* Arguments:
 * * ref - ATOM ref of the mutation to locate
	* * target_flags - Flags for storage mediums to search, see #defines
 */
/obj/machinery/computer/dna_console/proc/get_mut_by_ref(ref, target_flags)
	var/mutation

	// Assume the occupant is valid and the check has been carried out before
	// calling this proc with the relevant flags.
	if(target_flags & SEARCH_OCCUPANT)
		mutation = (locate(ref) in scanner_occupant.dna.mutations)
		if(mutation)
			return mutation

	if(target_flags & SEARCH_STORED)
		mutation = (locate(ref) in stored_mutations)
		if(mutation)
			return mutation

	if(diskette && (target_flags & SEARCH_DISKETTE))
		mutation = (locate(ref) in diskette.mutations)
		if(mutation)
			return mutation

	if(injector_selection && (target_flags & SEARCH_ADV_INJ))
		for(var/I in injector_selection)
			mutation = (locate(ref) in injector_selection["[I]"])
			if(mutation)
				return mutation

	return null

/**
 * Creates a randomised accuracy value for the enzyme pulse functionality.
	*
	* Donor code from previous DNA Console iteration.
	*
	* Arguments:
 * * position - Index of the intended enzyme element to pulse
	* * pulse_duration - Duration of intended genetic damage pulse
	* * number_of_blocks - Number of individual data blocks in the pulsed enzyme
 */
/obj/machinery/computer/dna_console/proc/randomize_GENETIC_DAMAGE_accuracy(position, pulse_duration, number_of_blocks)
	var/val = round(gaussian(0, GENETIC_DAMAGE_ACCURACY_MULTIPLIER/pulse_duration) + position, 1)
	return WRAP(val, 1, number_of_blocks+1)

/**
 * Scrambles an enzyme element value for the enzyme pulse functionality.
	*
	* Donor code from previous DNA Console iteration.
	*
	* Arguments:
 * * input - Enzyme identity element to scramble, expected hex value
	* * rs - Strength of genetic damage pulse, increases the range of possible outcomes
 */
/obj/machinery/computer/dna_console/proc/scramble(input,rs)
	var/length = length(input)
	var/ran = gaussian(0, rs*GENETIC_DAMAGE_STRENGTH_MULTIPLIER)
	if(ran == 0)
		ran = pick(-1,1) //hacky, statistically should almost never happen. 0-chance makes people mad though
	else if(ran < 0)
		ran = round(ran) //negative, so floor it
	else
		ran = -round(-ran) //positive, so ceiling it
	return num2hex(WRAP(hex2num(input)+ran, 0, 16**length), length)

	/**
	  * Performs the enzyme genetic damage pulse.
		*
		* Donor code from previous DNA Console iteration. Called from process() when
		* there is a genetic damage pulse in progress. Ends processing.
	  */
/obj/machinery/computer/dna_console/proc/genetic_damage_pulse()
	// GUARD CHECK - Can we genetically modify the occupant? Includes scanner
	//  operational guard checks.
	// If we can't, abort the procedure.
	if(!can_modify_occupant() || genetic_damage_pulse_subject?.resolve() != scanner_occupant || (genetic_damage_pulse_type != GENETIC_DAMAGE_PULSE_UNIQUE_IDENTITY && genetic_damage_pulse_type != GENETIC_DAMAGE_PULSE_UNIQUE_FEATURES))
		cancel_genetic_damage_pulse()
		return
	if(genetic_damage_pulse_queue)
		for(var/list/position as anything in genetic_damage_pulse_queue)
			pulse_genetic_position(position["type"], position["index"])
	else
		pulse_genetic_position(genetic_damage_pulse_type, genetic_damage_pulse_index)
	scanner_occupant.updateappearance(mutcolor_update = TRUE, mutations_overlay_update = TRUE)
	cancel_genetic_damage_pulse()

/// Release all delayed pulse state, including a batch, without applying it.
/obj/machinery/computer/dna_console/proc/cancel_genetic_damage_pulse()
	genetic_damage_pulse_index = 0
	genetic_damage_pulse_timer = 0
	genetic_damage_pulse_type = null
	genetic_damage_pulse_queue = null
	genetic_damage_pulse_subject = null
	end_processing()

/// Apply the same random impulse used by an individual DNA button to one position.
/obj/machinery/computer/dna_console/proc/pulse_genetic_position(type, index)
	var/is_identity = type == GENETIC_DAMAGE_PULSE_UNIQUE_IDENTITY
	var/datum/dna/dna = scanner_occupant.dna
	var/sequence = is_identity ? dna.unique_identity : dna.unique_features
	var/len = length(sequence)
	if(index > len)
		return

	var/position = randomize_GENETIC_DAMAGE_accuracy(index, pulse_duration + (connected_scanner.precision_coeff ** 2), len)
	var/hex = scramble(copytext(sequence, position, position + 1), pulse_strength)
	sequence = copytext(sequence, 1, position) + hex + copytext(sequence, position + 1)
	if(is_identity)
		dna.unique_identity = sequence
	else
		dna.unique_features = sequence

/**
 * Sets the default state for the tgui interface.
 */
/obj/machinery/computer/dna_console/proc/set_default_state()
	tgui_view_state["consoleMode"] = "storage"
	tgui_view_state["storageMode"] = "console"
	tgui_view_state["storageConsSubMode"] = "mutations"
	tgui_view_state["storageDiskSubMode"] = "mutations"

/**
 * Ejects the DNA Disk from the console.
	*
	* Will insert into the user's hand if possible, otherwise will drop it at the
	* console's location.
	*
	* Arguments:
 * * user - The mob that is attempting to eject the diskette.
 */
/obj/machinery/computer/dna_console/proc/eject_disk(mob/user)
	// Check for diskette.
	if(!diskette)
		return

	to_chat(user, span_notice("Диск извлечён из консоли: [diskette]."))

	// Reset the state to console storage.
	tgui_view_state["storageMode"] = "console"

	// If the disk shouldn't pop into the user's hand for any reason, drop it on the console instead.
	if(!istype(user) || !Adjacent(user) || !user.put_in_active_hand(diskette))
		diskette.forceMove(drop_location())
	diskette = null

/// Move scanner subscriptions and reset work that belonged to the old link.
/obj/machinery/computer/dna_console/proc/set_connected_scanner(obj/machinery/dna_scannernew/new_scanner)
	if(connected_scanner == new_scanner)
		return

	reset_scanner_subject()
	if(connected_scanner)
		UnregisterSignal(connected_scanner, list(COMSIG_QDELETING, COMSIG_MACHINERY_SET_OCCUPANT))
		if(connected_scanner.linked_console == src)
			connected_scanner.set_linked_console(null)
	connected_scanner = new_scanner
	if(connected_scanner)
		RegisterSignal(connected_scanner, COMSIG_QDELETING, PROC_REF(react_to_scanner_del))
		RegisterSignal(connected_scanner, COMSIG_MACHINERY_SET_OCCUPANT, PROC_REF(on_scanner_occupant_changed))
		connected_scanner.set_linked_console(src)

/obj/machinery/computer/dna_console/proc/react_to_scanner_del(datum/source)
	SIGNAL_HANDLER
	set_connected_scanner(null)

#undef MIN_ACTIVATOR_TIMEOUT
#undef ACTIVATOR_COOLDOWN_MULTIPLIER
#undef MIN_INJECTOR_TIMEOUT
#undef INJECTOR_COOLDOWN_MULTIPLIER

#undef MIN_ADVANCED_TIMEOUT
#undef ADVANCED_COOLDOWN_MULTIPLIER
#undef ADVANCED_INJECTOR_MAX_COOLDOWN

#undef MISC_INJECTOR_TIMEOUT

#undef GENETIC_DAMAGE_PULSE_UNIQUE_IDENTITY
#undef GENETIC_DAMAGE_PULSE_UNIQUE_FEATURES

#undef ENZYME_COPY_BASE_COOLDOWN
#undef NUMBER_OF_BUFFERS
#undef SCRAMBLE_TIMEOUT
#undef JOKER_TIMEOUT
#undef JOKER_UPGRADE

#undef GENETIC_DAMAGE_STRENGTH_MAX
#undef GENETIC_DAMAGE_STRENGTH_MULTIPLIER

#undef GENETIC_DAMAGE_DURATION_MAX
#undef GENETIC_DAMAGE_ACCURACY_MULTIPLIER

#undef GENETIC_DAMAGE_IRGENETIC_DAMAGE_MULTIPLIER

#undef STATUS_TRANSFORMING

#undef SEARCH_OCCUPANT
#undef SEARCH_STORED
#undef SEARCH_DISKETTE
#undef SEARCH_ADV_INJ

#undef CLEAR_GENE
#undef NEXT_GENE
#undef PREV_GENE

#undef SCANNER_MUTATION_CLASS_ACTIVATOR
#undef SCANNER_MUTATION_CLASS_MUTATOR
#undef SCANNER_MUTATION_CLASS_OTHER

/// Display-only names: raw mutation names still identify choices and special cases in the UI.
/obj/machinery/computer/dna_console/proc/mutation_display_name(raw_name)
	var/static/list/names = list(
		"Adrenaline Rush" = "Выброс адреналина",
		"Adaptation" = "Адаптация",
		"Cold Adaptation" = "Адаптация к холоду",
		"Heat Adaptation" = "Адаптация к жаре",
		"Thermal Adaptation" = "Температурная адаптация",
		"Pressure Adaptation" = "Адаптация к давлению",
		"Antenna" = "Антенна",
		"Mind Reader" = "Чтение мыслей",
		"Extremely Unsightly" = "Необычайное уродство",
		"Extremely Comely" = "Необычайная красота",
		"Autotomy" = "Автотомия",
		"Epilepsy" = "Эпилепсия",
		"Unstable DNA" = "Нестабильная ДНК",
		"Cough" = "Кашель",
		"Paranoia" = "Паранойя",
		"Dwarfism" = "Карликовость",
		"Acromegaly" = "Акромегалия",
		"Gigantism" = "Гигантизм",
		"Clumsiness" = "Неуклюжесть",
		"Tourette's Syndrome" = "Синдром Туретта",
		"Deafness" = "Глухота",
		"Monkified" = "Обезьянья форма",
		"Glowy" = "Свечение",
		"Anti-Glow" = "Поглощение света",
		"Strength" = "Сила",
		"Stimmed" = "Стимуляция",
		"Insulated" = "Электроизоляция",
		"Fiery Sweat" = "Огненный пот",
		"Spatial Instability" = "Пространственная нестабильность",
		"Acidic Flesh" = "Кислотная плоть",
		"Spastic" = "Мышечные спазмы",
		"Two Left Feet" = "Две левые ноги",
		"Internal Martyrdom" = "Предсмертный распад",
		"H.A.R.S." = "Отторжение головы",
		"Hypermetabolic Blood" = "Гиперметаболическая кровь",
		"Rock Eater" = "Поедание камней",
		"Rock Absorber" = "Поглощение минералов",
		"Inexorable" = "Неудержимость",
		"Regeneration" = "Регенерация",
		"Chemical Allergy" = "Химическая аллергия",
		"Venomous" = "Ядовитые удары",
		"Chameleon" = "Хамелеон",
		"Geladikinesis" = "Создание снега",
		"Cryokinesis" = "Криокинез",
		"Farsight" = "Дальнее зрение",
		"Fire Breath" = "Огненное дыхание",
		"Cindikinesis" = "Создание пепла",
		"Pyrokinesis" = "Пирокинез",
		"Hulk" = "Халк",
		"Hulk (Magical)" = "Магический халк",
		"Hulk (Super)" = "Суперхалк",
		"Ork" = "Орк",
		"Transcendent Olfaction" = "Сверхъестественное обоняние",
		"Biotech Compatibility" = "Биосовместимость",
		"Clever" = "Сообразительность",
		"Radioactivity" = "Радиоактивность",
		"Telekinesis" = "Телекинез",
		"Elastic Arms" = "Эластичные руки",
		"Near Sightness" = "Близорукость",
		"Blindness" = "Слепота",
		"Thermal Vision" = "Тепловое зрение",
		"X Ray Vision" = "Рентгеновское зрение",
		"Laser Eyes" = "Лазерное зрение",
		"Illiterate" = "Неграмотность",
		"Night Vision" = "Ночное зрение",
		"Nervousness" = "Нервозность",
		"Wacky" = "Клоунская речь",
		"Heckacious Larincks" = "Демоническая гортань",
		"Mute" = "Немота",
		"Unintelligible" = "Неразборчивая речь",
		"Swedish" = "Шведская речь",
		"Chav" = "Уличный говор",
		"Elvis" = "Элвис",
		"Stoner" = "Растаманская речь",
		"Medieval" = "Средневековая речь",
		"Pig Latin" = "Поросячья латынь",
		"Telepathy" = "Телепатия",
		"Tongue Spike" = "Язык-шип",
		"Chem Spike" = "Химический язык-шип",
		"Shock Touch" = "Электрическое прикосновение",
		"Mending Touch" = "Исцеляющее прикосновение",
		"Void Magnet" = "Магнит пустоты",
		"Webbing Production" = "Выработка паутины",
	)
	return names[raw_name] || raw_name

/// Most mutation descriptions are already Russian; translate the remaining console entries locally.
/obj/machinery/computer/dna_console/proc/mutation_display_description(datum/mutation/mutation)
	var/static/list/descriptions = list(
		"Extremely Unsightly" = "Тело подопытного, особенно лицо, неестественно уродливо и вызывает отвращение у окружающих. Маска ослабляет этот эффект.",
		"Extremely Comely" = "Тело подопытного, особенно лицо, неестественно красиво и вызывает симпатию у окружающих. Маска ослабляет этот эффект.",
		"Rock Absorber" = "Тело подопытного способно переваривать камни и минералы, приобретая их свойства.",
		"Regeneration" = "Тело подопытного способно восстанавливать утраченные конечности и органы во сне при достаточном отдыхе и питании.",
		"Chemical Allergy" = "Тело подопытного реагирует аллергией почти на все лекарства и наркотики. Среди побочных эффектов — временный рост генетической нестабильности.",
		"Venomous" = "Тело подопытного вырабатывает слабый яд, который можно ввести другим существам через царапины и укусы. Этот же яд отфильтровывается из собственной крови подопытного.",
		"Night Vision" = "Подопытный способен видеть в темноте.",
	)
	return descriptions[mutation.name] || mutation.desc

/// Presentation metadata is separate from chromosome names accepted by storage and apply_chromo.
/obj/machinery/computer/dna_console/proc/chromosome_display_catalog()
	var/static/list/catalog = list(
		"blank chromosome" = list("name" = "Пустая хромосома", "description" = "Пробирка с хромосомными данными."),
		"stabilizer chromosome" = list("name" = "Стабилизирующая хромосома", "description" = "Снижает нестабильность мутации на 20%."),
		"synchronizer chromosome" = list("name" = "Синхронизирующая хромосома", "description" = "Ослабляет отдачу и побочные эффекты мутации на 50%."),
		"power chromosome" = list("name" = "Усиливающая хромосома", "description" = "Увеличивает силу мутации на 50%."),
		"energetic chromosome" = list("name" = "Ускоряющая хромосома", "description" = "Вдвое сокращает перезарядку способностей мутации."),
	)
	return catalog
