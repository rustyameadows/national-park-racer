import {read} from './game.mjs';
import {section as h,esc,icon,parkLine} from './blocks.mjs';
import {locationFor} from './locations.mjs';

export const photos=JSON.parse(read('game-guide/measurements/course-photos.json'));
const rock=JSON.parse(read('game-guide/measurements/sources.json')).face;

export function parkPair(code,title,observation,p,frame,view){
  const place=locationFor(code);
  const picture=(url,label,caption,[w,height])=>
    `<div><span>${esc(label)}</span><a href="${url}" class="frame" data-location="${esc(place)}" aria-label="Enlarge ${esc(label+' · '+title)}" data-caption="${esc(caption)}">
      <img src="${url}" alt="${esc(caption)}" width="${w}" height="${height}" loading="lazy" decoding="async"><span class="expand">${icon('expand')}</span></a></div>`;
  const source=(url,text)=>`<a href="${esc(url)}" target="_blank" rel="noreferrer">${esc(text)} ${icon('out')}</a>`;
  const pair=`<figure class="trail-reference" id="park-and-course">${parkLine(place)}
    <div class="study-pair" data-gallery>
      ${picture(p.src??'/references/trails/'+p.file,'Photograph',p.alt+' '+p.credit,p.size)}
      ${picture('/images/'+frame+'.webp','Parkbound',view+' · Parkbound · 3840 × 2160',[3840,2160])}
    </div>
    <figcaption>${esc(observation)}</figcaption>
    <div class="survey-credits">${source(p.page,p.title)} · ${esc(p.credit)}${p.rights?' · '+(p.page===p.license?esc(p.rights):source(p.license,p.rights)):''}</div>
  </figure>`;
  return h(title,pair);
}

// Compare landmarks from the park study with the corresponding Mac view.
// Only the Skull Rock study has a camera reconstructed from a photograph.
const desert={
  JOTR:['Skull Rock from the road','The eye sockets sit on either side of a narrow ridge of granite. The smaller rocks at the base hide the bottom of the face from the road.','face','Skull Rock from the park road'],
  AMBO:['Inside Amboy Crater','Two pale patches sit on opposite sides of the dark ridge. The photograph looks across the crater floor. In Parkbound, take the free camera above the rim to see where the black lava meets the desert.','ambo','Looking down into the cone at Amboy'],
  KELS:['Along the crest','Footprints trace a narrow ridge before it rises to the high dune. The same edge divides light and shadow in the game, with wind ripples across the slope below.','kels','The high crest at Kelso Dunes'],
  ARTD:['Artists Palette','Look below the brown ridge for the pockets of green rock. In Explore, take the spur to the overlook. A broad green band crosses the ravine above a strip of violet rock.','artd','Artists Palette from the overlook']
};
export function desertPair(code){
  const [title,note,frame,caption]=desert[code];
  const p=code==='JOTR'?{...rock,src:'/references/'+rock.file,page:rock.source,license:rock.source,
    alt:'The cavities in Skull Rock seen above the boulders beside the road.',size:[rock.width,rock.height]}:photos[code];
  return parkPair(code,title,note,p,'field/'+frame,caption);
}
