# Minigame success conditions

`SceneManager.evaluate_tasks()` returns independent `cake`, `banners`, and `table` booleans for the current scene. False means the task does not currently satisfy its requirements; unfinished or incorrect arrangements remain editable. These checks never start a cutscene or change story progression.

When running from Godot in a debug build, the manager checks every 0.5 seconds and prints only changed results in the editor's **Output** panel, for example `[Minigame] Cake: SUCCESS`, `[Minigame] Banner: FAIL`, and `[Minigame] Table Setting: FAIL`. `FAIL` also covers unfinished work. Opening the existing scrapbook calls `check_correct()`, which prints all three current results again and returns their combined boolean. `print_task_results()` can also be called explicitly. No result text, HUD, or prompts appear in the game.

## Cake

The recipe is sugar ×1, flour ×3, milkCarton ×1, saltShaker ×1, eggCarton ×3, butter ×1, vanillaExtract ×1, and bakingPowder ×1. Addition order does not matter. Missing, excess, substituted, or extra ingredients fail.

The oven snapshots the recipe when baking starts and carries it with the baked pan to `DecorationCake`. Later mixer changes cannot repair an already baked cake. The cake must also be baked and decorated with all three distinct bags: white frosting, pink top frosting, and red ribbon piping. Repeated use of one bag cannot replace a missing bag. A newly transferred baked cake resets its frosting state. The tray, cake, bottom frosting, top frosting, and ribbon use ordered transparent layers with small camera-facing depth separations so they do not fight for the same depth. The old `got a cake ready` transfer log is removed; only the actual success check prints `[Minigame] Cake: SUCCESS`. Camera reveal checks only the cake's own baked recipe and does not submit the other tasks.

The kitchen has a separate butter-stick source using the supplied artwork. Butter and the egg carton retain their own artwork instead of swapping appearances. Butter portions, flour, and sugar are counted by the mixer under their canonical recipe IDs. Egg and butter portions enter the mixer without rotating; other portions keep their pouring rotation. Mixer-bowl pouring retains its valid bowl texture throughout the transfer to the cake pan. Butter floats on hover and returns to its countertop position when the player looks away; its stationary hit area includes the lifted artwork.

The recipe card labels sugar/flour/milk in cups, eggs individually, butter in sticks, and salt/vanilla/baking powder in teaspoons. Counts are unchanged. All eight lines fit on the card. Left-clicking any screen position (including the text or background) closes the card without interacting with objects behind it.

## Banners

`DecorationWall.check_completion()` reads the currently displayed letters in banner-marker order and requires exactly `HAPPYBIRTHDAY`. Identical letters are interchangeable regardless of their source markers or hidden original IDs. A missing letter or incorrect visible order fails. Camera reveal is judged by the letters it displays. Balloons have no success requirement. Banner removal, return to the box, and rearrangement remain available after success.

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

Run `tests/minigame_conditions_test.tscn` for successful and failing recipes, order-independent ingredients, baked-recipe preservation, all three frosting bags, independent camera reveal, missing/swapped banner letters, balloon-independent banner success, four-person inventory and spatial mapping, wrong names, missing tableware, and combined completion. `tests/table_setting_flow_test.tscn` covers four-person cabinet-to-table interaction, and `tests/decoration_flow_test.tscn` covers placement/removal/return interaction.

`tests/kitchen_usability_test.tscn` checks aisle reachability for all sixteen kitchen objects in normal and alternate-art modes, full ingredient pickup/pouring through the player dispatcher, egg/butter rotation suppression, butter hover/return/click stability, continuous mixer-bowl pour artwork, recipe wording/fit, and closing the card by clicking its text, edge, or screen background.
