# Apex Circuit

A mobile Grand Prix racing game for Android, built from scratch in
[Godot 4](https://godotengine.org). Inspired by the feel of classic mobile
sim-racers. Cars and series are original designs with fictional names;
Grand Prix tracks follow real circuit layouts under fictional names.

## Cars and tracks

Five classes, the ladder a driver climbs, each with ten fictional teams,
plus two racing cars beside it (GT racing and rally) and three road cars:

| Car | Class | Power, weight | Top speed |
|---|---|---|---|
| **Apex K-125** | 125 cc racing kart (two-stroke, one gear, no suspension) | 30 hp, 165 kg | 125 km/h |
| **Apex J4** | F4-class single-seater (no DRS) | 160 hp, 570 kg | 228 km/h |
| **Apex J3** | F3-class single-seater | 380 hp, 675 kg | 280 km/h |
| **Apex J2** | F2-class single-seater | 620 hp, 795 kg | 325 km/h |
| **Apex GP-26** | current F1 car | 1000 hp, 800 kg | 342 km/h |
| **Apex GT3** | GT3-class racing car (closed wheels, big wing, ABS and TC as in the class) | 550 hp, 1300 kg | 290 km/h |
| **Apex Rallye** | four-wheel-drive rally car (45/55 drive split, long soft springs, gravel tyres) | 300 hp, 1230 kg | 200 km/h |
| **Apex Hornet** | hot hatch (turbo four, front-wheel drive) | 320 hp, 1320 kg | 255 km/h |
| **Apex Stallion** | muscle car (front-engined V8, rear-wheel drive, long hood, stripes) | 660 hp, 1680 kg | 300 km/h |
| **Apex Vanta** | mid-engined V12 supercar | 780 hp, 1450 kg | 345 km/h |

The GT3 races on every circuit (Quick race, time trial, with friends, and a
six-round GT Championship); it's heavier and softer than the single-seaters,
moves about under braking and slides more. The rally car is for the rally
stages (below), and drives on the circuits too.

The road cars race on every circuit too (Quick race, time trial, with
friends, the daily challenge), each against a field of owners' clubs and
privateers in their own colours, on road tyres with little downforce: they
brake early and slide. The Vanta has its own six-round **Supercar
Challenge** (open once you're out of karting).

Each has its own handling, grip, aero, gearing and engine note (from the
kart's two-stroke buzz to the GP car's scream). The one other car is the Safety Car, a
mid-engined road car.

Cars are modelled procedurally (scripts/mesh_kit.gd: lofted bodywork,
airfoil wings, lathed tyres). Names and teams are fictional.

| Track | Real layout of | Length |
|---|---|---|
| **Silvermoor Circuit** | the British GP venue | 5.86 km |
| **Autodromo di Brianza** | the Italian GP venue | 5.77 km |
| **Circuit des Ardennes** | the Belgian GP venue | 6.96 km |
| **Riviera Street Circuit** | the Monaco street circuit | 3.30 km |
| **Styria Ring** | the Austrian GP venue | 4.29 km |
| **Autodromo Entrelagos** | the Brazilian GP venue | 4.28 km |
| **Desert Sun International Circuit** | the Bahrain GP venue | 5.39 km |
| **Circuit Île-Royale** | the Canadian GP venue | 4.35 km |
| **Pannonia Ring** | the Hungarian GP venue | 4.37 km |
| **Marina Lights Street Circuit** | the Singapore night race | 4.93 km |
| **Gulf Lights Circuit** | the Abu Dhabi GP venue (under lights) | 5.28 km |
| **Lakeside Park Circuit** | the Australian GP venue | 5.28 km |
| **Circuit Duinen** | the Dutch GP venue | 4.26 km |
| **Caspian City Circuit** | the Azerbaijan street circuit | 5.97 km |
| **Lone Star Circuit** | the United States GP venue | 5.51 km |
| **Red Sea Street Circuit** | the Saudi Arabian night race | 6.18 km |
| **Ise Bay Circuit** | the Japanese GP venue (figure of eight, with its bridge) | 5.81 km |
| **Jiading International Circuit** | the Chinese GP venue | 5.45 km |
| **Coral Bay Autodrome** | the Miami GP venue | 5.40 km |
| **Autodromo del Santerno** | the Imola GP venue | 4.89 km |
| **Circuit del Vallès** | the Spanish GP venue | 4.66 km |
| **Autódromo Tres Volcanes** | the Mexico City GP venue | 4.29 km |
| **Neon Strip Circuit** | the Las Vegas night race | 6.21 km |
| **Pearl Coast International Circuit** | the Qatar GP venue (under lights) | 5.41 km |
| **Kestrel Park** | original club circuit | 2.06 km |

Karts race on three original kart circuits (narrow, tight, a tighter grid
and no pit lane), and only karts race there:

| Kart circuit | | Length |
|---|---|---|
| **Pinecrest Kart Circuit** | hairpins in the pines | 1.19 km |
| **Harbourline Karting** | two hairpins by the water | 1.57 km |
| **Red Rock Raceway** | fast sweepers in the canyon | 1.28 km |
| **Mills Mills** | eight corners and two hairpins, drawn by Soham | 1.00 km |

(Their layouts are drawn in tools/kart_track.py.)

Layouts are accurate to within ~1% of the official lengths, with real
elevation (see below).

**Ise Bay crosses over itself.** The road from Spoon to 130R goes over a
bridge; Degner to the hairpin runs underneath, 4.9 m lower (both heights
from 2025 qualifying telemetry, pooled along each car's own lap so the two
levels don't mix). The track finds its bridges (Track.bridges: the upper
road's samples over the lower road), builds a concrete deck from barrier to
barrier with fascias and abutment walls, and the landscape cuts down to the
lower road under it (tools/terrain.py). Which bit of road a car is on is
judged with its height too (Track.nearest_index), so laps, positions and
track limits never mix the levels up. tests/crossover_test.gd races 20 cars
over and under it: nobody on the wrong level, every lap counted, no
touching between levels, no resets.

**Night races:** Marina Lights, Gulf Lights and Red Sea race at night by default
(lighting towers all the way round, lit city windows, stars and a glow of
light on the horizon); any track can be raced by day, at sunset or at night
("Track's own time" picks the venue's usual one).

## Track builder

**Track builder** on the home screen: draw your own circuit and race it.

- **Draw:** trace a loop on the map with your finger (the map is 2.4 by
  1.35 km, with a 100 m grid; two fingers zoom and move it). The trace is
  closed up, smoothed and turned into control points, closer together in
  the bends. Or start from a shape (GP, Kidney, Oval, Club, Figure 8).
- **Shape:** drag a point to move the road, tap the road to add a point,
  tap a point and Remove point. Undo goes back 40 steps.
- **Choose:** scenery (parkland, forest, desert, street circuit), time of
  day, hills (flat to mountain) and road width (narrow for karts, standard,
  wide), and a name.
- **Bridges:** cross the road over itself (a figure of eight) and the later
  pass round the lap goes over on a bridge, the earlier one under it: up to
  two bridges, the roads crossing at 34 degrees or more, 260 m clear of the
  start line, with room round the lap to climb 7 m (the road over rises,
  the road under dips, both within the gradient limits; a deck and
  abutments are built and the land under the bridge follows the road below).
  The map draws the bridge over the road beneath.
- **Checked as you go:** a crossing that can't take a bridge (too shallow,
  too near the start, too soon round the lap), two parts too close side by
  side, a corner too tight to drive, or a lap under 0.7 km or over 8 km is
  circled in red and says what to change; Race it waits till it's fixed.
- **Race it:** saved in My tracks and opened in Quick race (any car but the
  boats; every race type, time trial, qualifying, rain). Your tracks come
  after the circuits in the track picker.

The game builds it like the real circuits (`Track._load_custom`): the lap
starts 60% of the way down the longest straight, so the grid, pit lane and
run to turn 1 fit; the racing line is worked out on the spot; kerbs,
barriers, run-off, DRS zones, grandstands and scenery are placed the usual
way. The road climbs and falls over the hills (smoothed along the lap, at
most 8% gradient, 11% in the mountains) and the landscape is made for it
(`Track._custom_terrain`, a quicker cousin of tools/terrain.py: held at the
road's height out past the barriers, then easing into the hills).

**Gallery** (the builder's header): tracks people built and shared, with
the track of the week (the most liked shared in the last seven days) on
top, sorted by most liked, newest or most raced. Like a track, Open it in
the builder, or Race it: it's saved in My tracks and its laps go to its own
world leaderboard (World top 50 in Quick race), like the real circuits.
**Share to the gallery** puts the track you're building in it (your name
on it; you can rename it by sharing again). The database side is
`server/gallery.sql` (run it once in Supabase's SQL Editor, after
leaderboard.sql); `tests/gallery_test.gd` runs against it, or against a
local Postgres through `tests/rpc_server.py`.

**Share:** a track is a short code (`APX1-…`, about 100 letters: the
control points on a 2 m grid, each one a step from the last). Share copies
a message with the code and a link; on an iPhone or a computer the link
opens the game in the browser with the track loaded, in the Android app
**Paste a code** reads it. The code also gives the track its id (from its
shape, width and hills; not its name or scenery), so a friend racing your
track keeps their laps on the same key, and a ghost code of your lap there
works for them. Tracks you drew aren't on the world leaderboard or in
Friends games (the other phones don't have them). They're kept in your
profile, so a backup code carries them.

## Powerboats

Its own section of the game (**Powerboats** on the home screen): circuit
powerboat racing on open water, laps round buoys.

| Boat | Class | Power, weight | Top speed |
|---|---|---|---|
| **Apex Tunnel H1** | tunnel-hull catamaran, racing outboard (two-stroke V6) | 400 hp, 520 kg | 215 km/h |

Ten fictional teams, each with its liveries and sponsors (down the
sponsons, across the deck and the rear wing, on the cockpit cell and the
engine's cowling). Two courses: **Lago Brisa**, a lake in the hills (long
straights, buoy hairpins), and **Porto Solmar Harbour**, a city harbour
(tight and twisty by the quays).

**The water** (`scripts/water.gd`, `shaders/open_water.gdshader`) is six
trochoidal (Gerstner) waves: the water moves in circles as each passes, so
crests come up sharp and troughs stay broad and flat. The same waves are the
surface you see and the height the boats float on (the boats feel the four
longest; the two shortest are ripples only drawn), so a boat rides exactly
the swell under it. On top: drifting ripples, sky and sun reflections, light
glowing through crests when you look towards the sun, whitecaps on the
steepest crests (more when it's rough), glancing reflections of the hills
or the town round the shore, and, where the bed shoals, water turning clear
and green and breaking into foam along the water's edge. In the wet the
wind gets up and the chop roughly doubles. The coastal circuits' sea uses it
too, shallows and surf included.

**Wakes are in the water.** Every boat leaves wake points behind it; another
boat crossing them rides over the two ridges of the V and the churned trail
between, and hops (`Water.wake_height`). The bow slamming into a wave or a
wake throws up a burst of spray.

**The boat's physics** (`scripts/boat_hull.gd`): points along the bottoms of
both sponsons each find the water under them every step. Buoyancy holds
the hull up (it bobs, pitches and rolls over the swell); water striking the
hull at speed lifts it onto the plane, until only the back of the sponsons
skims and the drag falls away; the tunnel's air cushion lifts it more; the
propeller pushes at the stern and loses its bite when the boat leaves the
water (the engine over-revs, the boat coasts). It turns by the outboard
swinging the stern and the sponsons' edges gripping: about 2 g, sliding wide
past it, scrubbing speed, leaning into the turn. The steering means the same
as a car's (a share of the hull's grip), so the computer drivers race boats
with the same code.

**Round the course** (`scripts/water_course.gd`): lines of buoys on both
sides that ride the swell, big inflatable sponsored buoys at every turn, a
floating start gantry with lights, sponsors' pontoons along the straights,
moored yachts, a grandstand on the shore, and the shore itself (beaches and
wooded hills, or quays and a city) that a boat can run aground on. Every
boat throws a white, lacy wake (the churned trail behind the propeller and
the two arms of the V), a rooster tail of spray and sheets of spray off the
outside sponson in hard turns (`scripts/boat_fx.gd`). Buoys and turn marks
rise, fall and sway with the water they sit on.

## Install on your phone

1. Open the [latest release](../../releases/latest) on your Android phone
   (or the mirror, <https://sohamtiwari-prog.github.io/apex-circuit/>, if that
   download is slow or fails: same file, different servers).
2. Download the `ApexCircuit-v….apk` file and open it.
3. Allow installs from your browser/file manager when Android asks, then tap **Install**.

New versions install **over** the old one and keep your progress, because
every build is signed with the same key (`android_signing/`).

### iPhone, iPad and computers

Every build is also a browser version, at
<https://sohamtiwari-prog.github.io/apex-circuit/play/> (a "Play in the
browser" button on the download page). In Safari, **Share → Add to Home
Screen** puts it on the home screen, full screen like an app, edge to edge
under the notch (and Safari keeps its progress: a site you don't visit for
a while can have its data cleared, a Home Screen app doesn't). The home
screen shows how, once, until you tap Got it. Tilt steering uses the
phone's motion sensor (iOS asks to allow motion on your first tap); with no
sensor (a laptop) it switches to drag steering, and the keyboard works too.
Online races work between the browser and the Android app on the same
version; Wi-Fi games need an app (a browser can't use the local network).
Progress is kept in that browser.

In a browser on an iPhone the game draws at 1.5 pixels per point (an
iPhone's screen has 3, nine times the pixels to fill) and starts on
Battery saver graphics; sound plays with the silent switch on. Typing (your
name, a ghost code, a backup code) opens a text bar across the top of the
page, above the keyboard, in the menus' light or dark look, since a phone
only raises its keyboard for a real text box (web/shell.html,
scripts/web_bridge.gd). The cars' numbers and sponsor lettering are flat
text meshes there, shared by every car (a grid's worth of Label3Ds stopped
WebGL drawing at all).

**Invites open the game.** A Friends invite or a shared ghost lap sends a
link (`…/apex-circuit/?join=CODE`, `?ghost=CODE`). On an iPhone or a
computer it plays in the browser straight away, nothing to install, and
joins the game or loads the lap as soon as it opens (after making a driver,
the first time); Android players get the code to type in the app.

**Notch, Dynamic Island, rounded corners, home bar.** scripts/safe_area.gd
moves every screen's buttons and text (and the race HUD and its pedals) in
by the iPhone's safe area, in the app and in the browser, while the 3D world
and backgrounds still fill the screen. Android keeps its layout exactly as
it was. (Tests: `APEX_SAFE=108,0,108,38 APEX_SAFE_FRAME=1` renders any
screen as an iPhone 15 Pro would show it, Dynamic Island and corners drawn
on.)

**The iPhone app (.ipa).** After each release, `.github/workflows/ios.yml`
builds the iPhone app on GitHub's Macs (Godot's Xcode project, built with
`xcodebuild`, unsigned) and attaches `ApexCircuit-iPhone.ipa` to the
release. It plays exactly like the Android app (full graphics, Wi-Fi games
by typing the host's address; sound with the silent switch on, alongside
your music). It isn't on the App Store, so it's signed with your own Apple
ID by **SideStore** or AltStore. The iPhone build also publishes a source
for them, <https://sohamtiwari-prog.github.io/apex-circuit/apps.json>
(.github/make_source.py): **Add to SideStore** on the download page adds it,
installs the app in a tap and shows every new version as an update.
SideStore needs a computer once to set up; after that it renews the 7-day
free signing and installs updates on the phone. Sideloadly (sideloadly.io)
also works, from a computer every 7 days. On the iPhone trust your Apple ID
(Settings → General → VPN & Device Management) and, on iOS 16+, turn on
Developer Mode. A TestFlight or App Store build would need Apple's paid
developer programme ($99 a year).

## Game modes

- **Race:** up to 20 cars (choose 20, 12 or 6 in the menu), standing start
  with five red lights, 1/3/5/10 laps, Easy/Medium/Hard AI. You start
  mid-grid. Timing tower with gaps, live circuit map, full classification
  with fastest lap at the flag. AI drivers follow a computed racing line,
  keep a safe braking gap, overtake only into free space and check their
  mirrors, so a full grid races without piling up.
- **Kinds of race** (Quick race, the chip beside your best): a normal
  **Grand Prix race**; **Eliminator** (last car out at the end of every lap,
  several a lap on a big grid, down to the last two or three for the final
  lap); **Duel** (you and one rival); **From the back** (start last); and the
  **Checkpoint run**: on your own against a clock that runs down, topped up
  at each of six gates a lap by about what that stretch takes, a little less
  every gate, so in the end the clock wins: how far can you get? Your
  furthest run is kept for every track and car.
- **Time trial:** you against the clock; best laps saved per car and track.
- **Friends:** race your friends, with bots filling the grid up to 20 cars.
  One phone hosts and picks the track, laps, grid size, bot difficulty and
  time of day; everyone picks their own car. See below.

## Driver ranking

Every race finish earns rank points (RP), and they never go down. Points
depend on where you finish (P1 75 on a 20-car, 3-lap, medium race; last place
still earns a few), with bonuses for a win, a podium and the fastest lap, and
multipliers for harder bots (easy x0.6, hard x1.4), longer races (1 lap x0.5
up to 10 laps x1.8), bigger grids and racing friends (x1.2). Ranks climb from
Rookie through Bronze, Silver, Gold, Platinum and Diamond (III, II, I each)
and Champion to **Legend** at 6000 RP, and past that a star for every 1000 RP.
Your rank is on the main menu (tap it for the whole ladder), the results
screen shows what you earned and animates your progress, and friends see each
other's ranks in the lobby.

## After the flag

- **Watch** (on the results while cars are still racing): the camera goes to
  the leader still running; arrows change car, **Results** comes back.
- **Highlights**: the replay as a reel: the start, overtakes, contacts and
  the finish, each from a few seconds before, one after another (in the
  replay, **Highlights** skips to the next one).

## Rally

**Rally** on the home screen: nine stages on narrow loose roads, one car at a
time against the clock, from a standing start, one run, for up to 3 stars
each: Forest Sprint and Pine Ridge (gravel through the forest), Red Canyon
(gravel in the desert), Frozen Lake and Glacier Pass (snow), Midnight Forest
(gravel at night), Desert Dunes (gravel at sunset), Coastal Run (gravel by
the sea) and Arctic Night (snow, in the dark). Each stage is made from a seed the way a track you draw
is built (a winding ring wobbled into hairpins and fast sections, checked
like a drawn track, its own hills and landscape: `scripts/rally.gd`). On
gravel a car has 72% of its tarmac grip, on snow 52% (the computer drivers
plan for it too); the road has no kerbs or lines, there's no pit lane, and
every car trails dust or snow. Star times come from the stage driven at the
car's limit on that surface. Going wide doesn't void a run.
(tests/rally_test.gd: every stage builds, the computer gets round on the
road in a starred time.)

## Photo mode and clips

**Photo mode** (pause menu, or **Photo** in a replay): the race stands still
and a free camera circles your car (the car you're watching, in a replay).
Drag to move round it, pinch or Closer / Further to move in and out, a
lens from wide to telephoto, tilt, a soft background (depth of field, in
the apps), and a look: natural, vivid, warm, black and white, or cinema
(bars and a vignette). **Save photo** takes the picture without the
controls on it: on Android into Pictures/Apex Circuit (the gallery finds
it), on iPhone/iPad into the Files app (On My iPhone > Apex Circuit >
Photos), in the browser as a download.

**Clips:** in the browser version a replay has **Record clip**: 12 seconds
of the replay with the controls hidden, saved as a video (MP4 where the
browser can, WebM otherwise; a tap stops early). The apps can't encode
video themselves, so there use the phone's own screen recording with the
replay's Hide button for a clean picture.

## Achievements and stats

**Records** on the home screen has your totals (races, wins, podiums, laps,
distance, overtakes, poles, fastest laps, career stars) and, on its
Achievements tab, 32 achievements with how far you've got on each: race
and lap totals, distance, overtakes, a pole, the fastest lap, a grand slam
(pole, win, fastest lap, every lap led), winning from the back, in the wet,
with a pit stop, without a penalty, in a kart; a powerboat race,
a race with friends; promotion, the Grand Prix series, a championship, 45
stars, a three-star daily; every driving school medal, all gold; saving and
racing a track you built; a lap at every Grand Prix circuit; a photo. A
banner says when one unlocks (scripts/achievements.gd; tests/achievements_test.gd).

## Driving school

**School** on the home screen: eight short lessons on real corners, each
with a bronze, silver or gold medal. The lesson sets its own car, track,
weather and assists (your own settings are left as they are); the car is
placed on the road already moving, held while the task is read out, then
let go, and the clock runs over the timed part. Going off (all four wheels
well past the kerb) or spinning ends the attempt.

1. **Stop in the box** (Apex J4, Kestrel Park): stop in a painted box from
   150 km/h, no brake assist; scored on how far from its middle.
2. **Brake for the chicane** (GP-26, Brianza turn 1) from 300 km/h.
3. **Through the esses** (J3, Silvermoor's fast esses) with the racing line.
4. **Power out of the hairpin** (GP-26, Riviera) with traction control off.
5. **Kart hairpins** (K-125, Pinecrest).
6. **Up the hill flat out** (J2, the Ardennes compression and climb).
7. **In the wet** (J2, Ardennes, on wets).
8. **A lap on your own** (GP-26, Silvermoor), every assist off.

Medal times come from the timed stretch driven at the car's limit
(`Track.segment_time`): gold within 4%, silver 10%, bronze 20%. The
computer driver at full pace gets gold in all eight (tests/school_test.gd).
Your best medal in each is kept.

## Career rivals and rewards

Every career series has its **rival**: Ollie Brandt in karting, Noa Kessler
in F4, Rafael Okoye in F3, Ines Marchetti in F2 and Kai Lindgren, the
reigning Grand Prix champion. They're on the grid of every race in their
series, a little quicker than the rest and tagged RIVAL
over their car; the series' duel is against them. The results say whether
you beat them, and the career screen keeps your head-to-head record.

Career stars unlock things for the paint shop: metallic colours at 6 stars,
the **Carbon** pattern at 20, the **Chequered** pattern at 40 and champion's
gold at 70 (the next one is shown on the career screen).

## Paint shop

Garage → **Paint**: your own livery for each car. Body, accent and stripe
colours (18 to choose from), the helmet on the Grand Prix car, a pattern
(**Classic**, **Twin stripes** or **Two-tone**) and your race number (1-99).
The car on the turntable changes as you tap; **Team colours** / **Factory
paint** switches back. Your paint is used wherever you drive that car, and
friends see it too (it goes with your car in the lobby).

## Time trials: a run-up to the line

A time trial starts a few hundred metres before the start line (8.5 % of a
lap, 220-600 m), so you cross it at racing speed: the clock stays at zero
on the run-up and starts at the line. Every timed lap, the first included,
is a flying lap. Races still start on the grid from a standstill.

## Ghost challenges

**Send yours:** Quick race → **Time trial**, pick the track and car, and
under the code box it shows your best lap there: **Share my lap** sends it
to the free relay servers under a 6-character code (copied, and on a phone
WhatsApp opens with a message saying what to do with it). Mid-session it's
also in the pause menu (**Share my best lap**). You need one clean lap on
that track in that car first.

**Race theirs:** a friend types the code in
Quick race → Time trial → **Race their lap**: their track and car load, your
lap drives as a ghost in your paint, and each lap they're told how far off
(or ahead of) you they were. The ghost waits on the line, sets off as you
cross it, and keeps lapping: if it finishes its lap before you, it goes round
again rather than disappearing. No need to be online at the same time.
(The lap is the car's path ten times a second, about 10 KB;
.github/workflows/ghost-probe.yml checks the real servers keep it.)

## Car setup

Garage → **Setup**, per car, a step at a time either side of the car's own:
**Wing** (-5..+5: downforce for fast corners against drag on the straights),
**Gearing** (-3..+3: pick-up against top speed), **Brake balance** (50-70 %
front), **Handling** (-3..+3, the anti-roll bars: steadier against more
rotation) and **Tyre pressure** (-3..+3: grip against wear). The screen shows
what it comes to (top speed, grip at 200 km/h, against the car's own);
**Car's own setup** puts it back.

## Racing with friends

**Quick match** (Friends > Online): race anyone. It looks for a race other
drivers are waiting in and joins it; if there isn't one it starts one that
others find. A quick match is a Grand Prix circuit at random (a kart track
in a kart), 3 laps, 12 cars, tyres and penalties on; it starts 20 s
after a second driver arrives (the host can start sooner and race bots).
How it works: the host posts an advert on the free public MQTT server
(retained, refreshed every 5 s, cleared when the race starts; the game's
protocol number is in the topic so only matching versions see it), and a
searcher listens for 2.5 s and joins the one with the most drivers,
ignoring stale adverts (scripts/matchmaker.gd; tests/quick_match_test.gd
runs two phones against a local broker).

**Party modes** (the host's last chip in the lobby):
- **Normal race.**
- **Eliminator:** the last cars are out at the end of every lap (several a
  lap on a big grid, so it's down to the last two or three for the final
  lap). The host's phone decides who's out and tells everyone.
- **Team race:** Orange against Blue. The players are split between the
  teams and the bots even the numbers up; name tags show your team's colour.
  Points for the top 10 (25-18-15-12-10-8-6-4-2-1) add up for each team.
- **Series (3 or 5 races):** this track and then others at random, points
  for every race, a table after each one and a champion at the end; the host
  taps **Next race** to go straight on to the next track.

**Rematch:** at the flag the host gets **Rematch** (the same race again,
straight away, everyone still in: the players line up in reverse of how they
finished, so the winner starts behind) as well as **Lobby**; friends get
**Ask for a rematch**, which pops up on the host's screen. **Quick chat**
(eight phrases: "Let's go!", "GG", "Nice move!", "Sorry!", "Rematch?",
"Close one!", "Too fast!", "Wait for me!") shows at the top of everyone's
screen and as a bubble over the sender's car.

Everyone needs the app on an Android phone. One person taps **Friends** and
hosts; the others join. The host's phone runs the bots, the start lights and
the timing, so the host should have a decent connection and keep the app open.

**Same place (Wi-Fi or hotspot):** no internet needed.
1. Everyone joins the same Wi-Fi, or connects to the host's phone hotspot.
2. Host taps **Host a game here**.
3. Friends see the game under **Games nearby** and tap it. If it doesn't
   appear (some routers block this), type the address the host's lobby shows.

If joining fails: each phone shows **This phone: 192.168.x.x** on the Friends
screen. The first three numbers must match on every phone; if they don't, one
phone is on a different network (a guest or other-band network). If they do
match and it still fails, the router is blocking phones from talking to each
other ("AP isolation"); use the host's hotspot instead.

**Online (anywhere, nothing to set up):** friends in another city, on
mobile data or any Wi-Fi.
1. Host taps **Create an online game**. A 4-letter code appears.
2. Tap **Invite on WhatsApp** (or **Copy code**) to send it. The message
   includes a link to download the game.
3. Friends open **Friends**, type the code under **Online** and tap **Join**.

This uses free public message servers (EMQX, HiveMQ, Mosquitto test
brokers); the code's first letter says which one, and the host moves to the
next if one is down. They're shared, best-effort services: anyone who knows a
code could listen in on that game's car positions, and they can be slow at
busy times.

**Your own server (optional, faster and private):** deploy `server/relay.js`
once on Render's free plan ([render.com](https://render.com) → sign in with
GitHub → **New → Blueprint** → this repo; it reads `render.yaml`, Singapore
region). Then everyone pastes `wss://<your service>.onrender.com` into **Own
server** on the Friends screen. A sleeping free server takes up to a minute
to wake.

**In the lobby and the race:** quick chat (Let's go! / GG / Nice move! /
Sorry! / Rematch?) and each friend's ping in the lobby (green under 150 ms).
The host also picks **Tyre wear & pit stops** (or no tyre wear) and the
weather (dry, rain on the way, wet: the same for everyone, rain arriving at
the same point of the race). With pit stops on, every player and bot has
tyres that wear, the pit board on the tyre panel, and stops in the pit lane
with their team's crew; you see your friends' stops (their crew, PIT in
the tower, their new tyres) on your phone too. **Flags & penalties** (on or
off) brings race control: yellow flags, penalties, the VSC and bot
breakdowns, the same on every phone; each phone judges its own driver.

## Controls

| | Tilt (default) | Wheel | Buttons |
|---|---|---|---|
| Steer | Tilt the phone like a steering wheel | Put your left thumb anywhere in the lower left and turn the wheel arc | ◀ ▶ buttons, bottom-left |
| Gas | GAS pedal, bottom-right | GAS, far right | GAS, far right |
| Brake / reverse | BRAKE pedal, bottom-left | BRAKE, next to GAS | BRAKE, next to GAS |

Wheel steering is a floating steering-wheel rim: your thumb lands on top of
it, and turning it (around the arc, or just sliding sideways) steers. It
follows your thumb past full lock and centres when you let go. Steering
sensitivity (pause menu) sets how far you turn (or tilt) for full lock.

Steering is calibrated per car (`tests/steer_calibrate.gd` writes
`data/steer_cal.json`): the input is the share of the car's peak cornering
grip, so 50% steering is 50% of the grip at any speed, and full lock is
exactly the grip peak, never past it.

**Reset** (top-right) puts the car back on the track. Pause (**II**) to switch
steering mode, change tilt sensitivity, invert tilt, turn on auto-accelerate,
toggle the assists and the racing-line guide, or switch graphics to battery saver.

**Assists** (Full by default, like RR3; each can be Off, Moderate or Full):
brake assist brakes for you when you arrive at a corner too fast (Moderate
only steps in when you're clearly too fast, and more gently); steering assist
adds a little racing-line steering while your own input is small and fades
out as soon as you steer (Moderate adds half as much), so you can always use
(or leave) the whole track.

**Racing line** (optional): a guide painted on the road ahead, green where you
can accelerate, yellow where you'll need to ease off, red where you must brake
now for what's coming at your current speed.

**Game controllers** (Xbox, PlayStation, Switch Pro, clip-on phone pads;
Bluetooth or USB, on Android, iPhone/iPad and in the browser): just start
using one. Left stick or d-pad steers, RT/R2 (or A/Cross) is the throttle,
LT/L2 (or X/Square) the brake; Y/Triangle changes camera, Start pauses,
View/Share resets the car, RB/R1 calls a pit stop. The on-screen controls
step aside while the pad drives and come back when you touch the screen.
In the menus a yellow ring follows the d-pad or stick, A presses and B goes
back (scripts/pad.gd; tests/pad_test.gd). Drawing a track in the track
builder still needs a finger.

## Career, garage and championships

- **Home screen:** Career, Championship, Quick race, Friends and Garage,
  with your car, rank and career stars.
- **Career:** a ladder, **Karting → F4 → F3 → F2 → Grand Prix**. Every
  driver starts in karts; **10 stars in a series promotes you** to the next
  (the results screen says so), and the series below stay open. Each
  series has six events in its own car: a race, a time trial (gold /
  silver / bronze), a duel against its rival, an overtake challenge (start
  last), an eliminator (last car out every lap), and a full championship
  season to finish. Up to 3 stars per event, 90 in all. Drivers from before
  the ladder keep Grand Prix and everything below it open; to climb it from
  the bottom, add a new driver.
- **Garage:** the five classes and each one's ten teams: pick the team you race for (its
  livery), see how the car performs (power, weight, top speed, grip,
  braking and its Performance Rating), and go to the paint shop or the car
  setup. No money, no buying, no upgrades: it's down to the driving.
- **Daily challenge:** a new event every day (picked from the date, the
  same for everyone), with a twist: a night
  race, rain, a charge from the back, a duel or a hot lap. Up to 3 stars.
- **Profile & trophies:** your rank, totals (races, wins, podiums, laps,
  distance, stars), your best lap at every track and the trophy
  cabinet from championships.
- **Championship:** one per class, each opened by reaching its series in
  the career: Karting (12 karts on the kart circuits), F4 (16 cars), F3, F2
  and the Grand Prix World Championship (20 cars, up to 10 rounds). The
  same drivers all season, points 25-18-15-12-10-8-6-4-2-1 (+1 fastest
  lap), driver and team standings and a trophy.
- **Quick race and Friends:** every class, any time (karts on the kart
  circuits, the rest on the full-size ones).
- **Race weekends:** qualifying (one flying lap from a rolling out-lap,
  or skip it) sets the grid; choose soft / medium / hard / wet tyres; tyres
  wear (grip fades, then drops off a cliff). Weather can be dry, wet or change during
  the race (glossy track, rain, spray, grey skies; slicks lose grip, so
  pit for wets). The AI makes the same calls. Quick races can have
  qualifying, rain and a tyre choice too.
- **Pit stops:** every circuit has a real pit lane beside the main
  straight, fitted to its layout (on the side with room; behind the walls
  on the street circuits): an entry road off the track, a lane behind the
  pit wall with a fast lane and the box lane in front of the garages,
  each team's box marked in its colours, and an exit road back on. Tap
  the tyre panel for the pit board, pick soft / medium / hard / wet (the
  engineer's pick is marked) or stay out. From just before the entry the
  car drives itself: down the entry road, LIMITER 80 from the line,
  into your team's box. The crew (gunner and two tyre men per wheel, jack
  men, lollipop) jack it up and swap all four wheels while a timer runs:
  usually 2.2-3 s, now and then a slow one when a wheel nut sticks. Then
  out along the lane and back onto the track. Cars queue behind a
  team-mate already in the box, and the timing tower shows PIT for cars
  in the pit lane. The pit board also shows where you'd rejoin and what
  the stop costs (much less under a VSC). Tapping Reset during a stop
  never leaves you stranded: on the way in the crew wheel the car into
  its box and the stop goes on; on the way out it's put at the pit exit.
  A car that sits still in the pit lane for 3 s is pushed on the same way.

## Racing features

- **Race engineer:** radio messages under the timing tower: each lap's
  time with the gaps to the cars ahead and behind, fastest laps, places
  gained or lost, a car right behind you, tyres going off, rain coming,
  the last lap and your result.
- **Race control** (Flags & penalties, on by default, in quick races and
  with friends):
  - **Yellow flags** by marshal sector (16 a lap, lit on the map): a car
    stopped or crawling shows a yellow there and in the sector before, a
    double yellow if it's on the track. No overtaking; bots lift.
  - **Time penalties**, 5 s each: track limits (all four wheels past the
    kerb, each wheel measured against its own bit of track: three
    warnings, the third with the black-and-white flag, then a penalty every
    time; messages name the corner, numbered like the real circuit), overtaking under yellow or the VSC (unless you
    give the place back within 10 s), going over the VSC limit, and
    running into the back of someone hard enough to spin them or put them
    off (the stewards look at what it did: a tap is no further action).
    Pit lane speeding too. Served at your next pit stop (held in the box
    before the crew start), otherwise added to your race time.
  - **Virtual Safety Car** while marshals clear a stopped car or debris:
    a speed limit of about half race speed, no overtaking, "VSC ending"
    before the green. The cheap time to pit, and the bots know it.
  - **Safety Car:** for a car stopped on the track (and some breakdowns).
    Until it's out everyone keeps to the VSC limit; it comes out of the pit
    exit ahead of the leader and the field closes up behind it in single
    file. Nobody overtakes (pass the Safety Car yourself and you must drop
    back, or it's a penalty). "Safety Car in this lap": it peels into the
    pits and racing resumes at the line.
  - **Retirements:** now and then a bot breaks down (gearbox, power unit,
    hydraulics...), pulls off and parks; it's out (DNF).
  - Race control messages appear at the top of the screen.
- **Flags:** yellow / double yellow and the VSC on the flag panel (green
  once it's clear), blue when the leaders come up to lap you (bots being
  lapped move over).
- **Timing tower:** the whole field or the cars around you, each with its
  tyre, the interval to the car ahead or the gap to the leader (tap the
  tower's header), PIT, DNF, unserved penalties and the fastest lap.
  Gaps come from 24 timing lines a lap, like real timing: steady, not
  guessed from speed.
- **Results and race stats:** the classification keeps updating as the
  others finish (penalties applied). The Race stats tab shows every
  driver's grid slot and places gained, best lap, top speed, tyre stints,
  penalties and laps led; tap a driver for every lap time, tyre and stop.
- **Race length:** 1, 3, 5, 10, 15, 20 or 30 laps.
- **Your own pit stops** (Pit stops: you drive; or Automatic): turn into
  the pit entry, the limiter comes on at the speed line (over 80 km/h
  there is a penalty, and it brakes you down to the limit), your box is lit
  up on the ground and a guide counts you in; stop there, the crew hold the
  car and change the tyres, then go. With the assists on they take you in:
  the steering assist follows the pit lane into your box and the brake
  assist slows you for the speed line and stops you on your marks. In the
  lane the brake holds the car (never reverses it). Tested the way thumbs
  drive (on/off pedals, late turn-ins, too fast, short of the box, throttle
  held all through the stop: `tests/pit_thumbs_test.gd`).
- **Running order board:** tap the timing tower for the whole field at
  once, two columns at the top: every driver's name, tyres, stops and gap
  (tap again for gaps to the leader, again to close).
- **Racing line:** the ideal line on the road ahead, coloured green / yellow
  / red for throttle, lift and brake; when you've called a stop it leads
  into the pit lane.
- **Ideal-lap ghost:** a purple ghost driving the ideal lap (the AI at full
  pace on the racing line, recorded for every circuit and car by
  `tests/make_ideal_laps.gd`), with your time against it as you go.
- **Sense of speed:** the chase camera sits low and close behind the car;
  the view widens with speed (68° standing, 85° flat out); the camera falls
  back as the car accelerates and closes in under braking; a fine buzz at
  high speed; other cars' engines change pitch as they pass (doppler).
  **Speed blur** (High graphics, pause-menu switch): the trackside at the
  edges of the picture streaks towards where you're heading, more the faster
  you go; your own car, the cockpit and the middle of the view stay sharp
  (`shaders/speed_blur.gdshader`).
- **Vibration:** the phone buzzes for contact with other cars and the
  barriers (harder hits buzz longer), and rumbles over kerbs and grass.
  Both can be switched off in the pause menu.

- **Sector times:** each lap in three sectors, coloured like F1 timing:
  purple fastest (anyone this session / your all-time best in time trial),
  green your best this session, yellow slower. Best sectors are saved.
- **Minisectors:** every sector is split into 8 (24 a lap). Each one lights
  up purple, green or yellow as you cross it, on the timing panel and on
  the track map, with its time and gap to your best. In a time trial the
  **Ideal** lap (your best minisectors added up) shows what's possible.
- **DRS (GP car):** zones on the long straights with painted detection and
  activation lines. Within 1 s of the car ahead at detection (from lap 2;
  always in time trial), the flap opens through the zone, cutting drag ~22%,
  until you brake. The AI uses it too.
- **Replays:** watch the whole race again from the results screen, or the
  last 30 seconds from the pause menu. Every car is recorded 20 times a
  second. Cameras: TV towers round the track (broadcast-style zoom, on
  grandstand and building roofs where there's no room), helicopter, blimp
  (straight down), drone orbit, chase, every onboard and a rear-facing one.
  Auto is a director that cuts between them. Play/pause, skip 10 s, drag
  the timeline, 1/2 and 1/4 slow motion (the sound slows too), 2x, follow
  any car. **Highlights** jumps to the start, overtakes, contacts, new
  leaders, fastest laps and the flag; they're marked on the timeline. The
  controls fade while you watch (tap to bring them back), or tap the eye
  for a clean picture.
- **Slipstream:** tuck in behind a car on a straight and its wake cuts your
  drag (up to 24% when close, fading by 40 m): you close in and can pull out
  to pass. The SLIPSTREAM pill fills to show how strong the tow is. The AI
  gets it too.
- **Ghost car (time trial):** your best lap, replayed as a see-through car,
  saved per car and track.
- **Braking boards:** 300 / 200 / 100 m boards before every big stop.
- **Sunset:** race at golden hour (menu option).
- **Brake lights:** cars light up when they brake (the GP car's rear light
  flashes, like a real one harvesting energy).

## Driving model

Cars use their own physics (scripts/car.gd), not a built-in vehicle:
raycast suspension with anti-roll bars (weight moves under braking and
cornering), a Pacejka-style tyre that builds grip progressively, peaks and
holds ~80% in a slide, a friction circle shared by steering and
drive/brakes, aero drag and downforce, and an always-on stability control.
Steering maps through the tyre curve, so 30% tilt gives about 30% of the
cornering force at any speed. Grass costs grip and speed, gravel traps bog
you down, asphalt run-off is safe. Traction control and ABS keep cornering
grip first; switch them off and you can spin the rears or lock the fronts.

Car-to-car contact (scripts/car_contacts.gd) is soft and fair rather than a
rigid crash: each car is a rounded shape seen from above, and overlapping
cars are pushed apart by a firm, heavily damped spring, sideways only. The
car doing the hitting takes 60% of the speed change, the car hit 40%: tap
someone at 12 m/s and they gain about 5 m/s while you lose about 6.5,
instead of them shooting off and you stopping dead. Low body friction and a
reduced turning effect mean rubbing wheels or a nudge doesn't spin anyone.
After any contact both cars also get about a second of contact recovery:
stability control holds the yaw to what the steering asks for and turns
the nose back to where the car is going, the way a driver catches a nudge.
Full races raced hard (tests/crash_audit.gd: from P12, on/off thumbs,
following close, squeezing cars alongside) had 1 contact in 3 spinning the
car or putting it off before this; now none.

With friends, each phone simulates its own car and sees the others through
the network, about a tenth of a second late. Their cars are drawn (and
touched) where they are now: interpolated from their states, then carried
forward along their path by that delay. Each phone gives its own car its
share of a contact and, until news of the other car's share arrives, moves
the other car's copy as if it had been pushed too, so a touch feels the
same as it does against a bot (tests/net_contact_test.gd replays squeezes,
taps and slipstreaming through the network code at 10 to 150 ms).

What's sent is small: a car is 23 bytes (position to the centimetre,
rotation, speed, inputs); its tyres, pit stop and penalties go only when
they change and once a second; cars far from every player go every other
update. The host's 20-car update (20 a second) is about 0.5 KB (it was
2.4 KB, over two packets, then 1 KB: online that was more than a slow
connection or a busy server could carry, and the friends' phones fell
behind, with cars stuttering and jumping, while the host was fine).
Standings are 20 bytes a car. tests/wire_test.gd checks it all survives.

Which free server: .github/workflows/net-probe.yml (run by hand) races two
copies of the game through each real one. HiveMQ passed every update on
time; EMQX, which every game used first until now, let through ~8 of the
20 a second with stalls of up to a second (with small updates too: it caps
messages, not bytes); Mosquitto didn't connect. Hosts now try HiveMQ first.
A friend's recording showed a 1.8 s ping through EMQX: on a link that slow
no guess is good, so a car guessed more than 0.6 s ahead is a ghost to you
(you pass through it, nobody is knocked off by a car that isn't there), and
a banner says the connection is slow.

Every phone draws the other cars where they are now. A friend's clock adds
half the round trip to the host's (the packets show the host's clock as it
was when they left), so "now" means the same moment on every phone; each
car is carried on from its newest state (speed, braking, its own yaw rate,
which is sent with it; a sideways slide fades out instead of being carried
on); corrections glide in (a small one in a few hundredths of a second, a
big one after a stall over up to a third of a second); a hiccup of up to a
second keeps cars moving. Before, a friend's phone drew the host's cars a
trip late: online, ~8 m behind where they were, so you'd touch cars that
on the host were elsewhere. Touching a car whose position is a long guess
pushes more gently. Only cars near yours are moved every physics step as
well as every frame (a friend's phone spent ~0.1 s of every second moving
19 cars 120 times a second; now under half that).

tests/run_mp_test.sh can put either phone on a bad connection (NETEM_CLIENT
/ NETEM_HOST: latency, jitter, loss, bandwidth, stalls); with TRUTH_DIR set
both phones log where every car really is and where it's drawn, and
tests/mp_truth.py compares them. On a mobile-data-like connection (0.3 s
round trip, jitter, 3% loss, a stall of up to 0.6 s every few seconds)
cars near you are drawn 1.2 m from where they really are (half the time;
95%: 3 m). It was 6.7 m (95%: 18 m). CI races two phones on it.

Barriers glance: brush one at 216 km/h and you lose a few km/h, and the hit
can't knock the car round into a spin (at most a little extra yaw). Only a
hard, square-on hit stops a car.

## Real elevation and landscape

Every real circuit has its true height profile, measured from F1 car-position
telemetry (about 25-30 qualifying laps per track, aligned to our centreline,
pooled and smoothed): Ardennes 102 m from top to bottom (down to the
compression, up the hill and the long straight to the highest corner), Styria
63 m, Entrelagos 43 m, Riviera 42 m, Ise Bay 40 m, Pannonia 35 m, Lone Star 30 m, Caspian 27 m, Desert 16 m,
Brianza 12 m, Silvermoor 11 m, Gulf 11 m, Duinen 9 m, Île-Royale 5 m,
Jiading 7 m, Marina 5 m, Lakeside 2 m, Red Sea 2 m. The same data put each lap's start on the real timing line.
`tools/elevation_from_telemetry.py` does this; `tools/terrain.py` then builds
each venue's landscape (`tracks/<id>.terrain`): level shelves by the track for
verges, pits and stands, smooth hillsides between stretches at different
heights, rolling land and woods beyond. The Riviera has its harbour (with
yachts) and the tunnel under the hotel. Far trees switch to simple models and
the landscape is tiled, so frame cost stays about where it was on flat ground.

## Engine sound

The GP car has a V12 voice built from a model of the engine
(`tools/engine_sound.py`): twelve exhaust pulses per cycle through two banks of
pipes with their reflections, the tailpipe bark, fixed body resonances, small
cylinder-to-cylinder differences (the roar under the note), combustion noise
and a little saturation. It is pre-rendered as engine-cycle tables at ten rpm
points, on and off throttle, all phase-locked; your car generates its sound
live from one engine phase that morphs between neighbouring tables, so it
stays one sharp voice and the pitch follows the revs exactly. Revs are voiced
as a big V12 (2300-8600 rpm for the car's 4000-12000) to keep it deep. Upshifts
crack, the overrun crackles. Road cars keep their synthesized engines.

## Look

**Colour grade.** Every circuit's picture goes through a broadcast-style
grade (a 3D lookup table, `Look.grade`): cool, clean shadows, warm
highlights, a gentle S-curve and a touch more colour in the mid-tones,
tuned for day, sunset and night.

**Cars:** road cars have real wheel arches (the sides rise over each tyre,
with the fenders standing proud), a shoulder line, a glass greenhouse with
a painted roof and pillars, door mirrors, splitter, side skirts, number
plates, headlights set into the nose, multi-spoke rims with brake discs
and painted calipers (which don't spin with the wheel). GP cars carry
sponsors (below) and race numbers, a T-cam, carbon-fibre weave on the
bare carbon parts, wheel covers, and tyre sidewall bands in the colour of
the compound they're on. Every car has a soft contact shadow, so it sits
on the track at any distance.

**Sponsors, like a real Grand Prix weekend.** 26 made-up brands (an oil
company, an energy drink, an airline, a bank, a logistics firm, a
timekeeper, a tyre maker and so on), each with its own logo, listed in
`data/sponsors.json` and drawn by `tools/make_sponsors.py` into
`textures/`. Every Grand Prix team has a title sponsor and a main partner
picked to suit its colours, and seven smaller partners. On the car: the title sponsor on the sidepods and both faces of the rear
wing, the partner on the engine cover, front wing and rear endplates, and
the rest on the nose, the chassis, the sidepod tops, the fin, the halo and
the endplates, with the championship's badge on the nose, the tyre maker
on the front endplates, the timekeeper on the mirrors and the tyre maker's
name round every sidewall. Each logo is shaped to the bodywork under it, in white or the
team's dark colour, whichever stands out on that paint. F2, F3, F4 and
karts carry their own sponsors. Garage shows each team's two
biggest backers. Round the tracks: boards on the walls, printed
covers on the tyre-block barriers, boards on the armco, logos painted on
the asphalt run-off, two-deck billboards at the big braking zones, the
race's title partner across the bridges, sponsors on the grandstand roofs,
the pit building and the start gantry, and the timekeeper's clock by the
line. Every circuit has its own mix.

**Tracks:** kerbs stand proud of the road (drawn raised, driven flat),
rubber streaks are laid down in every braking zone along the racing line,
the asphalt has a fine aggregate bump that catches the light, grass is a
more natural green with tufts and hollows that catch the sun close up,
painted run-off is sun-faded with the rough asphalt showing through, trees have lumpy multi-clump crowns with a leafy
texture, and braking boards have plain backs.

Procedural sky with clouds, filmic tonemapping and glow; rubbered-in racing
line, mown grass, gravel traps and painted run-off; concrete walls with
advertising boards, armco, tyre barriers and catch fencing; a start gantry
whose lights run the start; pit lane and garages in team colours; grandstands
with crowds; bridges; marshal posts; TV camera towers; flagpoles; trees (broadleaf, conifer, palm); distant hills; city
blocks with facades. Skid marks stay on the track and tyres smoke when they
slide.

**The look of the screens.** The menus are a team garage: the car on a
turntable with its grid box painted round it, wheels stood against the
cabinets, a red tool chest and the timing screen on the wall. **Light**
is the garage by day, white boards and black type; **Dark** is the garage
at night, black boards and white type; **Match phone** follows the
phone's dark mode (Your driver → Look, or the moon/sun on the home
screen). Home has your driver card (helmet, number, rank), the next
event in your career with **Race** straight into it, and a drawn icon
for each way to play. In the race the HUD is pit boards:
solid black with white figures. Colours mean one thing each, like flags:
green starts something (Race, Start, Drive it), yellow is you and what
you've picked, red leaves; purple and green on lap times keep their timing
meaning. Type is Archivo Expanded for the few loudest things (screen
titles, go buttons, your position) and Barlow Semi Condensed for the rest;
numbers on the cars and signs round the tracks keep Saira Condensed. All
three are under the SIL Open Font License (`fonts/OFL-*.txt`, `fonts/OFL.txt`).
The camera button cycles chase, far chase and the car's onboard cameras
(GP car: cockpit, T-cam, nose; GT: hood, bumper). On a computer: arrows/WASD, Space to brake,
C for camera, R to reset, Esc to pause.

## Your driver and your progress

The first time the game opens you **create your driver**: a name (what
friends see on the grid), a race number and two helmet colours. The helmet
is your picture on the home screen. Tap your card on the home screen to
change any of it.

**Several drivers on one phone** (Your driver → Drivers on this phone →
Add a driver): each has their own rank, career, records, paint, setups and
ghost laps; **Drive** switches seats without losing anyone's progress.

**Moving to another phone or the browser:** Your driver → **Copy my backup
code** puts all your progress on the clipboard as one line of text (paste
it into a chat to yourself or a note). On the other phone, paste it into
**Restore** (on Create your driver, or on Your driver). It comes in as a
driver of its own, so nothing on that phone is overwritten; best-lap ghosts
stay behind. On Android the save is also in the phone's Google backup.

### Progress is never lost

The profile (`user://save/profile.json`) is written atomically: a temp file is
written, verified, the previous save is copied to a backup, then the temp
file replaces the save. A corrupt save automatically falls back to the
backup. Android's auto-backup is enabled too.

## Roadmap

- [x] **Milestone 1: driving.** One car, the Kestrel Park circuit, tilt/touch controls,
  4 cameras, lap timing with checkpoints and track limits, saved best laps
- [x] **Milestone 1.5: Grand Prix.** GP car with downforce and aero-scaled brakes, real
  Silverstone layout, 8-speed gearbox with shift lights, synthesized engine/tyre/wind
  audio, traction control and ABS, cockpit view, main menu with car and track select
- [x] **Milestone 2: racing.** 20-car grids, start lights, overtaking AI, positions, results
- [x] **Multiplayer.** Race friends over Wi-Fi/hotspot or online, bots fill the grid
- [x] **Milestone 3: career and garage.** Career series, garage, championships, race weekends
- [ ] **Milestone 4: content and polish.** More GP tracks (Monza, Spa, ...), more cars,
  realistic textures and models, tyre compounds, pit stops, DRS

## Project layout

```
scripts/
  menu.gd            main menu: car/track select, turntable preview
  race.gd            session: grid, start lights, laps, positions, AI racecraft, results
  track.gd           circuit from data or control points: road mesh, walls, scenery
  car.gd             driving physics: suspension, tyres, gearbox, aero, TC/ABS
  car_wheel.gd       per-wheel suspension and tyre state
  car_specs.gd       every car's physics, gearing, sound and camera spec
  car_body.gd        car 3D models (lofted bodies, wings, liveries, wheels)
  mesh_kit.gd        procedural modelling: loft, tube, airfoil, lathe
  car_audio.gd       engine/tyre/wind sound synthesized in code
  ai_driver.gd       pure-pursuit steering + curvature speed planner
  trackside.gd       barriers, fencing, ads, gantry, pits, grandstands, hills
  sponsors.gd        the made-up sponsors: brands, logo textures, teams' deals
  water.gd           open water: waves (height for physics, the drawn surface)
  boat_hull.gd       powerboat physics: buoyancy, planing, outboard, turning
  boat_fx.gd         wakes and spray
  water_course.gd    powerboat courses: buoys, start gantry, shore, scenery
  look.gd            sky, lighting, post-processing per venue
  tyre_fx.gd         skid marks and tyre smoke
  line_guide.gd      racing-line guide
  ui_style.gd        shared UI look (fonts, colours, panels, buttons)
  rev_gauge.gd       rev arc / shift lights / gear / speed
  mini_map.gd        live circuit map (also the menu track preview)
  race_camera.gd     chase / hood / bumper cameras
  car_contacts.gd    soft car-to-car contact and slipstream
  replay.gd          records every car; replay playback, seeking, highlights
  replay_camera.gd   TV towers, helicopter, blimp, drone, chase, onboards, auto director
  replay_ui.gd       replay controls and timeline
  hub.gd             home screen
  career.gd / career_screen.gd          career series, events, stars, rewards
  garage.gd / garage_screen.gd          Performance Rating, car stats
  championship.gd / championship_screen.gd  seasons, points, standings
  weekend.gd         qualifying, tyre wear, pit stops, weather
  race_control.gd    yellow flags, penalties, the VSC, retirements
  race_engineer.gd   radio messages, flags, vibration
  daily.gd           the daily challenge
  profile_screen.gd  driver profile and trophy cabinet
  tyres.gd           compounds, wear and wet grip
  showroom.gd        the team garage behind the menus (day and night): turntable, wheels, timing screen
  driver_screen.gd   your driver: name, number, helmet; the look; drivers on this phone; backup code
  helmet_badge.gd    your helmet drawn as your picture
  ui_icon.gd         the drawn icons on the menus
  hud.gd             timing tower, lap timing, pause menu, classification
  touch_controls.gd  multi-touch pedals and steering buttons
  save_manager.gd    crash-safe profile saving (autoload "Save")
  net.gd             multiplayer connection: Wi-Fi (ENet + discovery), free public servers (MQTT) or own relay (autoload "Net")
  mqtt_link.gd       minimal MQTT 3.1.1 client over WebSocket
  net_race.gd        multiplayer race sync: car states, interpolation, standings
  lobby.gd           Friends screen: host/join, players, race settings
tracks/              imported circuit centrelines (JSON)
tools/
  import_circuit.py  converts a real circuit outline (GeoJSON) into a track file
  racing_line.py     adds a minimum-curvature racing line to a track file
  kart_track.py      the original kart circuits, drawn as control points
tests/
  sim_test.gd        physics checks per car (0-100, top speed, braking, AI laps)
  game_test.gd       end-to-end: countdown, laps, save, reload, corruption recovery
  tracks_test.gd     the AI completes a clean lap of every track (a kart on the kart circuits)
  grip_test.gd       measures each car's cornering grip (calibrates the AI)
  cars_test.gd       every car: 0-100, top speed, clean AI lap
  race_test.gd       a full 20-car race to the results screen
  collision_test.gd  rear-end hits, offset hits, rubbing wheels, slipstream
  replay_test.gd     recording, smooth playback, every replay camera, restore after
  career_test.gd     the career ladder and promotion, career events, karting and GP seasons
  weekend_test.gd    qualifying, tyre wear, pit stops, changing weather
  pit_test.gd        the pit lane on three circuits: entry, team box, crew, exit
  pit_stuck_test.gd  awkward stops never leave you stuck (late, offline, spins, resets, jams)
  race_control_test.gd  breakdowns and the VSC, penalties, the tower, live results and stats
  bot_probe.gd       bot behaviour over a race: resets, twitches, offs, stops
  contact_test.gd    racing contact with drivers at the wheel; brushing the barrier
  crash_audit.gd     full races raced hard against the bots: what every contact did to you
  flow_test.gd       finishing, pausing at the flag, Race again, restarting in qualifying
  race_types_test.gd checkpoint run (the clock, the gates, the best), eliminator, duel, from the back
  party_test.gd      party modes with friends: team split, eliminator settings, series points, rematch grid
  paint_test.gd      your own paint: on your car, off again, sent to friends
  driver_test.gd     drivers: create, switch seats, backup code and restore, the look setting
  flying_start_test.gd  time trial run-up (the clock starts at the line), a friend's ghost that keeps lapping
  setup_test.gd      car setup: each setting does what it says; a clean lap at the extremes
  ghost_test.gd      ghost challenges: a lap packed small and back, sent under a code and fetched
  rival_test.gd      career rivals (on the grid, quicker, the duel, head to head) and star rewards
  spectate_test.gd   watching the race after your finish, and the replay's highlights reel
  paint_shots.gd     the paint shop, for review
  error_sweep.gd     a full race on every track, every car and condition: errors, stuck cars
  net_contact_test.gd  multiplayer contact through the network code at 10-150 ms
  recovery_probe.gd  a full-grid race: every car put back on track, and why
  engineer_test.gd   radio lap reports, yellow/blue flags, vibration
  perf_test.gd       simulation cost per grid size
  edge_test.gd       no invisible walls: leaving and rejoining the track
  handling_diag.gd   step-steer response, the numbers behind the handling
  car_showcase.gd    renders every car for visual review
  gfx_shots.gd       screens for judging the graphics, no HUD: every camera, the car close up,
                     the track at its side, ahead and from above (draw calls and triangles printed)
```

Every push to `main` runs the tests and builds a signed APK via GitHub Actions
(`.github/workflows/build-apk.yml`), published as a GitHub release.

Run the tests locally:

```
godot --headless --import
godot --headless --fixed-fps 120 --script res://tests/sim_test.gd
godot --headless --fixed-fps 120 --script res://tests/game_test.gd
```

## License and credits

Code is MIT licensed (see `LICENSE`).

Circuit outlines come from [bacinger/f1-circuits](https://github.com/bacinger/f1-circuits),
MIT licence, Copyright (c) 2019-2025 Tomislav Bacinger.

Elevation profiles are derived from position telemetry published by
[TracingInsights](https://github.com/TracingInsights/2025) (Apache-2.0,
originally from the F1 live-timing feed via FastF1); only smoothed height
profiles are kept.

This project is not affiliated with Formula 1, the FIA, any racing team,
car manufacturer or circuit. All names in the game are fictional.
