import {page, section as h, gallery, link, tiles, tile} from '../src/blocks.mjs';

export default [
  page('', 'What is Parkbound?',
    'Parkbound is an arcade kart racer and a road trip through America’s parks. Pick an animal driver, join a twelve-kart race or head out to explore.',
    gallery([
      ['cover/jotr-314-1','Hidden Valley, Joshua Tree · Off the starting grid','Maple races away from the timber starting gate with Dash and Fern close behind.'],
      ['cover/acad-720-0','Great Head Trail, Acadia · Dash alongside Maple'],
      ['utah/00-view','Moki Dugway, Southern Utah · The road into the valley'],
      ['freestyle/04-barrel-roll','Skull Rock, Joshua Tree · A barrel roll in Explore']
    ]),
    h('One place, two ways to play',
      'In a race through Hidden Valley, the granite walls tell you when to turn. In Explore, you can get out of the kart, walk up to the same formations and look for a way over them.',
      'Both start at the desk. Pick a driver and a course for a quick race, trace an itinerary on the map, or choose a starting point in Explore. A second player can join a race on the same screen.'),
    tiles([
      tile('racing','races/jotr-motion','Racing','Circuits, open stages and time trials'),
      tile('explore','flight/jumb-ground','Explore','Driving, walking and guided visits'),
      tile('world','menus/trip-01','The World','Road trips and real places')
    ]),
    h('How a session plays out',
      `Start in Watch at Joshua Tree. Take over when the pack reaches the rocks and finish the race. Back at the desk, choose Skull Rock in Explore. A ledge on the trail gives you a place to ${link('explore/tricks','practice a jump')}. Save the landing as a postcard and the ${link('explore/photography','Fieldbook')} can return you to that camera on another visit.`),
    h('The drivers',
      'The karts borrow their shapes from the things you might see on a road trip. Maple drives a canvas backpack, June drives a suitcase and Fern sits behind the lens of a field camera. The pairings change how the kart accelerates, turns and charges a drift.',
      `Meet the ${link('characters/overview','characters')} or compare ${link('driving/karts','how their karts handle')}.`),
    tiles([
      tile('vision/players','split/split-golden','Who we’re making it for','From the first drive to a record attempt'),
      tile('vision/principles','cover/brca-435-0','Design principles','How a landscape shapes the drive')
    ]),
    ['docs/research/PARKBOUND-Game-Concept-and-Play-Guide.md','docs/Parkbound-Explore.md','docs/Parkbound-Road-Trips-and-Destinations.md','apple/README.md']),
  page('vision/players','Who we’re making it for',
    'One person wants to take a second off a lap. The person beside them wants to know where the road goes. The game gives both players a way into the same landscape.',
    gallery([
      ['cover/acad-720-0','Dash and Maple on the coast at Acadia'],
      ['split/split-golden','Two players on the rim at Bryce Canyon'],
      ['flight/olym-air','A free-camera view over the Hall of Mosses']
    ]),
    h('Getting comfortable',
      'Watch starts with an automatic driver. Take the wheel mid-race and keep the speed, position and progress already on the track. Auto gas lets a new driver focus on steering and braking.'),
    h('Getting faster',
      'In a time trial the player has the track to themselves. In a full field, the same bend becomes a decision about when to pass, which line to protect and whether to spend a boost.'),
    h('Staying a little longer',
      `A scenic drive can turn into a walk, a photograph or a string of jumps. A player can turn scoring off entirely or work through the ${link('progression/freestyle','Freestyle passports')} one discovery at a time.`),
    h('Playing side by side',
      `Each player chooses their own racer and auto gas setting. The ${link('playing-together/split-screen','split-screen setup')} accepts two controllers, a controller and keyboard, or a shared keyboard.`),
    ['apple/README.md','apple/Platform/Dashboard.swift','docs/Parkbound-Explore.md']),
  page('vision/principles','Design principles',
    'A player should be able to recognize a place from the driver’s seat, read the next turn at speed and find a reason to return after the finish.',
    gallery([
      ['cover/brca-435-0','Bryce Canyon · The exposed rim runs along the outside of the turn.'],
      ['races/olym-motion','Olympic · Lamps and gaps in the trees mark the way through the forest.'],
      ['races/whsa-motion','White Sands · Low rails trace the edge of a pale dune.']
    ]),
    h('Let the land set the pace',
      'A forest hides the next corner. The rim of a canyon gives it away. Preserve those differences when adapting a trail to fit a full field of karts. The shape of the road, the surface and the view all help a player choose a line.'),
    h('Keep the drive interesting on its own',
      `The Driving only ruleset leaves steering, braking, sliding and drafting in play. It makes the cost of entering a turn too fast easy to feel. ${link('driving/handling','Kart handling & physics')} covers the response under the wheels.`),
    h('Let the player find the activity',
      'At Skull Rock, a takeoff and a clean landing reveal a named gap. The rock is already there. Hints, tracking and a retry point become useful once the player cares about the jump.'),
    h('Keep both views legible',
      'The shape of a hat, a tail or a rolled sleeping mat still identifies a driver from behind in a half-width view. Gates show where to go. The controls and race position sit at the edge of the action.'),
    ['docs/research/PARKBOUND-Game-Concept-and-Play-Guide.md','art/README.md','docs/Parkbound-Explore.md','apple/Parkbound/RaceSession.swift'])
];
