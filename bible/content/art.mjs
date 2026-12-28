import {read} from '../src/game.mjs';
import {page,section as h,link,media,gallery,columns} from '../src/blocks.mjs';

const guide='art/README.md', desk='apple/Platform/Overlay.swift';
const crest=read('web/ui/art/crest.svg').trim();
const paint=[...read(desk).matchAll(/^private let (\w+) = Color\(red:([\d.]+),green:([\d.]+),blue:([\d.]+)\)/gm)]
  .map(([,key,r,g,b])=>[key[0].toUpperCase()+key.slice(1),'#'+[r,g,b].map(n=>Math.round(n*255).toString(16).padStart(2,'0')).join('').toUpperCase()]);
const palette=`<figure class="palette"><ul>${paint.map(([name,hex])=>`<li><svg viewBox="0 0 110 74" aria-hidden="true"><rect width="110" height="74" fill="${hex}"/></svg><strong>${name}</strong> <small>${hex}</small></li>`).join('')}</ul><figcaption>Desk colors · Eight-bit sRGB values from the game interface</figcaption></figure>`;

export default [
  page('art/identity','Visual identity',
    'The name appears on a carved wooden arch, across the sky on the desk and on small souvenirs. The lettering stays wide and leans forward.',
    gallery([
      ['menus/desk','The desk · The title sits above the six main choices.'],
      ['races/jotr-grid','The start · A timber arch frames the wordmark.'],
      ['/art/identity/parkbound.png','Cover artwork · Maple and Hidden Valley.']
    ]),
    h('Wordmark and crest',
      `<div class="emblem"><div role="img" aria-label="Parkbound crest, a winding road below mountains and a striped sun">${crest}</div><p>The crest reduces the landscape to a bend in a road, two trees, three peaks and a striped sun. The pale outline separates the mountain from the dark foreground. The gate repeats the sunrise behind the lettering.</p></div>`),
    h('Color on the desk',
      'Pine and ink carry the backgrounds. Spruce separates adjacent choices. Paper and sand read as printed surfaces. The yellow selection travels with focus, while moss carries supporting labels.',
      palette),
    h('Type and travel graphics',
      'The game uses Lato Heavy Italic for titles and Lato Black for upright labels. The slant links a course name to the big lettering on the cover. The smaller type holds still around changing numbers and button prompts.',
      columns(media('menus/trip-01','Road trips · Map and itinerary.'),media('utah/cedar-passport','Passport · A stamp, a location and a score.'))),
    [desk,'web/ui/art/crest.svg','art/identity/README.md','apple/Platform/Outings.swift']),

  page('art/silhouette','Shape, scale & silhouette',
    'The head and the object underneath it identify a racer at a glance. From behind, a hat brim, a pair of ears or a tail has to do much of that work.',
    gallery([
      ['cover/brca-1-0','Bryce Canyon · Horns, hats and ears above the grid.'],
      ['cover/mora-314-0','Mount Rainier · Vega and Maple at the same point on the road.'],
      ['split/split-grid','Joshua Tree · Reading the pack at half width.']
    ]),
    h('Width at the wheel',
      'Gus fills almost the entire width of the truck. The horn tips extend past the cab. Dash has a narrow neck, wide ears and an uninterrupted stripe down the low nose. The front tires give both figures a common scale.',
      columns(media('studio/gus-front','Gus · Trail truck'),media('studio/dash-front','Dash · Speed sled'))),
    h('The view from behind',
      'June’s ear falls across the open sky above a tall, square suitcase. Mica’s shell sits low between rounded fenders and almost meets the brim. Both shapes stay readable after the face disappears.',
      columns(media('studio/june-rear','June · Suitcase'),media('studio/mica-rear','Mica · Picnic buggy'))),
    h('A working miniature',
      `In profile, the driver’s hands, the steering wheel and the seat explain how the vehicle works. Rio’s long tail extends the outline behind the rear axle. Riff’s striped tail reaches across the camping gear. See the ${link('characters/overview','character pages')} for their expressions and movement.`,
      columns(media('studio/rio-side','Rio · Camp orchestra'),media('studio/riff-side','Riff · Picnic cooler'))),
    [guide,'art/key-art/README.md','apple/Platform/StudioRig.swift','apple/Renderer/DriverActing.swift']),

  page('art/materials','Materials & craftsmanship',
    'Maple’s kart puts hard wood, leather straps, a woven pack and a shiny metal rim within inches of one another. The same light gives each surface a different edge.',
    gallery([['studio/maple-badge','Camp pack · The rear plate, tail lamps and hanging mug.'],['studio/maple-wheel','Camp pack · Rounded shoulder, wood grain and the bear emblem.'],['studio/maple-face','Maple · Fur, hat brim and the catchlight in each eye.']]),
    h('The camp pack',
      'The seams turn the corners of the pocket. The leather crosses the pack at the buckles and a mug hangs from one side. Repeated circles carry from the ends of the bedroll down to the lamps and wheel hubs.',
      columns(media('studio/maple-hero','Maple · Game model'),media('/art/key-art/01-maple.png','Maple · Original key art'))),
    h('Brass, glass and cloth',
      'The brass rings on Fern’s camera catch a thin line of light. The recesses of the black bellows go dark between folds. Her fur breaks into small bright strands along the outline, while the goggle lenses hold a continuous reflection.',
      columns(media('studio/fern-hero','Fern · Game model'),media('/art/key-art/07-fern.png','Fern · Original key art'))),
    h('Inside the kart',
      'The cockpit is easiest to read with the driver out. On Scout’s desk, the boards run front to back. The pedal plates sit ahead of the upholstered seat. On Riff’s cooler, a bright enamel box shares the chassis with wood and dark rubber.',
      columns(media('studio/scout-cab','Survey desk · Empty cockpit'),media('studio/riff-hero','Picnic cooler · Enamel, rubber and wood'))),
    [guide,'art/key-art/01-maple.png','art/key-art/07-fern.png','apple/Renderer/Coat.metal','apple/Renderer/Kart.h']),

  page('art/landscapes','Landscapes & trackside design',
    'A road cuts across a cliff at Bryce, disappears under trees at Olympic and runs almost white against the dunes at White Sands. Each place gives the driver different clues about the next turn.',
    gallery([['cover/brca-435-0','Bryce Canyon · Wall on the right, long view across the left rail.'],['races/olym-motion','Olympic · The trunks narrow the visible road.'],['races/whsa-motion','White Sands · Posts and rails stand out against the dunes.'],['cover/yose-720-0','Yosemite · Beyond the meadow, the granite wall stays in view.']]),
    h('At the starting line',
      'A gate spans the road. Its heavy posts frame the field, while checks and small flags trace the space above it. Close to the camera, the timber joints and the rope between flags establish the scale of the miniature.',
      gallery([['races/acad-grid','Acadia · Gate and starting grid in the game.'],['races/mora-grid','Mount Rainier · A sunlit gate between the trees.'],['races/brca-grid','Bryce Canyon · The start at the rim.']]),
      columns(media('/art/key-art/finish-gate.png','Original gate design · Timber, checks and sunrise.'),media('/art/key-art/bunting.png','Original bunting design · Stitched pennants on braided rope.'))),
    h('Following the edge',
      'Rails hold a continuous line through a curve. Lamps punctuate the edge where the road falls into shade. In open country the horizon is part of the route, with the foreground moving past a ridge that barely seems to move.',
      columns(media('races/redw-motion','Redwood · Pools of light under the canopy.'),media('utah/08-view','Southern Utah · The edge of the mesa.'))),
    h('Canyon Country',
      `Castle Butte and the turns above it share one horizon. Look up at the tower in ${link('world/courses/vall','Valley of the Gods')}, then look for that silhouette again from ${link('world/courses/moki','the shelf on Moki Dugway')}. Haze softens the distant towers, leaving the edge of the gravel sharp against the drop.`,
      columns(media('mesa/vall-00-vista-golden','Castle Butte from the valley'),media('mesa/moki-00-vista-golden','Valley of the Gods from the shelf')),
      'On the Dugway the wall comes right up to the road. In White Canyon, sunlight through the stone separates the bridge from the far wall. The thick top of Sipapu and the narrow strip at Owachomo make different shapes against the shadow.',
      gallery([['mesa/moki-04-vista-golden','Across the face · Gravel against the wall'],['mesa/nabr-05-vista-golden','Sipapu Bridge · The high opening'],['mesa/nabr-00-vista-golden','Owachomo Bridge · A thin strip of stone']])),
    h('The Grand Staircase',
      `At Bryce the pale cap of ${link('world/courses/brca#explore-views','Thor’s Hammer')} stands free of the other fins. The road above Calf Creek works the same way. The dark stripe stays visible against the pale rock until the ridge falls away.`,
      columns(media('staircase/amph-01-vista-golden','The hoodoo in silhouette'),
              media('staircase/stages-hogb-crest','The road along the ridge')),
      `Green and gold cottonwoods follow the water. At ${link('world/courses/lcyn#slickrock-camp','camp')} the brightest shape after dark is the lit canvas. In the morning, look past it to the blue peaks.`,
      gallery([['staircase/hogb-01-vista-golden','The turn by the Escalante River'],
        ['staircase/hogb-12-vista-golden','Fields at Boulder'],
        ['staircase/dawn-lantern','Camp · The light beside the door'],
        ['staircase/dawn-horizon','Camp · The light on the horizon']])),
    h('Crossing Bixby Creek',
      `From the kart on ${link('world/courses/psur','Highway 1')}, the bright rail leads into the bend on the opposite bank. Watch moves outside the turn. The same rail becomes the top edge of the arch, with the creek visible far below.`,
      columns(media('california/stages-psur-bixby-drive','Drive · Following the rail south'),
              media('california/stages-psur-bixby','Watch · Across the face of the bridge'))),
    h('Lava Flow Trail',
      `At ${link('world/courses/sucr#the-lap-beside-loop-road','Sunset Crater')}, look past the gate to the right. A row of lamps traces the road back across the lava. The stone wall below them carries that line into the hillside.`,
      columns(media('canyon/stages-sucr-grid','Starting gate · The return road below the cone'),
              media('canyon/stages-sucr-02-middle','Basalt shelf · Wildflowers beside the left-turn arrow'))),
    h('Beyond the race',
      `Explore uses the places themselves for directions. A named trail sign, campsite number or familiar rock gives the player a way back. The ${link('world/map','atlas')} connects those details to the wider route.`,
      gallery([['study/day','Skull Rock · A trail sign at the fork.'],['flight/jotr-cockpit','Hidden Valley · The approach to the ranger window.'],['places/jumb-drive','Jumbo Rocks · The campground road in low light.']])),
    [guide,'art/key-art/bunting.png','art/key-art/finish-gate.png','apple/Renderer/RaceLandscape.swift','apple/Renderer/ExploreLandscape.swift','apple/Renderer/Race.h','atlas/volcanic_forms.gd','atlas/volcanic_carvings.gdshader','roadside.gd'])
];
