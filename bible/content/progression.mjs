import {cases,courses,passports,stampCount,ridgeBriefs,islandBriefs,texasBriefs,canyonBriefs,californiaBriefs,staircaseBriefs,mesaBriefs} from '../src/game.mjs';
import {page,section as h,link,media,gallery,table,facts,fold,esc,p,num,slug,parkLine} from '../src/blocks.mjs';
import {locationFor} from '../src/locations.mjs';

function passport({name,goals,code}){
  const cards=goals.map(({id,title,hint,detail},i)=>{
    const target=slug(name)+'-'+id;
    return `<div id="${target}" data-search="${esc(title)}"><dt><a href="#${target}"><small>${num(i+1)}</small>${esc(title)}</a></dt><dd>${esc(detail)}<span>${esc(hint)}</span></dd></div>`;
  });
  return fold(`${name} · ${goals.length}`,`<dl class="facts stamps">${cards.join('')}</dl>`,false,'stamps-'+slug(name),locationFor(code));
}
const trackList=stage=>`<div class="record-courses">${courses.filter(c=>c.stage===stage).map(c=>
  `<a href="/racing/rules/#${c.code.toLowerCase()}">${parkLine(locationFor(c.code))}<span>${esc(c.name)}</span></a>`).join('')}</div>`;
const assignments=({code,area,briefs})=>fold(area+' · '+briefs.length,
  facts(briefs.map(b=>[b.title,esc(b.description)])),false,undefined,locationFor(code));

export default [
  page('progression/records','Set a personal best on every course',
    'Every course has its own time to beat. On a circuit it’s the fastest lap. On a point-to-point stage it’s the entire run.',
    gallery([['menus/results','Race results · Finishing order and lap times.'],['split/split-finish','Split screen · Both drivers can set the course record.'],['races/artd-motion','Artists Drive · One continuous timed stage.']]),
    h('A first set of times',
      'Finish a player-started race or time trial to put a time against the course. Once a time is on file, the game keeps the quicker one. Race again goes straight back to the start with the same setup.',
      facts([
        ['Circuits',trackList(false)],
        ['Stages',trackList(true)]
      ])),
    h('Full trip bests',
      `Start at the first stop and choose Next after each race. On ${link('world/trips/canyon-country','Canyon Country')}, that means Goosenecks, Valley of the Gods, Moki Dugway and Natural Bridges. The clock counts the four races. Travel between stops is untimed.`,
      'On the last results screen, a new best appears beside the trip name. Return to Road trips and open the itinerary to see your fastest complete run. Racing a stop again replaces that leg of your current attempt. Returning to the desk ends the attempt and leaves your saved time in place.',
      'Solo and split screen have separate records. In split screen each driver carries one time through all four races. If one driver uses Watch, only the other driver can set a trip best. Auto gas still qualifies.',
      gallery([
        ['records/canyon-country-bests','Canyon Country · Both best times on the itinerary after loading the saved trip.'],
        ['records/canyon-country-solo-best','Natural Bridges National Monument, Utah · The last race and the solo trip total.'],
        ['records/canyon-country-split-best','Natural Bridges National Monument, Utah · Maple finishes this race ahead of June. June wins their four-race contest by 21.91 seconds.']
      ])),
    h('A quick lap and a winning race',
      'An opening lap in traffic can cost the race without spoiling a record attempt. A clean second or third lap still counts. In a stage, a slow first corner stays on the clock through the finish.',
      'Use Time trial to repeat the same line without the pack. In a race, a draft or a clean item pickup can change where you reach top speed. Both modes feed the same course time.'),
    h('Whose time counts',
      `In ${link('playing-together/split-screen','split screen')}, the quicker of the two players’ eligible times competes with the saved best once both finish. Starting in Watch keeps the entire run out of the records, including a run where someone takes the wheel halfway through.`),
    ['apple/Platform/Dashboard.swift','apple/Platform/RoadTrips.swift','apple/Platform/RaceOverlay.swift','apple/Platform/Application.swift','apple/Parkbound/RaceSession.swift','apple/World/RaceRoute.swift','apple/README.md']),

  page('progression/freestyle','Earn all Freestyle stamps',
    'Each stamp names a move or a line through a particular place. The first success fills a space in the passport. Coming back with a bigger combo improves the score on that stamp.',
    gallery([
      ['utah/cedar-passport','Southern Utah · The Rooster Roll stamp with the hint and best score.'],
      ['utah/rooster-roll','Rooster Butte · The landing that earned the stamp.'],
      ['menus/passport','The passport · Discoveries and their locations.']
    ]),
    h('Discovery',
      'Drive freely or open Activities and choose Freestyle. The first press of Return reveals the challenge. A second press places a pin when the challenge has a location. Passing through a pin is optional. It’s the move and where it happens that count.',
      `There are ${stampCount} stamps across ${passports.length} areas in this build. Expand an area for the move and the hint given in the game.`,
      gallery([['california/bald-bald-stamp','Bald Hills Road · A freestyle stamp in the redwoods.'],
        ['canyon/waca-waca-stamp','Walnut Canyon · A new stamp above the visitor loop.'],
        ['texas/boqu-boqu-stamp','Boquillas Canyon · Earning a stamp by the river.'],
        ['ridge/abbt-abbt-stamp','Peaks of Otter · A freestyle stamp in Explore.'],
        ['island/cocr-cocr-stamp','Wave Break · A combo on the coast below Hōlei Pali.']]),
      `<div class="folds">${passports.map(passport).join('')}</div>`),
    h('Canyon Country',
      'At San Juan overlook, jump on the bend. Tap jump again in the air without steering to wave. Land on the road to earn Two Bends. The passport keeps the score from the run that earned it.',
      gallery([['mesa/goos-goos-stamp','San Juan overlook · Two Bends on landing'],
        ['mesa/goos-goos-passport','Goosenecks · The first of seventeen stamps'],
        ['menus/canyon-country-stamps','Four local passports from the river to Natural Bridges']])),
    h('The Grand Staircase',
      'At Thor’s Hammer, steer on the second tap to roll in the air. A clean landing earns Tap the Hammer. If you wave during the same jump near Sunset Point, the passport can also record Curtain Call. The +1 on the first stamp tells you both counted.',
      gallery([['staircase/amph-amph-stamp','Thor’s Hammer · Two stamps on the same landing'],
        ['staircase/amph-amph-passport','Bryce Amphitheater · The hoodoo on the second stamp'],
        ['menus/staircase-stamps','Passport art · Four sets in trip order']])),
    h('Mastery',
      'A discovery keeps the score at the moment you meet its conditions. For Rooster Roll, build up a line on the road south of Rooster Butte before turning the kart in the air. A larger multiplier at touchdown improves the score for the same move.',
      `Your highest ${link('explore/combos','banked line')} is a separate record for the park. Earned stamps survive a rewind, a change of park and switching scoring off. Each park remembers whether scoring and recording are enabled.`),
    ['apple/World/FreestyleChallenges.swift','apple/World/Freestyle.swift','apple/Platform/Outings.swift']),

  page('progression/photographs','Complete the photo assignments',
    'The Fieldbook matches saved photographs to assignments in each park. A single exposure can answer several requests.',
    gallery([
      ['study/assignments','Fieldbook · The requests in Joshua Tree.'],
      ['flight/skul-air','Above Skull Rock · The brief asks for a steep downward view.']
    ]),
    h('Three assignments in every park',
      facts([
        ['Your first postcard','Save a photograph anywhere in the park.'],
        ['Local color','Switch the weather to Local and make an exposure. The park decides which weather you get.'],
        ['Same frame, different light','Return to a saved camera, change the time of day and photograph the same view again. Keep the lens, position and direction fixed.']
      ])),
    h('A matched pair',
      `The game accepted the two photographs below as a pair. The camera positions can differ by up to two metres. The directions must be within about 2.6° and the fields of view within about 1.15°. Only the time of day needs to change.`,
      gallery([['study/golden','Skull Rock · Golden hour.'],['study/night','Skull Rock · Night, after returning to the saved camera.']])),
    h('Location assignments',
      'The camera must be within 350 metres of the named arrival. At golden hour, frame the horizon in the middle third with a wide lens. For the aerial, tilt down at least 45°. At night, angle up toward the sky.',
      table(['Area','Golden hour','Aerial','Night'],[
        [parkLine(locationFor('JOTR'))+'Joshua Tree','Cholla Cactus Garden','Skull Rock','Jumbo Rocks'],
        [parkLine(locationFor('VOGS'))+'Southern Utah',parkLine(locationFor('muley-point'))+'Muley Point','Dugway Summit','Castle Butte'],
        [parkLine(locationFor('AMBO'))+'Amboy Crater','North Rim','Crater Floor','Amboy'],
        [parkLine(locationFor('KELS'))+'Kelso Dunes','East Crest','Ripple Field','Dunes Trailhead'],
        [parkLine(locationFor('ARTD'))+'Artists Drive','Artists Palette','The Hairpin','Valley Floor']
      ],'Fieldbook photography locations','assignments'),
      `Choose an unfinished request to pin the location. The Fieldbook checks framing and conditions from the ${link('explore/photography','postcard’s saved view')}. Mark a matching photograph as a favorite to feature it for a single-shot assignment.`),
    h('Blue Ridge assignments',
      'At Peaks of Otter the Fieldbook asks for both directions of the same view. Look across the water from the lodge, then take the separate summit start and aim back down toward the lake.',
      gallery([['arrivals/ABBT-1','Abbott Lake · Looking south from the shore.'],['arrivals/ABBT-7','Sharp Top · Looking back to the north.']]),
      `<div class="folds">${ridgeBriefs.map(assignments).join('')}</div>`),
    h('Island Time assignments',
      'At ʻAkaka Falls, shoot wide to keep the lip of the waterfall in frame. At Kahūnā, zoom through the leaves to isolate the second cascade. In the volcanoes, the angle of the camera separates the view from the deck from a look into the pit.',
      gallery([['arrivals/AKAK-1','Kahūnā · A narrow view between the trees.'],['arrivals/COCR-10','Puhimau · Above the pit.']]),
      `<div class="folds">${islandBriefs.map(assignments).join('')}</div>`),
    h('California Dreamin’ assignments',
      'At the grove, point straight up through the branches, then look down from the footbridge at the road you just drove. At Point Sur, return after dark. Start on the Lantern room walk and narrow the lens until the lamp fills the frame.',
      gallery([['california/bald-02-vista-golden','Lady Bird Johnson Grove · The footbridge from below'],['california/psur-11-vista-night','Point Sur · Facing the lantern room at night']]),
      `<div class="folds">${californiaBriefs.map(assignments).join('')}</div>`),
    h('Canyon Country assignments',
      'At San Juan overlook, look southwest and tip the camera down far enough to catch both bends of the river. At Castle Butte, tip it up to put the top of the tower against the sky. On the Dugway, climb above the upper turns and look straight down at the road.',
      gallery([['mesa/goos-00-walk','One river twice · The view from the rim'],['mesa/vall-00-vista-golden','Above the walls · Castle Butte from below']]),
      'At Natural Bridges the camera can look down on the roof of Kachina or up through the opening under Owachomo. For Kachina, narrow the lens below 24°. At Owachomo, tilt up at least 34°.',
      gallery([['mesa/nabr-08-vista-golden','Kachina · Looking down from the overlook'],['mesa/nabr-11-vista-golden','Owachomo · The sky below the span']]),
      `<div class="folds">${mesaBriefs.map(assignments).join('')}</div>`),
    h('The Grand Staircase assignments',
      `At the foot of Lower Calf Creek Falls, tilt up through the spray. At ${link('world/courses/lcyn#slickrock-camp','Slickrock camp')}, wait for the sun to clear Mount Pennell. A shot of the eastern skyline earns First light at camp. At the Fold, turn the lens down to find the returns below the rim.`,
      gallery([['staircase/hogb-09-vista-golden','The east rim above Calf Creek'],['staircase/lcyn-08-vista-night','The tent before dawn'],['staircase/dawn-pennell','Mount Pennell at sunrise'],['staircase/burr-06-vista-golden','The gravel shelf two turns down']]),
      `<div class="folds">${staircaseBriefs.map(assignments).join('')}</div>`),
    h('Grand Canyon Country assignments',
      'Look southwest from Cinder Hills in the last light. On the Wupatki side, use a longer lens to bring the peaks above the grass into the frame. At the South Rim the assignments move between a single outcrop, a distant temple, the river and the Watchtower.',
      gallery([['canyon/boni-07-vista-golden','Cinder Hills · Late light on Sunset Crater'],['canyon/wupa-07-vista-golden','The high return · The peaks across the grass']]),
      `<div class="folds">${canyonBriefs.map(assignments).join('')}</div>`),
    h('Big Bend assignments',
      'At Sotol Vista, zoom in on the distant notch. At Santa Elena, stand near the canyon mouth and look between the walls. The fieldbook records the two exposures under their own entrances.',
      gallery([['arrivals/ROSS-1','The distant cut · From Sotol Vista'],['parks/ELEN','Framed by limestone · At the river']]),
      `<div class="folds">${texasBriefs.map(assignments).join('')}</div>`),
    ['apple/Platform/FieldbookPhoto.swift','apple/Platform/Fieldbook.swift','apple/Platform/VisitCamera.swift','apple/Tools/stage_atlas.mjs']),

  page('progression/patches','Collect the Lost & Found patches',
    'Returning someone’s things fills the journal at that ranger station. A named patch and a reply come with each visitor’s letter.',
    gallery([['places/jotr-return','Hidden Valley · The Desert sun patch.'],['places/olym-return','Hall of Mosses · The Sword fern patch.'],['places/yose-return','Cook’s Meadow · The Half Dome patch.']]),
    h('Local journals',
      'Each object returned earns a stamp. Bringing back the ranger’s requested item adds one bonus per delivery. Solving a visitor case adds another. The journal also remembers the largest bag delivered at once.',
      'The first delivery earns a local patch. Every five stamps adds another. The game favors the least collected design, so all three designs appear before the first repeat.',
      facts([
        ['Hidden Valley','Desert sun, Rock garden, Joshua tree',locationFor('JOTR')],
        ['Hall of Mosses','Sword fern, Old growth, Raindrop',locationFor('OLYM')],
        ['Cook’s Meadow','Half Dome, Meadow bloom, Merced River',locationFor('YOSE')],
        ['Rim entrance','Double bend, Raven, Blue enamel',locationFor('GOOS')],
        ['East entrance','Seven sails, Red bow, Compass rose',locationFor('VALL')],
        ['The foot','Rattle, Switchback, Long view',locationFor('MOKI')],
        ['Visitor center','Sun cell, Star bear, Open span',locationFor('NABR')],
        ['Sunset Point','Capstone, First blush, Wind stitch',locationFor('AMPH')],
        ['Calf Creek','River blue, Cottonwood, North needle',locationFor('HOGB')],
        ['Wolverine Loop','Deer Creek, Echo, Flipping light',locationFor('LCYN')],
        ['Notom Road','Henry blue, Valley fold, Half turn',locationFor('BURR')],
        ['Creek parking','Timber, Grove light, Prairie Creek',locationFor('BALD')],
        ['Headlands turn','Goat Island, Coast wind, Little Lake',locationFor('MEND')],
        ['Hurricane Point','Bixby Creek, Sea bend, Hurricane Point',locationFor('PSUR')],
        ['Day lot','Sequit Canyon, Coast road, Camp light',locationFor('LEOC')],
        ['Buck Hollow','Skyline, Granite arch, Pinnacles',locationFor('SHEN')],
        ['West meadow','Sharp Top, Lake isle, Otter',locationFor('ABBT')],
        ['South approach','Linn Cove, Seven piers, Grandfather',locationFor('LINN')],
        ['Sugarlands','Big cove, Falls, Mill wheel',locationFor('SMKY')],
        ['Park entrance','Treetops, Kolekole, Red ginger',locationFor('AKAK')],
        ['Garden','Seawall, Red bridge, Mokuʻola',locationFor('HILO')],
        ['Devastation Trail · Summit','Crater floor, Rim trail, Steam',locationFor('HAVO')],
        ['Devastation Trail · Chain of Craters','Kealakomo, Pali, Surf',locationFor('COCR')],
        ['Visitor loop','Ponderosa, Rim Trail, Pale ledges',locationFor('WACA')],
        ['Lava Flow turn','Bonito, Cinder Hills, Lava flow',locationFor('BONI')],
        ['High return','Grassland, Doney, Juniper',locationFor('WUPA')],
        ['Desert View','Grandview, Moran, Watchtower',locationFor('GRCA')],
        ['Boquillas trailhead','River bluff, Canyon light, Village',locationFor('BOQU')],
        ['Chisos Basin','Casa Grande, Panther Pass, Window',locationFor('CHIS')],
        ['Sotol Vista','Sotol, Tule Mountain, Mule Ears',locationFor('ROSS')],
        ['Santa Elena trailhead','Canyon shade, Creek, Cottonwood',locationFor('ELEN')]
      ])),
    h('Thank-you letters',
      'The summit and coast share the ranger window at Devastation Trail. Each entrance keeps a separate journal and set of patches.',
      `These are the replies to the ${link('explore/lost-and-found#letters-from-visitors','letters from visitors')}. Each one arrives with a named patch when the object reaches the ranger window.`,
      `<div class="folds">${cases.map(c=>fold(c.station+' · '+c.patch+' · '+c.title,p('“'+esc(c.thanks)+'”')+p('— '+esc(c.visitor)),false,undefined,locationFor(c.code))).join('')}</div>`),
    ['apple/Parkbound/ExploreSession.swift','apple/Platform/Fieldbook.swift','apple/Platform/FieldbookView.swift'])
];
