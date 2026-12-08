# Kitchen decoration minigame

The kitchen scene includes `DecorationStation` on the living-room wall above the fireplace. Its banner box, balloon weight, and pump sit on the coffee table.

## Interaction

- The box supplies the 13 pennants in `HAPPY BIRTHDAY`, shuffled without replacement. Any banner can use any empty banner marker.
- Only banner markers show crossed tape, with stable variations in strip size, angle, offset, and shade. There are no ghost decorations, instructions, counts, reticles, or hovering object-name labels on the box or china cabinet.
- Held pennants smoothly approach nearby empty markers, floating 0.06 units in front at 1.08 scale. A fresh click attaches at 1.0 scale. Empty-handed clicks on attached banner artwork take it down for rearrangement, revealing its tape again. With a banner in hand, click its box to put it back into the shuffled inventory. A later draw reuses that same banner and preserves its revealed/alternate artwork. All banners remain editable after the box is empty or the arrangement is complete.
- Banner and balloon draws have no required order. The balloon weight beside the box supplies ten deflated balloons in random order: variants 1–5, exactly two each. Actual artwork colors are 1/2/5 pink (six total), 3/4 green (four total), and remain consistent through inflation and attachment.
- Aim a deflated balloon at the pump to lerp it to the nozzle, turning it upside down by 180 degrees. Click to inflate it on the pump. Inflation takes 0.45 seconds and changes to its matching inflated `hand` image. Click the pump again after inflation finishes to retrieve it.
- An inflated balloon smoothly follows the aimed position anywhere on the front of the decoration wall. Click to attach it at that exact point. Only attachment changes the image to its corresponding ribbon/string version. Inflating, inflated, and attached balloons always face the active camera. Their balloon/ribbon/string sprites use foreground render priority with depth testing disabled so pennants and cords cannot cover them. There are no balloon markers or tape, and deflated balloons cannot be attached.
- With empty hands, click an attached balloon's visible artwork to take it down, then click another wall point to attach it again. Pickup restores its inflated hand image without changing its variant or color or requiring another inflation. Balloons take precedence over banners they visibly cover; transparent image margins let clicks through. Removing and replacing decorations updates the arrangement count without adding inventory.
- The occupied pump blocks further supply draws until its balloon is retrieved, keeping the player's hands available. Held decorations also block additional draws. Empty supplies cannot create extras.
- Looking at the balloon weight with empty hands lifts and bobs its bag using the same hover motion as the pepper shaker. Looking away, holding an item, or exhausting the balloon supply returns it to rest. Its collider stays still.
- **F** focuses/leaves the wall; **Esc** also leaves. Normal movement and placement work without focusing the wall. Focus sets eye height and aim to the midpoint between the two strings, uses the wall's `focus_fov`, and extends interaction reach to cover the edges. Leaving restores the original camera positions and fields of view. The kitchen's focus point stands in front of the coffee table.

## Editing

Open `prefabs/decoration_station.tscn`, or enable editable children on the kitchen's station instance.

- `DecorationWall/BannerSlots`: editable `Marker3D` nodes; positions and rotations determine final pennant poses. Their item IDs build the finite banner inventory.
- `BalloonWeight`: uses the existing weight sprite and a shuffled finite variant bag. `box_path` links it to the same decoration wall, without gating balloon draws on banner progress; its sibling `BalloonPump` provides occupancy gating.
- `BalloonPump/Nozzle`: editable `Marker3D` controlling the hover/inflation pose. The pump currently uses a mesh placeholder because there is no pump artwork in the project.
- The kitchen instance positions the box, weight, and pump on the house's coffee table. `PlayerLockPoint` controls the horizontal wall-focus position and viewing distance; eye height follows the string midpoint. `DecorationWall.focus_fov` controls the focused framing.
- `PartyBalloon` uses the supplied deflated, hand, and string PNGs. The first hand asset is named `ballon_1_hand.png` (one o); this is handled explicitly. Full-size string art retains the inflated balloon body's size and top position.
- `placed_count` includes all attached banners and balloons. `decoration_placed` and `decoration_removed` report inventory changes. Task success and `completed` require the thirteen banner slots to spell `HAPPYBIRTHDAY` in order, using their actual item IDs; balloons do not affect this result. Removing a banner makes the task incomplete, and restoring the correct phrase can re-emit completion. Completion does not lock editing.

## Verification

Run `res://tests/decoration_flow_test.tscn` or:

```sh
godot --headless --path . --fixed-fps 60 --quit-after 1200 res://tests/decoration_flow_test.tscn
```

The integration test uses the real player and decoration station in an isolated fixture so house furniture and dialogue do not obscure its interaction rays. It exercises balloon-before-banner draws, mixed ordering, free letter placement, smooth hover/return, varied banner-only tape, click-only attachment, empty-handed removal/repositioning, banner return/redraw with preserved artwork, editing after full completion, blocked pickup, upside-down nozzle lerp, color preservation for all five variants, camera-facing and foreground rendering settings, inflation timing, retrieval, all ten variant/color counts, finite inventory, occupied-pump protection, arbitrary wall placement, texture changes, and completion. It also verifies banner snapping after moving/rotating the station, then loads the actual kitchen to check banner return/redraw and balloon repositioning after full completion with the house colliders and coffee-table box.
