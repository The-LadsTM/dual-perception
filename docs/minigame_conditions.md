# Minigame success conditions

`SceneManager.evaluate_tasks()` returns independent `cake`, `banners`, and `table` booleans for the current scene. False means the task does not currently satisfy its requirements; unfinished or incorrect arrangements remain editable. These checks never start a cutscene or change story progression.

When running from Godot in a debug build, the manager checks every 0.5 seconds and prints only changed results in the editor's **Output** panel, for example `[Minigame] Cake: SUCCESS`, `[Minigame] Banner: FAIL`, and `[Minigame] Table Setting: FAIL`. `FAIL` also covers unfinished work. Opening the existing scrapbook calls `check_correct()`, which prints all three current results again and returns their combined boolean. `print_task_results()` can also be called explicitly. No result text, HUD, or prompts appear in the game.

## Cake

The recipe is sugar ×1, flour ×3, milkCarton ×1, saltShaker ×1, eggCarton ×3, butter ×1, vanillaExtract ×1, and bakingPowder ×1. Addition order does not matter. Missing, excess, substituted, or extra ingredients fail.

The oven snapshots the recipe when baking starts and carries it with the baked pan to `DecorationCake`. Later mixer changes cannot repair an already baked cake. The cake must also be baked and decorated with all three distinct bags: white frosting, pink top frosting, and red ribbon piping. Repeated use of one bag cannot replace a missing bag. A newly transferred baked cake resets its frosting state. Camera reveal checks only the cake's own baked recipe and does not submit the other tasks.

## Banners

`DecorationWall.check_completion()` reads actual pennant item IDs in banner-marker order and requires exactly `HAPPYBIRTHDAY`. A missing letter or incorrect order fails. Balloons have no success requirement. The actual IDs remain authoritative when the camera reveals different artwork. Banner removal, return to the box, and rearrangement remain available after success.

## Table

The door-side `SeatHead` setting is removed. Cabinet stacks contain four items and name cards are shuffled from Amber, Clay, Diane, and Lindsey, with no Mary card. Every seat needs all nine existing layers: charger, plate, napkin, fork, knife, spoon, glass, place-card stand, and place card.

Facing the kitchen (world −X), use these positions:

| Position | Marker | Required card |
| --- | --- | --- |
| Left, far | SeatNorthWest | Amber |
| Left, near | SeatNorthEast | Clay |
| Right, far | SeatSouthWest | Diane |
| Right, near | SeatSouthEast | Lindsey |

The existing artwork spells the fourth guest `Lindsey` (the requested Lindsay); its resource name is retained. Expected names are editable on each marker through `expected_guest`. Complete tableware with swapped names still fails; correct names with any missing layer also fail.

## Verification

Run `tests/minigame_conditions_test.tscn` for successful and failing recipes, order-independent ingredients, baked-recipe preservation, all three frosting bags, independent camera reveal, missing/swapped banner letters, balloon-independent banner success, four-person inventory and spatial mapping, wrong names, missing tableware, and combined completion. `tests/table_setting_flow_test.tscn` covers four-person cabinet-to-table interaction, and `tests/decoration_flow_test.tscn` covers placement/removal/return interaction.
