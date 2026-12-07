/obj/item/tanya_normandy_camera
	name = "Дельта"
	desc = "Синий портативный передатчик изображения. Нажмите на него в руке, чтобы включить или выключить камеру реле Тани."
	icon = 'icons/obj/devices/tracker.dmi'
	icon_state = "pinpointer_crew"
	inhand_icon_state = "electronic"
	lefthand_file = 'icons/mob/inhands/items/devices_lefthand.dmi'
	righthand_file = 'icons/mob/inhands/items/devices_righthand.dmi'
	w_class = WEIGHT_CLASS_SMALL
	slot_flags = ITEM_SLOT_BELT
	/// Label advertised in the paired relay's camera list.
	var/feed_name = "Нормандия"
	/// The transmitter stays active until its carrier switches it off.
	var/active = FALSE
	/// Receiver paired when the device is placed on the map.
	var/datum/weakref/receiver_ref

/obj/item/tanya_normandy_camera/Initialize(mapload)
	. = ..()
	if(mapload)
		return INITIALIZE_HINT_LATELOAD

/obj/item/tanya_normandy_camera/LateInitialize()
	var/obj/machinery/tanya_relay/centcom/receiver
	var/closest = INFINITY
	for(var/obj/machinery/tanya_relay/centcom/candidate as anything in SSmachines.get_machines_by_type(/obj/machinery/tanya_relay/centcom))
		if(candidate.z != z)
			continue
		var/distance = get_dist(src, candidate)
		if(distance < closest)
			receiver = candidate
			closest = distance
	if(receiver)
		pair_receiver(receiver)

/// Keep the same receiver as the item travels between areas or levels.
/obj/item/tanya_normandy_camera/proc/pair_receiver(obj/machinery/tanya_relay/centcom/receiver)
	if(!istype(receiver) || QDELETED(receiver) || receiver_ref)
		return FALSE
	receiver_ref = WEAKREF(receiver)
	receiver.normandy_cameras += src
	return TRUE

/obj/item/tanya_normandy_camera/Destroy()
	var/obj/machinery/tanya_relay/receiver = receiver_ref?.resolve()
	if(receiver)
		receiver.normandy_cameras -= src
	return ..()

/obj/item/tanya_normandy_camera/attack_self(mob/living/user)
	if(!user.is_holding(src))
		return
	active = !active
	update_appearance(UPDATE_OVERLAYS)
	balloon_alert(user, active ? "камера включена" : "камера выключена")
	return TRUE

/obj/item/tanya_normandy_camera/update_overlays()
	. = ..()
	if(active)
		. += mutable_appearance('modular_bandastation/overmap/icons/tanya_normandy.dmi', "active")

/// Follow the transmitter's world tile through pockets and nested containers.
/obj/item/tanya_normandy_camera/proc/transmission_turf(obj/machinery/tanya_relay/receiver)
	if(!active || QDELETED(src) || QDELETED(receiver) || receiver_ref?.resolve() != receiver)
		return null
	return get_turf(src)

/obj/machinery/tanya_relay
	/// Portable feeds paired to this receiver, separate from the station camera subsystem.
	var/list/obj/item/tanya_normandy_camera/normandy_cameras = list()
	/// Selected portable feed to keep centred while it is transmitting.
	var/datum/weakref/normandy_camera_ref

/obj/machinery/tanya_relay/proc/set_normandy_camera(obj/item/tanya_normandy_camera/source)
	if(!can_operate(operator) || !(source in normandy_cameras))
		return FALSE
	var/turf/destination = source.transmission_turf(src)
	if(!destination)
		return FALSE
	focus_camera_at(destination)
	normandy_camera_ref = WEAKREF(source)
	return TRUE

/obj/machinery/tanya_relay/proc/update_normandy_camera()
	if(!normandy_camera_ref)
		return
	var/obj/item/tanya_normandy_camera/source = normandy_camera_ref.resolve()
	var/turf/destination = source?.transmission_turf(src)
	if(!destination)
		normandy_camera_ref = null
		return
	if(camera_eye && camera_eye.loc != destination)
		camera_eye.setLoc(destination)
