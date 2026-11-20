@tool
class_name World
extends RefCounted
## The rules of the 2017 game, without any drawing: Panoramic, the scrolling level, bandits, rings
## and Red Bobs. Views read it; input calls jump(), down(), step_forward() and throw().
##
## The level was tuned on the old game's fixed 40 updates a second: walls up to exactly 10 tiles
## can be climbed and the top of the screen can only be reached from some ledges. So the rules run
## that same 40 Hz step (advance() takes real time and runs whole ticks); views interpolate between
## ticks with `alpha`, so the picture is smooth at 60, 90 or 120 Hz.
##
## Units: the 960 x 640 design (30 x 20 tiles). The old code moved things by raw screen pixels per
## tick, so its speed changed with the phone. These values are its pixels converted at the phone
## the level was made on (the 2019 screenshots: a 1320 x 720 play area, so x / 1.375, y / 1.125).
## Positions of Panoramic and the rings are in the play window (0..960, 0..640); bandits and tiles
## use level coordinates; `scroll` is the level x at the window's left edge.

signal jumped
signal landed
signal hung
signal let_go
signal crouched
signal stepped
signal thrown(ring: Ring)
signal bandit_hit(bandit: Bandit, knocked_out: bool)
signal stomped(bandit: Bandit, knocked_out: bool)  ## he came down on its head: it took a blow and he bounced off it
signal bob_collected(col: int, row: int)
signal bobs_loosed(bandit: Bandit, cells: Array)  ## a knock-out shook loose the Red Bobs over it: his (_loosen)
signal hurt(bandit: Bandit, lives_left: int)
signal fell(lives_left: int)  ## a fall that cost a life (not the last): he springs back up next
signal sprang  ## out of the pit, back up towards the vine
signal splashed(level_x: float, hero: bool)  ## Panoramic or a bandit dropped into a pool
signal bumped  ## New: his head hit a ceiling on the way up (he drops back)
signal died(reason: StringName)
signal won
## World 2's (a level marked "!moon": Level.moon)
signal sprung(col: int, row: int)  ## a spirit spring threw him into a moon-leap
signal rune_lit(col: int, row: int)  ## a ring struck a rune stone: its bridge builds
signal bridge_built(col: int, row: int)  ## one cell of a moon bridge is built (solid from now on)
signal bandit_flared(bandit: Bandit)  ## a Moon Mask's eyes flare: it is about to blink forward
signal bandit_blinked(bandit: Bandit, from_x: float)  ## ... and it did (from level x `from_x`)
## World 2's lake and its spirits (Level.LAKE, WISP, FISH, PIKE) and the Great Ghost:
signal plunged(level_x: float)  ## he went into the lake from the air
signal dove  ## a swipe down in the water (or over it): he strokes down
signal leapt(power: float)  ## out of the water in a leap (0..1: how much a deep dive gave it)
signal spirit_hit(s: Spirit)  ## a ring struck a spirit: it is gone
signal pike_flared(s: Spirit)  ## a ghost pike's eyes flare: it lunges next
signal stung(s: Spirit, lives_left: int)  ## a spirit touched him (hurt is emitted too, with no bandit)
signal haunted(lives_left: int)  ## the Great Ghost reached him (hurt too)
signal ghost_pushed(amount: float)  ## his light drove the Great Ghost back
signal ghost_woke  ## the Great Ghost rises behind him (it hunts him from now on)
signal camp_lit(index: int)  ## he ran past a camp fire (CAMPS): it flares up; a run that ends after it can go on from it

const TICK := 1.0 / 40.0
const MAX_TICKS_PER_ADVANCE := 6  ## a long hitch doesn't run the game ahead in a burst
const KX := 960.0 / 1320.0
const KY := 640.0 / 720.0

const TILE := Level.TILE
const VIEW_W := 960.0  ## the play window the rules use (wider phones show more, nothing else)
const VIEW_H := 640.0

const SCROLL_SPEED := 8.0 * KX  ## old: tiles 8 px/tick (233 u/s)
const BACKGROUND_FACTOR := 0.25  ## old: background 2 px/tick against the tiles' 8
const GRAVITY := 3.0 * KY  ## old: speedY += 3 per tick (4,267 u/s²)
const JUMP_SPEED := 720.0 / 20.0 * KY  ## old: VITESSESAUT = -WINDOW_HEIGHT / 20 (32 u/tick, 6.5 tiles high)
const STEP := 15.0 * KX  ## old: VITESSEMOUVEMENT = 15 px per swipe right
const MIN_X := 61.0 * KX  ## old: never left of x = 61 px
## New: the old game let swipes walk him off the right of the screen (and out of the map). He now
## stops at the middle of the play window, except on the run home.
const MAX_X := VIEW_W / 2
const HERO_SIZE := Vector2(64, 128)  ## old: RECT_PANORAMIC = 960 / 7.5 / 2 by 640 / 2.5 / 2
const HERO_START := Vector2(150.0 * KX, 100.0 * KY)  ## old: centerX = 150, centerY = 100
const LIVES := 3  ## old: lifePan3 -> lifePan2 -> lifePan1 -> game over
const COVER_TICKS := 10  ## old: the brown cover shows 10 updates after a Red Bob
## New: a swipe up made just before landing (the old game dropped it) jumps on landing.
const JUMP_BUFFER := 6  ## ticks (0.15 s)
## New: after a hit, a second in which bandits can't take another life (he flickers meanwhile).
const MERCY_TICKS := 40
## New: the old rules lifted him onto a ledge the tick his body touched its grass, up to 5 tiles at
## once (a teleport on screen). He now climbs it over a few ticks; the same ledges are in reach.
const CLIMB_SNAP := 20.0  ## units: a smaller lift (or one no bigger than his fall this tick) is a landing
const CLIMB_SPEED := 36.0  ## units per tick at most; slower near the top
## New, behind a switch (falls_cost_life, config/game_config.cfg [rules]; off: the 2017 rule): a
## fall cost the whole run, hearts or not. With it on, it costs a life: he springs back up out of the
## pit to the vine (safe while he rises and for a second after) and lets go over ground.
const FALL_MERCY := 40  ## ticks of mercy after he is back on the vine
const SPRING_X := 230.0  ## he springs back at least this far in (not under the hearts in the corner)
const SPRING_THROUGH := 3  ## rows of rock he comes up through at most where a clearer column is near: a bank, not a wall or a pinnacle
## Hanging, the rules keep him at y 0 (half above the screen, as in 2017) but he is drawn hanging
## under the vine from his staff, his centre this far down (HeroView's hanging pose).
const VINE_DRAW_Y := 92.0
## New: he lets go from there, where he is seen (the old game dropped him from y 1, so the picture
## jumped up half his height before he fell). He lands about 2 ticks sooner. He throws from there
## too (the old rings flew along the top edge, through the HUD, and could hit nothing).
const LET_GO_Y := VINE_DRAW_Y
const HANG_AHEAD := 16.0  ## units before his hanging body a wall knocks him off the vine (a bough's end is drawn rounded, 14 past its cells)
const VINE_EASE := 200.0  ## units: the end of a rise to the vine is drawn easing into the hang

const BANDIT_SIZE := Vector2(48.0 * KX, 96.0 * KY)  ## old: bandit image 48 x 96 px, not scaled
const BANDIT_COUNT := 50  ## old: nbEnnemies, one every LEVEL_WIDTH / 50
## New: none starts on the first screen (the first one hit 0.7 s after "Tap to start").
const FIRST_BANDIT_X := VIEW_W
const BANDIT_START_Y := VIEW_H - TILE * 3  ## old: WINDOW_HEIGHT - 3 tiles
const BANDIT_RUN := 10.0 * KX  ## old: vitesseDeMouvement = 10 px/tick against the ground (291 u/s)
const BANDIT_GRAVITY := 4.0 * KY  ## old: EnemyPesanteur = 4
const BANDIT_HOP := 10.0 * KY  ## old: EnemyJumpSpeed = -10 when a wall stops them
const BANDIT_HEALTH := 2  ## old: sante = 2, one ring takes one
## New (the user, 2026-11-07): two kinds of bandit, and bandits that jump. About 3 in 10 are strong (their leader,
## drawn bigger: is_strong()), and take STRONG_HEALTH rings. Jumpers (every strong one, and one in three of the
## others) see a ring coming and leap over it, DODGES times each: the player throws again, or as it lands.
const STRONG_HEALTH := 3
## New (the owner, 2026-11-13: "propper positionning of the bandits in the whole world to get better user experience ...
## Be stractegic for best user experience"): a strong one comes at a heavier stride. At the others' pace it reached him
## 1.5 s after it came into the window like them, and it takes four rings (STRONG_HEALTH, and the one it leaps): at
## three rings a second the late ones left under 0.8 s to start answering, at two a second under 0.4 s (tests/fair.gd).
## At this pace it is 2 s in coming: 0.95 s and more to start at three rings a second, 0.4 s at two (run_of).
const STRONG_RUN := 7.0 * KX
const BANDIT_JUMP := 28.0 * KY  ## a jumper's leap: its feet rise ~87 units, over a ring thrown from his middle
const DODGES := 1
const DODGE_LOOK := 14  ## ticks ahead a jumper on the ground looks for a ring that would hit it
const LAND_SLACK := 2.0  ## how near the top of its grass a bandit's feet count as on it (standing, or coming down)
## New (the user, 2026-11-10: "the interaction of the enemies in the world should be improved"): bandits read the
## ground ahead of them (_sense). The 2017 ones ran blind: 12 of the 31 in the level ran off a bank into a pool in
## plain view, and a wall slid them up its face on little hops (10 tiles of it at the tower and the tunnel). Now:
## - a wall or a step up ahead: one leap onto its top, taken from far enough to clear its corner (from its foot
##   when it wakes there: straight up, then over);
## - a pool ahead: a leap across when the far bank is in reach (GAP_MAX tiles, a bank BANK_MIN tiles long: never
##   onto the stepping stones, where he has no room to answer); otherwise it holds its bank (`holding`), GUARD_BACK
##   from its end: a guard he rings or hops once he has landed (one that would hold a stepping stone isn't placed);
## - a floating ledge at the height of its body (a stepping stone) is no step: its bank ends there;
## - a step down: it runs off and drops, as it did.
## A leap is a planned arc (`arc`: so many ticks from `arc_from` to `arc_to` under LEAP_GRAVITY, checked clear
## of rock when it is planned), seen coming for all of its flight.
## - a ring that doesn't knock it out stops it for STAGGER_TICKS and knocks it out of a leap: over a pool it drops
##   in, knocked out as it goes under (bandit_hit, as any knock-out).
const LEAP_GRAVITY := 2.0 * KY  ## a leap's gravity (a drop's is BANDIT_GRAVITY): a long arc
const LEAP_CLEAR := 24.0  ## units a leap onto a wall tops it by
const LEAP_RISE_MAX := 190.0  ## units a leap over a pool rises at most (longer ones fly flatter)
const WALL_LOOK := 7  ## tiles ahead a bandit sees a wall (its lead for the tallest, 10 tiles: 5.5)
const WALL_MAX := 11  ## tiles: the tallest wall it leaps
const GAP_MAX := 6  ## tiles: the widest pool it leaps
const BANK_MIN := 4  ## tiles of grass a far bank needs for it to leap there
const DROP_MAX := 4  ## tiles down (or STEP_UP up) the far bank may be
const STEP_UP := 3
const GUARD_BACK := 6.0 * TILE  ## a guard holds this far back from the end of its bank: he has room to land, and to answer
const GUARD_GAP := 46.0  ## units a guard holds behind another on the same bank
## No leap comes down on him: one that would land within LAND_CLEAR of where his run will have brought him by then,
## while he is about that height (LAND_ABOVE, LAND_UNDER: on the wall's top, on the far bank), isn't begun: the bandit holds
## where it is, a guard for him to answer once he is down or across (the bot lost a life to the one that leapt onto
## the end of the tunnel's roof as he reached it).
const LAND_CLEAR := 8.0 * TILE
const LAND_ABOVE := 3.0 * TILE
const LAND_UNDER := 5.0 * TILE  ## (higher than that over it, on the vine or a ledge, he is out of its way)
const STAGGER_TICKS := 10  ## 0.25 s
## (2026-11-15, round 13) Onto a bandit's head: coming down on it (his body's bottom over the top of its body a tick
## ago) is no blow to him but one to it, a ring's, and he bounces off it (STOMP_BOUNCE: about two thirds of a jump's
## height). A jump over a bandit taken a little early used to land him on it, a heart lost: 8 of the 22 ticks around
## a good take-off (tests: the leap over it). It can't hurt him from then on (Bandit.stomped).
const STOMP_BOUNCE := JUMP_SPEED * 0.8
const STOMP_GRACE := 6.0  ## units his body's bottom may already be into its head a tick ago
## New (collision pass, 2026-11-07): rings and blows meet the bodies as they are drawn now. The 2017 box sat on the
## back half of a bandit's picture (it leans into its run: its head, chest and fists are drawn up to 50 units
## ahead of its centre, the strong one's hair 55 units over the box), so rings flew into its face before they
## counted; its club reach (56 units out, the box's whole height) struck ~20 units before its fist was drawn
## touching him; and his legs never counted from in front (a hop of 22 units "cleared" a bandit whose head was
## drawn running through them). Each body is a little inside its picture (measured on BanditView's sheets and
## HeroView's atlas round the rules' centres): forgiving to him, and his rings a little generous. Relative to a
## bandit's centre, by kind (it runs left: its front is at negative x); its 2017 box (BANDIT_SIZE, bandit_rect)
## still meets the ground and the walls:
## (Re-measured 2026-11-08 on the redrawn bandits, with the hero's proportions and their head-wraps: the bandit ~117
## units to the top of his wrap, the strong one ~149, as tall as the hero. The collision pass's margins kept.)
const BANDIT_BODY := Rect2(-38.8, -63.7, 53.9, 106.4)  ## its hair (not the spikes' tips) to its feet, chest to back
const STRONG_BODY := Rect2(-34.2, -95.4, 69.0, 138.0)  ## the strong one, as tall as the hero
const BLOW_BACK := 4.0  ## its blow comes from its body only up to the back of its head (its back, cape and trailing
## leg behind that, under him as he drops or hops over it, are forgiven; rings hit all of it)
const BANDIT_FIST := Rect2(-50.5, -47.5, 10.0, 24.0)  ## its fist out in front (its punch: at his chest), never through a wall
const STRONG_FIST := Rect2(-66.2, -79.0, 20.0, 28.0)  ## (the strong one's at his face)
## His body for the blows, relative to his centre (hurt_rect): his forehead to his knees, his back to the front of
## his chest (drawn leaning into his run, his face 37 units ahead of his centre). His shins and boots don't count:
## forgiving, and in the air they are drawn hanging up to 50 units lower than the rules' box. A jump clears a
## running bandit from 0.375 s of take-off moments (a strong one 0.325 s; 2017: 0.4 s, its head through his legs).
const HURT_BOX := Rect2(-16.0, -56.0, 38.0, 96.0)

## World 2, the Moon Kingdom (Level.moon; the owner, 2026-11-14: "change ... the whole gameplay, the whole world, the
## element, the placement"):
## - a spirit spring (Level.SPRING) throws him up at SPRING_SPEED as he lands on it or runs onto it: from the ground he
##   reaches the vine (a 6.5-tile jump is JUMP_SPEED; the vine is 17 to 18 tiles over the grass);
## - a ring that strikes a rune stone (Level.RUNE) lights it, and the cells of the bridge after it (Level.BRIDGE, up to
##   the next rune stone) are built one by one, BRIDGE_PACE ticks apart, from BRIDGE_DELAY ticks on: a grass top each;
## - a Moon Mask (a plain bandit of world 2) blinks forward once: its eyes flare BLINK_WARN ticks when it is at BLINK_FROM
##   in the play window, then it is up to BLINK_DIST nearer, on its own grass; a ring that strikes it while its eyes
##   flare knocks it out at once; it does not blink through a ring flying at it, nor into rock, nor nearer than
##   BLINK_KEEP.
const SPRING_SPEED := 40.0  ## (from the islands at row 12 his head rises to the top of the window: there is no vine in world 2)
const BRIDGE_DELAY := 4
const BRIDGE_PACE := 2
const BLINK_FROM := Vector2(700.0, 820.0)  ## play-window x (the window is VIEW_W wide): on screen for a moment
const BLINK_DIST := 4.0 * Level.TILE
const BLINK_WARN := 20  ## (0.5 s: it closes 13 units a tick, so a ring thrown at the flare meets it as it blinks)
const BLINK_KEEP := 170.0
## The Moon Lake (Level.LAKE; the owner, 2026-11-14: "swimming, fishes, big ghost ... imagine a different way"): from the
## islands' grass (row 12) down to the bottom of the play window. He goes in from the air and swims: the water bears him
## up to float at its surface (BUOYANCY, WATER_DRAG); a swipe down strokes him down (DIVE_SPEED: about 150 units a
## stroke); a swipe up at the surface leaps out (LEAP_BASE), and from the deep surges him up (SURGE_SPEED) into a leap out
## that is the higher the deeper he was (LEAP_DEPTH, up to LEAP_MAX): the dolphin's leap. Swimming he is drawn lying in
## the water, his head ahead: SWIM_BOX is his body then. He climbs out where an island's grass meets him at the surface.
const FLOAT_DEPTH := 14.0  ## his centre under the surface while he floats
const BUOYANCY := 0.55
const WATER_DRAG := 0.9
const SURGE_DRAG := 0.985
const DIVE_SPEED := 19.0
const SURGE_SPEED := 21.0
const PLUNGE_SPEED := 24.0  ## a swipe down in the air over the lake: down into it
const LEAP_BASE := 26.0  ## (127 units over the surface)
const LEAP_DEPTH := 0.05
const LEAP_MAX := 38.0
const LEAP_FROM := 6.0  ## units a tick he must be rising at to leave the water from a surge
const ENTER_KEEP := 0.45  ## of his fall's speed going on into the water
const BED_CLEAR := 26.0  ## his centre at least this far over the bottom of the play window (the lake bed)
const SWIM_BOX := Rect2(-50.0, -22.0, 100.0, 44.0)  ## his body lying in the water (head to the right)
const SWIM_FRONT := Rect2(6.0, -18.0, 40.0, 36.0)  ## ... its front: what rock stops
const HIDE_DEPTH := 70.0  ## units under the float line where the Great Ghost loses him
## The spirits (Spirit): a wisp drifts at him in a slow wave over land and water; a moon-fish swims at him in a wave under
## it; a ghost pike waits in the deep and, when he comes level with it in the water ahead (PIKE_SEE, PIKE_LEVEL), its eyes
## flare PIKE_WARN ticks and it lunges along its depth (PIKE_LUNGE). Each takes a heart (with the bandits' mercy) and one
## ring ends it. A fish or a pike keeps to its own water: at a shore it turns back (_spirit_swim).
const WISP_DRIFT := 1.6
const WISP_WAVE := 26.0
const WISP_FREQ := 0.11
const WISP_BOX := Rect2(-18.0, -18.0, 36.0, 36.0)
const FISH_SWIM := 2.6
const FISH_WAVE := 12.0
const FISH_FREQ := 0.16
const FISH_BOX := Rect2(-24.0, -11.0, 48.0, 22.0)
const PIKE_SEE := 520.0
const PIKE_LEVEL := 70.0
const PIKE_WARN := 18
const PIKE_LUNGE := 13.0
const PIKE_BOX := Rect2(-62.0, -18.0, 124.0, 36.0)
## The Great Ghost (world 2): it hunts him from behind for the whole run. `ghost_gap` is how far its reach is behind his
## back: it closes GHOST_CREEP a tick, GHOST_STALL more while a wall holds him, and GHOST_HURT at a blow; his light drives
## it back: each Red Bob GHOST_BOB, a spirit or a bandit he ends GHOST_FOE, a rune stone he lights GHOST_RUNE (up to
## GHOST_MAX). Deep in the lake it loses him (GHOST_LOSE a tick). When it reaches him it takes a heart and falls back to
## GHOST_RESET. It wakes GHOST_WAKE units into the level and leaves him on the last screen (the Moon Gate's light).
const GHOST_START := 300.0
const GHOST_MAX := 320.0
const GHOST_RESET := 320.0
const GHOST_CREEP := 0.6  ## (24 units a second: with nothing driving it back it reaches him from GHOST_MAX in 13 s)
const GHOST_STALL := 2.5
const GHOST_HURT := 60.0
const GHOST_BOB := 3.0
const GHOST_FOE := 20.0
const GHOST_RUNE := 160.0
const GHOST_LOSE := 1.6
## (the polish pass, round 12: at 1600 it rose as world 2's first bandit came at him on the island after the first
## swim, and its notice under the HUD's bar hid that bandit's head and pips: two new things at once) it wakes at the
## first island's end, before the dive, so its notice is gone (its first-time hint all but) before that bandit shows
const GHOST_WAKE := 960.0
const RING_SPEED := 20.0 * KX  ## old: Projectile speedX = 20 px/tick (582 u/s)
const RING_OFFSET := 40.0 * KX  ## old: thrown from centerX + 40
## New (collision pass): a ring's boxes are round its drawn middle, RING_CENTRE from its corner x, y (WorldView
## draws it there, 36 units across): what hits bandits (2017: 25 x 44 from the corner, 12 units below the picture),
## and what stops at rock, walls and grass tops alike (2017: 13 units at its top left corner, walls only, so rings
## flew through the grass tops of steps and ledges).
const RING_CENTRE := Vector2(12.0, 14.0)
const RING_HIT_SIZE := Vector2(36.0, 36.0)
const RING_WALL_SIZE := 24.0
const SIDE_SHRINK := 10.0 * KX  ## old: wall tiles are tested 10 px smaller on the right and bottom

const SURFACE_Y := (Level.ROWS - 2) * TILE + 6.0  ## the water line of the pools (play y)

const SCROLL_END := Level.WIDTH - VIEW_W  ## old: the screen stops when the last screen is in view
const HOME_X := 790.0  ## Panoramic is home when his centre passes this x of the last screen
## New: the screen stopped dead at the last screen, and he then sprinted to the hut (a swipe step,
## 11 units, every tick) and stopped dead in the doorway. Now the screen slows to a stop over its
## last END_EASE units while he keeps his pace, he runs across at HOME_PACE and slows into the
## doorway to the pace HeroView walks him in at.
const END_EASE := 60.0  ## units of scroll
const HOME_PACE := 9.0  ## units a tick
const HOME_DOOR_PACE := 4.0  ## units a tick in the doorway
## New: this close to the doorway he only goes in: swipes and taps are ignored (they made him hop
## and throw rings at the hut as he arrived; the last bandit is long past by then).
const HOME_REACH := 160.0
const HOME_DOOR_X := HOME_X + 34.0  ## for views: the middle of the doorway he walks into (play x)

## The end of a run, in seconds of `end_time` (the game screen waits this long before its panel;
## views time the hero's last moves on it). Caught: he falls to the ground (the death animation)
## and lies there. Into a pit: shorter, he is gone. Home: he lands at the door (HOME_LAND), the
## victory beat (to HOME_CHEER), then he walks in (to HOME_TIME). From SKIP_AFTER a fresh tap skips to
## the panel: not sooner, a player tapping to throw when it happened would skip his last beat.
const DYING_TIME := 2.0
const FALL_DEATH_TIME := 0.7
const HOME_LAND := 0.25
const HOME_CHEER := 1.3
const HOME_TIME := 2.1
const SKIP_AFTER := 1.2

## What he is doing, for the views' animations (move_phase()): idle before the start, run, land
## (LAND_TICKS after touching down), takeoff (TAKEOFF_TICKS after leaving the ground in a jump),
## rise, apex (|vy| under APEX_VY), fall, climb, hang, crouch, then dead or home.
const LAND_TICKS := 4  ## 0.1 s
const TAKEOFF_TICKS := 2  ## 0.05 s
const APEX_VY := 6.0  ## units a tick: about 0.11 s around the top of a jump
const JUMP_RISE := 208.0  ## units a jump rises (the old integration: 32 + 29.3 + ... 6.5 tiles)

## For views: a bandit's blow is drawn back over its last STRIKE_TICKS before its club reaches him
## (strike()), so it can be seen coming; the rules still land it on first contact, as in 2017.
const STRIKE_TICKS := 6  ## 0.15 s
## For the camera (camera_must_see()): what the 2017 screen always showed must stay on screen.
const SEE_BEHIND := 72.0  ## units behind his centre (his back, his scarf)
const SEE_AHEAD_DOWN := 320.0  ## units ahead in which the grass or water he could drop to is shown
const SEE_ABOVE := 24.0  ## units over his head
const VINE_SEEN := -12.0  ## play y shown when the vine matters (it hangs at 0..8)

## New (the owner, 2026-11-15: "allow a way to let users be able to win. it is too hard"): camp fires on long safe ground
## along each level, at the columns of CAMPS (CAMPS_MOON in world 2). He lights one as he runs past it (camp_lit); the
## run keeps a copy of itself at its first calm tick after (camp_world: on the ground, nothing near), and a run that ends
## past a fire goes on from there if the player wants (resumed(): hearts full, CAMP_MERCY ticks of mercy, the Great
## Ghost pushed back), as often as it takes: the level can always be finished. A run that went on doesn't earn the third
## star (stars()).
const CAMPS: Array[int] = [300, 520]
const CAMPS_MOON: Array[int] = [210, 485]  # (210: clear of the Red Bobs over the island at 203 to 208 and of its spring at 212)
const CAMP_MERCY := 80  ## (2 s)
const CAMP_CALM := 420.0  ## units round him with no bandit or spirit for the copy to be taken

enum State { RUNNING, DEAD, WON }


## (world 2) A wisp, a moon-fish or a ghost pike (Level.WISP, FISH, PIKE).
class Spirit:
	var kind := 0  ## its Level id
	var x := 0.0  ## level x of its centre
	var y := 0.0
	var prev_x := 0.0
	var prev_y := 0.0
	var base_y := 0.0  ## the middle of its wave
	var phase := 0.0
	var age := 0  ## ticks since it woke
	var flare := 0  ## (a pike) ticks left of its eyes' flare before it lunges
	var lunging := false
	var active := false
	var gone := false
	var touched := false
	var id := 0
	var dir := 1.0  ## (a fish or a pike) 1 swimming left, at him; -1 turned back at a shore (_spirit_swim)

	func copy() -> Spirit:
		var s := Spirit.new()
		s.kind = kind; s.x = x; s.y = y; s.prev_x = prev_x; s.prev_y = prev_y; s.base_y = base_y; s.phase = phase
		s.age = age; s.flare = flare; s.lunging = lunging; s.active = active; s.gone = gone; s.touched = touched; s.id = id
		s.dir = dir
		return s


class Bandit:
	var x := 0.0  ## level x of the centre
	var y := 0.0
	var prev_x := 0.0
	var prev_y := 0.0
	var vy := 0.0
	var health := BANDIT_HEALTH
	var strong := false  ## New: the strong kind (STRONG_HEALTH rings)
	var jumper := false  ## New: leaps over a ring coming at it (dodges times)
	var dodges := 0
	var leap := false  ## New: leaps on its next move
	var leaping := false  ## New: in the air from a leap (until it lands)
	var holding := false  ## New: holds the bank of a pool it can't leap (a guard: it stands there)
	var stagger := 0  ## New: ticks a ring's blow still stops it
	var arc := 0  ## New: ticks left of a planned leap (over a pool, onto a wall); 0: none
	var arc_n := 0  ## its length in ticks
	var arc_from := Vector2.ZERO  ## its ends (level x, y of its centre)
	var arc_to := Vector2.ZERO
	var arc_v := 0.0  ## its vertical speed at take-off, and its gravity
	var arc_g := 0.0
	var arc_late := false  ## from the foot of a wall: up first, then over its top
	var landed_tick := -99  ## for views: the tick its last leap or drop ended on the ground
	var hurt := false  ## hit once: drawn hurt
	var touched_hero := false  ## each bandit can take only one life
	var stomped := false  ## he bounced off its head: it can't hurt him from then on
	var blinker := false  ## (world 2) a Moon Mask: it blinks forward once (BLINK_*)
	var flare := 0  ## ticks left of its eyes' flare before the blink
	var blinked := false
	var gone := false
	var active := false  ## has entered the play window (runs from then on)
	var id := 0
	## For views: where to draw it while it waits for the play window (see World._place_bandits).
	var wait_x := 0.0
	var wait_y := 0.0

	func copy() -> Bandit:
		var b := Bandit.new()
		b.x = x; b.y = y; b.prev_x = prev_x; b.prev_y = prev_y; b.vy = vy; b.health = health; b.hurt = hurt
		b.strong = strong; b.jumper = jumper; b.dodges = dodges; b.leap = leap; b.leaping = leaping
		b.holding = holding; b.stagger = stagger; b.arc = arc; b.arc_n = arc_n; b.arc_from = arc_from
		b.arc_to = arc_to; b.arc_v = arc_v; b.arc_g = arc_g; b.arc_late = arc_late; b.landed_tick = landed_tick
		b.touched_hero = touched_hero; b.stomped = stomped; b.gone = gone; b.active = active; b.id = id
		b.wait_x = wait_x; b.wait_y = wait_y
		b.blinker = blinker; b.flare = flare; b.blinked = blinked
		return b


class Ring:
	var x := 0.0  ## play-window x of the top left of its hit box
	var y := 0.0
	var prev_x := 0.0
	var id := 0

	func copy() -> Ring:
		var r := Ring.new()
		r.x = x; r.y = y; r.prev_x = prev_x; r.id = id
		return r


var level: Level
var state := State.RUNNING
var ticks := 0
var scroll := 0.0
var blocked := false  ## a wall is holding Panoramic: the level doesn't move
var at_end := false  ## the last screen is in view: Panoramic runs home

# Panoramic
var x := HERO_START.x
var y := HERO_START.y
var vy := 0.0
var jumping := false  ## old Saute: set by a jump, cleared by landing (a fall can still jump once)
var crouching := false
var hanging := false
## Standing on a grass top. The old rules snap him onto the grass, then gravity pulls him 2.7 units
## into it the next tick before the next snap, so the raw contact flickers every other tick: count
## him grounded when the grass held him this tick or the one before.
var on_ground := false
var ground_y := 0.0  ## y he stands at when grounded (draw there, not in the flicker)
var lives := LIVES
var cover := 0  ## ticks left of the Red Bob glow
var mercy := 0  ## ticks left in which bandits can't hurt him
var climbing := false  ## pulling himself up onto a ledge (see CLIMB_SNAP)
var land_speed := 0.0  ## units per tick he was falling at when he last landed (for sound and shake)
var falls := 0  ## lives lost to falls
var falls_cost_life := false  ## the switch above (GameScreen sets it from the config)
var bobs := 0
var knocked_out := 0
var death_reason := &""
## Seconds since the run ended (died or won), for views and the game screen (see DYING_TIME).
var end_time := 0.0
## For views: the last blow, as views should knock him back (the rules don't move him): its
## direction (unit, from the bandit to him, mostly back and a little up) and 0..1 its strength
## (0.6 a blow, 1 the last one).
var hit_dir := Vector2.ZERO
var lit_runes: Array[Vector2i] = []  ## (world 2) the rune stones a ring has lit
var _bridge_queue: Array = []  # (world 2) [tick, cell] of bridge cells still to be built
var hit_strength := 0.0
## For views: where he was when the run ended (play units; his centre), and the scroll then.
var end_at := Vector2.ZERO

var bandits: Array[Bandit] = []
var rings: Array[Ring] = []
var spirits: Array[Spirit] = []  ## (world 2)
var swimming := false  ## (world 2) in the Moon Lake
var ghost_gap := GHOST_START  ## (world 2) units between the Great Ghost's reach and his back
var ghost_awake := false
var popped := 0  ## (world 2) spirits his rings ended
var camp := -1  ## the last camp fire he lit (an index of camps())
var camp_world: World = null  ## the run as it was at that fire (null until its first calm tick)
var continues := 0  ## times this run went on from a camp fire
var _camp_due := false  # a fire lit, its copy not yet taken
var _surging := false  # (world 2) a surge up from the deep: a leap out when he reaches the surface
var _surge_depth := 0.0

## Previous tick, for drawing between ticks.
var prev_x := x
var prev_y := y
var prev_scroll := 0.0
var alpha := 0.0  ## 0..1: how far real time is past the last tick
var _time := 0.0
var _actions: Array[StringName] = []
var _next_id := 0
var _air_ticks := 99
var _jump_buffer := 0  # ticks left of a jump asked for in the air
var _springing := false  # out of the pit, on his way back up (_fall): no ceiling stops him
var _climb_to := 0.0  # the y he is climbing up to
var _home_pace := SCROLL_SPEED  # units a tick on the run home
var _since_land := 0  # ticks since he last touched down
var _phase := &"idle"  # move_phase() at the last tick, and the tick it began
var _phase_tick := 0
var _jump_tick := -99  # the tick of the last jump
var _land_tick := -1  # ticks_to_land(), worked out at this tick
var _land_in := -1
var _land_y := 0.0  # where the last look-ahead's landing stands him (his centre y)
var _doom_tick := -1  # falling_to_death(), worked out at this tick
var _doomed := false


func _init(map: Level = null, with_bandits := true) -> void:
	level = map if map else Level.load_default()
	if not with_bandits:  # (a clone copies them)
		return
	for i in level.spirits.size():
		var cell: Array = level.spirits[i]
		var sp := Spirit.new()
		sp.kind = cell[2]
		sp.x = (cell[0] + 0.5) * TILE
		sp.y = (cell[1] + 0.5) * TILE
		sp.base_y = sp.y
		sp.prev_x = sp.x
		sp.prev_y = sp.y
		sp.phase = float(i) * 2.1
		sp.id = 1000 + i
		spirits.append(sp)
	# New (the user, 2026-11-13: "propper positionning of the bandits in the whole world ... sometimes they are juste
	# after whe the hero jumps"): the level says where each bandit starts and of which kind (Level.spawns: cells painted in
	# the level editor), each standing on the grass under its cell: on a ledge or a roof as well as on the low ground.
	# A level with no such cell keeps the 2017 rule: one every LEVEL_WIDTH / 50, three tiles over the bottom.
	if not level.spawns.is_empty():
		for s: Array in level.spawns:
			var top: int = s[1]
			while top < Level.ROWS and level.kind_at(s[0], top) != Level.Kind.TOP:
				top += 1
			_add_bandit(bandits.size() + 1, (s[0] + 0.5) * TILE, top * TILE - BANDIT_SIZE.y / 2, s[2] == Level.BANDIT_STRONG,
					s[2] != Level.BANDIT)
			bandits[-1].gone = top >= Level.ROWS  # (no grass under its cell: not placed)
	else:
		for i in range(1, BANDIT_COUNT + 1):
			if i * Level.WIDTH / BANDIT_COUNT >= FIRST_BANDIT_X:
				_add_bandit(i, i * Level.WIDTH / BANDIT_COUNT, BANDIT_START_Y, is_strong(i), is_strong(i) or posmod(i, 3) == 0)
	_place_bandits()


func _add_bandit(id: int, at_x: float, at_y: float, strong: bool, jumper: bool) -> void:
	var b := Bandit.new()
	b.x = at_x
	b.y = at_y
	b.prev_x = b.x
	b.prev_y = b.y
	b.id = id
	b.strong = strong
	b.jumper = jumper
	b.dodges = DODGES if b.jumper else 0
	b.health = STRONG_HEALTH if b.strong else BANDIT_HEALTH
	b.blinker = level.moon and not b.strong and not b.jumper
	bandits.append(b)


## How far bandit `b` runs in a tick against the ground: its kind's stride.
static func run_of(b: Bandit) -> float:
	return STRONG_RUN if b.strong else BANDIT_RUN


## New: whether the bandit with this id is of the strong kind: about 3 in 10, scattered along the level.
static func is_strong(id: int) -> bool:
	return posmod(id * 7 + 3, 10) < 3


## New: the old rules placed every bandit 3 tiles above the bottom of the screen and sorted it out
## on its first tick in the play window: shoved out of a wall it stood in, onto its grass, or down
## into a pool. On a phone wider than the play window that happened in plain view: 18 of the 49
## appeared at the window's edge only to drop into the river. Those aren't placed now. The others
## run exactly as in 2017; `wait_x`, `wait_y` say where views draw one still waiting (where its first
## tick will put it: out of the rock, on the grass).
func _place_bandits() -> void:
	var at := scroll
	for b in bandits:
		if b.gone:
			continue
		scroll = b.x - VIEW_W  # (the moment it comes into the window)
		var trial := b.copy()
		var lands := false
		var placed := false
		for t in 24:
			if not _move_bandit(trial):
				break
			var box := bandit_rect(trial)
			box.position.x += run_of(b)  # (before its step left)
			if not placed and _find(box, Level.Kind.SIDE, SIDE_SHRINK).x < 0:
				placed = true
				b.wait_x = trial.x + run_of(b)
				b.wait_y = trial.y
				var c := floori(b.wait_x / TILE)
				for r in range(maxi(floori((trial.y + BANDIT_SIZE.y / 2 - 8.0) / TILE), 0), Level.ROWS):
					if level.kind_at(c, r) == Level.Kind.TOP:
						b.wait_y = r * TILE - BANDIT_SIZE.y / 2
						break
			if trial.holding or _grass_under(trial).x >= 0:
				lands = true
				if placed:
					break
		# New: nor one whose post would be a stepping stone or the block in the last pool (he must land there)
		for t in 40:  # (on to its post, if it takes one)
			if trial.holding or trial.arc > 0 or not _move_bandit(trial):
				break
		if lands and trial.holding:
			var row := roundi((trial.y + BANDIT_SIZE.y / 2) / TILE)
			var col := floori((trial.x - BANDIT_SIZE.x / 2) / TILE)  # (the grass under its front foot)
			if _bank_length(col, row, -1) + _bank_length(col + 1, row, 1) < BANK_MIN:
				lands = false
		b.gone = not lands
	scroll = at


# ------------------------------------------------------------------ input (applied next tick)

func jump() -> void:
	_ask(&"jump")


## Swipe down: let go of the top of the screen, or crouch.
func down() -> void:
	_ask(&"down")


func step_forward() -> void:
	_ask(&"right")


func throw() -> void:
	_ask(&"throw")


## New: the same move asked twice before a tick (two fingers swiping together, a swipe and a key)
## is one move: two jumps used to leave a jump buffered for the next landing.
func _ask(action: StringName) -> void:
	if action not in _actions:
		_actions.append(action)


# ------------------------------------------------------------------ time

## Runs as many 40 Hz ticks as real time allows. Returns the number of ticks run.
## `before_tick` (optional) is called before each tick: a bot gives its input there.
func advance(delta: float, before_tick := Callable()) -> int:
	if state != State.RUNNING:
		end_time += delta
	_time += minf(delta, TICK * MAX_TICKS_PER_ADVANCE)
	var n := 0
	while _time >= TICK:
		_time -= TICK
		if before_tick.is_valid() and state == State.RUNNING:
			before_tick.call(self)
		tick()
		n += 1
	# (the user, 2026-11-08: "the bandit shakes when the hero dies"): once the run is over no tick moves anything, so
	# the picture stays on the last one (alpha kept cycling between the last two places: everything shook)
	alpha = _time / TICK if state == State.RUNNING else 1.0
	return n


func tick() -> void:
	if state != State.RUNNING:
		return
	prev_x = x
	prev_y = y
	prev_scroll = scroll
	for b in bandits:
		b.prev_x = b.x
		b.prev_y = b.y
	for r in rings:
		r.prev_x = r.x
	ticks += 1
	_apply_actions()
	_update_rings()
	if not _bridge_queue.is_empty():
		_build_bridges()
	_update_hero()
	if state != State.RUNNING:
		return
	if cover > 0:
		cover -= 1
	if mercy > 0:
		mercy -= 1
	_update_bandits()
	if state != State.RUNNING:
		return
	if level.moon:
		_update_spirits()
		if state != State.RUNNING:
			return
	_collide_hero()
	if level.moon and state == State.RUNNING:
		_update_ghost()
	if state == State.RUNNING:
		_update_camps()
	_since_land += 1
	var phase := _current_phase()
	if phase != _phase:
		_phase = phase
		_phase_tick = ticks


func _apply_actions() -> void:
	if at_end and x >= HOME_X - HOME_REACH:
		_actions.clear()
		_jump_buffer = 0
		return
	if _jump_buffer > 0 and not climbing:
		_jump_buffer -= 1
		if not jumping and not hanging:
			_jump_buffer = 0
			_jump()
	for a in _actions:
		if swimming and a in [&"jump", &"down"]:
			_swim_action(a)
			continue
		if a == &"down" and level.moon and not on_ground and not climbing and lake_top(scroll + x) < INF:
			vy = maxf(vy, PLUNGE_SPEED)  # (world 2) in the air over the lake: down into it
			dove.emit()
			continue
		match a:
			&"jump":
				if hanging:
					pass  # already as high as he goes: nothing to do (the old game played a jump)
				elif climbing:  # New: kept for the top of the ledge (the climb used it up, unseen)
					_jump_buffer = JUMP_BUFFER
				elif not jumping:  # old sauter(): one jump until the next landing
					_jump()
				else:
					_jump_buffer = JUMP_BUFFER
			&"down":
				if hanging:  # old: setCenterY(centerY + 1), then gravity takes him
					_let_go()
				elif on_ground and not crouching:  # new: not in the air (he landed kneeling, stuck)
					crouching = true
					crouched.emit()
			&"right":
				crouching = false
				_move_right()
				stepped.emit()
			&"throw":
				var r := Ring.new()
				r.x = x + (SWIM_FRONT.end.x if swimming else RING_OFFSET)
				r.prev_x = r.x - RING_SPEED
				r.y = VINE_DRAW_Y if hanging else y  # new: hanging, from his hand under the vine
				r.id = _new_id()
				rings.append(r)
				thrown.emit(r)
	_actions.clear()


## (world 2) A swipe in the water: down, a stroke down; up, a leap out at the surface or a surge up from the deep.
func _swim_action(a: StringName) -> void:
	var float_y := lake_top(scroll + x) + FLOAT_DEPTH
	if a == &"down":
		_surging = false
		vy = maxf(vy, 0.0) * 0.4 + DIVE_SPEED
		dove.emit()
	elif y <= float_y + 18.0:
		_leap_out(0.0)
	elif not _surging:
		_surging = true
		_surge_depth = y - float_y
		vy = minf(vy, 0.0) - SURGE_SPEED


## (world 2) Out of the water in a leap: higher the deeper the surge began (`depth` under the float line).
func _leap_out(depth: float) -> void:
	swimming = false
	_surging = false
	var v := minf(LEAP_BASE + depth * LEAP_DEPTH, LEAP_MAX)
	vy = -v
	y = minf(y, lake_top(scroll + x) + FLOAT_DEPTH)
	jumping = true
	crouching = false
	on_ground = false
	_air_ticks = 2
	_jump_tick = ticks
	leapt.emit(clampf((v - LEAP_BASE) / (LEAP_MAX - LEAP_BASE), 0.0, 1.0))


func _jump() -> void:
	vy = -JUMP_SPEED
	jumping = true
	crouching = false
	on_ground = false
	_jump_tick = ticks
	jumped.emit()


func _let_go() -> void:
	hanging = false
	y = LET_GO_Y
	prev_y = y
	let_go.emit()


## Across the last screen to the hut: up to HOME_PACE, slowing into the doorway.
func _run_home() -> void:
	crouching = false  # New: a swipe down on the last screen left him kneeling there for good
	_home_pace = minf(minf(_home_pace + 0.4, HOME_PACE), HOME_DOOR_PACE + (HOME_X - x) * 0.06)
	x = minf(x + maxf(_home_pace, HOME_DOOR_PACE), HOME_X + 1.0)


func _move_right() -> void:
	if not crouching:
		var was := x
		# On the run home he stops at the doorway, so a jump can't carry him past the hut.
		x = minf(x + STEP, HOME_X + 1.0) if at_end else minf(x + STEP, maxf(MAX_X, x))
		# New: not into a wall (the old game let a few swipes right walk him through one).
		if _find(chest_rect(), Level.Kind.SIDE, SIDE_SHRINK).x >= 0 or _find(feet_rect(), Level.Kind.SIDE, SIDE_SHRINK).x >= 0:
			x = was


func _update_rings() -> void:
	for r in rings.duplicate():
		r.x += RING_SPEED
		if r.x > VIEW_W:
			rings.erase(r)
			continue
		var box := ring_box(r.x, r.y)
		for b in bandits:
			if b.gone or not b.active or not _hits(box, bandit_hit_rect(b)):
				continue
			rings.erase(r)
			_blow(b)
			bandit_hit.emit(b, b.gone)
			break
		if level.moon and rings.has(r):
			_strike_spirit(r)
		if level.moon and rings.has(r):
			_strike_rune(r)


func _update_hero() -> void:
	var feet := y + HERO_SIZE.y / 2
	if swimming:
		_swim()
	elif climbing:  # gathers speed from the jump's, then eases onto the top
		vy = -minf(minf(CLIMB_SPEED, absf(vy) + 10.0), maxf((y - _climb_to) * 0.6, 10.0))
		y = maxf(y + vy, _climb_to)
		if y <= _climb_to:
			_land(_climb_to)
			vy = GRAVITY  # settles into the grass next tick, like any landing
	elif y <= 0.0 and not level.moon:
		if not hanging:
			hanging = true
			hung.emit()
		jumping = false
		_springing = false
		y = 0.0
		vy = 0.0
	else:
		var head := y - HERO_SIZE.y / 2
		y += vy
		vy += GRAVITY
		var ceiling := ceiling_above(x, head, scroll) if vy < GRAVITY and not _springing else -1.0
		if ceiling >= 0.0 and y - HERO_SIZE.y / 2 < ceiling:  # New: the 2017 rules let him rise through it
			y = ceiling + HERO_SIZE.y / 2
			vy = 0.0
			bumped.emit()
		if level.moon:
			if y < MOON_TOP:  # (world 2: no vine) the top of the window holds him
				y = MOON_TOP
				vy = maxf(vy, 0.0)
			var surface := lake_top(scroll + x)
			if surface < INF and y >= surface + FLOAT_DEPTH * 0.5 and vy >= 0.0:
				_enter_lake(surface)
	x = maxf(x, MIN_X)
	if feet < SURFACE_Y and y + HERO_SIZE.y / 2 >= SURFACE_Y and water_at(scroll + x):
		splashed.emit(scroll + x, true)
	if chest_rect().position.y > VIEW_H:
		_fall()


const MOON_TOP := 24.0  ## (world 2) his centre at least this far into the window: his head stays in it


## (world 2) From the air into the Moon Lake.
func _enter_lake(surface: float) -> void:
	swimming = true
	jumping = false
	crouching = false
	_surging = false
	_jump_buffer = 0
	vy *= ENTER_KEEP
	plunged.emit(scroll + x)
	splashed.emit(scroll + x, true)
	# (a dive at a slant: he is drawn lying in the water from now on, his middle where his centre is)
	y = maxf(y, surface + FLOAT_DEPTH * 0.5)


## (world 2) One tick in the water: the water bears him up to his float line and slows him; a surge carries him up and
## out in a leap; the lake bed and rock hold him.
func _swim() -> void:
	var surface := lake_top(scroll + x)
	if surface == INF:  # (no water under him here: the land's rules again)
		swimming = false
		_surging = false
		return
	var float_y := surface + FLOAT_DEPTH
	if _surging:
		vy = vy * SURGE_DRAG - BUOYANCY
		y += vy
		if y <= float_y and vy <= -LEAP_FROM:
			_leap_out(_surge_depth)
			return
		if vy > -LEAP_FROM:
			_surging = false
	else:
		if y > float_y:
			vy -= BUOYANCY
		else:
			vy += BUOYANCY * 2.0
		vy *= WATER_DRAG
		y += vy
		if y < float_y and vy < 0.0:  # up to the surface: he floats there
			y = lerpf(y, float_y, 0.5)
			vy *= 0.5
	var bed := VIEW_H - BED_CLEAR
	if y > bed:
		y = bed
		vy = minf(vy, 0.0)
	if y < float_y - 10.0 and not _surging:
		y = float_y - 10.0


## Out of the bottom of the screen: a life lost, then a spring back up to the vine (or the end).
func _fall() -> void:
	if not falls_cost_life:  # old: the run ends at once
		_die(&"fall")
		return
	lives -= 1
	falls += 1
	if lives <= 0:
		_die(&"fall")
		return
	fell.emit(lives)
	x = maxf(x, SPRING_X)
	for on in 4:  # (2026-11-13: not up through a wall or a pinnacle's whole height: the nearest column on that is clear of one)
		if _rock_rows(x + on * TILE) <= SPRING_THROUGH:
			x += on * TILE
			break
	prev_x = x
	# from below the screen, just fast enough to reach the top (position first, then speed: the
	# old integration rises v²/2g + v/2)
	y = VIEW_H + HERO_SIZE.y / 2
	vy = -(sqrt(GRAVITY * GRAVITY / 4.0 + 2.0 * GRAVITY * (y + 8.0)) - GRAVITY / 2.0)
	jumping = true
	crouching = false
	climbing = false
	_jump_buffer = 0
	# New (the user, 2026-11-13: "Work on the gameplay now: collision"): he springs back SPRING_X in, and the level has
	# scrolled on while he sank: out of a pool a few cells wide that is under its far bank, where the ceiling rule
	# (_update_hero) held him under the screen: a second fall the next tick, a third, the run over for one slip. No
	# ceiling stops the spring: he comes up through the bank and pulls himself onto its grass (_collide_hero's climb),
	# or rises to the vine where nothing stands over him.
	_springing = true
	mercy = ceili(-vy / GRAVITY) + FALL_MERCY
	sprang.emit()


## The rows of rock (grass tops and walls) in the columns his chest spans at screen x `at_x`: what a spring out of the
## pit there comes up through.
func _rock_rows(at_x: float) -> int:
	var most := 0
	for c in range(floori((scroll + at_x - HERO_SIZE.x / 4) / TILE), floori((scroll + at_x + HERO_SIZE.x / 4 - 0.01) / TILE) + 1):
		var n := 0
		for r in Level.ROWS:
			if level.kind_at(c, r) in [Level.Kind.TOP, Level.Kind.SIDE]:
				n += 1
		most = maxi(most, n)
	return most


## A pool's surface at level x?
func water_at(level_x: float) -> bool:
	return level.kind_at(int(level_x / TILE), Level.ROWS - 2) == Level.Kind.WATER


func _update_bandits() -> void:
	var hero := hurt_rect()
	for b in bandits:
		if b.gone:
			continue
		var r := bandit_rect(b)
		if not b.active:
			if r.end.x > 0.0 and r.position.x < VIEW_W:
				b.active = true
			else:
				continue
		if b.blinker and not b.blinked:
			_blink(b)
		# New: a jumper leaps over the ring (on this move). Not while a ring's blow still staggers it (the polish pass,
		# round 81: the first of two rings struck the level's first jumper and, on that very tick, it leapt the second,
		# the stagger spent in the air, and came on at once with a pip left while he was in the leap its arc of Red Bobs
		# showed: a heart lost at col 247 in 8 of 24 novice runs. A blow stops it a moment, as it knocks it out of a leap.)
		if b.dodges > 0 and b.stagger <= 0 and _ring_coming(b):
			b.dodges -= 1
			b.leap = true
		if not _move_bandit(b):
			continue
		# New (collision pass): its drawn body or fist meets his drawn body (old isCollidingWith: its box and club
		# met his chest, or his feet when he was behind and below its centre)
		var touches := _blow_hits(b, hero) and not b.stomped
		if touches and not b.touched_hero and _on_its_head(b, hero):
			_stomp(b)
			continue
		if touches and not b.touched_hero:
			b.touched_hero = true
			if mercy > 0:
				continue
			mercy = MERCY_TICKS
			lives -= 1
			hit_dir = Vector2(-1.0 if b.x - scroll > x else 1.0, -0.35).normalized()
			hit_strength = 1.0 if lives <= 0 else 0.6
			hurt.emit(b, lives)
			if lives <= 0:
				_die(&"bandit")
				return


## (round 42, the j9_12 judge of the blow: "the gems overlap the reeling enemy's head and arms, burying the hit moment:
## keep gems spawning outside the impact zone") a knock-out shakes loose the Red Bobs its tumble goes through, up and
## back from its box (BanditView: it is thrown back and up, into them): his at once, they burst out with its drop. (All
## of an arc over it, the A/B lost: "a flat lane and one enemy, so there is nothing to choose": the rest stays.)
const LOOSE_UP := 3  ## cells over its box
const LOOSE_BACK := 2  ## cells behind it (the side it is thrown to)
const LOOSE_FRONT := 3  ## (round 44) cells in front of it at its body's height: the low route it ran over (tools/level1_bobs.py)


func _loosen(b: Bandit) -> void:
	var box := bandit_rect(b)
	var left := box.position.x + scroll
	var cells: Array[Vector2i] = []
	var c0 := floori(left / TILE)
	var r0 := floori(box.position.y / TILE)
	for c in range(maxi(c0 - LOOSE_FRONT, 0), mini(floori((box.end.x + scroll) / TILE) + LOOSE_BACK, Level.COLS - 1) + 1):
		for r in range(maxi(r0 - LOOSE_UP, 0), mini(floori(box.end.y / TILE), Level.ROWS - 1) + 1):
			if c < c0 and r < r0:  # (in front of it: its body's height only, the arc over him stays his to leap for)
				continue
			if level.kind_at(c, r) == Level.Kind.BOB:
				cells.append(Vector2i(c, r))
	for cell in cells:
		level.clear(cell.x, cell.y)
		bobs += 1
		if level.moon:
			_push_ghost(GHOST_BOB)
	if not cells.is_empty():
		bobs_loosed.emit(b, cells)


## A blow on a bandit (a ring's, or his feet on its head): a pip of its health; the last one knocks it out (its
## drop is his at once), another stops it a moment.
func _blow(b: Bandit) -> void:
	b.hurt = true
	b.health -= 1
	if b.flare > 0:  # (world 2) struck while its eyes flare: out at once
		b.health = 0
		b.flare = 0
	if b.health <= 0:
		b.gone = true
		knocked_out += 1
		bobs += drop_of(b)
		_loosen(b)
		if level.moon:
			_push_ghost(GHOST_FOE)
	else:  # New: the blow stops it a moment, and knocks it out of a leap (it drops where it is)
		b.stagger = STAGGER_TICKS
		if b.arc > 0:
			b.arc = 0
			b.vy = maxf(b.vy, 0.0)
			b.leaping = false


## (round 13) Coming down on its head: falling, the bottom of his body over the top of its body a tick ago.
func _on_its_head(b: Bandit, hero: Rect2) -> bool:
	if vy <= 0.0 or swimming or hanging or climbing:
		return false
	var top := bandit_hit_rect(b).position.y
	return hero.end.y - vy <= top - b.vy + STOMP_GRACE


func _stomp(b: Bandit) -> void:
	b.stomped = true
	_blow(b)
	vy = -STOMP_BOUNCE
	jumping = true
	crouching = false
	on_ground = false
	_jump_tick = ticks
	stomped.emit(b, b.gone)


## One tick of a bandit's run (old Enemy.update): onto the grass, off a wall with a hop, then left
## and down. False if it is gone (off the left of the screen or down a hole). New: it reads the ground ahead
## (_sense): it leaps walls and pools, or holds its bank.
func _move_bandit(b: Bandit) -> bool:
	if b.arc > 0:
		return _fly(b)
	var r := bandit_rect(b)
	var top := _grass_under(b)
	var grounded := false
	if top.x >= 0 and b.leaping and b.y + BANDIT_SIZE.y / 2 > top.y * TILE + TILE / 2.0:
		b.vy = maxf(b.vy, 0.0)  # New: a leap into a ledge from below bumps its head (no snap up onto it)
	elif top.x >= 0:
		if b.vy > BANDIT_GRAVITY * 2.5 or b.leaping:
			b.landed_tick = ticks
		b.vy = 0.0
		b.y = top.y * TILE - BANDIT_SIZE.y / 2
		b.leaping = false
		grounded = true
	var wall := _find(r, Level.Kind.SIDE, SIDE_SHRINK)
	if wall.x >= 0:  # old: pushed back to the right of the wall, with a hop (New: the hop only as a last resort, below)
		b.x = wall.x * TILE + TILE - SIDE_SHRINK + BANDIT_SIZE.x
	if b.leap:  # New: a jumper's leap over a ring
		b.leap = false
		b.leaping = true
		grounded = false
		b.vy = -BANDIT_JUMP
	r = bandit_rect(b)
	if r.end.x < 0.0 or r.position.y > VIEW_H:
		b.gone = true
		return false
	var feet := b.y + BANDIT_SIZE.y / 2
	if b.holding:  # a guard: it stands on its bank
		return true
	if b.stagger > 0:  # stopped by a ring's blow (it still drops)
		b.stagger -= 1
	elif grounded and _sense(b):
		return true  # (it holds its bank now, or its leap began with this tick's move)
	else:
		if wall.x >= 0:  # in the air against a wall, or at the foot of one it can't leap: the 2017 hop up its face
			b.vy = -BANDIT_HOP
		b.x -= run_of(b)
	b.y += b.vy
	b.vy += BANDIT_GRAVITY
	# New (the owner, 2026-11-13: "Work on the gameplay now: collision"): a fall ends on the grass on the tick its feet
	# reach it. They went a move into the ground first and were set back on it the tick after: a dip of up to a cell.
	# Out of a ring's leap, which comes down over half a cell a tick, they went so deep that it read as a leap into a
	# ledge from below: it sank into the ground, the wall rule threw it two cells a tick to the right and it hopped
	# there for ever.
	if b.vy > BANDIT_GRAVITY:
		var onto := _find(bandit_rect(b), Level.Kind.TOP)
		if onto.x >= 0 and feet <= onto.y * TILE + LAND_SLACK:
			b.y = onto.y * TILE - BANDIT_SIZE.y / 2
	if feet < SURFACE_Y and b.y + BANDIT_SIZE.y / 2 >= SURFACE_Y and water_at(b.x):
		splashed.emit(b.x, false)
		if b.hurt:  # New: a ring knocked it out of its leap into the pool: knocked out, his
			b.health = 0
			b.gone = true
			knocked_out += 1
			bobs += drop_of(b)
			bandit_hit.emit(b, true)
			return false
	return true


## The grass tile a bandit's box is on or in ((-1, -1): none). New: the 2017 snap stands it exactly on its grass,
## where the strict overlap missed it every other tick (it sank a hair, then was snapped back): standing there
## counts, so it reads the ground ahead, dodges and is placed on every tick alike. So does a fall or a leap that
## has come down exactly onto its grass (_move_bandit ends a fall there; a ring's leap comes back to the height it
## left to a hair): the strict overlap let it fall a move further, into the ground.
func _grass_under(b: Bandit) -> Vector2i:
	var r := bandit_rect(b)
	var top := _find(r, Level.Kind.TOP)
	if top.x < 0 and b.vy >= 0.0:
		top = _find(Rect2(r.position.x, r.position.y + LAND_SLACK, r.size.x, r.size.y), Level.Kind.TOP)
		if top.x >= 0 and absf(top.y * TILE - (b.y + BANDIT_SIZE.y / 2)) > LAND_SLACK:
			top = Vector2i(-1, -1)  # (not the grass under its feet)
	return top


## New: one tick of a planned leap: along its arc (clear of rock: checked when it was planned), onto its far end.
func _fly(b: Bandit) -> bool:
	var k := b.arc_n - b.arc + 1
	b.arc -= 1
	var u := float(k) / b.arc_n
	b.x = lerpf(b.arc_from.x, b.arc_to.x, pow(u, 4.0) if b.arc_late else u)
	b.y = b.arc_from.y + b.arc_v * k + b.arc_g * k * k / 2.0
	b.vy = b.arc_v + b.arc_g * k
	if b.arc == 0:
		b.x = b.arc_to.x
		b.y = b.arc_to.y
		b.vy = 0.0
		b.leaping = false
		b.landed_tick = ticks
	if bandit_rect(b).end.x < 0.0:
		b.gone = true
		return false
	return true


## New: a bandit standing on grass reads the ground ahead of it. True if it took this tick's move itself: it holds
## its bank from now on, or began a leap. False: it runs on (a clear run, a step down, a wall still far off).
func _sense(b: Bandit) -> bool:
	var feet := b.y + BANDIT_SIZE.y / 2
	var row := roundi(feet / TILE)  # the row of the grass under it
	var front := b.x - BANDIT_SIZE.x / 2
	var c0 := floori(front / TILE)
	for c in range(c0, maxi(c0 - WALL_LOOK, 0) - 1, -1):
		# rock at the height of its body in this column: a wall, or a step up
		var rock := false
		for rr in range(maxi(row - STEP_UP, 0), row):
			var k := level.kind_at(c, rr)
			if k == Level.Kind.SIDE or (k == Level.Kind.TOP and level.kind_at(c, rr + 1) in [Level.Kind.SIDE, Level.Kind.TOP]):
				rock = true
		if rock or level.kind_at(c, row) == Level.Kind.SIDE:
			if c == c0:  # (in the column it stands in: the 2017 push off a wall deals with it)
				return false
			return _leap_wall(b, c, row)
		if level.kind_at(c, row) == Level.Kind.TOP:
			continue
		# the grass ends at the right edge of column c
		var edge := (c + 1) * TILE
		for cc in range(c, maxi(c - 2, 0) - 1, -1):  # ground to drop to just below: it runs off, as it did
			for rr in range(row + 1, Level.ROWS):
				var k := level.kind_at(cc, rr)
				if k == Level.Kind.TOP:
					return false
				if k == Level.Kind.SIDE or k == Level.Kind.WATER:
					break
		var to := _gap_landing(c, row)
		# a pool it can't leap, or one whose far bank he is coming to: it holds this bank, back from its end (he has
		# room to land)
		if to == Vector2.INF or (front - edge > BANDIT_RUN and _lands_on_him(b, to)):
			if front - edge > GUARD_BACK:
				return _behind_guard(b)
			b.holding = true
			return true
		if front - edge > BANDIT_RUN:
			return false  # not at the end yet
		if not _leap_gap(b, to):
			b.holding = true
		return true
	# (a guard ahead on this bank: it holds behind it)
	return _behind_guard(b)


## New: whether a leap of `b` that ends at `to` (level x, y) would come down on him (LAND_CLEAR): where his run will
## have brought him by the time it gets there, at its pace.
func _lands_on_him(b: Bandit, to: Vector2) -> bool:
	var n := maxf((b.x - to.x) / BANDIT_RUN, 0.0)
	var pace := 0.0 if blocked or at_end else SCROLL_SPEED
	var his := scroll + x + pace * n
	return absf(to.x - his) < LAND_CLEAR and y < to.y + LAND_ABOVE and y > to.y - LAND_UNDER


## New: whether a guard holds just ahead of `b` on its grass (then `b` holds too, behind it).
func _behind_guard(b: Bandit) -> bool:
	for o in bandits:
		if o != b and o.holding and not o.gone and absf(o.y - b.y) < 1.0 and b.x - o.x > 0.0 and b.x - o.x < GUARD_GAP + BANDIT_RUN:
			b.holding = true
			return true
	return false


## New: a leap onto the wall (or step) whose first column is `c`, from the grass at `row`: begun when it is as far
## off as its flight takes (true), or not yet (false: it runs on). From closer (it woke there, or dropped at its
## foot) it goes up first, then over. A wall too tall, or under a roof: false too (the 2017 hop at its face).
func _leap_wall(b: Bandit, c: int, row: int) -> bool:
	var t := row - 1  # the row of the grass on top of it: up from the lowest rock in its way
	while t >= 0 and level.kind_at(c, t) not in [Level.Kind.SIDE, Level.Kind.TOP]:
		t -= 1
	while t > 0 and level.kind_at(c, t) == Level.Kind.SIDE:
		t -= 1
	if t < 0 or level.kind_at(c, t) != Level.Kind.TOP or row - t > WALL_MAX:
		return _behind_guard(b)
	var to := Vector2((c + 0.5) * TILE, t * TILE - BANDIT_SIZE.y / 2)
	if _lands_on_him(b, to):  # he is up there, where it would come down: it holds here
		b.holding = true
		return true
	var rise := b.y - to.y + LEAP_CLEAR
	var n := ceili(sqrt(2.0 * rise / LEAP_GRAVITY) + sqrt(2.0 * LEAP_CLEAR / LEAP_GRAVITY))
	var lead := b.x - to.x
	if lead > n * BANDIT_RUN + BANDIT_RUN / 2.0:
		return _behind_guard(b)  # not yet
	var late := lead < (n - 1) * BANDIT_RUN
	if not late:
		n = maxi(roundi(lead / BANDIT_RUN), 2)
	# (the arc that ends exactly on its top after n ticks: its speed at take-off from its gravity)
	var v := (to.y - b.y - LEAP_GRAVITY * n * n / 2.0) / n
	if not _arc_clear(b.x, b.y, to, n, v, LEAP_GRAVITY, late):
		if late or not _arc_clear(b.x, b.y, to, n, v, LEAP_GRAVITY, true):
			return _behind_guard(b)
		late = true
	_begin_arc(b, to, n, v, LEAP_GRAVITY, late)
	return true


## New: where a leap from the end of the grass at `row` (the pool begins at column `c`) comes down on the far bank
## (its centre: level x, y), or Vector2.INF: none in reach, rock in the way, or a stepping stone at either end.
func _gap_landing(c: int, row: int) -> Vector2:
	if _bank_length(c + 1, row, 1) < BANK_MIN:
		return Vector2.INF
	for cc in range(c - 1, maxi(c - GAP_MAX, 0) - 1, -1):
		for rr in range(maxi(row - STEP_UP, 0), mini(row + DROP_MAX, Level.ROWS - 1) + 1):
			var k := level.kind_at(cc, rr)
			if k == Level.Kind.SIDE:
				return Vector2.INF
			if k != Level.Kind.TOP:
				continue
			if _bank_length(cc, rr, -1) < BANK_MIN:
				return Vector2.INF
			return Vector2((cc + 1) * TILE - 22.0, rr * TILE - BANDIT_SIZE.y / 2)
	return Vector2.INF


## New: begins the leap over a pool to `to` (_gap_landing), if its arc is clear of rock.
func _leap_gap(b: Bandit, to: Vector2) -> bool:
	var n := maxi(roundi((b.x - to.x) / BANDIT_RUN), 4)
	var up := maxf(b.y - to.y, 0.0)  # how far its far end is above it (or, `down`, below)
	var down := maxf(to.y - b.y, 0.0)
	# over its higher end by what LEAP_GRAVITY gives in that time, LEAP_RISE_MAX at most (a longer leap flies flatter)
	var g := LEAP_GRAVITY
	var over := 0.0
	for i in 8:
		over = _arc_over(n, g, up, down)
		if over <= LEAP_RISE_MAX:
			break
		g *= 0.85
	if over <= 0.0:
		return false
	var v := (to.y - b.y - g * n * n / 2.0) / n  # (ends exactly on the bank after n whole ticks)
	if not _arc_clear(b.x, b.y, to, n, v, g, false):
		return false
	_begin_arc(b, to, n, v, g, false)
	return true


## The height over its higher end of a flight of `n` ticks under gravity `g` whose ends are `up` above or `down`
## below its start (0 if it can't last that long).
static func _arc_over(n: int, g: float, up: float, down: float) -> float:
	var lo := 0.0
	var hi := 2000.0
	if sqrt(2.0 * (hi + up) / g) + sqrt(2.0 * (hi + down) / g) < n:
		return hi
	if sqrt(2.0 * up / g) + sqrt(2.0 * down / g) > n:
		return 0.0
	for i in 24:
		var mid := (lo + hi) / 2.0
		if sqrt(2.0 * (mid + up) / g) + sqrt(2.0 * (mid + down) / g) < n:
			lo = mid
		else:
			hi = mid
	return hi


## The run of grass at `row` from column `c` on (`step` -1: leftwards, 1: rightwards), in tiles (BANK_MIN at most).
func _bank_length(c: int, row: int, step: int) -> int:
	var n := 0
	while n < BANK_MIN and level.kind_at(c + n * step, row) == Level.Kind.TOP:
		n += 1
	return n


## Whether the arc from (x0, y0) to `to` in `n` ticks (take-off speed `v`, gravity `g`, `late`: across at its end)
## passes clear of rock: its box, a little inside, meets no wall or grass tile but at its last moments, landing.
func _arc_clear(x0: float, y0: float, to: Vector2, n: int, v: float, g: float, late: bool) -> bool:
	for k in range(1, n):
		var u := float(k) / n
		var px := lerpf(x0, to.x, pow(u, 4.0) if late else u)
		var py := y0 + v * k + g * k * k / 2.0
		if py < to.y and k > n - 3:
			continue  # (settling onto its top)
		var c0 := floori((px - BANDIT_SIZE.x / 2 + 5.0) / TILE)
		var c1 := floori((px + BANDIT_SIZE.x / 2 - 5.0) / TILE)
		var r0 := floori((py - BANDIT_SIZE.y / 2 + 5.0) / TILE)
		var r1 := floori((py + BANDIT_SIZE.y / 2 - 3.0) / TILE)
		for c in range(c0, c1 + 1):
			for r in range(maxi(r0, 0), mini(r1, Level.ROWS - 1) + 1):
				if level.kind_at(c, r) in [Level.Kind.SIDE, Level.Kind.TOP]:
					if k <= 1 and r * TILE >= y0 + BANDIT_SIZE.y / 2 - 1.0:
						continue  # (the grass it leaves)
					return false
	return true


func _begin_arc(b: Bandit, to: Vector2, n: int, v: float, g: float, late: bool) -> void:
	b.arc_from = Vector2(b.x, b.y)
	b.arc_to = to
	b.arc_n = n
	b.arc = n
	b.arc_v = v
	b.arc_g = g
	b.arc_late = late
	b.leaping = true
	_fly(b)


## New: a jumper on the ground, with a ring coming that would hit it if it ran on, and that a leap now would clear.
func _ring_coming(b: Bandit) -> bool:
	if rings.is_empty():
		return false
	var top := _grass_under(b)
	if top.x < 0:  # (in the air already)
		return false
	var ground := top.y * TILE - BANDIT_SIZE.y / 2
	# New: only with grass under the whole of its leap (it dodged off the end of a bank into the pool)
	for c in range(floori((b.x - BANDIT_SIZE.x / 2 - run_of(b) * DODGE_LOOK) / TILE), floori(b.x / TILE) + 1):
		if level.kind_at(c, top.y) != Level.Kind.TOP:
			return false
	return _ring_meets(b, ground, 0.0) and not _ring_meets(b, ground, -BANDIT_JUMP)


## Whether a ring flying now meets bandit `b` in the next DODGE_LOOK ticks, if it makes this tick's move from
## `ground` with vertical speed `vy0` (0: running on along the ground). In the rules' order: it moves now; each
## tick after, the rings move and hit, the scroll moves on (as it did this tick), then it moves. A leap that a
## ledge overhead would stop counts as met (it can't leap there).
func _ring_meets(b: Bandit, ground: float, vy0: float) -> bool:
	var ds := scroll - prev_scroll
	var sc := scroll
	var bx := b.x
	var by := ground
	var vy := vy0
	var xs: Array[float] = []
	for r in rings:
		xs.append(r.x)
	for k in DODGE_LOOK + 1:
		if k > 0:
			for i in rings.size():
				xs[i] += RING_SPEED
				var box := _bandit_body_at(b, bx, by, sc)
				if xs[i] <= VIEW_W and _hits(ring_box(xs[i], rings[i].y), box):
					return true
			sc += ds
		bx -= run_of(b)
		if vy != 0.0 or by < ground:
			by += vy
			vy += BANDIT_GRAVITY
			if by >= ground:
				by = ground
				vy = 0.0
			# a ledge over it (its grass reached from below) would stop the leap: no leap under a low roof
			var body := Rect2(bx - sc - BANDIT_SIZE.x / 2, by - BANDIT_SIZE.y / 2, BANDIT_SIZE.x, BANDIT_SIZE.y)
			var roof := _find(body, Level.Kind.TOP, 0.0, sc)
			if roof.x >= 0 and by + BANDIT_SIZE.y / 2 > roof.y * TILE + TILE / 2.0:
				return true
			# (2026-11-13) nor under a bough or a wall's foot: its body as drawn would rise into it (in the tunnel a
			# jumper's head went through the bough over it)
			var drawn := bandit_body(b)
			if by < ground and _find(Rect2(bx - sc + drawn.position.x, by + drawn.position.y, drawn.size.x, drawn.size.y),
					Level.Kind.SIDE, 0.0, sc).x >= 0:
				return true
	return false


func _collide_hero() -> void:
	var top := _find(body_rect(), Level.Kind.TOP)
	var stand := top.y * TILE - HERO_SIZE.y / 2
	if top.x >= 0 and swimming and (_surging or y > lake_top(scroll + x) + FLOAT_DEPTH + 30.0):
		top = Vector2i(-1, -1)  # (world 2) under the water an island's grass is out of his reach: only at the surface
	if top.x >= 0 and swimming:
		swimming = false  # (world 2) at the surface an island's grass meets him: he pulls himself out
		_surging = false
		climbing = true
		_climb_to = stand
		vy = minf(vy, -6.0)
		_air_ticks += 1
	elif top.x >= 0 and not climbing and y - stand > maxf(vy, 0.0) + CLIMB_SNAP:
		climbing = true  # a ledge his body reached from below or beside it: he pulls himself up
		_climb_to = stand
		_air_ticks += 1
	elif top.x >= 0 and not climbing:
		_land(stand)
		if level.moon and not hanging:
			_spring_from(top.y)
	else:
		_air_ticks += 1
	on_ground = _air_ticks <= 1

	# New (the user, 2026-11-13: "Work on the gameplay now: collision"): hanging, the rules hold him at y 0, over every
	# wall, while he is drawn under the vine: along the bough over the tunnel he hung through its wood, and letting go
	# there he fell through it. A wall in the way of his body as drawn knocks him off the vine before it: he drops to
	# what lies under him there.
	if hanging and _find(hang_rect(), Level.Kind.SIDE, SIDE_SHRINK).x >= 0:
		_let_go()
	var wall := _find(chest_rect(), Level.Kind.SIDE, SIDE_SHRINK)
	if wall.x < 0:
		wall = _find(feet_rect(), Level.Kind.SIDE, SIDE_SHRINK)
	blocked = wall.x >= 0
	if not blocked:
		if scroll >= SCROLL_END:
			scroll = SCROLL_END
			at_end = true
			_run_home()  # old: the screen stops, Panoramic keeps running (_move_right)
			if hanging and x >= HOME_X:  # New: over the doorway he lets go (he hung there for good)
				_let_go()
		else:
			var step := minf(SCROLL_SPEED, SCROLL_END - scroll)
			if SCROLL_END - scroll < END_EASE:  # slowing: he takes up the rest of the pace
				step = minf(maxf(SCROLL_SPEED * sqrt((SCROLL_END - scroll) / END_EASE), 0.5), SCROLL_END - scroll)
				x += SCROLL_SPEED - step
			scroll += step

	var bob := _find(body_rect(), Level.Kind.BOB)
	if bob.x >= 0:
		level.clear(bob.x, bob.y)
		bobs += 1
		cover = COVER_TICKS
		bob_collected.emit(bob.x, bob.y)
		if level.moon:
			_push_ghost(GHOST_BOB)

	for r in rings.duplicate():
		var rock := ring_wall_rect(r)  # New: grass tops are rock too, as drawn (whole cells)
		if _find(rock, Level.Kind.SIDE).x >= 0 or _find(rock, Level.Kind.TOP).x >= 0:
			rings.erase(r)

	if at_end and x >= HOME_X and on_ground:
		end_at = Vector2(x, y)
		state = State.WON
		won.emit()


## On the grass at `stand` (his centre y): the end of a jump, a fall or a climb.
## (world 2) Standing on a spirit spring (any cell of the grass under his feet in `row`): a moon-leap.
func _spring_from(row: int) -> void:
	var c0 := floori((scroll + x - HERO_SIZE.x / 4.0) / TILE)
	var c1 := floori((scroll + x + HERO_SIZE.x / 4.0 - 0.01) / TILE)
	for c in range(c0, c1 + 1):
		if level.id_at(c, row) == Level.SPRING:
			vy = -SPRING_SPEED
			y -= 1.0
			jumping = true
			on_ground = false
			_air_ticks = 2
			_jump_buffer = 0
			sprung.emit(c, row)
			return


## (world 2) A ring that strikes a rune stone not yet lit lights it, and its bridge's cells (those after it, up to the
## next rune stone) are queued to be built.
func _strike_rune(r: Ring) -> void:
	var box := ring_box(r.x, r.y)
	for i in level.runes.size():
		var rune: Vector2i = level.runes[i]
		if rune in lit_runes:
			continue
		if not _hits(box, rune_rect(rune, scroll)):
			continue
		rings.erase(r)
		lit_runes.append(rune)
		rune_lit.emit(rune.x, rune.y)
		_push_ghost(GHOST_RUNE)
		var until := level.runes[i + 1].x if i + 1 < level.runes.size() else Level.COLS
		var first := -1
		for cell: Vector2i in level.bridges:
			if cell.x > rune.x and cell.x < until:
				if first < 0:
					first = cell.x
				_bridge_queue.append([ticks + BRIDGE_DELAY + (cell.x - first) * BRIDGE_PACE, cell])
		return


## (world 2) A rune stone's box in the play window: 3 cells tall over its foot cell `rune`, a little wider than a cell.
static func rune_rect(rune: Vector2i, at_scroll: float) -> Rect2:
	return Rect2(rune.x * TILE - at_scroll, (rune.y - 2) * TILE, TILE, TILE * 3).grow(6.0)


func _build_bridges() -> void:
	for q: Array in _bridge_queue.duplicate():
		if q[0] <= ticks:
			_bridge_queue.erase(q)
			level.build_bridge(q[1].x, q[1].y)
			bridge_built.emit(q[1].x, q[1].y)


## (world 2) A Moon Mask's blink: its eyes flare once it is BLINK_FROM in the play window (well on screen) on its grass,
## and BLINK_WARN ticks later it is up to BLINK_DIST nearer on the same grass, never nearer him than BLINK_KEEP: unless a
## ring is flying at it, or there is rock in the way or no grass there (then it runs on as any bandit: it blinks once,
## or never).
func _blink(b: Bandit) -> void:
	if b.flare > 0:
		b.flare -= 1
		if b.flare > 0:
			return
		b.blinked = true
		for r in rings:
			if r.x < b.x - scroll and r.x > x:
				return
		var grass := _grass_under(b)
		if grass.x < 0:
			return
		var to := maxf(b.x - BLINK_DIST, scroll + x + BLINK_KEEP)
		if b.x - to < TILE:
			return
		for c in range(floori((to - BANDIT_SIZE.x / 2) / TILE), grass.x + 1):
			if level.kind_at(c, grass.y) != Level.Kind.TOP:
				return
			for up in range(1, 4):
				if level.kind_at(c, grass.y - up) in [Level.Kind.SIDE, Level.Kind.TOP]:
					return
		var from := b.x
		b.x = to
		b.prev_x = to
		bandit_blinked.emit(b, from)
		return
	var at := b.x - scroll
	if at >= BLINK_FROM.x and at <= BLINK_FROM.y and at - x > BLINK_KEEP + TILE and b.arc == 0 and not b.leaping \
			and not b.holding and b.stagger == 0 and _grass_under(b).x >= 0:
		b.flare = BLINK_WARN
		bandit_flared.emit(b)


## (world 2) The Moon Lake's surface (play y) at level x, or INF where there is none.
func lake_top(level_x: float) -> float:
	var r := level.lake_row(floori(level_x / TILE))
	return INF if r < 0 else r * TILE + 6.0


## (world 2) A ring that meets a spirit ends it.
func _strike_spirit(r: Ring) -> void:
	var box := ring_box(r.x, r.y)
	for sp in spirits:
		if sp.gone or not sp.active or not _hits(box, spirit_rect(sp)):
			continue
		rings.erase(r)
		sp.gone = true
		popped += 1
		bobs += spirit_drop(sp)
		spirit_hit.emit(sp)
		_push_ghost(GHOST_FOE)
		return


## (world 2) A spirit's box in the play window.
func spirit_rect(sp: Spirit) -> Rect2:
	var box: Rect2 = WISP_BOX if sp.kind == Level.WISP else (PIKE_BOX if sp.kind == Level.PIKE else FISH_BOX)
	return Rect2(sp.x - scroll + box.position.x, sp.y + box.position.y, box.size.x, box.size.y)


## (world 2) The spirits' moves, and their touch.
func _update_spirits() -> void:
	var hero := hurt_rect()
	for sp in spirits:
		sp.prev_x = sp.x
		sp.prev_y = sp.y
		if sp.gone:
			continue
		if not sp.active:
			if sp.x - scroll < VIEW_W + 60.0:
				sp.active = true
			else:
				continue
		sp.age += 1
		match sp.kind:
			Level.WISP:
				sp.x -= WISP_DRIFT
				sp.y = sp.base_y + sin(sp.age * WISP_FREQ + sp.phase) * WISP_WAVE
			Level.FISH:
				_spirit_swim(sp, FISH_SWIM, FISH_BOX)
				sp.y = sp.base_y + sin(sp.age * FISH_FREQ + sp.phase) * FISH_WAVE
			Level.PIKE:
				if sp.lunging:
					if not _spirit_swim(sp, PIKE_LUNGE, PIKE_BOX):
						sp.lunging = false  # (its lunge ends at the shore)
				elif sp.flare > 0:
					sp.flare -= 1
					sp.lunging = sp.flare == 0
				else:
					_spirit_swim(sp, 0.4, PIKE_BOX)
					var ahead := sp.x - scroll - x
					if swimming and sp.dir > 0.0 and ahead > 0.0 and ahead < PIKE_SEE and absf(sp.y - y) < PIKE_LEVEL:
						sp.flare = PIKE_WARN
						pike_flared.emit(sp)
		if sp.x - scroll < -160.0:
			sp.gone = true
			continue
		if sp.touched or not _hits(spirit_rect(sp), hero):
			continue
		sp.touched = true
		if sp.kind == Level.WISP:
			sp.gone = true  # (it bursts on him)
		if mercy > 0:
			continue
		_harm(Vector2(-1.0, -0.35))
		stung.emit(sp, lives)
		if state != State.RUNNING:
			return


## (world 2) A fish or a pike swims `speed` units its way (Spirit.dir); where its front would leave the lake (an island's
## or an islet's rock) it turns back instead. The polish pass, 2026-11-16: shoals swam through the islands' rock to meet
## him (under the isles before the bridges, through the Leaping Stones' islets); now each keeps to its own water and
## patrols it. False when it turned.
func _spirit_swim(sp: Spirit, speed: float, box: Rect2) -> bool:
	var nx := sp.x - speed * sp.dir
	var front := nx + (box.position.x if sp.dir > 0.0 else box.end.x)
	if level.lake_row(floori(front / TILE)) < 0:
		sp.dir = -sp.dir
		return false
	sp.x = nx
	return true


## The columns of this level's camp fires.
func camps() -> Array[int]:
	return CAMPS_MOON if level.moon else CAMPS


## Lights the next camp fire as he passes it, and copies the run at the first calm tick after.
func _update_camps() -> void:
	var cols := camps()
	if camp + 1 < cols.size() and scroll + x >= (cols[camp + 1] + 0.5) * TILE:
		camp += 1
		_camp_due = true
		camp_lit.emit(camp)
	if _camp_due and on_ground and not swimming and not hanging and not climbing and mercy == 0 and _calm():
		_camp_due = false
		camp_world = null  # (the copy keeps no copy of its own)
		camp_world = clone()


func _calm() -> bool:
	var at := scroll + x
	for b in bandits:
		if b.active and not b.gone and b.health > 0 and absf(b.x - at) < CAMP_CALM:
			return false
	for sp in spirits:
		if sp.active and not sp.gone and absf(sp.x - at) < CAMP_CALM:
			return false
	return true


## The run going on from its last camp fire (camp_world): hearts full, a moment of mercy, the Great Ghost pushed back.
## Null when no fire has been reached.
func resumed() -> World:
	if camp_world == null:
		return null
	var w := camp_world.clone()
	w.camp_world = camp_world
	w.continues = continues + 1
	w.state = State.RUNNING
	w.lives = LIVES
	w.mercy = CAMP_MERCY
	w.crouching = false  # (the recording review of 2026-11-20: saved riding his shield, he waited on the start card crouched on it)
	w.rings.clear()
	w.end_time = 0.0
	w.death_reason = &""
	w.ghost_gap = GHOST_MAX
	w.hit_strength = 0.0
	return w


## (world 2) A spirit's touch or the Great Ghost's reach: a heart, as a bandit's blow.
func _harm(dir: Vector2) -> void:
	mercy = MERCY_TICKS
	lives -= 1
	hit_dir = dir.normalized()
	hit_strength = 1.0 if lives <= 0 else 0.6
	if level.moon:
		ghost_gap = maxf(ghost_gap - GHOST_HURT, 0.0)
	hurt.emit(null, lives)
	if lives <= 0:
		_die(&"bandit")


## (world 2) The Great Ghost closes on him, and takes a heart when it reaches him.
func _update_ghost() -> void:
	if not ghost_awake:
		if scroll < GHOST_WAKE:
			return
		ghost_awake = true
		ghost_woke.emit()
	if at_end:
		ghost_gap = minf(ghost_gap + 6.0, GHOST_MAX)
		return
	if swimming and y > lake_top(scroll + x) + FLOAT_DEPTH + HIDE_DEPTH:
		ghost_gap = minf(ghost_gap + GHOST_LOSE, GHOST_MAX)
		return
	ghost_gap -= GHOST_CREEP + (GHOST_STALL if blocked else 0.0)
	if ghost_gap > 0.0:
		return
	ghost_gap = GHOST_RESET
	if mercy > 0:
		return
	_harm(Vector2(1.0, -0.3))
	haunted.emit(lives)


## (world 2) His light drives the Great Ghost back.
func _push_ghost(amount: float) -> void:
	if not ghost_awake:
		return
	var was := ghost_gap
	ghost_gap = minf(ghost_gap + amount, GHOST_MAX)
	if ghost_gap > was:
		ghost_pushed.emit(ghost_gap - was)


## (world 2) For views: 0 (far off) .. 1 (its reach on him).
func ghost_near() -> float:
	if not ghost_awake or state == State.WON:
		return 0.0
	return clampf(1.0 - ghost_gap / GHOST_MAX, 0.0, 1.0)


func _land(stand: float) -> void:
	if _air_ticks > 1:
		land_speed = 0.0 if climbing else maxf(vy, 0.0)
	climbing = false
	jumping = false
	_springing = false
	vy = 0.0
	y = stand
	ground_y = y
	if _air_ticks > 1:
		_since_land = 0
		landed.emit()
	_air_ticks = 0


func _die(reason: StringName) -> void:
	end_at = Vector2(x, y)
	state = State.DEAD
	death_reason = reason
	died.emit(reason)


# ------------------------------------------------------------------ geometry
## His boxes (in play units; x, y is his centre). Views must draw him around them:
## - body_rect, 64 x 128 (2017): stands on grass (its bottom is his feet, y + 64), picks up Red Bobs,
##   climbs ledges. Generous: a Red Bob anywhere in it is his.
## - chest_rect and feet_rect, 32 x 64 each (2017), the middle half of the body: walls stop them.
## - hurt_rect (New, HURT_BOX): what a bandit's blow hurts, his drawn body a little inside.
## - bandit_rect, 35 x 85 (2017): a bandit's ground and walls; bandit_hit_rect and bandit_fist_rect (New,
##   by kind): its drawn body and fist, what rings hit and its blow comes from (the overlay draws them all:
##   CollisionOverlay, F3 in a debug build).
## Drawn: his feet on the bottom of the body box, his torso over the chest box. Drawn bigger than
## the box (HeroView.DRAW_SCALE 1.25: ~160 tall) is fine and fair as long as the torso stays within
## about 24 units of x: what touches a bandit on screen is what the rules count, give or take the
## limbs. Hanging, the rules hold him at y 0 but he is drawn under the vine at VINE_DRAW_Y.

func body_rect() -> Rect2:
	if swimming:
		return Rect2(position_of(SWIM_BOX))
	return Rect2(x - HERO_SIZE.x / 2, y - HERO_SIZE.y / 2, HERO_SIZE.x, HERO_SIZE.y)


func chest_rect() -> Rect2:
	if swimming:
		return position_of(SWIM_FRONT)
	return Rect2(x - HERO_SIZE.x / 4, y - HERO_SIZE.y / 2, HERO_SIZE.x / 2, HERO_SIZE.y / 2)


func feet_rect() -> Rect2:
	if swimming:
		return position_of(SWIM_FRONT)
	return Rect2(x - HERO_SIZE.x / 4, y, HERO_SIZE.x / 2, HERO_SIZE.y / 2)


## A box relative to his centre, in the play window.
func position_of(box: Rect2) -> Rect2:
	return Rect2(x + box.position.x, y + box.position.y, box.size.x, box.size.y)


## New: his body as drawn hanging under the vine (VINE_DRAW_Y), and HANG_AHEAD units before it: what a wall up there
## knocks off the vine (_collide_hero).
func hang_rect() -> Rect2:
	return Rect2(x - HERO_SIZE.x / 2, VINE_DRAW_Y - HERO_SIZE.y / 2, HERO_SIZE.x + HANG_AHEAD, HERO_SIZE.y)


## A bandit's box in the play window.
func bandit_rect(b: Bandit) -> Rect2:
	return Rect2(b.x - scroll - BANDIT_SIZE.x / 2, b.y - BANDIT_SIZE.y / 2, BANDIT_SIZE.x, BANDIT_SIZE.y)


## New (collision pass): his body for the blows (HURT_BOX).
func hurt_rect() -> Rect2:
	if swimming:
		return position_of(SWIM_BOX).grow(-4.0)
	return Rect2(x + HURT_BOX.position.x, y + HURT_BOX.position.y, HURT_BOX.size.x, HURT_BOX.size.y)


## New: a bandit's drawn body, by kind (BANDIT_BODY, STRONG_BODY: the one place the kinds' sizes are kept).
static func bandit_body(b: Bandit) -> Rect2:
	return STRONG_BODY if b.strong else BANDIT_BODY


## New: a bandit's drawn body in the play window: what rings hit and what its blow comes from.
func bandit_hit_rect(b: Bandit) -> Rect2:
	return _bandit_body_at(b, b.x, b.y, scroll)


## Its body with its centre at level x `level_x`, y `at_y`, at scroll `at_scroll`; cut at the face of a wall in
## front of it (pressed on one, it is drawn on the face, never in the rock: WorldView), so neither rings nor
## its blow reach through a pillar.
func _bandit_body_at(b: Bandit, level_x: float, at_y: float, at_scroll: float) -> Rect2:
	var k := bandit_body(b)
	var r := Rect2(level_x - at_scroll + k.position.x, at_y + k.position.y, k.size.x, k.size.y)
	var face := wall_behind(level_x - at_scroll, at_y, BANDIT_SIZE.y / 2, -k.position.x, at_scroll)
	if face > r.position.x:
		r = Rect2(face, r.position.y, maxf(r.end.x - face, 0.0), r.size.y)
	return r


## New: its fist out in front in the play window (BANDIT_FIST, STRONG_FIST); empty when it is in a wall (the
## 2017 club never reached through one).
func bandit_fist_rect(b: Bandit) -> Rect2:
	var k := STRONG_FIST if b.strong else BANDIT_FIST
	var r := Rect2(b.x - scroll + k.position.x, b.y + k.position.y, k.size.x, k.size.y)
	return Rect2() if _find(r, Level.Kind.SIDE, SIDE_SHRINK).x >= 0 else r


## New: what of a bandit's body its blow comes from: its body up to the back of its head (BLOW_BACK).
func bandit_blow_rect(b: Bandit) -> Rect2:
	var r := bandit_hit_rect(b)
	return Rect2(r.position, Vector2(clampf(b.x - scroll + BLOW_BACK - r.position.x, 0.0, r.size.x), r.size.y))


## New: whether a bandit's blow (its body, or its fist) reaches his body `hero` (hurt_rect()).
func _blow_hits(b: Bandit, hero: Rect2) -> bool:
	return _hits(bandit_blow_rect(b), hero) or _hits(bandit_fist_rect(b), hero)


## New: what a ring with its corner at x, y hits: its drawn ring (RING_HIT_SIZE round RING_CENTRE).
static func ring_box(at_x: float, at_y: float) -> Rect2:
	return Rect2(at_x + RING_CENTRE.x - RING_HIT_SIZE.x / 2, at_y + RING_CENTRE.y - RING_HIT_SIZE.y / 2, RING_HIT_SIZE.x, RING_HIT_SIZE.y)


func ring_hit_rect(r: Ring) -> Rect2:
	return ring_box(r.x, r.y)


## New: what of a ring stops at rock (walls and grass tops): the middle of its drawn ring.
func ring_wall_rect(r: Ring) -> Rect2:
	var c := Vector2(r.x, r.y) + RING_CENTRE
	return Rect2(c.x - RING_WALL_SIZE / 2, c.y - RING_WALL_SIZE / 2, RING_WALL_SIZE, RING_WALL_SIZE)


## Strict overlap, like Android's RectF.intersects (touching edges don't count). New: an empty box (a bandit's
## body cut away at a wall, a fist in one) meets nothing (with strict edges a box 0 wide still met one across it).
static func _hits(a: Rect2, b: Rect2) -> bool:
	return a.position.x < b.end.x and b.position.x < a.end.x and a.position.y < b.end.y and b.position.y < a.end.y \
			and a.size.x > 0.0 and a.size.y > 0.0 and b.size.x > 0.0 and b.size.y > 0.0


## The tile of `kind` that `rect` (play window) overlaps, as the old code found it: the last one in
## column order, then row order. (-1, -1) if none. Wall tiles are tested `shrink` smaller.
## `at_scroll`: the level's scroll to test at (the current one if negative).
func _find(rect: Rect2, kind: int, shrink := 0.0, at_scroll := -1.0) -> Vector2i:
	var sc := scroll if at_scroll < 0.0 else at_scroll
	var left := rect.position.x + sc
	var c0 := maxi(floori(left / TILE), 0)
	var c1 := mini(floori((left + rect.size.x) / TILE), Level.COLS - 1)
	var r0 := maxi(floori(rect.position.y / TILE), 0)
	var r1 := mini(floori(rect.end.y / TILE), Level.ROWS - 1)
	var found := Vector2i(-1, -1)
	for c in range(c0, c1 + 1):
		for r in range(r0, r1 + 1):
			if level.kind_at(c, r) != kind:
				continue
			var tile := Rect2(c * TILE - sc, r * TILE, TILE - shrink, TILE - shrink)
			if _hits(rect, tile):
				found = Vector2i(c, r)
	return found


## The 2017 run began with him falling from the sky; with the start card he waits on the grass.
func stand_at_start() -> void:
	var row := 18
	for r in Level.ROWS:  # (on the grass of his column: world 2's islands stand higher than world 1's ground)
		if level.kind_at(floori((scroll + x) / TILE), r) == Level.Kind.TOP:
			row = r
			break
	y = row * TILE - HERO_SIZE.y / 2
	prev_y = y
	ground_y = y
	vy = 0.0
	_air_ticks = 0
	on_ground = true


# ------------------------------------------------------------------ for views and tests

## Interpolated positions for drawing between ticks.
func draw_scroll() -> float:
	return lerpf(prev_scroll, scroll, alpha)


func draw_hero() -> Vector2:
	var p := Vector2(lerpf(prev_x, x, alpha), lerpf(prev_y, y, alpha))
	if on_ground and not hanging:
		p.y = minf(p.y, ground_y)
	elif p.y < VINE_EASE and rising_to_vine():  # meets the hanging picture (VINE_DRAW_Y) at the top
		p.y += VINE_DRAW_Y * pow(1.0 - maxf(p.y, 0.0) / VINE_EASE, 2.0)
	return p


## Whether the rise in progress ends hanging from the vine (the top of the screen).
func rising_to_vine() -> bool:
	if level.moon or hanging or climbing or vy >= 0.0 or ceiling_above(x, y - HERO_SIZE.y / 2, scroll) >= 0.0:
		return false
	var py := y
	var v := vy
	while v < 0.0:
		py += v
		v += GRAVITY
		if py <= 0.0:
			return true
	return false


## For views: the play x of the face of the first wall within `reach` ahead of x = `from`, at the
## height of his body (centre y = `at_y`); -1 if none. `at_scroll` is the drawn scroll.
func wall_ahead(from: float, at_y: float, reach: float, at_scroll: float) -> float:
	var r0 := maxi(floori((at_y - HERO_SIZE.y / 2) / TILE), 0)
	var r1 := mini(floori((at_y + HERO_SIZE.y / 2 - 1.0) / TILE), Level.ROWS - 1)
	for c in range(maxi(floori((at_scroll + from) / TILE), 0), mini(floori((at_scroll + from + reach) / TILE), Level.COLS - 1) + 1):
		for r in range(r0, r1 + 1):
			if level.kind_at(c, r) == Level.Kind.SIDE:
				return c * TILE - at_scroll
	return -1.0


## For views: the play x of the right face of the first wall within `reach` behind (left of) x =
## `from`, between heights at_y ± half_h (a bandit pressed on a wall); -1 if none.
func wall_behind(from: float, at_y: float, half_h: float, reach: float, at_scroll: float) -> float:
	var r0 := maxi(floori((at_y - half_h) / TILE), 0)
	var r1 := mini(floori((at_y + half_h - 1.0) / TILE), Level.ROWS - 1)
	for c in range(mini(floori((at_scroll + from) / TILE), Level.COLS - 1), maxi(floori((at_scroll + from - reach) / TILE), 0) - 1, -1):
		for r in range(r0, r1 + 1):
			if level.kind_at(c, r) == Level.Kind.SIDE:
				return (c + 1) * TILE - at_scroll
	return -1.0


## New, for views: the bottom of the first ceiling above a head at `head_y` (a wall tile with
## nothing solid under it, over his chest at play x `at_x`), or -1 if open sky. The tunnel's roof
## (columns 336-405) is the only one he can reach.
func ceiling_above(at_x: float, head_y: float, at_scroll: float) -> float:
	var c0 := maxi(floori((at_scroll + at_x - HERO_SIZE.x / 4) / TILE), 0)
	var c1 := mini(floori((at_scroll + at_x + HERO_SIZE.x / 4 - 0.01) / TILE), Level.COLS - 1)
	for r in range(floori((head_y + 0.01) / TILE) - 1, -1, -1):
		for c in range(c0, c1 + 1):
			if level.kind_at(c, r) == Level.Kind.SIDE and level.kind_at(c, r + 1) not in [Level.Kind.SIDE, Level.Kind.TOP]:
				return (r + 1) * TILE
	return -1.0


## For views: what he is doing (see LAND_TICKS): &"idle" (before the first tick), &"run", &"land",
## &"crouch", &"takeoff", &"rise", &"apex", &"fall", &"climb", &"hang", &"dead" or &"home".
func move_phase() -> StringName:
	return _current_phase() if state != State.RUNNING else _phase


## For views: seconds since move_phase() began (between ticks too); since the end of the run once
## it is over.
func phase_time() -> float:
	if state != State.RUNNING:
		return end_time
	return (ticks - _phase_tick + alpha) * TICK


func _current_phase() -> StringName:
	if state == State.DEAD:
		return &"dead"
	if state == State.WON:
		return &"home"
	if ticks == 0:
		return &"idle"
	if hanging:
		return &"hang"
	if climbing:
		return &"climb"
	if swimming:
		return &"swim" if y > lake_top(scroll + x) + FLOAT_DEPTH + 12.0 or _surging else &"float"
	if jumping and vy < 0.0 and ticks - _jump_tick < TAKEOFF_TICKS:
		return &"takeoff"
	if on_ground and not (jumping and vy < 0.0):
		if _since_land <= LAND_TICKS:
			return &"land"
		return &"crouch" if crouching else &"run"
	if absf(vy) < APEX_VY:
		return &"apex"
	return &"rise" if vy < 0.0 else &"fall"


## For views: ticks until his feet touch grass if nobody touches the screen (0 on the ground), or
## -1 if no landing comes within 60 ticks (a pit, the vine, or a ledge he will climb). Worked out
## once a tick (a look-ahead: about 0.1 ms in the air).
func ticks_to_land() -> int:
	if _land_tick != ticks:
		_land_tick = ticks
		_land_in = _look_for_landing(60)
	return maxi(_land_in, -1)


## For views and the camera: true while he is falling into a pit he can't get out of, even with
## the jump a fall may still have (the camera holds still and shows him drop in). Worked out once a
## tick, only when no landing is ahead.
func falling_to_death() -> bool:
	if _doom_tick == ticks:
		return _doomed
	_doom_tick = ticks
	_doomed = false
	if state == State.DEAD:
		_doomed = death_reason == &"fall"
	elif state == State.RUNNING and not on_ground and vy > 0.0 and not hanging and not climbing \
			and (not falls_cost_life or lives <= 1) and _look_for_landing(90) == OUT:
		_doomed = jumping or _look_for_landing(90, -JUMP_SPEED) == OUT
	return _doomed


## The ends of a fall that aren't a landing (_look_for_landing).
const VINE := -1
const CLIMB := -2
const OUT := -3  ## out of the bottom of the screen
const NONE := -4


## What a fall comes to if nobody touches the screen (from `start_vy` if given: a jump now): the
## ticks to the landing, 0 on the ground, or VINE, CLIMB, OUT or NONE.
func _look_for_landing(horizon: int, start_vy := NAN) -> int:
	if hanging or climbing or state != State.RUNNING:
		return NONE
	if swimming:
		return 0
	var v := vy if is_nan(start_vy) else start_vy
	if is_nan(start_vy) and on_ground and not (jumping and vy < 0.0):
		return 0
	var py := y
	var sc := scroll
	for t in range(1, horizon + 1):
		var head := py - HERO_SIZE.y / 2
		py += v
		v += GRAVITY
		if v < GRAVITY:
			var ceiling := ceiling_above(x, head, sc)
			if ceiling >= 0.0 and py - HERO_SIZE.y / 2 < ceiling:
				py = ceiling + HERO_SIZE.y / 2
				v = 0.0
			elif py <= 0.0:
				return VINE
		if level.moon and v >= 0.0 and py >= lake_top(sc + x) + FLOAT_DEPTH * 0.5:
			return t  # (world 2) into the lake: it holds him
		var body := Rect2(x - HERO_SIZE.x / 2, py - HERO_SIZE.y / 2, HERO_SIZE.x, HERO_SIZE.y)
		var top := _find(body, Level.Kind.TOP, 0.0, sc)
		if top.x >= 0:
			if py - (top.y * TILE - HERO_SIZE.y / 2) > maxf(v, 0.0) + CLIMB_SNAP:
				return CLIMB
			if is_nan(start_vy):  # (not a jump being tried out)
				_land_y = top.y * TILE - HERO_SIZE.y / 2
			return t
		if py - HERO_SIZE.y / 2 > VIEW_H:
			return OUT
		var chest := Rect2(x - HERO_SIZE.x / 4, py - HERO_SIZE.y / 2, HERO_SIZE.x / 2, HERO_SIZE.y)
		if _find(chest, Level.Kind.SIDE, SIDE_SHRINK, sc).x < 0 and not at_end:
			sc = minf(sc + SCROLL_SPEED, SCROLL_END)
	return NONE


## For views: 0..1 through his time in the air (0 leaving the ground, about 0.5 at the top of a
## hop, 1 touching down), from ticks_to_land(); -1 on the ground, hanging, climbing, or with no
## landing ahead (a fall into a pit: flail).
func air_progress() -> float:
	var left := ticks_to_land()
	if left <= 0 or (on_ground and not jumping):
		return -1.0
	var done := maxf(float(ticks - maxi(_jump_tick, ticks - _air_ticks)) + alpha, 0.0)
	return clampf(done / (done + float(left) - alpha), 0.0, 1.0)


## For views: his centre y standing on the first grass top at or below `from_y` (his centre) at play
## x `at_x`, or -1 over a pit (where he falls when caught in the air, for the death animation).
func ground_below(at_x: float, from_y: float) -> float:
	var c := floori((scroll + at_x) / TILE)
	for r in range(maxi(floori((from_y + HERO_SIZE.y / 2 - 8.0) / TILE), 0), Level.ROWS):
		if level.kind_at(c, r) == Level.Kind.TOP:
			return r * TILE - HERO_SIZE.y / 2
	return -1.0


## For the camera: whether the vine matters now: he hangs from it, rises to it, or a jump from where
## he is would reach it (a ledge high enough; a fall that still has its jump), or will from where he
## is about to stand (the top of the ledge he climbs, the ledge a fall comes down on): so the camera
## has drawn back by the time he stands there (the 10-tile wall's top is 2 tiles wide: 0.3 s).
func vine_catchable() -> bool:
	if level.moon:
		return false
	if hanging or rising_to_vine():
		return true
	if state != State.RUNNING:
		return false
	var stand := y
	if climbing:
		stand = _climb_to
	elif not on_ground and vy >= 0.0 and ticks_to_land() > 0:
		stand = _land_y
	elif jumping:
		return false
	return stand - JUMP_RISE <= 0.0 and ceiling_above(x, stand - HERO_SIZE.y / 2, scroll) < 0.0


## For the camera (GameScreen keeps it on screen whatever the framing): the part of the play window,
## in play units, the player must see now, so a closer camera never shows less than the 2017 screen
## where it matters:
## - across, from just behind him to the play window's right edge: bandits wake there, so the
##   time they are seen before they reach him is never shorter than in 2017;
## - down, the grass or water he stands on or could drop to in the next SEE_AHEAD_DOWN units (hanging
##   from the vine, the grass only: _ground_ahead());
## - up, what a jump from here reaches (Red Bobs, ledges), or the vine when it matters
##   (vine_catchable()).
## The run over: caught, him where he lies; into a pit, him and the water; home, him and the door.
func camera_must_see() -> Rect2:
	var top := y - HERO_SIZE.y / 2 - SEE_ABOVE
	if state == State.RUNNING and falling_to_death():  # nothing can come of the rest: him and the water
		return Rect2(x - 110.0, minf(top, SURFACE_Y - HERO_SIZE.y - SEE_ABOVE), 220.0, VIEW_H - minf(top, SURFACE_Y - HERO_SIZE.y - SEE_ABOVE))
	if state == State.WON:
		return Rect2(HOME_X - 150.0, VIEW_H - 320.0, 270.0, 290.0)
	if state == State.DEAD:
		var bottom := VIEW_H if death_reason == &"fall" else minf(end_at.y + HERO_SIZE.y / 2 + 40.0, VIEW_H)
		top = minf(end_at.y, VIEW_H - HERO_SIZE.y) - HERO_SIZE.y / 2 - SEE_ABOVE
		return Rect2(end_at.x - 110.0, top, 220.0, bottom - top)
	# up to his head, and to whatever a jump from here can go for (a Red Bob, a ledge and who stands on
	# it); nothing over the vine matters (rising to it, his box goes past the top: he is drawn under it)
	top = minf(y - HERO_SIZE.y / 2, _reachable_top()) - SEE_ABOVE
	top = VINE_SEEN if vine_catchable() else maxf(top, VINE_SEEN)
	return Rect2(x - SEE_BEHIND, top, VIEW_W - (x - SEE_BEHIND), _ground_ahead() + 24.0 - top)


## The top of the highest thing a jump from here can go for in the next SEE_AHEAD_DOWN units: a Red
## Bob, or a ledge's grass less the height of whoever may stand on it, between his head and the top
## of the jump (from where he stands or climbs to, or of the jump he is in); INF if none.
func _reachable_top() -> float:
	var apex := y
	if climbing:
		apex = _climb_to - JUMP_RISE
	elif not jumping:
		apex = y - JUMP_RISE
	else:
		var v := vy
		while v < 0.0:
			apex += v
			v += GRAVITY
	var head := y - HERO_SIZE.y / 2
	var r0 := maxi(floori((apex - HERO_SIZE.y / 2) / TILE), 0)
	var r1 := mini(floori(head / TILE), Level.ROWS - 1)
	var c0 := maxi(floori((scroll + x - HERO_SIZE.x / 2) / TILE), 0)
	var c1 := mini(floori((scroll + x + SEE_AHEAD_DOWN) / TILE), Level.COLS - 1)
	for r in range(r0, r1 + 1):
		for c in range(c0, c1 + 1):
			var k := level.kind_at(c, r)
			if k == Level.Kind.BOB:
				return r * TILE
			if k == Level.Kind.TOP:
				return r * TILE - HERO_SIZE.y
	return INF


## The lowest grass top or pool surface he could come down to within SEE_AHEAD_DOWN units ahead (play
## y), at least his feet. Hanging from the vine, grass only (blind rounds 12, 13, 15 and 16: "the hero
## is a tiny figure" up there, the camera drawn back to a pool he has no reason to drop into): the
## camera may close in on him over the water, and draws back for any grass he could come down to.
func _ground_ahead() -> float:
	var feet := y + HERO_SIZE.y / 2
	var lowest := feet
	var c0 := floori((scroll + x - HERO_SIZE.x / 2) / TILE)
	var c1 := floori((scroll + x + SEE_AHEAD_DOWN) / TILE)
	for c in range(maxi(c0, 0), mini(c1, Level.COLS - 1) + 1):
		for r in range(clampi(floori((feet - 1.0) / TILE), 0, Level.ROWS - 1), Level.ROWS):
			var k := level.kind_at(c, r)
			if k == Level.Kind.TOP or (k == Level.Kind.WATER and not hanging) or k == Level.Kind.LAKE:
				lowest = maxf(lowest, r * TILE)
				break
	if swimming:  # (world 2) in the lake: down to the bed
		lowest = VIEW_H
	return minf(lowest, VIEW_H - 24.0) if not swimming else VIEW_H


## For views: a bandit's blow, 0..1, over the last STRIKE_TICKS before its club would reach him at
## the speed they close in now (club drawn back from 0, the blow at 1), or -1 when none is coming
## (behind him, above or below him, it hit him already, knocked out, or the run is over).
func strike(b: Bandit) -> float:
	if b.gone or not b.active or b.touched_hero or b.stomped or b.health <= 0 or state != State.RUNNING:
		return -1.0
	var r := bandit_hit_rect(b)
	var body := hurt_rect()
	if r.end.y <= body.position.y or r.position.y >= body.end.y or b.x - scroll < x:
		return -1.0
	var front := r.position.x  # (New: what of it reaches him first, its fist when it is at his height)
	var fist := bandit_fist_rect(b)
	if fist.has_area() and fist.end.y > body.position.y and fist.position.y < body.end.y:
		front = minf(front, fist.position.x)
	# (New: a guard holds its bank, a staggered one stands: only his own run closes on it)
	var closing := (0.0 if b.holding or b.stagger > 0 else run_of(b)) + (0.0 if blocked or at_end else SCROLL_SPEED)
	if closing <= 0.0:
		return -1.0
	var left := (front - body.end.x) / closing - alpha
	if left > STRIKE_TICKS:
		return -1.0
	return clampf(1.0 - left / STRIKE_TICKS, 0.0, 1.0)


## 0..1: how far into the level.
func progress() -> float:
	return clampf(scroll / SCROLL_END, 0.0, 1.0)


## New: all 281 Red Bobs can be taken alive (tests/probes.gd --probe=bobs, 2026-11-16). (The polish pass, round 13:
## the 16 that hung over the river after the pillars, row 12, cols 596-628, are gone: no ground under them, and the
## camera drawn in on him at the vine never showed them: only a fatal drop off it took them; 281 of 297 until then.) 80 % of all of them asked for
## nearly all the takeable ones, without a hit: nearly no player's 3 stars. (248 of 264 until the polish pass's round 11
## strung 33 under the vine, cols 540-632, where he hangs 14 s; 224 of 240 until round 44 of 2026-11-15
## added the low routes under the fight arcs, whose count the results showed as "298 / 280"; 181 of 197 until round 12 of 2026-11-15
## added the arcs where he meets the bandits he can leap, 79 of 95 until round 10 added the arcs over the pools and
## the prizes behind the bandits, tools/level1_bobs.py; 84 of 104 until the level of 2026-11-13.)
const BOBS_REACHABLE := 281
## World 2's (the Moon Kingdom, tools/level2.py): 412 of its 426 (tests/probes.gd --probe=bobs --world=2, 2026-11-16: the 14
## left are those under the two bridges; 405 of 421 until the low routes and the wider islet; round 24 widened the islet after the first spring: 5
## more, all taken alive, tests/probes.gd --probe=bobs --from=222 --to=245), what one run can take: at each of the two bridges with a
## dive line under them (cols 163-177, 692-706) he takes the line along the bridge or, the rune left unlit, the 8 under
## it, not both (2026-11-15, tests/probes.gd --probe=bobs --world=2: 405 taken, the 14 left are those under the bridges,
## as its bot lights each rune).
const BOBS_REACHABLE_MOON := 412


## (round 11, the blind judge of round 10: "have the enemy drop a burst of coins when hit") a bandit knocked out gives
## Red Bobs, a strong one more: they burst from it and fly to the counter (WorldView.bobs_burst), counted at once.
const BANDIT_DROP := 3
const STRONG_DROP := 5


static func drop_of(b: Bandit) -> int:
	return STRONG_DROP if b.strong else BANDIT_DROP


## (world 2, polish round 97; the round 96 judge of a wisp's end: "the kill has no payoff beyond the petals: ... no score
## or "pop" number") a spirit a ring ends gives Red Bobs as a knocked-out bandit does: a wisp WISP_DROP, a moon-fish
## FISH_DROP, a ghost pike PIKE_DROP; they burst from it and fly to the counter (WorldView.bobs_burst), counted at once.
## A bonus: not in bobs_reachable (the stars' "/ N"), so ending spirits helps toward a star and never raises the bar.
const WISP_DROP := 2
const FISH_DROP := 1
const PIKE_DROP := 3
static func spirit_drop(sp: Spirit) -> int:
	return WISP_DROP if sp.kind == Level.WISP else (PIKE_DROP if sp.kind == Level.PIKE else FISH_DROP)


## The Red Bobs of this level a run can take alive (the results' "/ N"): its own and every bandit's.
func bobs_reachable() -> int:
	var drops := 0
	for b in bandits:
		drops += drop_of(b)
	return mini(BOBS_REACHABLE_MOON if level.moon else BOBS_REACHABLE, level.bobs_total) + drops


## Stars for a finished level: 1 for getting home, 1 for half the Red Bobs he can take, 1 for 80 %
## of them without losing a life.
func stars() -> int:
	if state != State.WON:
		return 0
	var share := float(bobs) / maxi(bobs_reachable(), 1)
	return 1 + int(share >= 0.5) + int(share >= 0.8 and lives == LIVES and continues == 0)


## A deep copy without signal connections (for the bot's look-ahead).
func clone() -> World:
	var w := World.new(level.copy(), false)
	w.state = state; w.ticks = ticks; w.scroll = scroll; w.blocked = blocked; w.at_end = at_end
	w.x = x; w.y = y; w.vy = vy; w.jumping = jumping; w.crouching = crouching; w.hanging = hanging
	w.on_ground = on_ground; w.ground_y = ground_y; w._air_ticks = _air_ticks; w._jump_buffer = _jump_buffer; w._springing = _springing; w.lives = lives; w.cover = cover; w.mercy = mercy; w.bobs = bobs
	w.climbing = climbing; w._climb_to = _climb_to; w.land_speed = land_speed; w.falls = falls; w._home_pace = _home_pace
	w._since_land = _since_land; w._phase = _phase; w._phase_tick = _phase_tick; w._jump_tick = _jump_tick; w.end_time = end_time
	w.prev_x = prev_x; w.prev_y = prev_y; w.prev_scroll = prev_scroll; w.alpha = alpha; w._time = _time
	w.hit_dir = hit_dir; w.hit_strength = hit_strength; w.end_at = end_at  # New: drawn where it is
	w.falls_cost_life = falls_cost_life
	w.knocked_out = knocked_out; w.death_reason = death_reason
	w.bandits.clear()
	for b in bandits:
		w.bandits.append(b.copy())
	for r in rings:
		w.rings.append(r.copy())
	w._next_id = _next_id
	w.lit_runes = lit_runes.duplicate()
	w._bridge_queue = _bridge_queue.duplicate(true)
	for sp in spirits:
		w.spirits.append(sp.copy())
	w.swimming = swimming; w._surging = _surging; w._surge_depth = _surge_depth
	w.ghost_gap = ghost_gap; w.ghost_awake = ghost_awake; w.popped = popped
	w.camp = camp; w.camp_world = camp_world; w.continues = continues; w._camp_due = _camp_due
	return w


func _new_id() -> int:
	_next_id += 1
	return _next_id
