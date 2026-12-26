import {cast, cues} from '../src/game.mjs';
import {page, section as h, link, media, gallery, video, facts, fold, tiles, tile} from '../src/blocks.mjs';
import {notes} from './roster.mjs';

const refs=['art/README.md','docs/research/PARKBOUND-Game-Concept-and-Play-Bible.md','apple/Renderer/DriverActing.swift','apple/Platform/StudioRig.swift'];
const roster=page('characters/overview','Character overview',
  'Twelve animals travel with the rally. Choose a racer to see the in-game model, how the driver reacts behind the wheel and the original art for the pairing.',
  tiles(cast.map(d=>tile('characters/'+d.id,'studio/'+d.id+'-hero',d.name,d.species))),
  h('Behind the wheel',
    'The driver’s pose follows the steering, speed, braking and load on the kart. When two racers draw level, the driver can turn toward the other kart. A clean pass triggers a different gesture from dropping a place.',
    media('menus/drivers','Driver selection · Fern and the full field'),
    `Each racer carries ${cues.length} performance cues. Open Model Studio with Z at the desk. Use Q and E to select a gesture, Space to replay it and H for a clean view. On a controller, open the studio with R3, advance with A and replay with L3.`),
  h('What the kart changes',`The driver selection also picks a vehicle. A racer’s expressions and movement follow the action, while the four handling settings belong to the pairing. ${link('driving/karts','Compare the karts')}.`),
  [...refs,'web/gpu/bundles/cast.json']);

function character(d){
  const [bio,appearance,acting]=notes[d.id];
  const kart=link('driving/'+d.key,d.kart+' #'+d.number);
  const prefix='studio/'+d.id+'-';
  const record=page('characters/'+d.id,d.name,bio,
    gallery([['hero',d.name+' · '+d.species+' · '+d.kart+' #'+d.number],
      ['face','Face study · '+d.name],['front','Front view · Seated posture'],['rear','Rear three-quarter view · Driver and equipment']]
      .map(([id,cap])=>[prefix+id,cap])),
    h('At the wheel',appearance,`${d.name} drives the ${kart}. The kart page shows the instruments, bodywork, empty seat and race settings.`),
    h('Animations & reactions',acting,
      video(d.id,prefix+'win',d.name+' · Overtake, then victory'),
      gallery([[prefix+'pass',d.name+' · Overtake, 0.35 seconds into the gesture'],[prefix+'win',d.name+' · Victory, 0.35 seconds into the gesture']]),
      fold('Performance cues',facts([
        ['In the pack',cues.slice(0,5).concat(cues[23]).join(' · ')],
        ['Handling',cues.slice(5,7).concat(cues.slice(11,14)).join(' · ')],
        ['Items',cues.slice(7,11).join(' · ')],
        ['Terrain',cues.slice(14,19).join(' · ')],
        ['Race progress',cues.slice(19,23).join(' · ')],
        ['In Explore','A clean barrel roll calls up the overtake gesture. A backflip uses the lead reaction. A new stamp on landing can trigger victory.']
      ]))),
    h('Original key art',media('/art/key-art/'+d.art,d.name+' · Original character and kart illustration')),
    [...refs,'art/key-art/'+d.art,'apple/Geometry/ActingTracks.swift']);
  record.nav=d.name;
  return record;
}
export default [roster,...cast.map(character)];
