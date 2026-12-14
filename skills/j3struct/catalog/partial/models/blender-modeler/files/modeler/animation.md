# Creature rigging and animation

How a creature is rigged and animated: the body has weight, the head shows what caught its attention, and the smaller parts react. At gameplay size the viewer can tell when a foot lands and what the creature is looking at. Read this before placing bones or authoring clips.

The worked example is Drive To Steal's studded voxel chicken. Its paths are read from `~/Documents/RobloxGames/Drive To Steal`: the rest rig `assets/Pets/Chicken/Chicken.blend` (built by `scripts/rig_chicken.py`), and the clip set `assets/Animations/Chicken/` (`Chicken.blend`, `scripts/animate.py`, `scripts/preview.py`, `previews/Walk.gif`, `previews/Idle.gif`). Take the method from it, never its numbers.

## Personality first

Before any bone or key, decide who the creature is. A brief or a design that gives it a character (a themed skin, a named pet, a boss) gets its personality written down in a line or two, drawn from how it looks: its theme, its outfit, its proportions. A plain species without one keeps the species' own behaviour.

The personality then shapes every clip, without changing what the clip is for. It sets the timing, how high and how carefully the feet lift, how the head is carried, which gestures the idle picks and how big they are. A posh skin of the chicken would step carefully, lifting each foot a little higher and setting it down precisely on a slower beat, and carry its head raised. Its idle would be smug: a slow look round with the bill tipped up, an unhurried preen, a satisfied settle of the wings where the plain chicken glances about in curiosity.

Name the personality in the report beside the clips, so {{OWNER}} can change it before the animations are judged.

## Rig for the motion

Plan the signature poses before placing bones. For the chicken that meant a planted listening tilt, a lifted foot and a wing shake. Check where parts hinge, which pieces must travel together and where the silhouette needs to flex.

- **The root sits at ground level between the feet**, and the body carries the head, wings, legs and tail. Keep the root free for positioning, so the body can bounce and lean on its own.
- **Each pivot sits at its attachment.** Every feature that moves on its own gets its own bone: a foot carries its toes, a tail its feathers, an eye its highlight. A shared tail control moves the fan as one while each feather can trail it.
- **Rigid parts take full weight from one bone.** Disconnected regions sharing a mesh are separated by connectivity, as the chicken's head and torso are. Blend weights only where a bend is intended, and keep studded faces square through ordinary poses.
- **The source rig stays at rest.** Named actions are saved in a separate clip set under `assets/Animations/<ClipSet>/`.

### Reactive rigging

Plan a reaction for each big change of speed or direction before animating, and build it into the bone hierarchy: what starts the movement, what stays attached, and what can keep moving after its parent stops. Parenting carries the attachment, weights decide where the mesh flexes, and the animation supplies the delay and the rebound.

| Trigger | Bone relationship | What the player sees |
|---|---|---|
| The head snaps sideways and stops | `Head` carries the comb tip and both wattles | The comb's root follows at once; its tall tip trails the turn, catches up and bends a little past upright. The wattles swing from their own hinges |
| A foot lands | `Body` carries both wings and the tail; the planted foot holds its ground target | The breast compresses; the wings keep dropping for a beat as the body starts back up |
| The rump rebounds | `Body` carries `Tail`, which carries three feather bones | The fan follows the rump; the outer feathers finish a little after the centre one, roots still seated |
| A gust passes | Head and tail controls carry the exposed tips | The longest tips yield most; the feet stay planted and the torso stays quiet |

(Drive To Steal's chicken.) **Keep the intended pose and the reaction apart.** Pose the parent first, then layer a small local rotation on the child round its attachment: while the parent speeds up, the child turns slightly against it so the free end lags; when the parent brakes, the free end carries on forward. It returns to the child's intended pose at that moment, which may have changed during the gesture. Keyed reactions only show in playback: moving the head by hand in Pose Mode just carries the comb with it.

### A fixed base and a flexible tip

The chicken's comb (`assets/Pets/Chicken/previews/CombRest.png` against `CombBend.png`) has one control driving three blocks. The short block barely moves, the middle one yields a little and the tall one carries the gesture, so the stepped outline stays recognizable.

1. Measure each piece from the surface it grows out of to its tip, leaving out the buried root, and add cross-sections through the bend so the mesh can curve.
2. Paint the base wholly to the supporting bone and fade the tip bone in smoothly toward the end. Longer pieces get more influence as well as more leverage. The support bone takes the rest of the weight, so the two sum to one.
3. Test equal rotations both ways: the base stays fixed to its support, the tip curves gradually and the studs stay readable. If the whole piece leans like a hinged plate, reduce the influence or the travel.

The chicken keeps the lower 39% of each exposed block fixed, remaps the height above that to 0–1, applies smoothstep and multiplies by `0.46 × (exposed height / tallest exposed height)^1.8`. At ±12° on local Z its three tips move about 0.004, 0.019 and 0.051 studs. Those values are that comb's; tune each feature for its own length and stiffness.

## Reactions and spring feel

### Every movement asks what else moves

Before keying a movement, read the anatomy: which parts are joined to the one that moves, which carry weight, and which hang loose. Then decide what reacts, by how much, and in what order. A chicken raising a leg shifts its weight over the other foot first, its hips tilt and its body leans over the planted side, its head holds steady, and its wings and tail lag behind the shift and settle after it. The lifted foot's toes trail as it rises. A reaction gets smaller and later the further a part sits from the movement down the chain, and the looser it is attached.

### The spring is the speed of the reaction

How fast a part responds is what makes it feel light or heavy. A light part reacts almost at once and reaches its peak quickly. A heavy part is faked by delaying its reaction, on its bone or on the vertices weighted to it, so it takes longer to reach its peak, then overshoots less and settles sooner. The same motion reads as a feather or a sandbag depending only on that timing.

What sets how bouncy a part is:

- **Mass and size.** Heavier and bigger means a slower rise, a lower frequency and fewer, smaller overshoots. Small creatures move on quicker springs than big ones.
- **Stiffness and material.** A stiff plate or feather snaps back fast with a small overshoot; soft flesh, fur or jelly wobbles longer; cloth and hair trail without much rebound.
- **Length and leverage.** A longer piece swings further and slower from the same push (the comb's tall block against its short one).
- **How it's attached.** A part hinged at one point (an ear, a tail, a wattle) swings freely; one fused along its length barely moves.
- **Place in the chain.** Each link further from the source adds delay and loses amplitude, so the tip of a tail finishes last.
- **How hard the trigger is.** A sharp stop or a hard landing earns a bigger overshoot than a gentle ease into a pose.
- **The surroundings.** Wind keeps tips moving between gestures; water or mud damps everything; in the air nothing pushes back until the landing.
- **Personality and state.** A nervous creature runs on quick, twitchy springs; a posh or proud one keeps them restrained; a tired or sick one goes heavy and late (Personality first).
- **Reading at gameplay size.** The overshoot has to show from the game's camera. Past that it turns rubbery, so stop there.

Each part is tuned as compress, release, overshoot, settle. Smooth curves with a quick crossing and softer extremes; a shorter time between peaks for a stiffer part; each peak cut more sharply for a heavier, quieter settle; a small second swing for a light feather. If another step arrives early, carry the remaining motion into it so the tip never snaps back to zero. The strongest motion stays near the gesture that started it, and if every part bounces on the same beat, mute the secondary motion and add it back one part at a time.

The chicken's comb tip during a quick head turn at 30 fps, as local offsets from its intended pose (positive follows the turn; mirror the signs for the other direction):

| Frame | Head | Tip offset |
|---|---|---|
| 0 | starts turning | 0° |
| 2 | moving fastest | −6°, lagging |
| 4 | brakes into the new pose | −2°, catching up |
| 6 | holds still | +3°, overshooting |
| 9 | still holding | −1°, returning |
| 12 | still holding | 0°, settled |

For procedural clips, the chicken's `ring` helper in `assets/Animations/Chicken/scripts/animate.py` adds a damped swing to an existing pose: with elapsed time over duration as `x`, `amplitude × sin(2π × cycles × x) × (1 − x)²` during the event and zero outside it. Trigger it from the gesture (the wing fluff), and time repeated steps from the stride's phase so a change of cadence keeps the reactions in step.

### Physical contact

Where an action touches the world, the contact drives the reactions.

- **Lift-off.** The planted foot pushes, the body rises, and the loose parts lag downward before following it up.
- **Plant.** The foot stops dead, the impact travels up the leg, the body keeps going down and compresses, and the loose parts carry on down past it before they rebound.
- **A jump** has four moments: a crouch that loads it, a stretch at take-off, the parts trailing in the air, and the landing. How the legs meet the ground sets the landing. Feet under the body take it straight down into a deep compression; feet out ahead brace it and rock the body back; one foot first twists and rolls the body toward that side. The higher the fall, the deeper the compression and the bigger the rebound through every loose part, then the recovery back to the stance.

**Check one sharp stop in slow motion.** Freeze the parent after the movement: the base stays attached while the tip crosses its target, reverses with less travel and comes to rest. Then watch at gameplay speed. Heavy: speed up the release. Rubbery: cut the overshoot and settle sooner. Everything peaking together: stagger the children.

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

## Review and delivery

- **Check the rig:** normalized weights, the undeformed rest pose and both extremes of every flexible control, and attachments during the deepest tilt, the highest step and the widest wing pose.
- **Seamless loops:** the opening and closing poses and the direction of travel match across the seam. Keep a closing key for interpolation and leave that duplicate frame out of playback and previews (the chicken plays frames 1–180 for Idle and 1–24 for Walk, with closing keys at 181 and 25).
- **A looping GIF per action**, at the same framing and scale, rendered from the actual rig. Watch several repeats at gameplay size, then the contacts up close. Renders follow `modeler/building.md` (one at a time through `render_lock.py`, in background Blender).
- **Report** the clip's length, and the stride and intended speed where it walks. Say which checks ran in Blender and which in Studio: the chicken's have run in Blender only.
