import {esc, icon, num, photo} from '../src/blocks.mjs';
import {courses, trips} from '../src/game.mjs';

// The three existing overviews own their original URLs. The other chapters
// have an unnumbered illustrated contents page before their first article.
export const openings = {
  vision: {entry:''},
  world: {
    lead:'The national map connects parks by road trip. Mojave Madness takes you from the granite at Hidden Valley to the bends of Artists Drive. Up close, a trail survey gives the course its shape.',
    topics:{
      map:['menus/united-states', `Follow ${trips.length} itineraries from one stop to the next. Each pin shows where you can race or explore.`],
      'real-places':['utah/00-view','Compare a trail survey with the racing line and see how elevation and aerial imagery shape the terrain.']
    }
  },
  characters: {entry:'characters/overview'},
  driving: {entry:'driving/karts'},
  racing: {
    lead:'Start in a pack of twelve or take the road alone. On a circuit you get three chances at the same corner. On an open stage the clock runs all the way from the start to the finish.',
    topics:{
      rules:['races/jotr-grid',`Compare the ${courses.length} routes, choose a starting grid and set the rules for the run.`],
      rivals:['cover/mora-314-0','See how Friendly, Rally and Expert drivers take a corner and look for room to pass.'],
      items:['races/jotr-pins','Follow a mystery pin from pickup to use and learn when to spend each item.']
    }
  },
  explore: {
    lead:'Take a scenic drive, step out on a trail or fly above it. At Skull Rock, try a jump off the granite. In Hidden Valley, a visitor’s letter leads to a lost brass compass.',
    topics:{
      'free-roam':['utah/00-hud','Pick a starting point, follow a guide or take the wheel on a regional drive.'],
      tricks:['tricks/roll-air','See how a second tap in the air turns a jump into a salute, barrel roll or backflip.'],
      combos:['utah/rooster-roll','Link a slide, boost and landing, then bank the score.'],
      replay:['freestyle/03-freeze','Pause a run, move the camera and try the approach again at the same speed.'],
      photography:['flight/skul-air','Frame a postcard and return to the same viewpoint from the Fieldbook.'],
      'lost-and-found':['places/jotr-find','Follow a visitor’s clue and take the missing object back to the ranger window.']
    }
  },
  progression: {
    lead:'A faster lap replaces an old time. Clearing a named gap earns a passport stamp. Away from the course, the Fieldbook and ranger journals keep a record of the places you’ve visited and the people you’ve helped.',
    topics:{
      records:['menus/results','Beat the fastest lap on a circuit or the full time on an open stage.'],
      freestyle:['utah/cedar-passport','Discover a named line and return with a higher multiplier to improve its score.'],
      photographs:['study/golden','Match a brief or revisit one viewpoint at two different times of day.'],
      patches:['places/jotr-return','Fill the local journals and read the letters that come back after a return.']
    }
  },
  art: {
    lead:'The starting gate, the bunting and the equipment strapped to each kart give the race the scale of a handmade miniature. Beyond the rail, the shape of the land tells you which park you’re in.',
    topics:{
      identity:['menus/desk','Follow the lettering, crest and colors from the desk to the starting line.'],
      silhouette:['studio/gus-hero','Compare the outlines of the drivers from the side and from the seat behind them.'],
      materials:['studio/maple-badge','Look closely at the wood grain, woven cloth, glass and metal fittings.'],
      landscapes:['cover/brca-435-0','See how gates, rails, landmarks and gaps in the trees mark a route.']
    }
  },
  graphics: {
    lead:'At Moki Dugway the camera sees gravel under the tires and the far rim of the valley in the same frame. The road, its shadows and the distant skyline all have to hold together as the kart moves.',
    topics:{
      terrain:['utah/08-view','Follow the ground from the contact patch under a wheel to a distant ridge.'],
      light:['study/night','Slide between day and night at Skull Rock and compare local forecasts.'],
      quality:['racefilm/yose','Watch a 4K run and check the background measurements for each course.']
    }
  },
  sound: {
    lead:'The pitch of the engine follows speed. A short cue marks the instant a drift charges. Step out of the kart and the wind, leaves and sound of each footstep come forward.',
    topics:{
      music:['utah/02-view','Listen to Loose Gravel, the Freestyle trailer score, and jump between changes in the arrangement.'],
      karts:['cover/acad-720-1','Hear the motor, the stages of a jump and the cues for passing, items and the finish.'],
      environment:['flight/olym-ground','Compare footsteps across surfaces, weather layers and the ranger radio.']
    }
  },
  interface: {
    lead:'The desk is where you choose a driver and set up a run. Once you’re moving, the corners of the screen carry the clock, map and prompts for the controls in your hands.',
    topics:{
      menus:['racefilm/jotr','Read the desk, the race display and the messages that appear in Explore.'],
      controls:['menus/zero-2','Find the bindings for a full-size pad, the 8BitDo Zero 2, a keyboard or a mouse.']
    }
  },
  together: {
    lead:'Two people race on one screen with ten rivals. Each chooses a driver, camera and auto gas setting. The first player across the line can watch the other finish before the results appear.',
    topics:{
      'split-screen':['split/split-golden','Set up two controllers, pair one with a keyboard or share the keys. Both drivers can set the course record.']
    }
  }
};

export function chapterGuide({items,opening}){
  const cards=items.map(({key,title,number})=>{
    const [src,caption]=opening.topics[key.split('/').at(-1)];
    return `<a href="/${key}/"><img src="${photo(src)}" alt="" width="3840" height="2160" loading="lazy" decoding="async"><div><span class="page-no">${num(number)}</span><strong>${esc(title)}</strong>${icon('next')}<p>${esc(caption)}</p></div></a>`;
  });
  return `<nav class="chapter-guide" aria-label="In this chapter">${cards.join('')}</nav>`;
}
