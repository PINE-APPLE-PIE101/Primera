/// Extracted food should go into the user's free hand, including food that remains unpacked.
/datum/unit_test/deep_fryer_servings/Run()
	var/mob/living/carbon/human/operator = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	var/obj/machinery/deepfryer/fryer = allocate(/obj/machinery/deepfryer, run_loc_floor_bottom_left)
	var/obj/item/food/breaded_vox/early_batch = allocate(/obj/item/food/breaded_vox, fryer)

	fryer.start_fry(early_batch, operator)
	fryer.attack_hand(operator)
	TEST_ASSERT(operator.is_holding(early_batch), "An early batch must return to a free hand without becoming a bucket.")
	operator.dropItemToGround(early_batch)

	for(var/batch_type in list(/obj/item/food/breaded_vox, /obj/item/food/breaded_vox/sparra))
		var/obj/item/food/breaded_vox/batch = allocate(batch_type, fryer)
		fryer.start_fry(batch, operator)
		fryer.process(30)
		fryer.attack_hand(operator)
		var/obj/item/storage/kentucky_fried_vox/bucket = locate() in operator.get_held_items()
		TEST_ASSERT_NOTNULL(bucket, "A cooked batch must yield a bucket in the user's hand.")
		allocated += bucket
		TEST_ASSERT(QDELETED(batch), "Packing the servings must consume the fried batch.")
		var/expected_servings = batch_type == /obj/item/food/breaded_vox ? 6 : 3
		TEST_ASSERT_EQUAL(length(bucket.contents), expected_servings, "The resulting bucket must contain the correct number of servings.")
		operator.dropItemToGround(bucket)
