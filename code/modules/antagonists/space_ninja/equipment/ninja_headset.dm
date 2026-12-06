/obj/item/encryptionkey/spider_clan
	name = "шифроключ клана Паука"
	greyscale_colors = "#143829#67ca86"
	channels = list(RADIO_CHANNEL_SPIDER_CLAN = 1)
	language_data = list(/datum/language/machine = 100)
	special_channels = RADIO_SPECIAL_BINARY | RADIO_SPECIAL_SPIDER_CLAN

/obj/item/radio/headset/spider_clan
	name = "гарнитура клана Паука"
	icon = 'icons/obj/antags/ninja/accessories.dmi'
	icon_state = "headset_green"
	desc = "Поддерживает закрытую связь с кланом и двоичный канал. Приложите к ней чужую гарнитуру, чтобы скопировать её радиоканалы."
	keyslot = /obj/item/encryptionkey/spider_clan
	keylock = RADIO_KEYSLOT_LOCKED
	freqlock = RADIO_FREQENCY_LOCKED
	freerange = TRUE

/obj/item/radio/headset/spider_clan/Initialize(mapload)
	. = ..()
	set_frequency(FREQ_SPIDER_CLAN)

/obj/item/radio/headset/spider_clan/install_key(mob/living/user, obj/item/encryptionkey/key)
	balloon_alert(user, "нужна гарнитура с ключом!")
	return ITEM_INTERACT_BLOCKING

/obj/item/radio/headset/spider_clan/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(!istype(tool, /obj/item/radio/headset) || tool == src)
		return ..()
	var/obj/item/radio/headset/sample = tool
	if(loc != user || !user.is_holding(sample))
		return ITEM_INTERACT_BLOCKING
	balloon_alert(user, "копирование каналов...")
	if(!do_after(user, 2 SECONDS, target = src) || QDELETED(sample) || loc != user || !user.is_holding(sample) || !keyslot)
		return ITEM_INTERACT_BLOCKING
	for(var/channel in sample.channels)
		keyslot.channels[channel] = 1
	keyslot.special_channels |= sample.special_channels
	recalculateChannels()
	balloon_alert(user, "каналы скопированы")
	return ITEM_INTERACT_SUCCESS
