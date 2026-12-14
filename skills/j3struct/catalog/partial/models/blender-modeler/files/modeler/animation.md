# Creature rigging and animation

How a creature is rigged and animated: the body has weight, the head shows what caught its attention, and the smaller parts react. At gameplay size the viewer can tell when a foot lands and what the creature is looking at. Read this before placing bones or authoring clips.

The worked example is Drive To Steal's studded voxel chicken. Its paths are read from `~/Documents/RobloxGames/Drive To Steal`: the rest rig `assets/Pets/Chicken/Chicken.blend` (built by `scripts/rig_chicken.py`), and the clip set `assets/Animations/Chicken/` (`Chicken.blend`, `scripts/animate.py`, `scripts/preview.py`, `previews/Walk.gif`, `previews/Idle.gif`). Take the method from it, never its numbers.

## Rig for the motion

Plan the signature poses before placing bones. For the chicken that meant a planted listening tilt, a lifted foot and a wing shake. Check where parts hinge, which pieces must travel together and where the silhouette needs to flex.

- **The root sits at ground level between the feet**, and the body carries the head, wings, legs and tail. Keep the root free for positioning, so the body can bounce and lean on its own.
- **Each pivot sits at its attachment.** Every feature that moves on its own gets its own bone: a foot carries its toes, a tail its feathers, an eye its highlight. A shared tail control moves the fan as one while each feather can trail it.
- **Rigid parts take full weight from one bone.** Disconnected regions sharing a mesh are separated by connectivity, as the chicken's head and torso are. Blend weights only where a bend is intended, and keep studded faces square through ordinary poses.
- **The source rig stays at rest.** Named actions are saved in a separate clip set under `assets/Animations/<ClipSet>/`.

### A fixed base and a flexible tip

The chicken's comb (`assets/Pets/Chicken/previews/CombRest.png` against `CombBend.png`) has one control driving three blocks. The short block barely moves, the middle one yields a little and the tall one carries the gesture, so the stepped outline stays recognizable.

1. Measure each piece from the surface it grows out of to its tip, leaving out the buried root, and add cross-sections through the bend so the mesh can curve.
2. Paint the base wholly to the supporting bone and fade the tip bone in smoothly toward the end. Longer pieces get more influence as well as more leverage. The support bone takes the rest of the weight, so the two sum to one.
3. Test equal rotations both ways: the base stays fixed to its support, the tip curves gradually and the studs stay readable. If the whole piece leans like a hinged plate, reduce the influence or the travel.

The chicken keeps the lower 39% of each exposed block fixed, remaps the height above that to 0–1, applies smoothstep and multiplies by `0.46 × (exposed height / tallest exposed height)^1.8`. At ±12° on local Z its three tips move about 0.004, 0.019 and 0.051 studs. Those values are that comb's; tune each feature for its own length and stiffness.

## Walk

Start with the feet and the body, and add the reactions once the weight transfer reads.

| Moment | Main motion | Reaction |
|---|---|---|
| Contact | The sole plants and the body keeps dropping briefly | The head steadies while the wings and loose parts finish the previous swing |
| Weight transfer | The body shifts over the supporting foot, compresses and pushes up | The other foot lifts; the head reaches forward in a quick bob |
| Passing | The free foot passes the planted one with toe clearance | The wings counter the body's roll; comb, wattles and tail follow with different delays |
| Next contact | The other foot sets down and the cycle repeats on that side | The tips pass their resting angle slightly and settle into the next step |

- **In-place walks move the planted foot backward at the travel speed.** Compensate for body roll and lift at the leg so the whole sole follows that path, check ground contact on every frame, and match playback speed to travel speed so nothing slides.
- The chicken takes two steps in 24 frames at 30 fps: a 0.84-stud stride in 0.8 seconds, 1.05 studs per second. The body rises twice per stride and sways once.
- A hopping creature uses the same compression, push and delayed settling round a two-footed landing.

## Idle

Start from a calm stance with the feet planted. Layer slow breathing and a light breeze through the flexible parts, let the breeze vary in strength, and leave quiet gaps between gestures.

- **Pick a behaviour that suggests what the animal noticed.** The chicken glances sideways, pauses with its head cocked, opens its bill twice, then looks down; a short wing fluff travels into the tail and settles; blinks mark each change of attention. Its six-second loop gives the gestures room to happen at different times.
- **A springy reaction delays the loose part slightly, overshoots once and swings less the next time.** The strongest motion stays near the gesture that started it. If every part bounces on the same beat, mute the secondary motion and add it back one part at a time.

## Review and delivery

- **Check the rig:** normalized weights, the undeformed rest pose and both extremes of every flexible control, and attachments during the deepest tilt, the highest step and the widest wing pose.
- **Seamless loops:** the opening and closing poses and the direction of travel match across the seam. Keep a closing key for interpolation and leave that duplicate frame out of playback and previews (the chicken plays frames 1–180 for Idle and 1–24 for Walk, with closing keys at 181 and 25).
- **A looping GIF per action**, at the same framing and scale, rendered from the actual rig. Watch several repeats at gameplay size, then the contacts up close. Renders follow `modeler/building.md` (one at a time through `render_lock.py`, in background Blender).
- **Report** the clip's length, and the stride and intended speed where it walks. Say which checks ran in Blender and which in Studio: the chicken's have run in Blender only.
