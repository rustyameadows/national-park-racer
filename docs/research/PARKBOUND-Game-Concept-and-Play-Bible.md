# PARKBOUND: Game Concept and Play Bible

Working concept v0.1. Prepared for Rusty, December 13, 2026.

## 1. The game

PARKBOUND is a console arcade racer about taking the most spectacular road trip imaginable. An original cast of animal racers travels across the continental United States in small, expressive adventure vehicles, competing through 36 national parks and monuments. Players drift beneath giant trees, race through mountain mist, follow the rim of a blue caldera, and time a jump as a fictional geothermal launch pad erupts.

The emotional promise is simple: a competitive, funny race through a place that makes you want to stop and look. The landscape supplies the scale, the vehicles supply the personality, and learning the landscape supplies the depth.

The recommended identity combines cinematic, stylized landscapes with tactile, toy-like cars and expressive animal characters. A travel-poster graphic language ties together the map, menus, souvenirs, and campaign. The title is a working creative proposal.

### Product definition

| Element | Proposed full-game specification |
| --- | --- |
| Genre | Accessible arcade kart racing with a road-trip campaign |
| Destinations | 36 distinct places: 34 national parks and two national monuments, including units with preserve designations |
| Geography | 32 destinations in the contiguous US and four in Alaska |
| Race formats | 24 three-lap circuits and 12 stages divided into three sectors |
| Championship | Nine themed cups of four destinations |
| Field | 12 racers, including human players |
| Cast and garage | 12 racers, eight vehicle bodies, three tire sets |
| Local multiplayer | One to four players; two-player split screen is a core design requirement |
| Online intent | Up to 12 racers; separate delivery milestone after the local racing systems work |
| Performance goal | Consistent 60 fps for one and two players on the selected baseline hardware; four-player quality settings established through profiling |
| Typical session | Circuit: 3 to 4 minutes. Stage: 4 to 5 minutes. Four-race cup: approximately 15 to 20 minutes with transitions |
| Progression | Park stamps, mastery badges, rival challenges, cosmetic rewards |
| Business model | Premium complete game; optional future destination expansions, with no paid racing advantages |

These are design targets, not measured performance or production commitments. The 36 destinations represent the intended complete game. Seasonal versions do not count as additional parks.

### Design pillars

- **A place determines how you race.** The shape of the land, surfaces, weather, and available lines give each park a recognizable driving identity.
- **Driving remains satisfying without items.** Cornering, overtaking, recovery, and boost timing must support an enjoyable race on their own.
- **The scenery is composed for motion.** Every course contains memorable views that players experience while retaining control.
- **The road trip works with a friend.** Two players can complete the campaign together, with independent assists and meaningful opportunities to cooperate.
- **Mastery comes from understanding.** Better players read corners, opponents, and environmental opportunities. Difficulty does not depend on hidden advantages for computers.

## 2. World, tone, and presentation

The fictional Parkbound Rally is a friendly touring competition. Its traveling paddock consists of campers, a repair station, folding chairs, a snack table, a large route map, and a start gantry. The paddock changes its backdrop as the tour moves. It serves as a compact menu environment and recurring home, without requiring a separate exploration game.

The cast has friendships, rivalries, and personal reasons to travel. There is no world-saving plot. The story is the championship, the places, the relationships, and the memories accumulated along the way. Short character exchanges appear before rival races and after regional finals. Routine races begin quickly.

The campaign map communicates real regional relationships, with stylized travel transitions between destinations. Cups are themed itineraries. They do not imply that their parks share roads or lie a few minutes apart. Alaska is reached through a travel transition. Individual courses compress landmarks and invent racing infrastructure openly.

Landmarks establish identity and orientation. Temporary racing decks, invented roads, launch devices, and power effects carry the slapstick. Wildlife provides animation, distant activity, and moments of wonder. Animals are not targets. Historic structures and culturally significant landmarks remain intact.

For example, [the National Park Service identifies Devils Tower as sacred to Northern Plains Indigenous peoples](https://www.nps.gov/deto/index.htm). Its course circles the surrounding landscape with the tower as its visual anchor. Cultural stories or motifs would require collaboration with the relevant communities, rather than being invented as decorative game lore.

### Recommended art direction: cinematic storybook landscapes

Build recognizable geological forms and convincing atmospheric depth, then simplify shapes and control color. Rock should look substantial, forests should feel deep, and distant mountains should feel enormous. Cars use enamel, rubber, canvas, brushed metal, painted panels, and small expressive mechanical movements. Characters have clear silhouettes and economical facial animation.

The environment can feel sophisticated without requiring photographic detail everywhere. Broad color masses and deliberate lighting make the course readable. Saturated accents belong on cars, items, and selected environmental features. Busy texture, dense rain, and heavy shadow cannot conceal the next turn.

Travel-poster influence belongs especially in course cards, maps, collectible postcards, and menus. The racing world retains dimensional light, mist, reflective water, and changing cloud shadows.

| Art direction | What it offers | Main tradeoff |
| --- | --- | --- |
| Cinematic storybook | Scenic grandeur, recognizable places, expressive characters, clear motion | Requires disciplined shape and lighting direction |
| Graphic travel-poster 3D | Strong identity, bold palettes, beautiful promotional material | Can flatten depth and make night or weather less expressive |
| Tactile miniature world | Charming collectible cars, crafted surfaces, distinctive detail | Miniature scale can reduce the sense of landscape grandeur |
| Highly realistic scenery with cartoon racers | Striking landscape spectacle | Greater visual density and risk that characters feel disconnected |

Test the first three treatments with the same camera and driving scene before locking the style. Evaluate a canyon, a wet forest, and a night scene in motion and in split screen. A still image alone cannot settle racing readability.

## 3. Racers

Use original North American animal characters with distinct personalities. Every racer can drive every vehicle. Character selection changes appearance, animations, reactions, and dialogue; handling comes from the car and tires. Players should be able to choose a favorite personality without accepting a competitive disadvantage.

| Racer | Personality and visual identity | Signature vehicle presentation |
| --- | --- | --- |
| June, jackrabbit | Enthusiastic trip planner. Long ears, coral field jacket, folded maps. Always suggests one more stop. | Coral Pocket Wagon with stacked luggage |
| Gus, bison | Patient mechanic with dry humor. Broad silhouette, canvas overalls, large gloves. | Cream and forest-green Trail Truck |
| Pip, river otter | Joyful improviser who turns every route into a playground. Turquoise splash jacket, lively tail. | Turquoise Canoe Cruiser |
| Vega, raven | Quiet night driver and weather enthusiast. Silver goggles, sleek dark plumage. | Violet Streamliner with silver trim |
| Maple, black bear | Generous camp cook and unexpectedly fierce competitor. Ochre neckerchief, rolled sleeves. | Ochre Campfire Camper |
| Dash, pronghorn | Charming high-speed showoff. Orange racing jacket and a confident stance. | Orange Longshot Roadster |
| Fern, red fox | Observant photographer and precise driver. Red windbreaker, small camera, expressive tail. | Red Switchback Hatch |
| Riff, raccoon | Inventive tinkerer who favors risky shortcuts. Patched sleeves, tool pouch, asymmetric goggles. | Blue Scrambler Buggy |
| Mica, desert tortoise | Patient strategist who reads the race several corners ahead. Sun hat and practical vest. | Pistachio Campfire Camper |
| Kip, mountain goat | Enthusiastic climber who enjoys difficult lines. Mint climbing vest and short horns. | Mint Trail Truck |
| Scout, bobcat | Reserved technical driver with mischievous celebrations. Tufted ears and burgundy scarf. | Burgundy Scrambler Buggy |
| Rio, roadrunner | Animated rhythm obsessive. Swept crest, yellow gloves, constant steering-wheel drumming. | Yellow Longshot Roadster |

Relationships provide short narrative threads: Gus repairs Riff's experiments; June and Mica disagree over planning versus patience; Fern wants to photograph Vega's favorite night route; Maple keeps quietly winning.

Seated scale and camera framing prevent a large character from hiding the road. Character and cosmetic changes never alter the gameplay collision shape. Voices use short reactions and occasional exchanges, with a separate volume control.

## 4. Vehicle design and customization

Vehicles should look like objects someone might want as a small collectible. Most are recognizable cars with exaggerated proportions. Two eccentric designs make the garage memorable without losing the road-trip identity.

| Body | Concept | Handling emphasis and tradeoff |
| --- | --- | --- |
| Pocket Wagon | Short rounded station wagon, roof luggage, optional wood accents | Balanced introductory preset |
| Trail Truck | Compact pickup, broad fenders, visible suspension | Good rough-surface grip; slower acceleration |
| Longshot Roadster | Low open cockpit and exaggerated rear wheels | High top speed; less forgiving on loose surfaces |
| Scrambler Buggy | Exposed springs, open frame, canvas side panels | Fast recovery and responsive changes of direction; lower top speed |
| Switchback Hatch | Squat rally hatch with chunky tires | Tight cornering; weaker on long straights |
| Streamliner | Rounded riveted body with a tapered tail | Sweeping high-speed lines; slower recovery after mistakes |
| Campfire Camper | Tiny self-propelled teardrop camper with an open cockpit | Predictable, forgiving handling; modest top speed |
| Canoe Cruiser | Canoe-shaped body on a compact wheeled chassis | Smooth drifting and recovery; average straight-line pace |

Show four understandable setup attributes: top speed, acceleration/recovery, cornering, and surface grip. Bodies use equal overall performance budgets. A vehicle is a play style, not a permanent upgrade.

Three tire sets provide a modest final adjustment: Road favors firm surfaces, Trail reduces loose-surface penalties, and All-Terrain provides the baseline balance. Tires never make a route inaccessible. Forecast cards explain the expected surfaces before a race.

Customization includes two-color paint, canvas patterns, luggage, pennants, wheel appearance, number plates, stickers, and dashboard souvenirs. Large accessories cannot obscure drivers or suggest a different collision boundary. All gameplay bodies and tires are immediately available in local play; campaign rewards emphasize liveries and accessories.

All cars use the same contextual behavior on special sections. Marked water lanes deploy small stabilizers automatically and preserve steering, drifting, and item controls. Outside marked lanes, deep water causes a quick reset. Ramps produce short controllable airborne arcs. There is no separate piloting interface, and long free flight is outside the initial design.

## 5. Driving and race rules

### Core loop

Read the next corner, choose a line, drift, bank Momentum, judge an environmental opportunity, spend a boost, and use or defend against a power. Successive choices should fit together smoothly.

Three speed classes serve different audiences: Cruise, Rally, and Expert. Speed class and CPU difficulty are independent. A player can choose fast vehicles against forgiving opponents or slower vehicles against skilled opponents.

### Steering and drifting

Steering is immediate, with enough vehicle weight to distinguish a wagon from a buggy. Tap the drift button to hop. Hold it while steering to enter a drift. Countersteering adjusts the arc; braking during a drift tightens it. Corners offer room for both a forgiving outer line and a more demanding fast line.

Small bumps displace the car without routinely causing a full spin. Rough ground slows the vehicle progressively. A significant item hit produces a short, readable interruption, then a prompt return of control. Earned Momentum survives a hit so a player can use it to recover. A failed jump resets the car on a valid nearby lane, facing forward, without granting progress through unpassed checkpoints.

### Momentum: earned boost that can be saved

The car stores up to three boost charges. Sustained clean drifts, drafting, and clean trick landings contribute to the meter. Releasing a drift banks the earned charge. There is no additional automatic drift-release turbo in the manual ruleset.

Press the boost button to spend one charge. Holding it does not consume additional charges automatically. Further presses extend duration rather than increasing the boost speed ceiling. Momentum generation pauses during a boost, preventing self-sustaining loops. A charge is useful exiting a bend, recovering after contact, crossing a short rough patch, or reaching an environmental launch window. Exact charge rates and boost durations are tuning variables; the first prototype should start with approximately a one-second burst per charge.

Charge comes from real corner progress, time spent drafting, and a valid jump opportunity. Repeated tiny steering movements or hopping on a straight should not create free boost. Once the meter is full, the next decision is where to spend it.

An optional automatic-boost assist spends a charge on a clear corner exit and is calibrated to avoid waste near an approaching sharp turn. It does not grant additional energy. A simple training event teaches manual saving with one obvious rough shortcut.

### Formats and scoring

Circuits use three laps. Stages use a single journey through three sectors with a visible progress indicator. Checkpoints establish legal progress; alternate routes reconnect before shared checkpoints. Competitive timing uses the front of the car crossing the finish plane.

Initial cup scoring for places one through twelve is 15, 12, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1. A cup tie is settled by most wins, then best placement in the final race. Team modes combine the two teammates' points. Single-player local races can pause; an online race continues when its menu opens.

Campaign co-op lets every local human finish. After one partner finishes, the group can agree to skip the remaining time, with unfinished placements resolved from valid course progress; objectives requiring an actual finish remain incomplete for an unfinished racer. Competitive custom and online races can use a short completion window before resolving remaining positions. Campaign events can be retried individually. A poor finish does not erase collected park stamps or earlier challenge rewards.

## 6. Powers

Carry one item at a time. Momentum is a separate, earned resource. This gives players one tactical power to manage while preserving attention for the road and forecast.

Powers appear as large, readable illustrated tokens at supply gates. Their function remains recognizable across parks. Environmental styling may change, but the same icon and sound always mean the same effect. These are fantasy interpretations of natural forces.

Six powers form the shared pool; each course adds up to two appropriate choices from the four terrain powers below. The pre-race card shows its complete pool. A filled item slot is not replaced by driving through another pickup.

| Power | Pool | Action | Counterplay or limitation |
| --- | --- | --- | --- |
| Stone Skipper | Shared | A visible rolling projectile with one predictable ricochet | Dodge, block, or use a bend; no homing |
| Tumbleweed | Shared | Drop a clearly visible rolling trap behind the car | Avoid its path or clear it with Gust |
| Gust | Shared | A short forward cone nudges nearby cars and clears loose traps | Limited range; Canopy absorbs its major effect |
| Canopy | Shared | Deploy a protective shell that absorbs one major hit and reduces wind displacement | Lasts briefly; opponents can wait or break it |
| Firefly Trail | Shared | The user gets a small acceleration benefit and leaves a short glowing boost wake | Following rivals can benefit too; useful for cooperative driving |
| Aurora Run | Shared | A trailing racer receives a recovery burst with temporary protection | Available according to actual gap; fixed short duration; steering remains active and success is not guaranteed |
| Geyser Kick | Terrain | A short upward impulse clears a trap or reaches a marked launch line, with a clean-landing reward | Limited height and distance; cannot bypass checkpoints |
| Raincloud | Terrain | Creates a small moving rain zone on the road ahead, temporarily changing the grip beneath it | Read its border and direction, adjust the turn, or use the dry line |
| Snow Puff | Terrain | A visible lobbed burst causes a brief slowdown and sideways nudge | Dodge or shield; does not cover the camera |
| Sunburst | Terrain | Refills up to two empty Momentum charges for the player to spend | Wasted at a full meter; grants no protection or higher boost speed |

Terrain selections reflect the course: a dry desert adds Sunburst; a summer-rain configuration can also add Raincloud; Yellowstone adds Geyser Kick; alpine snow adds Snow Puff. A course does not need to force two extra powers into its theme. Powers remain portable rally tokens, so their effects are not literal claims about nature.

Distribution considers both position and the actual time gap. A racer in twelfth but within a compact group should not receive the same recovery assistance as someone far behind. Front runners receive more precision and defense; trailing racers receive more mobility. The system cannot guarantee a win or target a player just because they lead.

Initial frustration controls: ordinary hit interruption below one second; approximately two seconds of visible protection after a substantial hit; no full-screen mud, blinding overlays, control reversal, or unavoidable leader-seeking attack. These values and distributions require playtesting.

## 7. Weather, seasons, and environmental opportunities

Weather has three layers: atmosphere, surface behavior, and opportunities. A race may look misty without changing grip. A wet patch may change grip without changing the route. A scheduled gust or receding tide may make an alternate line worthwhile.

### Forecast windows

Each course gets one defining environmental system, used selectively. Wind can activate a high jump lane. A receding tide can uncover a coastal shortcut. Steam can power an invented launch platform. Snow can make an outside line slower while leaving a packed line usable. A distant glacier event can send a readable wave toward a floating section.

The schedule is shared by the entire field and does not adapt to help or hurt an individual racer. A warning appears before the commitment point. Landscape animation, sound, an icon, and a simple countdown agree. Timing is a skill opportunity; every event retains a reliable route that does not require an item.

Initial route-balancing target: a well-executed environmental line can save roughly one second, while a mistake usually costs a few seconds rather than causing a prolonged reset. Repeatedly missing a forecast window cannot make a novice unable to finish.

Competitive presets and time trials fix the weather schedule, course version, and available lines. Custom races may randomize a supported schedule before the start. Major route choices are still previewed, and ranked conditions are never selected in response to current standings.

### Seasonal scope

Every destination gets a primary configuration and one curated condition variant. Most variants change lighting, atmosphere, or a few surface sections. Eight flagship parks receive substantial seasonal route remixes: Shenandoah, Great Smoky Mountains, Everglades, Yellowstone, Bryce Canyon, Yosemite, Mount Rainier, and Crater Lake.

A seasonal remix must change at least one meaningful decision, not just the color of foliage. Conditions remain tied to place. [Everglades uses wet and dry seasons](https://www.nps.gov/ever/planyourvisit/weather.htm). [Crater Lake rarely freezes over](https://www.nps.gov/crla/learn/nature/crater-lake.htm), so its winter course races through snow around an open blue lake. [The Smokies' synchronous fireflies provide an authentic late-spring or early-summer night reference](https://www.nps.gov/grsm/learn/nature/fireflies.htm), while the course lighting and road remain invented and readable.

There is no universal switch that adds snow to every park, and no real-world calendar gate. Players select supported configurations whenever they want.

### Obstacles

Use drifting sand ribbons, loose stones, clearly signaled falling ice on invented sections, puddles, wave motion, snow berms, spray, wind, and terrain changes. Most are readable surface or route problems, not repeated loss-of-control events. Wildlife is visible beyond the racing line or uses separated crossings. Large disasters are not the routine comic obstacle vocabulary.

## 8. Course design requirements

Each destination must have a one-sentence driving identity, an identifiable landmark or landform, a distinct palette and light, a signature movement sequence, one environmental system, and useful overtaking space.

Every course includes a forgiving main route, a more demanding alternate line, a readable finish, and a scenic reveal experienced while driving. The road boundary remains distinct from vegetation and distant terrain. At least one open section allows players to appreciate the view without immediately demanding a precise input.

Difficulty comes from the sequence of decisions. Early courses teach wide drifts and simple boosts. Later courses combine elevation, route selection, and timing. Late-game scenery should not require late-game punishment: Cruise mode still needs to make Alaska enjoyable for a new player.

The following catalog identifies genuine places and source references. All names of courses, layouts, racing structures, and mechanics are proposed fiction. C means a three-lap circuit; S means a three-sector stage. There are exactly 24 C courses and 12 S courses.

## 9. Complete destination catalog

### Cup 1: Atlantic and Appalachians

| Destination and course | Driving identity | Featured condition |
| --- | --- | --- |
| [Acadia, Maine](https://www.nps.gov/acad/index.htm). Granite Tideway. C. | Rolling granite headlands and wooded climbs lead into an Atlantic reveal. Choose a tighter inside lane or a wider spray-swept outer curve. | Clear sunrise / coastal fog |
| [Shenandoah, Virginia](https://www.nps.gov/shen/index.htm). Skyline Switchbacks. C. | Ridge-road bends, wooded hollows, tunnel exits, and overlooks form a sustained drift course. Build and spend Momentum through successive corners. | Autumn foliage / winter frost |
| [New River Gorge, West Virginia](https://www.nps.gov/neri/index.htm). Gorge Runner. S. | Descend forest switchbacks toward whitewater scenery, then finish with the great bridge in view. High and low racing lines reward different skills. | Autumn sun / rain and river mist |
| [Great Smoky Mountains, NC and TN](https://www.nps.gov/grsm/index.htm). Firefly Run. C. | Flowing woodland bends open onto layered ridges. The night version adds a rhythmic firefly spectacle beside reflective course markers. | Autumn mist / early-summer night |

### Cup 2: Waterways

| Destination and course | Driving identity | Featured condition |
| --- | --- | --- |
| [Everglades, Florida](https://www.nps.gov/ever/index.htm). Sawgrass Slipstream. C. | Low sweeping curves, raised racing decks, and marked shallow-water lanes emphasize drafting. Wet-season channels change the best optional route. | Dry season / wet season |
| [Biscayne, Florida](https://www.nps.gov/bisc/index.htm). Key-to-Key Dash. C. | Fictional floating lanes connect green island scenery above transparent water. Skimming segments and long outer arcs reward wave timing. Reefs remain below and outside contact. | Turquoise midday / breezy golden hour |
| [Mammoth Cave, Kentucky](https://www.nps.gov/maca/index.htm). Echo Run. S. | Enter from woodland, descend through broad cave chambers and branching passages, then emerge into daylight. Corner echoes and lit silhouettes support navigation. | Dry approach / rainy approach |
| [Indiana Dunes, Indiana](https://www.nps.gov/indu/index.htm). Lakewind Loop. C. | Lake Michigan, dunes, woodland, and prairie create a broad-sky handling course. Crosswinds and soft-sand strips reward clean exits. | Summer lake light / autumn wind |

### Cup 3: Big Sky

| Destination and course | Driving identity | Featured condition |
| --- | --- | --- |
| [Badlands, South Dakota](https://www.nps.gov/badl/index.htm). Painted Breakaway. C. | Layered buttes and prairie alternate between technical ridges and open drafting stretches. A visible storm front announces an approaching gust window. | Clear sunset / approaching storm |
| [Theodore Roosevelt, North Dakota](https://www.nps.gov/thro/index.htm). Cottonwood Run. C. | A stylized Little Missouri River bend frames striped buttes and long passing zones. The emphasis is positioning and drafting. | Green summer / golden autumn |
| Devils Tower National Monument, Wyoming. Tower Orbit. C. | Roll through prairie and woodland around a constant skyline anchor. Banked curves change the tower's apparent scale; the route never climbs the tower itself. | Blue afternoon / distant thunderheads |
| [Craters of the Moon National Monument and Preserve, Idaho](https://www.nps.gov/crmo/index.htm). Moonshot. S. | Cooled lava, cinder cones, and fictional passages inspired by lava tubes create a dark sculptural landscape. Sheltered technical sections open into exposed bends. | Spring flowers / starry night |

### Cup 4: Great Divide

| Destination and course | Driving identity | Featured condition |
| --- | --- | --- |
| [Yellowstone, WY, MT, and ID](https://www.nps.gov/yell/index.htm). Prismatic Circuit. C. | Thermal colors, meadow openings, and geyser spectacle frame a timing course. Fictional steam launch pads offer optional elevated lines. | Summer light / snowy steam |
| [Grand Teton, Wyoming](https://www.nps.gov/grte/index.htm). Mirror Mountain. C. | Reflected mountain silhouettes and a flowing lakeshore lead to one technical climb and a long descent. Smooth momentum beats constant aggression. | Clear morning / autumn color |
| [Glacier, Montana](https://www.nps.gov/glac/index.htm). Sun Road Sprint. S. | A mountain-road interpretation progresses through cliffside bends, waterfall spray, meadows, and a pass reveal. Hold speed through changing elevation. | Summer snowbanks / passing squall |
| [Rocky Mountain, Colorado](https://www.nps.gov/romo/index.htm). Above the Trees. S. | Climb from meadow and forest into exposed tundra scenery. Uphill boost management gives way to wind and large open views. | Alpine summer / early snow |

### Cup 5: Red Rock

| Destination and course | Driving identity | Featured condition |
| --- | --- | --- |
| [Zion, Utah](https://www.nps.gov/zion/index.htm). Canyon Current. S. | Tall sandstone walls frame a low river-side section and broader climbing bends. A longer elevated lane avoids wet surfaces. | Dry morning / light rain |
| [Bryce Canyon, Utah](https://www.nps.gov/brca/index.htm). Hoodoo Hop. C. | Repeated crests and banked corners among hoodoo scenery create a rhythm course. Rim openings provide spectacular visual releases. | Orange sunrise / snowy hoodoos |
| [Arches, Utah](https://www.nps.gov/arch/index.htm). Sandstone Slingshot. C. | Fast drafting lines pass between rock fins and beneath arch-shaped skyline compositions. Tight gateways create decisive passing points. | Golden hour / moonlit desert |
| [Canyonlands, Utah](https://www.nps.gov/cany/index.htm). Confluence Crossing. S. | A fictional descent through terraces and canyon views makes route selection the main skill. Visible branches rejoin at major overlooks. | Clear afternoon / windy dusk |

### Cup 6: Desert Color

| Destination and course | Driving identity | Featured condition |
| --- | --- | --- |
| [Grand Canyon, Arizona](https://www.nps.gov/grca/index.htm). Rim to River. S. | A panoramic opening becomes a descending journey through changing rock layers and switchbacks toward a river-side finish. | Sunrise / moving cloud shadows |
| [Petrified Forest, Arizona](https://www.nps.gov/pefo/index.htm). Painted Time. C. | Purple, gray, and red badlands frame a technical flow course with road-trip references to historic Route 66. Petrified wood stays outside the racing surface. | Bright afternoon / low sunset |
| [Saguaro, Arizona](https://www.nps.gov/sagu/index.htm). Sunset Slalom. C. | Tall cactus silhouettes frame repeating S-curves and short straights. Rain creates several visible wet patches in the alternate configuration. | Dry sunset / summer rain |
| [White Sands, New Mexico](https://www.nps.gov/whsa/index.htm). Gypsum Glide. C. | Broad drifts through white dune forms. Wind moves shallow sand ribbons across the route; clear edge markers preserve depth and direction. | Blue midday / violet moonrise |

### Cup 7: Golden State

| Destination and course | Driving identity | Featured condition |
| --- | --- | --- |
| [Joshua Tree, California](https://www.nps.gov/jotr/index.htm). Boulder Nightshift. C. | Forking lanes weave between sculptural boulders and Joshua tree silhouettes. Tight passages open into fast desert sections and a large sky. | Warm dusk / star-filled night |
| [Death Valley, CA and NV](https://www.nps.gov/deva/index.htm). Badwater Velocity. C. | Salt-flat-inspired racing surfaces, dune edges, badland colors, and distant mountains make the fastest open course. Dust ribbons change the preferable line. | Winter golden hour / heat shimmer |
| [Yosemite, California](https://www.nps.gov/yose/index.htm). Granite Grandeur. S. | A valley opening establishes granite landmarks, then river-side bends, forest turns, waterfall spray, and a final overlook form a showcase journey. | Spring waterfalls / autumn valley |
| [Sequoia, California](https://www.nps.gov/seki/index.htm). Giant Forest Rally. C. | Long arcing curves between enormous reddish trunks make cars feel wonderfully small. Broad, weighty movement distinguishes it from Redwood. | Dappled summer / snowy forest |

### Cup 8: Pacific Giants

| Destination and course | Driving identity | Featured condition |
| --- | --- | --- |
| [Redwood, California](https://www.nps.gov/redw/index.htm). Fog Cathedral. C. | Tall trunks and fern-lined corridors produce an intimate technical race before a coastal opening. Fog sits beyond the legible racing lane. | Soft fog / clear late afternoon |
| [Olympic, Washington](https://www.nps.gov/olym/index.htm). Three Worlds Run. S. | A deliberately compressed journey moves from mountain scenery through temperate rainforest to sea stacks and surf. Each sector changes the driving rhythm. | Clear mountain start / coastal rain finish |
| [Mount Rainier, Washington](https://www.nps.gov/mora/index.htm). Paradise Bloom. C. | Wildflowers, dark forest, waterfall scenery, and the icy mountain frame linked curves. An exposed upper line trades safety for speed. | Summer bloom / snowy forest |
| [Crater Lake, Oregon](https://www.nps.gov/crla/index.htm). Blue Rim Rush. C. | Sweeping rim curves keep the blue caldera in view. Winter snowbanks change road width and grip while the lake remains open water. | Clear summer / snowy rim |

### Cup 9: Alaska

| Destination and course | Driving identity | Featured condition |
| --- | --- | --- |
| [Denali, Alaska](https://www.nps.gov/dena/index.htm). Tundra Horizon. C. | Taiga-to-tundra transitions, braided-river scenery, and enormous mountain views support long tactical drafting lines before tighter ridge turns. | Autumn tundra / clear winter night |
| [Kenai Fjords, Alaska](https://www.nps.gov/kefj/index.htm). Icefield Descent. S. | A descending journey moves from icefield scenery through forest toward a fjord. Vertical travel and ice-blue shadows carry the spectacle. | Long summer evening / low coastal cloud |
| [Glacier Bay, Alaska](https://www.nps.gov/glba/index.htm). Tidewater Thunder. C. | Fictional floating sections sit within glacier and fjord scenery. A distant, scheduled ice event produces readable waves that change ramp timing. | Blue daylight / maritime rain |
| [Wrangell-St. Elias, Alaska](https://www.nps.gov/wrst/index.htm). Copper and Ice. S. | Red Kennecott mining architecture appears beside immense mountain and glacier scenery. Invented neighboring racing structures support a final climb and descent. | Late summer / early snow |

Redwood represents one destination. Sequoia represents one destination; this roster does not also count Kings Canyon. Hawaii and territories sit outside this continental concept and could form a later expansion with their own character and course research.

## 10. Three flagship races in detail

### Joshua Tree: Boulder Nightshift

This is the clearest introductory expression of the game. Warm rock, blue-purple distance, sculptural trees, and a small car create an immediate silhouette. The course introduces two connected drifts before the first supply gate, then opens onto a broad desert straight.

The middle sector splits around a boulder formation. The outer route is wide and dependable. The inside route has a sharper entry and a short loose-sand exit, making a saved Momentum charge valuable. Both routes rejoin before a checkpoint, with enough visibility to avoid an unseen collision.

The final sector presents the signature wind window. Streamers and airborne sand announce an updraft crossing an invented ramp. The ordinary road bends around the obstacle. A player who lines up, saves a boost, and reaches the ramp at the right moment takes a shorter airborne arc. The route is never a mandatory leap.

Night changes the atmosphere, not the basic ability to see. Cool road-edge reflectors, pale rock, controlled headlight spill, and dark distant terrain create depth. Stars remain scenic. A player can race by road shape without staring at the minimap.

### Yellowstone: Prismatic Circuit

Yellowstone demonstrates environmental timing. The opening has clear track boundaries and broad views of thermal color. The first lap presents the ordinary line and lets players see a steam launch device from a distance before they can use it.

At the central fork, an elevated route is reached from a timed steam platform. Hissing audio, a filling circular indicator, and rising steam communicate the next pulse. A player arriving at the wrong time follows the steady lower bend. A correctly timed entry earns a short cut and a clean landing opportunity.

Steam beside the course provides spectacle, while the immediate racing surface stays legible. Cars do not drive through recognizable hot springs. The winter remix narrows some optional side lines with snow and changes grip on selected open stretches; the primary steam timing remains learnable.

A mastery challenge asks the player to catch two launch windows in one race. A separate time trial removes item randomness and uses a fixed event schedule. Both teach skills useful in ordinary competition.

### Olympic: Three Worlds Run

Olympic provides the emotional scale of a journey. Sector one begins in mountain scenery with long exposed corners and a major horizon reveal. Sector two enters a darker rainforest, tightening the line and changing the sound from wind to wet tire noise and close echoes. Sector three emerges onto coastal scenery and broad ocean light.

The transition compresses geography deliberately. It is one designed stage, not a representation of a real road connecting these environments. The player sees the next landscape before entering it, preserving orientation and anticipation.

The coastal section offers a lower tide-window lane and a permanently open upper route. The lower lane is accessible only when its entrance clearly shows availability; a commitment check prevents it from closing around a racer already inside. The final straight has room for drafting and one last deliberate boost, with sea stacks and surf providing the finish's scale.

## 11. Modes

| Mode | Experience |
| --- | --- |
| Quick Race | Pick a racer, setup, park, and supported condition. Race immediately against friends and CPUs. |
| Grand Tour | Nine four-race cups with trophies, speed classes, and optional custom item rules. |
| Road Trip | Campaign map, park stamps, character rivals, optional trials, and a shared traveling paddock. |
| Two-player Road Trip | The full campaign with two local players on one team and independent assists. |
| Park Mastery | Three authored challenges per destination, 108 total, focused on driving skills and its environmental identity. |
| Time Trial | Fixed conditions, ghosts, clean records, and separate comparisons for speed class and driving-assist rules. |
| Custom Itinerary | Save a playlist of parks, configurations, CPU settings, item rules, and team options. |
| Scenic Drive | Explore each course environment at your own pace, with no race timer, supported weather choices, and photo mode. |

Scenic Drive reuses course environments with optional short scenic spurs. It does not require a freely explorable continental world. One or two local players can drive; each retains an independent camera. Photo mode can pause offline play with both players' agreement. Online photography must not interrupt other racers.

A separate battle-arena mode is a later possibility, not part of the initial full-game baseline. The priority is making the 36 racing destinations exceptional.

## 12. Campaign and cooperative play

Road Trip follows the nine regional chapters. Every chapter includes its four destination races and a rival invitation on an existing course configuration. Optional skill trials appear along the route. The first chapter teaches drifting, banked boost, powers, and environmental cues through ordinary racing and short focused events.

Completing a park race earns its stamp, regardless of finishing position. Podiums and challenge results earn additional badges and cosmetic rewards. Chapter progression combines completion with achievable point goals, and Cruise mode offers forgiving targets. The tour can always continue after reasonable participation; Expert trophies remain available for players seeking a demanding championship.

The first completion should target approximately four to six hours, with much greater depth in mastery and faster classes. This is a pacing intention to validate, not a promised playtime. Challenge design should add decisions and discovery rather than require repeated collection of currency.

Each park's three mastery badges cover a pace challenge, a line or movement challenge, and a condition challenge. Examples include carrying Momentum through a linked corner sequence, using a forecast window twice, beating a rival ghost, or completing a stage without major impacts. Objectives are visible before the event, and optional challenges do not penalize a player who prefers straight racing.

### Two-player cooperation

Co-op races use six teams of two. The human pair competes through combined finishing points against five CPU pairs. Either player can still win the individual race. Teammates are identified by symbols and color, with CPU teams following the same rules.

Buddy drafting gives the following player normal Momentum gain and the teammate ahead a small, capped contribution. This encourages trading the lead rather than waiting. Firefly Trail creates another visible way to help a partner. Friendly offensive hits are disabled by default in team play, with ordinary physical contact softened.

Shared chapter goals can ask the team to beat a rival pair or achieve a combined points target. Optional cooperative badges can reward both players reaching the finish within a window or both using a forecast route during the race. Core progression does not depend on both partners having equal skill.

Local profiles retain individual records and cosmetics. A guest can join without creating an account. The host owns campaign progression, while a signed-in second local profile receives earned stamps and eligible cosmetic rewards. This save behavior should be explained before the first cooperative session.

## 13. Computer players and rivals

CPUs drive with the same vehicle limits, available items, Momentum rules, and legal checkpoints as people. They understand supported alternate routes and event schedules, but their ability to execute depends on difficulty and personality.

Difficulty adjusts line precision, reaction delay, mistake frequency, shortcut confidence, defensive awareness, and item timing. It does not grant unadvertised top speed, impossible grip, teleporting, or immunity. Actual physics limits are identical for an equivalent setup.

Four CPU levels are Friendly, Competitive, Expert, and Park Legend. Friendly drivers leave more passing space and miss some optional opportunities. Park Legends consistently use good lines and forecast windows, but still obey the handling model. Adaptive difficulty can suggest a change between events; it never changes the race secretly in its final lap.

The roster supplies readable rival behaviors. Dash contests fast straights. Mica saves resources and chooses reliable lines. Riff attempts difficult shortcuts and sometimes fails. Fern drives precisely. Vega excels in forecast timing. Maple holds defensive tools until the right moment.

Rival invitations emphasize a driving problem: follow Dash through a drafting race, challenge Mica without offensive items, or beat Vega under a known changing-weather schedule. Rivals are characters with understandable habits, not boss vehicles with different physical rules.

## 14. Controls

Default console layout below uses Xbox-style labels; other platforms display their equivalent buttons. All actions are remappable.

| Input | Action |
| --- | --- |
| Left stick | Steer |
| Right trigger | Accelerate |
| Left trigger | Brake; reverse when stopped |
| Right bumper, tap | Hop |
| Right bumper, hold with steering | Drift; release to bank Momentum |
| Right bumper near a marked jump lip | Optional trick; clean landing earns Momentum |
| Left bumper | Use the carried power |
| Left stick backward plus left bumper | Fire backward if that power supports it |
| A / south face button | Spend one Momentum charge |
| B / east face button, hold | Rear view |
| Right stick | Limited camera look in a race; broader look in Scenic Drive |
| D-pad up | Short horn or friendly expression |
| D-pad left/right | Team quick messages where enabled |
| Menu / Start | Pause offline; race menu online |
| View / Select | Itinerary or course information outside active racing |

The left stick controls horizontal correction in short airborne sections. Water lanes use the same steering and drifting inputs. New players learn acceleration and steering first, then drift, boost, and the single power slot. A face-button acceleration preset supports players who prefer it, and automatic acceleration removes that hold requirement entirely.

## 15. Settings and accessibility

Settings are saved per player. A local partner can use a different level of assistance without changing the other player's controls.

| Category | Options |
| --- | --- |
| Driving | Automatic acceleration, steering assist, edge assist, automatic boost, automatic trick, sensitivity and stick dead zone |
| Controls | Full remapping, hold/toggle alternatives where suitable, vibration intensity, alternate acceleration preset |
| Camera | Follow distance, limited look sensitivity, horizontal or vertical two-player split, reduced shake, motion blur off |
| Visibility | Larger text and HUD, high-contrast route markers, symbols alongside color, stronger hazard outlines, reduced decorative particles |
| Comfort | Reduced flashes, reduced camera motion, adjustable weather visual intensity without changing physical rules |
| Audio | Separate music, ambience, vehicles, effects, voices, and warnings; subtitles and captions for important cues |
| Custom race | Speed class, CPU count and skill, teams, lap count, course configuration, item set, recovery items, and forecast schedule |
| Online | Privacy and invitation settings, mute controls, clear distinction between private and public sessions |

Gameplay cues use at least two channels: visible shape or icon plus sound, with optional haptics. Fog and weather settings must preserve the same gameplay-relevant information for everyone. No essential instruction depends only on color.

Time-trial records distinguish meaningful driving assists and course configurations. Visibility, subtitles, remapping, and comfort options do not create separate competitive categories. Local customs can be as forgiving or chaotic as the group prefers.

## 16. Interface, sound, and rewards

The race HUD contains position, lap or sector, one item, three Momentum charges, a compact route map, and a small contextual forecast cue. It must remain readable from a sofa and in a quarter-screen view. Scenic composition should not be crowded by permanent meters that do not affect decisions.

The pre-race postcard shows the destination, fictional course name, configuration, surfaces, one forecast diagram, and the item pool. An experienced player can skip directly to the start. The post-race screen gives results first, then earned stamps, badges, and a short optional replay.

The campaign passport collects illustrated park stamps, postcards, trophies, local photographs, and short optional factual notes. Educational material is available through curiosity; it never interrupts a competitive lap. Cosmetic rewards include regional paint palettes, luggage, textile patterns, and racer outfits.

The original score combines acoustic texture with a contemporary racing pulse. Each region changes arrangement and atmosphere without reducing places to musical stereotypes. Music can thin out at a major vista, letting wind, water, tire noise, and engine character carry a moment before the rhythm returns.

Mechanical sound distinguishes vehicles. Surface sound communicates grip. Environmental audio previews important events: wind rising, a platform hissing, a wave approaching. The announcer is restrained, with separate voice controls.

## 17. Areas of differentiation

[Nintendo's official Mario Kart World material already describes connected courses, dynamic weather, a day/night cycle, and Free Roam](https://www.nintendo.com/us/whatsnew/mario-kart-world-direct-revs-up-new-details-on-the-biggest-mario-kart-ever-coming-to-nintendo-switch-2-at-launch/). PARKBOUND should not present weather or exploration alone as its unique contribution.

| Area | PARKBOUND's specific emphasis |
| --- | --- |
| Places | Real park identities determine route rhythm, visual composition, surfaces, and signature opportunities |
| Weather | Forecast windows are readable tactical choices, with safe alternatives and learnable timing |
| Driving | Earned boost can be saved for a particular terrain decision |
| Campaign | A road-trip passport gives each destination a coherent sequence of race, rival, and mastery experiences |
| Cooperation | Two local players complete the championship as a team, supported by buddy drafting and shared boost trails |
| Presentation | Scenic grandeur, small tactile adventure vehicles, and sophisticated travel graphics establish a consistent identity |
| Replay | Distinct seasonal remixes, fixed-condition ghosts, custom itineraries, and Scenic Drive reuse places meaningfully |

The strongest combination is recognizable American landscapes, forecast-informed racing, banked Momentum, and a cooperative road trip. No individual feature needs to be claimed as unprecedented.

## 18. Scope and development priorities

The complete concept is deliberately ambitious. Thirty-six distinct destinations require substantial course design, art, audio, environment research, and testing. The correct first milestone proves the driving and place identity at small scale, then expands through a repeatable course process.

### Phase 1: handling prototype

Build a simplified Joshua Tree course with three corners, a fork, one rough shortcut, and one jump. Use one car, one character placeholder, no decorative production art, and then a full 12-racer field. Prove steering, drifting, banked boost, contact, resets, and two-player split screen.

The test is whether players enjoy improving a lap with items turned off. If not, further landscape content will not solve the central problem.

### Phase 2: representative four-park slice

Use Joshua Tree, Great Smoky Mountains, Yellowstone, and Biscayne. Together they test open desert, dense forest and mist, forecast timing, and water lanes. Include four racers, three handling presets, six powers, one major condition remix, a complete CPU field, and two-player cooperation.

This slice must demonstrate stable target performance on the actual baseline hardware. It also determines whether banked boost is satisfying, whether forecast cues remain readable at speed, and whether a novice and experienced player can enjoy the same race.

### Phase 3: course production

For every new destination, establish its factual visual references, one-sentence driving identity, landmark composition, graybox route, signature opportunity, baseline configuration, condition variant, and three mastery challenges. Review handling before detailed decoration. Test the most visually difficult condition in split screen before approving the course for completion.

Online racing, four-player presentation, and larger content delivery follow explicit technical milestones. A performance target is not a substitute for measurement. Do not expand race counts or visual complexity merely because a single-camera scene runs well.

### Acceptance questions

- Can a new player finish, understand a power, and enjoy the route within the first few races?
- Can an experienced player explain why one line was faster and improve consistently?
- Can a player recognize the destination from its scenery and driving sequence without reading its label?
- Do environmental opportunities remain understandable in two-player split screen?
- Does a missed window cost an opportunity rather than strand the player?
- Can every car finish and compete under every supported condition?
- Do CPU wins remain physically plausible and legible?
- Is the course enjoyable with items disabled and in a relaxed scenic session?

## 19. Decisions to settle through prototypes

The working concept recommends the animal cast, eight road-trip vehicle bodies, 36 destinations, twelve-racer fields, one item slot, banked Momentum, and two-player campaign as its foundation.

The highest-value open decisions are the final visual treatment, whether banked Momentum feels better than immediate drift rewards for the intended audience, the exact strength of forecast shortcuts, and the minimum hardware target. These should be resolved with moving gameplay and player observation before expanding the content plan.

The creative test for the entire project is a single complete race: a player should enjoy the handling, make a memorable decision, laugh at a rival, and remember the landscape afterward.
