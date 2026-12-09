# Minigame success conditions

`SceneManager.evaluate_tasks()` returns independent `cake`, `banners`, and `table` booleans for the current scene. False means the task does not currently satisfy its requirements; unfinished or incorrect arrangements remain editable. All correctness checks use the real state revealed by the camera, regardless of which view is currently active. Reading individual results never starts a cutscene or changes story progression. Story completion requires **all three activities to be finished**. At least two successes select the successful ending; two or three failures select the failed ending. `evaluate_task_completion()` reports finished state separately from correctness:

- Cake: baked cake placed on its plate and all three frosting bags applied, regardless of recipe correctness.
- Decoration: all thirteen banner markers occupied and all ten inflated balloons attached to the wall, regardless of the visible letter order. A balloon in the hand or on the pump does not count; removing one from the wall makes decoration unfinished again.
- Table: all nine layers at all four seats, including all four name cards, regardless of guest order.

Missing any banner, attached balloon, frosting step, dish, utensil, glass, stand, or name card blocks the ending even if the other two activities succeeded. Fully finishing a task incorrectly still counts as finished, while its individual result remains `FAIL`.

In both editor and exported builds, the manager monitors task results every 0.5 seconds without starting story playback. After all three activities are finished, the player must press **G to open the gallery**. Only opening the gallery submits the current real task results and starts the existing `cutscene_2` sequence for either outcome. The majority result is stored at that point: two or three successes lead to `good_end`, while two or three failures lead to `bad_end`, after the final photo. Later photo-reveal changes do not alter this selected outcome. Active dialogue and card close-ups delay the transition until they close. A per-round latch prevents repeat playback and resets in `start_game()`.

In debug builds, the manager prints only changed results in the editor's **Output** panel, for example `[Minigame] Cake: SUCCESS`, `[Minigame] Banner: FAIL`, and `[Minigame] Table Setting: FAIL`. `FAIL` also covers unfinished work. Opening the gallery calls `submit_from_gallery()`. It checks that all three activities are finished, then selects and starts either ending. `check_correct()` is a read-only success query; it never starts a cutscene. T only prints diagnostics. Finishing the last task, taking a photo, or leaving a card/dialogue does not auto-submit an already open gallery; open it again with G to submit the updated results. `print_task_results()` can also be called explicitly. `[Ending]` messages show which activity is still unfinished, whether dialogue/card viewing is delaying playback, or which ending is starting. No result text, HUD, or prompts appear in the game.

The final photo prompt enables the ending before displaying “Press C”, so the player can follow that instruction without another dialogue click. Final reveal ends the old photo timeline and frees its closing layout before starting the selected ending; otherwise its cleanup can hide the new dialogue. Both endings continue to the credits screen.

## Cake

The recipe is sugar ×1, flour ×3, milkCarton ×1, saltShaker ×1, eggCarton ×3, butter ×1, vanillaExtract ×1, and bakingPowder ×1. Addition order does not matter. Missing, excess, substituted, or extra ingredients fail.

The recipe travels with the batter from mixer bowl to cake pan to oven and then to `DecorationCake`. Emptying the mixer starts a fresh batch. The oven snapshots the actual pan contents, so additions to the mixer after pouring cannot change or contaminate that pan or its baked cake. The cake must also be baked and decorated with all three distinct bags: white frosting, pink top frosting, and red ribbon piping. Repeated use of one bag cannot replace a missing bag. A newly transferred baked cake resets its frosting state. The tray, cake, bottom frosting, top frosting, and ribbon use ordered transparent layers with small camera-facing depth separations so they do not fight for the same depth. The old `got a cake ready` transfer log is removed; the last required decoration immediately reports `[Minigame] Cake: SUCCESS` if the recipe is correct. Failure output explains missing frosting, incorrect ingredient counts, or unexpected ingredients. Camera reveal checks only the cake's own baked recipe and does not submit the other tasks.

Sugar and flour retain their own correctly labelled jar artwork in both open and closed states instead of randomly swapping. Ingredients, frosting bags, and the recipe tin show a small English name above their artwork when aimed at during normal play. Labels describe the actual ingredient added to the recipe.

The kitchen has a separate butter-stick source using the supplied artwork. Butter and the egg carton retain their own artwork instead of swapping appearances. Butter portions, flour, and sugar are counted by the mixer under their canonical recipe IDs. Egg and butter portions enter the mixer without rotating; other portions keep their pouring rotation. Mixer-bowl pouring retains its valid bowl texture throughout the transfer to the cake pan. Butter floats on hover and returns to its countertop position when the player looks away; its stationary hit area includes the lifted artwork.

After the baked cake is retrieved from the oven, a small arrow marks the cake plate. Placing it there highlights the three unused frosting bags. Holding an unused bag points back to the cake; each applied bag's arrow disappears, and a completely decorated cake has no arrows. Hover names and arrows hide in card close-ups, photo cameras, wall focus, and story playback. No balloon guidance is added.

The recipe card labels sugar/flour/milk in cups, eggs individually, butter in sticks, and salt/vanilla/baking powder in teaspoons. Counts are unchanged. All eight lines fit on the card. Left-clicking any screen position (including the text or background) closes the card without interacting with objects behind it.

## Banners

`DecorationWall.check_completion()` reads the real letters revealed by the camera (`camera_letter()` / `item_id`) in banner-marker order and requires exactly `HAPPYBIRTHDAY`. The normal view can show substituted letters; those visual substitutions never determine success. Identical real letters are interchangeable regardless of the source marker or pennant instance. A missing letter or incorrect real-letter order fails. Entering or leaving camera view cannot change the result. Banner correctness still depends on the letters; decoration completion additionally requires all ten balloons attached to the wall. Banner removal, return to the box, and rearrangement remain available after success.

## Table

The door-side `SeatHead` setting is removed. Cabinet stacks contain four items and name cards are shuffled from Amber, Clay, Diane, and Lindsey, with no Mary card. The cabinet provides six stacks: chargers, plates, cutlery bundles, glasses, stands, and cards. One bundle per seat places the napkin, fork, knife, and spoon together; the four individual layers still count toward completion. Every seat needs all nine existing layers: charger, plate, napkin, fork, knife, spoon, glass, place-card stand, and place card.

Facing the kitchen (world −X), use these positions:

| Position | Marker | Required card |
| --- | --- | --- |
| Left, far | SeatNorthWest | Amber |
| Left, near | SeatNorthEast | Clay |
| Right, far | SeatSouthWest | Diane |
| Right, near | SeatSouthEast | Lindsey |

The existing artwork spells the fourth guest `Lindsey` (the requested Lindsay); its resource name is retained, while the held label displays `Lindsay`. Only the top held card shows its name. Cards can be picked up at any time, including after success, and exchanged with an occupied card position. Taking a card clears completion until every guest is correctly seated again. Expected names are editable on each marker through `expected_guest`. Complete tableware with swapped names still fails; correct names with any missing layer also fail.

## Verification

Run `tests/minigame_conditions_test.tscn` for successful and failing recipes, order-independent ingredients, baked-recipe preservation, all three frosting bags, independent camera reveal, missing/swapped banner letters, banner-letter correctness, ten-balloon decoration completion, and holding/removing/reattaching the tenth balloon, four-person inventory and spatial mapping, wrong names, missing tableware, normal-view/camera-truth disagreement in both directions, camera-toggle invariance, and all eight correctness combinations selecting success/failure endings only after G, each unfinished activity blocking two otherwise successful tasks, read-only polling/status checks, gallery-only submission, dialogue deferral, and one-time playback. `tests/table_setting_flow_test.tscn` covers four-person cabinet-to-table interaction, and `tests/decoration_flow_test.tscn` covers placement/removal/return interaction.

`tests/kitchen_usability_test.tscn` checks aisle reachability for all sixteen kitchen objects in normal and alternate-art modes, full ingredient pickup/pouring through the player dispatcher, egg/butter rotation suppression, butter hover/return/click stability, continuous mixer-bowl pour artwork, recipe wording/fit, and closing the card by clicking its text, edge, or screen background.

`tests/completion_cutscene_test.tscn` loads the real kitchen and verifies waiting while table setting is unfinished, waiting even after every activity is finished, then entry through the actual G key with correct cake + camera-revealed banners and a fully set but incorrectly named table, card-close deferral, leaving banner focus, each camera handoff, the final-photo story signal, both ending timelines, stable visible dialogue after the photo prompt, and the actual credits screen. Use `-- --bad-ending` for two failures and `-- --all-failed` for three failures. Native runs press C through the real photo input and timer; `--capture-ending` captures the visible ending and credits.

`tests/kitchen_guidance_test.tscn` checks correct sugar/flour art in forced alternate mode, every ingredient/tin hover name and clickable target, real oven-to-cake transfer, all three frosting pickup/application steps, used-bag cleanup, and hiding hints in card/photo/story views. Run with `-- --capture-hints` in a native window to capture the hover names and arrows.

`tests/cake_recipe_flow_test.tscn` follows real player interactions from all recipe ingredients through mixing, pouring, baking, cake-plate transfer and all three frosting bags. It checks successful output, preserves the pan recipe when the mixer is used again after pouring, and verifies a fully decorated wrong-recipe cake fails with a specific quantity explanation.
