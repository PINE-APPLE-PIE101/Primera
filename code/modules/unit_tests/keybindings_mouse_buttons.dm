/// Side mouse buttons arrive from the map in MouseDown/MouseUp/Click: this is how Dream Seeker 516 reports them.
/datum/unit_test/keybindings_mouse_buttons
	var/action_triggers = 0

/datum/unit_test/keybindings_mouse_buttons/proc/on_action_trigger(datum/source)
	SIGNAL_HANDLER
	action_triggers++

/datum/unit_test/keybindings_mouse_buttons/Run()
	action_triggers = 0
	TEST_ASSERT_EQUAL(mouse_event_side_button_key("icon-x=1;icon-y=32;xbutton1=1;button=xbutton1;screen-loc=6:1,5:32"), MOUSE_SIDE_BUTTON_BACK, "back button did not map to Mouse4")
	TEST_ASSERT_EQUAL(mouse_event_side_button_key("icon-x=1;icon-y=32;xbutton2=1;button=xbutton2;screen-loc=6:1,5:32"), MOUSE_SIDE_BUTTON_FORWARD, "forward button did not map to Mouse5")
	TEST_ASSERT_EQUAL(mouse_event_side_button_key("xbutton1=1;shift=1;button=xbutton1"), MOUSE_SIDE_BUTTON_BACK, "Shift + side button dropped the mouse button")
	TEST_ASSERT_NULL(mouse_event_side_button_key("icon-x=1;icon-y=32;left=1;button=left;screen-loc=6:1,5:32"), "LMB was treated as a side button")
	TEST_ASSERT_NULL(mouse_event_side_button_key("right=1;button=right"), "RMB was treated as a side button")
	TEST_ASSERT_NULL(mouse_event_side_button_key("middle=1;button=middle"), "MMB was treated as a side button")
	TEST_ASSERT_NULL(mouse_event_side_button_key("left=1;xbutton1=1;button=left"), "LMB with held side button was treated as a side button")
	TEST_ASSERT_NULL(mouse_event_side_button_key(null), "null params returned a mouse button")

	TEST_ASSERT_EQUAL(mouse_event_modifier_flags(null), NONE, "null params returned modifier flags")
	TEST_ASSERT_EQUAL(mouse_event_modifier_flags("xbutton1=1;button=xbutton1"), NONE, "unmodified side button returned modifier flags")
	TEST_ASSERT_EQUAL(mouse_event_modifier_flags("xbutton1=1;alt=1;button=xbutton1"), KEYBIND_MOD_ALT, "Alt modifier from map event was lost")
	TEST_ASSERT_EQUAL(mouse_event_modifier_flags("xbutton2=1;ctrl=1;shift=1;button=xbutton2"), KEYBIND_MOD_CTRL | KEYBIND_MOD_SHIFT, "Ctrl+Shift modifiers from map event were lost")

	TEST_ASSERT(keybind_is_mouse_button("Mouse4"), "Mouse4 was not recognized as a mouse button")
	TEST_ASSERT(keybind_is_mouse_button("ShiftMouse5"), "Shift+Mouse5 was not recognized as a mouse button")
	TEST_ASSERT(keybind_is_mouse_button("AltCtrlMouse4"), "Alt+Ctrl+Mouse4 was not recognized as a mouse button")
	for(var/key in list("M", "CtrlM", "Numpad4", "F5", "Northeast", "Space"))
		TEST_ASSERT(!keybind_is_mouse_button(key), "key [key] was falsely recognized as a mouse button")

	var/list/zero_loc = get_loc_from_mousepos(0, 0, 0, 0, null)
	TEST_ASSERT_NULL(zero_loc[1], "zero window size should return a null turf")
	var/list/null_loc = get_loc_from_mousepos(null, null, null, null, null)
	TEST_ASSERT_NULL(null_loc[1], "null coordinates should not fail with division by zero")

	TEST_ASSERT_EQUAL(format_action_keybind_label("Mouse4"), "M4", "Mouse4 should shorten to M4")
	TEST_ASSERT_EQUAL(format_action_keybind_label("Mouse5"), "M5", "Mouse5 should shorten to M5")
	TEST_ASSERT_EQUAL(format_action_keybind_label("ShiftMouse4"), "ShiftM4", "ShiftMouse4 should shorten to ShiftM4")
	TEST_ASSERT_EQUAL(format_action_keybind_label("AltCtrlShiftMouse5"), "AltCtrlShiftM5", "AltCtrlShiftMouse5 should shorten to AltCtrlShiftM5")
	TEST_ASSERT_EQUAL(format_action_keybind_label("Q"), "Q", "ordinary keys should not be altered")
	TEST_ASSERT_NULL(format_action_keybind_label(null), "null label should remain null")

	var/atom/movable/screen/movable/action_button/button = allocate(__IMPLIED_TYPE__)
	button.update_keybind_maptext("ShiftMouse4")
	TEST_ASSERT_NOTNULL(button.keybind_maptext, "action button keybind maptext was not created")
	TEST_ASSERT(findtextEx(button.keybind_maptext.maptext, ">ShiftM4<"), "action button should display shortened label ShiftM4")

	var/mob/living/carbon/human/consistent/actor = allocate(__IMPLIED_TYPE__)
	var/datum/action/test_action = allocate(__IMPLIED_TYPE__, actor)
	RegisterSignal(test_action, COMSIG_ACTION_TRIGGER, PROC_REF(on_action_trigger))
	test_action.Grant(actor)
	test_action.set_key("ShiftMouse4")

	actor.key_down("Mouse4", null, "Mouse4")
	TEST_ASSERT_EQUAL(action_triggers, 0, "pressing Mouse4 without Shift should not trigger ShiftMouse4 keybind")
	actor.next_click = 0
	actor.key_down("Mouse4", null, "ShiftMouse4")
	TEST_ASSERT_EQUAL(action_triggers, 1, "pressing ShiftMouse4 should trigger the action")
	UnregisterSignal(test_action, COMSIG_ACTION_TRIGGER)
