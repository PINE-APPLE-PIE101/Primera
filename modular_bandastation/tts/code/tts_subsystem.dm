#define TTS_REPLACEMENTS_FILE_PATH "config/bandastation/tts_replacements.json"
#define TTS_ACRONYM_REPLACEMENTS "tts_acronym_replacements"
#define TTS_JOB_REPLACEMENTS "tts_job_replacements"

#define FILE_CLEANUP_DELAY 30 SECONDS
#define TTS_CLIENT_PLAYBACK_BASE_OFFSET (2 SECONDS)
#define TTS_CLIENT_PLAYBACK_MAX_PING_OFFSET (4 SECONDS)
#define TTS_LOCAL_QUEUE_MAX_DELAY (60 SECONDS)
#define TTS_LOCAL_QUEUE_MAX_PENDING 15
#define TTS_EFFECTS_MAX_CONCURRENT 4
#define TTS_EFFECTS_QUEUE_LIMIT 64
#define TTS_SANITIZED_CACHE_GEN_LIMIT 512

SUBSYSTEM_DEF(tts220)
	name = "Text-to-Speech 220"
	wait = 0.5 SECONDS
	runlevels = RUNLEVEL_LOBBY | RUNLEVELS_DEFAULT

	/// All time tts uses
	VAR_PRIVATE/tts_wanted = 0
	/// Amount of errored requests to providers
	VAR_PRIVATE/tts_request_failed = 0
	/// Amount of successfull requests to providers
	VAR_PRIVATE/tts_request_succeeded = 0
	/// Amount of cache hits
	VAR_PRIVATE/tts_reused = 0
	/// Assoc list of request error codes
	VAR_PRIVATE/list/tts_errors = list()
	/// Last errored requests' contents
	VAR_PRIVATE/tts_error_raw = ""

	// Simple Moving Average RPS
	VAR_PRIVATE/list/tts_rps_list = list()
	VAR_PRIVATE/tts_sma_rps = 0

	/// Requests per Second (RPS), only real API requests
	VAR_PRIVATE/tts_rps = 0
	VAR_PRIVATE/tts_rps_counter = 0

	/// Total Requests per Second (TRPS), all TTS request, even reused
	VAR_PRIVATE/tts_trps = 0
	VAR_PRIVATE/tts_trps_counter = 0

	/// Reused Requests per Second (RRPS), only reused requests
	VAR_PRIVATE/tts_rrps = 0
	VAR_PRIVATE/tts_rrps_counter = 0

	var/is_enabled = TRUE
	/// List of all available TTS seeds
	var/list/datum/tts_seed/tts_seeds = list()
	/// List of all available TTS providers
	var/list/datum/tts_provider/tts_providers = list()

	VAR_PRIVATE/tts_requests_queue_limit = 100
	VAR_PRIVATE/tts_rps_limit = 11
	VAR_PRIVATE/last_network_fire = 0

	/// General request queue
	VAR_PRIVATE/list/tts_queue = list()
	/// Ffmpeg queue. Is an assoc list. Each entry is a filename mapped to the list of sound processing requests which require it.
	VAR_PRIVATE/list/tts_effects_queue = list()
	/// Playbacks waiting for files FFmpeg is currently writing.
	VAR_PRIVATE/list/tts_effects_processing = list()
	/// Lazy list of request that need to performed to TTS provider API
	VAR_PRIVATE/list/tts_requests_queue

	/// List of currently existing binding of atom and sound channel: `atom` => `sound_channel`.
	VAR_PRIVATE/list/tts_local_channels_by_owner = list()
	/// Active delayed cache cleanup timers keyed by relative filename.
	VAR_PRIVATE/list/tts_cleanup_timers = list()
	/// Per-speaker listener queue end times: `speaker` => list(`listener_ref` => `world.time`).
	VAR_PRIVATE/list/tts_local_channel_busy_until = list()
	/// Per-speaker queued utterance counts: `speaker` => list(`listener_ref` => `count`).
	VAR_PRIVATE/list/tts_local_pending_by_owner = list()
	/// Reverse index of speakers tracked per listener ref for COMSIG_QDELETING cleanup.
	VAR_PRIVATE/list/tts_local_speakers_by_listener = list()
	/// Active 3D sound datum weakrefs keyed by stringified channel number then listener ref.
	VAR_PRIVATE/list/tts_active_threed_by_channel = list()
	/// Timestamp of the last queue-overflow warning to suppress repeated alerts.
	VAR_PRIVATE/last_queue_limit_warning = 0

	/// Mapping of BYOND gender to TTS gender
	VAR_PRIVATE/list/gender_table = list(
		NEUTER = TTS_GENDER_ANY,
		PLURAL = TTS_GENDER_ANY,
		MALE = TTS_GENDER_MALE,
		FEMALE = TTS_GENDER_FEMALE
	)
	/// Is debug mode enabled or not. Information about `sanitized_messages_cache_hit` and `sanitized_messages_cache_miss` is printed to debug logs each SS fire
	VAR_PRIVATE/debug_mode_enabled = FALSE
	/// Whether or not caching of sanitized messages is performed
	VAR_PRIVATE/sanitized_messages_caching = TRUE
	/// Amount of message duplicates that were sanitized current SS fire. Debug purpose only
	VAR_PRIVATE/sanitized_messages_cache_hit = 0
	/// Amount of unique messages that were sanitized current SS fire. Debug purpose only
	VAR_PRIVATE/sanitized_messages_cache_miss = 0
	/// List of all messages that were sanitized as: `meesage md5 hash` => `message`
	VAR_PRIVATE/list/sanitized_messages_cache = list()
	/// Previous generation of sanitized message cache entries for two-generation eviction.
	VAR_PRIVATE/list/sanitized_messages_cache_cold = list()

	/// List of all available TTS seed names
	VAR_PRIVATE/list/tts_seeds_names = list()
	/// List of all available TTS seed names, mapped by donator level for faster access
	VAR_PRIVATE/list/tts_seeds_names_by_donator_levels = list()

	/// List of all tts seeds mapped by TTS gender: `tts gender` => `list of seeds`
	VAR_PRIVATE/list/tts_seeds_by_gender
	/// Replacement map for acronyms for proper TTS spelling. Not private because `replacetext` can use only global procs
	var/list/tts_acronym_replacements
	/// Precompiled targeted regex matching normalized keys in tts_acronym_replacements.
	VAR_PRIVATE/regex/tts_acronym_regex
	/// Replacement map for jobs for proper TTS spelling
	VAR_PRIVATE/list/tts_job_replacements
	/// Whether the rust-g Aho-Corasick automaton for job replacements is initialized
	VAR_PRIVATE/tts_job_replacements_ac_ready = FALSE

/datum/controller/subsystem/tts220/stat_entry(msg)
	msg += "tRPS:[tts_trps] "
	msg += "rRPS:[tts_rrps] "
	msg += "RPS:[tts_rps] "
	msg += "smaRPS:[tts_sma_rps] | "
	msg += "W:[tts_wanted] "
	msg += "F:[tts_request_failed] "
	msg += "S:[tts_request_succeeded] "
	msg += "R:[tts_reused] "
	return ..()

/datum/controller/subsystem/tts220/PreInit()
	. = ..()
	for(var/path in subtypesof(/datum/tts_provider))
		var/datum/tts_provider/provider = new path
		tts_providers[provider.name] += provider

	for(var/path in subtypesof(/datum/tts_seed))
		var/datum/tts_seed/seed = new path
		if(seed.value == "STUB")
			continue
		seed.provider = tts_providers[initial(seed.provider.name)]
		tts_seeds[seed.name] = seed
		tts_seeds_names += seed.name
		tts_seeds_names_by_donator_levels["[seed.required_donator_level]"] += list(seed.name)
		LAZYADDASSOCLIST(tts_seeds_by_gender, seed.gender, seed.name)
	tts_seeds_names = sortTim(tts_seeds_names, GLOBAL_PROC_REF(cmp_text_asc))

/datum/controller/subsystem/tts220/Initialize(start_timeofday)
	if(!CONFIG_GET(flag/tts_enabled))
		is_enabled = FALSE
		ss_flags |= SS_NO_FIRE
		return SS_INIT_NO_NEED

	if(!CONFIG_GET(string/tts_api_url_silero))
		is_enabled = FALSE
		ss_flags |= SS_NO_FIRE
		log_config("TTS_ENABLED is set, but TTS_API_URL_SILERO is empty. Text-to-speech stays disabled.")
		return SS_INIT_NO_NEED

	load_replacements()

	return SS_INIT_SUCCESS

/datum/controller/subsystem/tts220/fire()
	if(last_network_fire + 1 SECONDS <= world.time)
		fire_networking()
	fire_sound_processing()

/datum/controller/subsystem/tts220/proc/fire_networking()
	last_network_fire = world.time

	tts_rps = tts_rps_counter
	tts_rps_counter = 0
	tts_trps = tts_trps_counter
	tts_trps_counter = 0
	tts_rrps = tts_rrps_counter
	tts_rrps_counter = 0

	tts_rps_list += tts_rps
	if(length(tts_rps_list) > 15)
		tts_rps_list.Cut(1,2)

	var/rps_sum = 0
	for(var/rps in tts_rps_list)
		rps_sum += rps
	tts_sma_rps = round(rps_sum / length(tts_rps_list), 0.1)

	var/requests_to_send = min(LAZYLEN(tts_requests_queue), tts_rps_limit)
	if(requests_to_send)
		var/list/requests = LAZYCOPY_RANGE(tts_requests_queue, 1, requests_to_send + 1)
		LAZYCUT(tts_requests_queue, 1, requests_to_send + 1)
		for(var/list/request as anything in requests)
			var/text = request[1]
			var/datum/tts_seed/seed = request[2]
			var/datum/callback/proc_callback = request[3]
			var/datum/tts_provider/provider = seed.provider
			if(!provider.request(text, seed, proc_callback))
				proc_callback.InvokeAsync(null)
				continue
			tts_rps_counter++

	if(sanitized_messages_caching && debug_mode_enabled)
		logger.Log(LOG_CATEGORY_DEBUG, "sanitized_messages_cache: HIT=[sanitized_messages_cache_hit] / MISS=[sanitized_messages_cache_miss]")
		sanitized_messages_cache_hit = 0
		sanitized_messages_cache_miss = 0

/datum/controller/subsystem/tts220/proc/fire_sound_processing()
	dispatch_sound_effect_processing(respect_tick_check = TRUE)

/// Launches queued FFmpeg renders immediately up to the active worker cap.
/datum/controller/subsystem/tts220/proc/dispatch_sound_effect_processing(respect_tick_check = FALSE)
	while(length(tts_effects_queue) && length(tts_effects_processing) < TTS_EFFECTS_MAX_CONCURRENT)
		var/filename = tts_effects_queue[1]
		var/list/requests = tts_effects_queue[filename]
		tts_effects_queue -= filename
		tts_effects_processing[filename] = requests
		INVOKE_ASYNC(src, PROC_REF(process_filename_sound_effect_requests), filename)

		if(respect_tick_check && MC_TICK_CHECK)
			break

/// Completes a queued render and delivers it to the listeners that joined while it ran.
/datum/controller/subsystem/tts220/proc/process_filename_sound_effect_requests(filename)
	var/list/filename_requests = tts_effects_processing[filename]
	var/datum/sound_effects_request/request = filename_requests[1]

	var/rendered = apply_sound_effects(request.filter_arguments, request.original_filename, request.output_filename)
	tts_effects_processing -= filename
	dispatch_sound_effect_processing()
	if(!rendered)
		fdel(request.output_filename)
		SSsounds.clear_sound_length(request.output_filename)
		for(var/datum/sound_effects_request/adjacent_request as anything in filename_requests)
			adjacent_request.on_filter_failure?.InvokeAsync()
		return
	schedule_file_cleanup(request.output_filename)

	for(var/datum/sound_effects_request/adjacent_request as anything in filename_requests)
		adjacent_request.cb.InvokeAsync()

/datum/controller/subsystem/tts220/Recover()
	is_enabled = SStts220.is_enabled
	tts_wanted = SStts220.tts_wanted
	tts_request_failed = SStts220.tts_request_failed
	tts_request_succeeded = SStts220.tts_request_succeeded
	tts_reused = SStts220.tts_reused
	tts_acronym_replacements = SStts220.tts_acronym_replacements
	tts_acronym_regex = SStts220.tts_acronym_regex
	tts_job_replacements = SStts220.tts_job_replacements
	tts_job_replacements_ac_ready = SStts220.tts_job_replacements_ac_ready

/datum/controller/subsystem/tts220/proc/load_replacements()
	tts_acronym_replacements = null
	tts_acronym_regex = null
	tts_job_replacements = null
	tts_job_replacements_ac_ready = FALSE
	if(!fexists(TTS_REPLACEMENTS_FILE_PATH))
		logger.Log(LOG_CATEGORY_DEBUG, "No file for TTS replacements located at: [TTS_REPLACEMENTS_FILE_PATH]. No replacements will be applied for TTS.")
		return

	var/tts_replacements_json = file2text(TTS_REPLACEMENTS_FILE_PATH)
	if(!length(tts_replacements_json))
		logger.Log(LOG_CATEGORY_DEBUG, "TTS replacements file is empty at: [TTS_REPLACEMENTS_FILE_PATH].")
		return

	var/list/replacements = json_decode(tts_replacements_json)
	var/list/raw_acronyms = replacements[TTS_ACRONYM_REPLACEMENTS]
	if(LAZYLEN(raw_acronyms))
		var/list/normalized_acronyms = list()
		for(var/raw_key in raw_acronyms)
			var/normalized_key = LOWER_TEXT(raw_key)
			if(!length_char(normalized_key) || !raw_acronyms[raw_key])
				continue
			normalized_acronyms[normalized_key] = raw_acronyms[raw_key]
		if(length(normalized_acronyms))
			tts_acronym_replacements = normalized_acronyms
			tts_acronym_regex = build_acronym_regex(normalized_acronyms)

	tts_job_replacements = replacements[TTS_JOB_REPLACEMENTS]
	if(LAZYLEN(tts_job_replacements))
		var/list/job_patterns = list()
		var/list/job_values = list()
		for(var/job in tts_job_replacements)
			job_patterns += job
			job_values += tts_job_replacements[job]
		rustg_setup_acreplace_with_options(TTS_JOB_REPLACEMENTS, list("ascii_case_insensitive" = TRUE, "match_kind" = "LeftmostLongest"), job_patterns, job_values)
		if(rustg_acreplace(TTS_JOB_REPLACEMENTS, job_patterns[1]) == job_values[1])
			tts_job_replacements_ac_ready = TRUE

/// Compiles a case-insensitive boundary-checked PCRE trie matching only configured acronym keys.
/datum/controller/subsystem/tts220/proc/build_acronym_regex(list/acronym_map)
	var/list/root = list()
	for(var/key in acronym_map)
		var/key_len = length_char(key)
		if(!key_len)
			continue
		var/list/node = root
		for(var/i in 1 to key_len)
			var/ch = copytext_char(key, i, i + 1)
			if(!node[ch])
				node[ch] = list()
			node = node[ch]
		node[""] = TRUE

	var/body = serialize_acronym_trie_node(root)
	if(!length(body))
		return null
	return new /regex(@"(?<![a-zA-Zа-яёА-ЯЁ0-9])" + body + @"(?![a-zA-Zа-яёА-ЯЁ0-9])", "gm")

/// Serializes a prefix-trie node into a compact PCRE group supporting Cyrillic and ASCII case folding.
/datum/controller/subsystem/tts220/proc/serialize_acronym_trie_node(list/node)
	var/static/list/regex_meta = list(".", "+", "*", "?", "(", ")", "\[", "\]", "{", "}", "|", "^", "$", "\\", "-")
	var/is_end = !!node[""]
	var/list/branches = list()
	for(var/ch in node)
		if(ch == "")
			continue
		var/char_pattern
		if(ch in regex_meta)
			char_pattern = "\\[ch]"
		else
			var/upper_ch = uppertext(ch)
			char_pattern = upper_ch != ch ? "\[[ch][upper_ch]\]" : ch
		branches += "[char_pattern][serialize_acronym_trie_node(node[ch])]"

	if(!length(branches))
		return ""
	if(length(branches) == 1)
		var/single_branch = branches[1]
		return is_end ? "(?:[single_branch])?" : single_branch
	var/joined_branches = branches.Join("|")
	return is_end ? "(?:[joined_branches])?" : "(?:[joined_branches])"

/// Queues or dispatches an asynchronous TTS synthesis HTTP request.
/datum/controller/subsystem/tts220/proc/queue_request(text, datum/tts_seed/seed, datum/callback/proc_callback)
	if(LAZYLEN(tts_requests_queue) >= tts_requests_queue_limit)
		if(world.time - last_queue_limit_warning >= 30 SECONDS)
			last_queue_limit_warning = world.time
			log_game(span_warning("TTS220 request queue limit ([tts_requests_queue_limit]) reached, dropping overflow requests."))
			message_admins(span_warning("TTS220 request queue limit ([tts_requests_queue_limit]) reached, dropping overflow requests."))
		return FALSE

	if(tts_rps_counter < tts_rps_limit)
		var/datum/tts_provider/provider = seed.provider
		if(!provider.request(text, seed, proc_callback))
			return FALSE
		tts_rps_counter++
		return TRUE

	LAZYADD(tts_requests_queue, list(list(text, seed, proc_callback)))
	return TRUE

/// Gets speech from the cache or provider, carrying the optional custom filter to playback.
/datum/controller/subsystem/tts220/proc/get_tts(
	atom/speaker,
	listener,
	message,
	datum/tts_seed/tts_seed,
	is_local = TRUE,
	list/effect_types,
	traits = TTS_TRAIT_RATE_MEDIUM,
	preSFX = null,
	postSFX = null,
	channel_override,
	voice_filter,
)
	set waitfor = FALSE

	if(!is_enabled)
		return
	if(!message)
		return
	var/list/listeners = islist(listener) ? listener : list(listener)
	var/list/valid_listeners = list()
	for(var/mob/current_listener as anything in listeners)
		if(current_listener && GET_CLIENT(current_listener))
			valid_listeners += current_listener
	if(!length(valid_listeners))
		return
	if(ispath(tts_seed) && SStts220.tts_seeds[initial(tts_seed.name)])
		tts_seed = SStts220.tts_seeds[initial(tts_seed.name)]
	if(!istype(tts_seed))
		return

	tts_wanted++
	tts_trps_counter++

	var/datum/tts_provider/provider = tts_seed.provider
	if(!provider.is_enabled)
		return
	if(provider.throttle_check())
		return

	var/dirty_text = message
	var/text = sanitize_tts_input(dirty_text)

	if(!text)
		return

	text = trim(text, MAX_MESSAGE_LEN)

	if(traits & TTS_TRAIT_RATE_FASTER)
		text = provider.rate_faster(text)

	if(traits & TTS_TRAIT_RATE_MEDIUM)
		text = provider.rate_medium(text)

	if(traits & TTS_TRAIT_PITCH_WHISPER)
		text = provider.pitch_whisper(text)

	var/hash = md5(LOWER_TEXT(text))

	var/filename = "data/tts_cache/[tts_seed.name]/[hash]"
	var/list/effect_singletons = list()
	for(var/effect_type in effect_types)
		effect_singletons += GET_SINGLETON_TYPE_LIST(effect_type)

	if(fexists("[filename].ogg"))
		tts_reused++
		tts_rrps_counter++
		schedule_file_cleanup("[filename].ogg")
		play_tts(speaker, valid_listeners, filename, is_local, effect_singletons, preSFX, postSFX, channel_override, voice_filter)
		return

	var/datum/callback/play_tts_cb = CALLBACK(\
		src, PROC_REF(play_tts), speaker, valid_listeners, filename, is_local, effect_singletons, preSFX, postSFX, channel_override, voice_filter
	)

	if(LAZYLEN(tts_queue[filename]))
		tts_reused++
		tts_rrps_counter++
		LAZYADD(tts_queue[filename], play_tts_cb)
		return

	LAZYADD(tts_queue[filename], play_tts_cb)
	if(!queue_request(text, tts_seed, CALLBACK(src, PROC_REF(get_tts_callback), filename, tts_seed)))
		tts_queue -= filename

/// Completes a synthesis HTTP response, caches the waveform, and flushes waiting callbacks.
/datum/controller/subsystem/tts220/proc/get_tts_callback(filename, datum/tts_seed/seed, datum/http_response/response)
	if(isnull(response))
		tts_queue -= filename
		return

	var/datum/tts_provider/provider = seed.provider

	// Bail if it errored
	if(response.errored)
		provider.timed_out_requests++
		tts_queue -= filename
		log_game(span_warning("Error connecting to [provider.name] TTS API. Please inform a maintainer or server host."))
		message_admins(span_warning("Error connecting to [provider.name] TTS API. Please inform a maintainer or server host."))
		return

	if(response.status_code != 200)
		provider.failed_requests++
		tts_queue -= filename
		log_game(span_warning("Error performing [provider.name] TTS API request (Code: [response.status_code])"))
		message_admins(span_warning("Error performing [provider.name] TTS API request (Code: [response.status_code])"))
		tts_request_failed++
		if(response.status_code)
			if(tts_errors["[response.status_code]"])
				tts_errors["[response.status_code]"]++
			else
				tts_errors += "[response.status_code]"
				tts_errors["[response.status_code]"] = 1
		tts_error_raw = response.error
		return

	tts_request_succeeded++

	var/voice = provider.process_response(response)
	if(!voice)
		tts_queue -= filename
		return

	if(!write_voice_file(voice, filename))
		tts_queue -= filename
		return

	schedule_file_cleanup("[filename].ogg")

	for(var/datum/callback/cb in tts_queue[filename])
		cb.InvokeAsync()
		tts_queue[filename] -= cb

	tts_queue -= filename

/// Decodes and writes a synthesized OGG waveform to disk, returning FALSE on write failure.
/datum/controller/subsystem/tts220/proc/write_voice_file(voice, filename)
	rustutils_file_write_b64decode(voice, "[filename].ogg")
	if(!fexists("[filename].ogg"))
		log_runtime("TTS220: failed to write audio into [filename].ogg")
		return FALSE
	return TRUE

/// Groups playbacks waiting for the same filtered waveform and dispatches FFmpeg up to concurrency limits.
/datum/controller/subsystem/tts220/proc/queue_sound_effect_processing(
	pure_filename, filter_arguments, processed_filename, datum/callback/output_tts_cb, datum/callback/on_filter_failure
)
	var/datum/sound_effects_request/request = new("[pure_filename].ogg", processed_filename, filter_arguments, output_tts_cb, on_filter_failure)
	var/list/processing_requests = tts_effects_processing[processed_filename]
	if(processing_requests)
		processing_requests += request
		return
	var/list/queued_requests = tts_effects_queue[processed_filename]
	if(queued_requests)
		queued_requests += request
		return
	if(length(tts_effects_queue) >= TTS_EFFECTS_QUEUE_LIMIT)
		on_filter_failure?.InvokeAsync()
		return
	LAZYADD(tts_effects_queue[processed_filename], request)
	dispatch_sound_effect_processing()

/// Plays cached speech or queues processing using the same filter graph that identifies its output.
/datum/controller/subsystem/tts220/proc/play_tts(
	atom/speaker,
	list/listeners,
	pure_filename,
	is_local = TRUE,
	list/effects,
	preSFX = null,
	postSFX = null,
	channel_override = null,
	voice_filter,
)
	if(!length(listeners))
		return

	if(!length(effects) && !voice_filter)
		output_tts(speaker, listeners, "[pure_filename].ogg", is_local, preSFX, postSFX, channel_override)
		return

	var/list/filename_suffixes = list()
	var/list/ffmpeg_arguments = list()
	var/datum/singleton/sound_effect/complex_effect
	for(var/datum/singleton/sound_effect/effect as anything in effects)
		if(effect.complex)
			complex_effect = effect
			break

		filename_suffixes |= effect.suffix
		ffmpeg_arguments |= effect.ffmpeg_arguments

	var/filter_arguments
	var/filename_suffix
	var/custom_filter_applied = voice_filter && !complex_effect
	if(complex_effect)
		filter_arguments = complex_effect.ffmpeg_arguments
		filename_suffix = complex_effect.suffix
	else
		if(custom_filter_applied)
			ffmpeg_arguments.Insert(1, voice_filter)
		var/filter_chain = ffmpeg_arguments.Join(", ")
		filter_arguments = {"-filter:a "[filter_chain]""}
		if(custom_filter_applied)
			filename_suffix = "_voice_[md5(filter_chain)]"
		else
			sortTim(filename_suffixes, GLOBAL_PROC_REF(cmp_text_asc))
			filename_suffix = filename_suffixes.Join()

	var/filename2play = "[pure_filename][filename_suffix].ogg"
	if(!tts_effects_processing[filename2play] && fexists(filename2play))
		schedule_file_cleanup(filename2play)
		output_tts(speaker, listeners, filename2play, is_local, preSFX, postSFX, channel_override)
		return

	var/datum/callback/output_tts_cb = CALLBACK(src, PROC_REF(output_tts), speaker, listeners, filename2play, is_local, preSFX, postSFX, channel_override)
	var/datum/callback/on_filter_failure
	if(custom_filter_applied)
		on_filter_failure = CALLBACK(src, PROC_REF(play_tts), speaker, listeners, pure_filename, is_local, effects, preSFX, postSFX, channel_override)
	else
		on_filter_failure = CALLBACK(src, PROC_REF(output_tts), speaker, listeners, "[pure_filename].ogg", is_local, preSFX, postSFX, channel_override)
	queue_sound_effect_processing(pure_filename, filter_arguments, filename2play, output_tts_cb, on_filter_failure)

/datum/controller/subsystem/tts220/proc/get_volume_preference_for_channel(channel_override)
	var/static/alist/channel_to_preference = alist(
		CHANNEL_TTS_RADIO = /datum/preference/numeric/volume/sound_tts_radio_volume,
		CHANNEL_TTS_ANNOUNCEMENT = /datum/preference/numeric/volume/sound_tts_volume_announcement,
		CHANNEL_TTS_TELEPATHY = /datum/preference/numeric/volume/sound_tts_volume_telepathy
	)
	return channel_to_preference[channel_override] || /datum/preference/numeric/volume/sound_tts_volume

/// Returns TRUE if a mob is eligible to hear radio TTS synthesis for the given frequency.
/datum/controller/subsystem/tts220/proc/can_hear_radio_tts(mob/hearer, radio_frequency)
	if(!is_enabled || !hearer)
		return FALSE
	if(HAS_TRAIT(hearer, TRAIT_DEAF) || IS_UNCONSCIOUS(hearer))
		return FALSE
	var/client/hearer_client = GET_CLIENT(hearer)
	var/tts_pref = hearer_client?.prefs?.read_preference(/datum/preference/choiced/sound_tts) || TTS_SOUND_OFF
	if(tts_pref != TTS_SOUND_ENABLED)
		return FALSE
	var/radio_tts_pref = hearer_client?.prefs?.read_preference(/datum/preference/choiced/sound_tts_radio) || TTS_SOUND_NO_RADIO
	switch(radio_tts_pref)
		if(TTS_SOUND_NO_RADIO)
			return FALSE
		if(TTS_SOUND_DEPARTMENTAL_RADIO)
			return radio_frequency != FREQ_COMMON
	return TRUE

/// Schedules or dispatches TTS playback to valid listeners while preserving local channel ordering.
/datum/controller/subsystem/tts220/proc/output_tts(
	atom/speaker,
	list/listeners,
	filename2play,
	is_local = TRUE,
	preSFX = null,
	postSFX = null,
	channel_override = null,
)
	var/channel_volume_preference_path = get_volume_preference_for_channel(channel_override)
	var/list/valid_listeners = list()
	var/highest_ping = 0
	for(var/mob/listener as anything in listeners)
		var/client/listener_client = (listener && !QDELETED(listener)) ? GET_CLIENT(listener) : null
		if(!listener_client?.prefs?.read_preference(channel_volume_preference_path))
			continue
		valid_listeners += listener
		if(listener.client)
			highest_ping = max(highest_ping, listener.client.avgping || listener.client.lastping)
	if(!length(valid_listeners))
		return

	var/measured_length = SSsounds.get_sound_length(filename2play) || 0
	var/pre_sfx_length = preSFX ? (SSsounds.get_sound_length(preSFX) || (0.5 SECONDS)) : 0
	var/post_sfx_length = postSFX ? (SSsounds.get_sound_length(postSFX) || (0.5 SECONDS)) : 0
	// highest_ping is in ms while BYOND timers use deciseconds (1 ds = 100 ms); scale for download/jitter margin.
	var/client_playback_offset = TTS_CLIENT_PLAYBACK_BASE_OFFSET + min(ceil(highest_ping / 25), TTS_CLIENT_PLAYBACK_MAX_PING_OFFSET)
	var/sound_length = (measured_length || FILE_CLEANUP_DELAY) + pre_sfx_length + post_sfx_length

	if(!is_local || isnull(speaker))
		var/sound/output = sound(filename2play)
		output.status = SOUND_STREAM
		output.wait = TRUE
		output.environment = SOUND_ENVIRONMENT_NONE
		output.channel = channel_override
		schedule_file_cleanup(filename2play, max(FILE_CLEANUP_DELAY, sound_length + client_playback_offset))
		for(var/mob/listener as anything in valid_listeners)
			var/client/listener_client = GET_CLIENT(listener)
			output.volume = listener_client.prefs.read_preference(channel_volume_preference_path)
			play_sfx_if_exists(listener, preSFX, output)
			SEND_SOUND(listener, output)
			play_sfx_if_exists(listener, postSFX, output)
		return

	var/turf/turf_source = get_turf(speaker)
	if(!turf_source) // 3D sounds need a turf source to calculate position
		return

	var/uses_owner_channel = FALSE
	if(ismob(speaker))
		var/mob/speaking_mob = speaker
		if(GET_CLIENT(speaking_mob) || tts_local_channels_by_owner[speaker])
			uses_owner_channel = TRUE

	if(uses_owner_channel)
		var/owner_channel = get_local_channel_by_owner(speaker)
		if(owner_channel)
			var/queue_step = measured_length ? (measured_length + pre_sfx_length + post_sfx_length) : 0
			var/list/busy_by_listener = tts_local_channel_busy_until[speaker]
			if(!busy_by_listener)
				busy_by_listener = list()
				tts_local_channel_busy_until[speaker] = busy_by_listener
			var/list/pending_by_listener = tts_local_pending_by_owner[speaker]
			var/list/immediate_listeners = list()
			var/list/queued_by_delay = list()
			var/list/overflow_listeners = list()
			var/max_cleanup_delay = 0
			for(var/mob/listener as anything in valid_listeners)
				track_local_listener(speaker, listener)
				var/listener_key = REF(listener)
				var/busy_until = busy_by_listener[listener_key] || 0
				if(busy_until > world.time)
					var/delay = busy_until - world.time
					var/pending_count = LAZYACCESS(pending_by_listener, listener_key) || 0
					if(pending_count < TTS_LOCAL_QUEUE_MAX_PENDING && delay <= TTS_LOCAL_QUEUE_MAX_DELAY)
						if(!pending_by_listener)
							pending_by_listener = list()
							tts_local_pending_by_owner[speaker] = pending_by_listener
						pending_by_listener[listener_key] = pending_count + 1
						busy_by_listener[listener_key] = busy_until + queue_step
						max_cleanup_delay = max(max_cleanup_delay, delay + FILE_CLEANUP_DELAY)
						LAZYADDASSOCLIST(queued_by_delay, "[delay]", listener)
					else
						overflow_listeners += listener
				else
					busy_by_listener[listener_key] = world.time + queue_step
					if(queue_step)
						max_cleanup_delay = max(max_cleanup_delay, queue_step + FILE_CLEANUP_DELAY)
					immediate_listeners += listener

			if(max_cleanup_delay)
				schedule_file_cleanup(filename2play, max_cleanup_delay)

			if(length(immediate_listeners))
				dispatch_local_tts(speaker, immediate_listeners, filename2play, preSFX, postSFX, channel_override, owner_channel, highest_ping, measured_length, pre_sfx_length, post_sfx_length)

			for(var/delay_key in queued_by_delay)
				var/delay = text2num(delay_key)
				var/list/listener_entries = list()
				for(var/mob/queued_listener as anything in queued_by_delay[delay_key])
					listener_entries[REF(queued_listener)] = WEAKREF(queued_listener)
				var/datum/callback/dispatch_cb = CALLBACK(src, PROC_REF(dispatch_queued_local_tts), WEAKREF(speaker), listener_entries, filename2play, preSFX, postSFX, channel_override, owner_channel, queue_step)
				addtimer(dispatch_cb, delay, TIMER_DELETE_ME)

			if(length(overflow_listeners))
				dispatch_local_tts(speaker, overflow_listeners, filename2play, preSFX, postSFX, channel_override, null, highest_ping, measured_length, pre_sfx_length, post_sfx_length)
			return

	dispatch_local_tts(speaker, valid_listeners, filename2play, preSFX, postSFX, channel_override, null, highest_ping, measured_length, pre_sfx_length, post_sfx_length)

/// Executes a delayed local TTS utterance once its owner channel turn arrives.
/datum/controller/subsystem/tts220/proc/dispatch_queued_local_tts(
	datum/weakref/speaker_ref,
	list/listener_entries,
	filename2play,
	preSFX,
	postSFX,
	channel_override,
	owner_channel,
	queue_step,
)
	var/atom/speaker = speaker_ref?.resolve()
	if(!speaker)
		return
	var/list/pending_by_listener = tts_local_pending_by_owner[speaker]
	for(var/listener_key in listener_entries)
		if(!pending_by_listener)
			break
		var/pending_count = (pending_by_listener[listener_key] || 0) - 1
		if(pending_count > 0)
			pending_by_listener[listener_key] = pending_count
		else
			pending_by_listener -= listener_key
	if(QDELETED(speaker))
		return
	if(tts_local_channels_by_owner[speaker] != owner_channel)
		return

	var/list/busy_by_listener = tts_local_channel_busy_until[speaker]
	var/missing_cache_file = istext(filename2play) && findtextEx(filename2play, "data/tts_cache/") == 1 && !fexists(filename2play)
	if(!get_turf(speaker) || missing_cache_file)
		if(queue_step && busy_by_listener)
			for(var/listener_key in listener_entries)
				if(listener_key in busy_by_listener)
					busy_by_listener[listener_key] = max(world.time, (busy_by_listener[listener_key] || world.time) - queue_step)
		return

	var/channel_volume_preference_path = get_volume_preference_for_channel(channel_override)
	var/list/valid_listeners = list()
	var/highest_ping = 0
	for(var/listener_key in listener_entries)
		var/datum/weakref/listener_ref = listener_entries[listener_key]
		var/mob/listener = listener_ref?.resolve()
		var/client/listener_client = listener ? GET_CLIENT(listener) : null
		if(QDELETED(listener) || !listener_client?.prefs?.read_preference(channel_volume_preference_path))
			if(queue_step && busy_by_listener && (listener_key in busy_by_listener))
				busy_by_listener[listener_key] = max(world.time, (busy_by_listener[listener_key] || world.time) - queue_step)
			continue
		valid_listeners += listener
		if(listener.client)
			highest_ping = max(highest_ping, listener.client.avgping || listener.client.lastping)
	if(!length(valid_listeners))
		return

	var/measured_length = SSsounds.get_sound_length(filename2play) || 0
	var/pre_sfx_length = preSFX ? (SSsounds.get_sound_length(preSFX) || (0.5 SECONDS)) : 0
	var/post_sfx_length = postSFX ? (SSsounds.get_sound_length(postSFX) || (0.5 SECONDS)) : 0
	dispatch_local_tts(speaker, valid_listeners, filename2play, preSFX, postSFX, channel_override, owner_channel, highest_ping, measured_length, pre_sfx_length, post_sfx_length)

/// Sends localized TTS playback and registers its 3D tracking datum without cutting off queued audio.
/datum/controller/subsystem/tts220/proc/dispatch_local_tts(
	atom/speaker,
	list/valid_listeners,
	filename2play,
	preSFX,
	postSFX,
	channel_override,
	owner_channel,
	highest_ping,
	measured_length,
	pre_sfx_length,
	post_sfx_length,
)
	var/turf/turf_source = get_turf(speaker)
	if(!turf_source)
		return

	var/channel_volume_preference_path = get_volume_preference_for_channel(channel_override)
	var/sound/output = sound(filename2play)
	output.status = SOUND_STREAM
	output.falloff = SOUND_RANGE
	var/reserved_channel
	var/list/threed_by_listener
	if(owner_channel)
		output.channel = owner_channel
		output.wait = TRUE
		threed_by_listener = tts_active_threed_by_channel["[owner_channel]"]
		if(!threed_by_listener)
			threed_by_listener = list()
			tts_active_threed_by_channel["[owner_channel]"] = threed_by_listener
		for(var/mob/listener as anything in valid_listeners)
			var/listener_key = REF(listener)
			var/datum/weakref/previous_threed_ref = threed_by_listener[listener_key]
			var/datum/threed_sound/previous_threed = previous_threed_ref?.resolve()
			if(previous_threed && !QDELETED(previous_threed))
				previous_threed.detach_listener(listener, FALSE)
			threed_by_listener -= listener_key
	else
		reserved_channel = SSsounds.reserve_sound_channel()
		output.channel = reserved_channel || SSsounds.random_available_channel()

	for(var/mob/listener as anything in valid_listeners)
		var/client/listener_client = GET_CLIENT(listener)
		output.volume = listener_client.prefs.read_preference(channel_volume_preference_path)
		play_sfx_if_exists(listener, preSFX, output)

	output.volume = 100
	var/list/threed_listeners = valid_listeners
	var/mob/self_listener
	if(ismob(speaker))
		var/mob/speaking_mob = speaker
		if(speaking_mob in valid_listeners)
			self_listener = speaking_mob
			threed_listeners = valid_listeners.Copy()
			threed_listeners -= self_listener

	var/sound_length = (measured_length || FILE_CLEANUP_DELAY) + pre_sfx_length + post_sfx_length
	// highest_ping is in ms while BYOND timers use deciseconds (1 ds = 100 ms); scale for download/jitter margin.
	var/client_playback_offset = TTS_CLIENT_PLAYBACK_BASE_OFFSET + min(ceil(highest_ping / 25), TTS_CLIENT_PLAYBACK_MAX_PING_OFFSET)

	if(self_listener)
		self_listener.playsound_local(
			turf_source,
			vol = 100,
			falloff_exponent = SOUND_FALLOFF_EXPONENT,
			channel = output.channel,
			pressure_affected = TRUE,
			sound_to_use = output,
			max_distance = SOUND_RANGE,
			falloff_distance = SOUND_DEFAULT_FALLOFF_DISTANCE,
			distance_multiplier = 1,
			use_reverb = TRUE,
			wait = output.wait,
			volume_preference = channel_volume_preference_path
		)

	if(length(threed_listeners)) // Empty 3d sounds do not pick up listeners anyways
		var/datum/threed_sound/created_threed = new /datum/threed_sound(
			speaker,
			output,
			threed_listeners,
			volume = 100,
			sound_range = SOUND_RANGE,
			sound_length = sound_length + client_playback_offset,
			channel = output.channel,
			preference_volume = channel_volume_preference_path,
			preference_signal = channel_override == CHANNEL_TTS_RADIO ? COMSIG_MOB_TTS_RADIO_VOLUME_PREFERENCE_APPLIED : COMSIG_MOB_TTS_VOLUME_PREFERENCE_APPLIED,
			falloff_exponent = SOUND_FALLOFF_EXPONENT,
			falloff_distance = SOUND_DEFAULT_FALLOFF_DISTANCE,
			pressure_affected = TRUE,
			stop_channel_on_cleanup = FALSE,
		)
		if(owner_channel && !QDELETED(created_threed))
			for(var/mob/listener as anything in threed_listeners)
				threed_by_listener[REF(listener)] = WEAKREF(created_threed)
	if(reserved_channel)
		addtimer(CALLBACK(SSsounds, TYPE_PROC_REF(/datum/controller/subsystem/sounds, free_sound_channel), reserved_channel), sound_length + client_playback_offset, TIMER_DELETE_ME)

	if(postSFX)
		for(var/mob/listener as anything in valid_listeners)
			var/client/listener_client = GET_CLIENT(listener)
			play_sfx(listener, postSFX, listener_client.prefs.read_preference(channel_volume_preference_path), output.environment, output.channel)

/datum/controller/subsystem/tts220/proc/play_sfx_if_exists(mob/listener, sfx, sound/output)
	if(sfx)
		play_sfx(listener, sfx, output.volume, output.environment, output.channel)

/datum/controller/subsystem/tts220/proc/play_sfx(mob/listener, sfx, volume, environment, channel)
	var/sound/output = sound(sfx)
	output.status = SOUND_STREAM
	output.wait = TRUE
	output.volume = volume
	output.environment = environment
	output.channel = channel
	SEND_SOUND(listener, output)

/datum/controller/subsystem/tts220/proc/get_local_channel_by_owner(owner)
	var/channel = tts_local_channels_by_owner[owner]
	if(isnull(channel))
		channel = SSsounds.reserve_sound_channel()
		if(!channel)
			return null
		if(!tts_local_speakers_by_listener[REF(owner)])
			RegisterSignal(owner, COMSIG_QDELETING, PROC_REF(clear_local_actor))
		tts_local_channels_by_owner[owner] = channel
	return channel

/// Releases both owner channel state and listener queue state when a local TTS actor is deleted.
/datum/controller/subsystem/tts220/proc/clear_local_actor(datum/actor)
	SIGNAL_HANDLER

	clear_channel(actor)
	clear_local_listener(actor)
	UnregisterSignal(actor, COMSIG_QDELETING)

/// Releases the owner's reserved channel and clears active playback state on deletion.
/datum/controller/subsystem/tts220/proc/clear_channel(owner)
	SIGNAL_HANDLER

	var/channel = tts_local_channels_by_owner[owner]
	if(channel)
		tts_active_threed_by_channel -= "[channel]"
		SSsounds.free_sound_channel(channel)
	tts_local_channels_by_owner -= owner
	tts_local_channel_busy_until -= owner
	tts_local_pending_by_owner -= owner

/// Subscribes a listener for cleanup of per-speaker local channel queues on deletion.
/datum/controller/subsystem/tts220/proc/track_local_listener(atom/speaker, mob/listener)
	var/listener_key = REF(listener)
	var/list/tracked_speakers = tts_local_speakers_by_listener[listener_key]
	if(!tracked_speakers)
		tracked_speakers = list()
		tts_local_speakers_by_listener[listener_key] = tracked_speakers
		if(isnull(tts_local_channels_by_owner[listener]))
			RegisterSignal(listener, COMSIG_QDELETING, PROC_REF(clear_local_actor))
	tracked_speakers |= WEAKREF(speaker)

/// Drops cached local queue and 3D-tracking entries referencing a deleted listener.
/datum/controller/subsystem/tts220/proc/clear_local_listener(mob/listener)
	SIGNAL_HANDLER

	var/listener_key = REF(listener)
	var/list/speaker_refs = tts_local_speakers_by_listener[listener_key]
	tts_local_speakers_by_listener -= listener_key
	for(var/datum/weakref/speaker_ref as anything in speaker_refs)
		var/atom/speaker = speaker_ref?.resolve()
		if(!speaker)
			continue
		var/list/busy_by_listener = tts_local_channel_busy_until[speaker]
		if(busy_by_listener)
			busy_by_listener -= listener_key
		var/list/pending_by_listener = tts_local_pending_by_owner[speaker]
		if(pending_by_listener)
			pending_by_listener -= listener_key
		var/owner_channel = tts_local_channels_by_owner[speaker]
		if(owner_channel)
			var/list/threed_by_listener = tts_active_threed_by_channel["[owner_channel]"]
			if(threed_by_listener)
				threed_by_listener -= listener_key

/// Schedules or extends deferred cache deletion for a generated TTS file when caching is disabled.
/datum/controller/subsystem/tts220/proc/schedule_file_cleanup(filename, delay = FILE_CLEANUP_DELAY)
	if(!istext(filename) || findtextEx(filename, "data/tts_cache/") != 1 || CONFIG_GET(flag/tts_cache_enabled))
		return
	var/existing_timer = tts_cleanup_timers[filename]
	if(existing_timer)
		if(timeleft(existing_timer) >= delay)
			return
		deltimer(existing_timer)
	tts_cleanup_timers[filename] = addtimer(CALLBACK(src, PROC_REF(cleanup_tts_file), filename), delay, TIMER_STOPPABLE | TIMER_DELETE_ME)

/// Returns TRUE if a cached waveform is still waiting for or undergoing FFmpeg processing.
/datum/controller/subsystem/tts220/proc/is_tts_file_pending_effects(filename)
	for(var/processed_filename in tts_effects_queue)
		for(var/datum/sound_effects_request/request as anything in tts_effects_queue[processed_filename])
			if(request.original_filename == filename)
				return TRUE
	for(var/processed_filename in tts_effects_processing)
		for(var/datum/sound_effects_request/request as anything in tts_effects_processing[processed_filename])
			if(request.original_filename == filename)
				return TRUE
	return FALSE

/// Deletes an expired cache file unless an FFmpeg job still depends on it.
/datum/controller/subsystem/tts220/proc/cleanup_tts_file(filename)
	tts_cleanup_timers -= filename
	if(is_tts_file_pending_effects(filename))
		schedule_file_cleanup(filename, FILE_CLEANUP_DELAY)
		return
	fdel(filename)
	SSsounds.clear_sound_length(filename)

/datum/controller/subsystem/tts220/proc/get_available_seeds(owner)
	var/list/_tts_seeds_names = list()

	var/client/C
	if(istype(owner, /client))
		C = owner
	else if(ismob(owner))
		var/mob/M = owner
		C = M.client
	else
		_tts_seeds_names |= tts_seeds_names
		return _tts_seeds_names

	if(!C)
		_tts_seeds_names |= tts_seeds_names
		return sortTim(_tts_seeds_names, GLOBAL_PROC_REF(cmp_text_asc))

	var/donator_level = C.get_donator_level()

	for(var/level in tts_seeds_names_by_donator_levels)
		if(text2num(level) <= donator_level)
			_tts_seeds_names |= tts_seeds_names_by_donator_levels[level]

	return sortTim(_tts_seeds_names, GLOBAL_PROC_REF(cmp_text_asc))

/datum/controller/subsystem/tts220/proc/get_random_seed(owner)
	return pick(get_available_seeds(owner))

/datum/controller/subsystem/tts220/proc/sanitize_tts_input(message)
	var/hash
	if(sanitized_messages_caching)
		hash = md5(LOWER_TEXT(message))
		var/cached = sanitized_messages_cache[hash]
		if(!cached && sanitized_messages_cache_cold[hash])
			cached = sanitized_messages_cache_cold[hash]
			if(length(sanitized_messages_cache) >= TTS_SANITIZED_CACHE_GEN_LIMIT)
				sanitized_messages_cache_cold = sanitized_messages_cache
				sanitized_messages_cache = list()
			sanitized_messages_cache[hash] = cached
		if(cached)
			sanitized_messages_cache_hit++
			return cached
		sanitized_messages_cache_miss++
	. = message
	. = trim(.)
	var/static/regex/punctuation_check = new(@"[.,?!]\Z")
	if(!punctuation_check.Find(.))
		. += "."
	var/static/regex/html_tags = new(@"<[^>]*>", "g")
	. = html_tags.Replace(., "")
	. = html_decode(.)
	var/static/regex/forbidden_symbols = new(@"[^a-zA-Z0-9а-яА-ЯёЁ,!?+./ \r\n\t:—()-]", "g")
	. = forbidden_symbols.Replace(., "")
	if(tts_acronym_regex && LAZYLEN(tts_acronym_replacements))
		. = replacetext_char(., tts_acronym_regex, GLOBAL_PROC_REF(tts_acronym_replacer))

	if(LAZYLEN(tts_job_replacements))
		if(tts_job_replacements_ac_ready)
			. = rustg_acreplace(TTS_JOB_REPLACEMENTS, .)
		else
			for(var/job in tts_job_replacements)
				. = replacetext_char(., job, tts_job_replacements[job])
	. = rustutils_latin_to_cyrillic(.)

	var/static/regex/decimals = new(@"-?\d+\.\d+", "g")
	. = replacetext_char(., decimals, GLOBAL_PROC_REF(dec_in_words))

	var/static/regex/numbers = new(@"-?\d+", "g")
	. = replacetext_char(., numbers, GLOBAL_PROC_REF(num_in_words))
	if(sanitized_messages_caching)
		if(length(sanitized_messages_cache) >= TTS_SANITIZED_CACHE_GEN_LIMIT)
			sanitized_messages_cache_cold = sanitized_messages_cache
			sanitized_messages_cache = list()
		sanitized_messages_cache[hash] = .

/datum/controller/subsystem/tts220/proc/get_tts_by_gender(gender)
	return LAZYACCESS(tts_seeds_by_gender, get_tts_gender(gender))

/datum/controller/subsystem/tts220/proc/get_tts_gender(gender)
	var/tts_gender = gender_table[gender]
	if(!tts_gender)
		log_runtime("No mapping found for gender `[gender]` in `SStts220.gender_table`")
		return TTS_GENDER_ANY

	return tts_gender

/datum/controller/subsystem/tts220/proc/pick_tts_seed_by_gender(gender, list/allowed_seeds)
	var/tts_gender = SStts220.get_tts_gender(gender)
	var/list/tts_by_gender = LAZYACCESS(SStts220.tts_seeds_by_gender, tts_gender)

	if(tts_by_gender)
		tts_by_gender = tts_by_gender.Copy()
	else
		tts_by_gender = list()

	tts_by_gender |= LAZYACCESS(SStts220.tts_seeds_by_gender, TTS_GENDER_ANY)

	if(!isnull(allowed_seeds))
		var/list/valid_seeds = list()
		for(var/seed in tts_by_gender)
			if(seed in allowed_seeds)
				valid_seeds += seed
		tts_by_gender = valid_seeds

	if(!length(tts_by_gender))
		logger.Log(LOG_CATEGORY_DEBUG, "No tts for gender `[gender]`, tts_gender: `[tts_gender]`")
		return null

	return pick(tts_by_gender)

/// Proc intended to use with `replacetext`. Is global because `replacetext` cant use non globabl procs.
/proc/tts_acronym_replacer(word)
	if(!word || !LAZYLEN(SStts220.tts_acronym_replacements))
		return word

	var/match = SStts220.tts_acronym_replacements[LOWER_TEXT(word)]
	return match || word

/// One playback waiting on a processed TTS file.
/datum/sound_effects_request
	/// Original TTS audio file.
	var/original_filename
	/// Processed audio file, which also identifies the request in the processing queue.
	var/output_filename
	/// FFmpeg arguments captured when the processed filename was chosen.
	var/filter_arguments
	/// Plays the processed file for this request's listeners.
	var/datum/callback/cb
	/// Replays the speech without the custom filter if processing fails.
	var/datum/callback/on_filter_failure

/datum/sound_effects_request/New(original_filename, output_filename, filter_arguments, datum/callback/cb, datum/callback/on_filter_failure)
	src.original_filename = original_filename
	src.output_filename = output_filename
	src.filter_arguments = filter_arguments
	src.cb = cb
	src.on_filter_failure = on_filter_failure

#undef TTS_REPLACEMENTS_FILE_PATH
#undef TTS_ACRONYM_REPLACEMENTS
#undef TTS_JOB_REPLACEMENTS

#undef FILE_CLEANUP_DELAY
#undef TTS_CLIENT_PLAYBACK_BASE_OFFSET
#undef TTS_CLIENT_PLAYBACK_MAX_PING_OFFSET
#undef TTS_LOCAL_QUEUE_MAX_DELAY
#undef TTS_LOCAL_QUEUE_MAX_PENDING
#undef TTS_EFFECTS_MAX_CONCURRENT
#undef TTS_EFFECTS_QUEUE_LIMIT
#undef TTS_SANITIZED_CACHE_GEN_LIMIT
