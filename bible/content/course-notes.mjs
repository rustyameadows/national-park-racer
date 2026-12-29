import {sierraLead} from '../src/sierra.mjs';
import {passageLead} from '../src/passage.mjs';
import {mesaLead} from '../src/mesa.mjs';
import {staircaseLead} from '../src/staircase.mjs';
import {californiaLead} from '../src/california.mjs';
import {canyonLead} from '../src/canyon.mjs';
import {texasLead} from '../src/texas.mjs';
import {islandLead} from '../src/island.mjs';
export const lineNotes={
  ...islandLead,
  ...texasLead,...canyonLead,...californiaLead,...staircaseLead,...sierraLead,...passageLead,...mesaLead,
  JOTR:'Granite and Joshua trees frame Hidden Valley. The main road has two alternate lines, one across sand and one over a jump.',
  OLYM:'Low lamps mark the bends through the moss. The gaps between trunks give a better preview of the next turn than the horizon.',
  YOSE:'Light cuts across the meadow through the trees. The granite walls stay above the canopy as the racing line changes direction.',
  ROMO:'The first bend takes the whole field down to Bear Lake. Keep the water on your left through the long sweep, then follow the lamps into the trees.',
  WHSA:'The track disappears over each gypsum crest. Look for the blue markers above the dunes to see which way the next turn goes.',
  SHEN:'The climb starts at Thornton Gap. The lights lead through Marys Rock Tunnel, then the road turns toward the walls above Buck Hollow and Hazel Mountain.',
  ABBT:'The west meadow gives the field room to pass. The lodge turn sets up the arched crossing and a narrow run along the dam. The timber bridge and boardwalk bring the kart back to the meadow.',
  LINN:'Follow the southbound bends from Rough Ridge. After two short ravine crossings the bank reverses high above the boulders on the long viaduct.',
  GRSM:'The canopy closes over the road. Warm track lights space out the turns while the local forecast fills the air with leaves.',
  YELL:'The lap leaves the pools at Mud Volcano and climbs past the bare trunks on the hillside. A tight right below Dragon’s Mouth Spring brings the karts back down to the basin.',
  ACAD:'The first climb puts the Atlantic on your right. The road threads between the pines, follows the ledge above the water and turns inland under the flags.',
  MORA:'The lap drops through the meadows at Paradise. Look across the valley for Mount Rainier before the road doubles back into the trees.',
  LAVO:'The first straight runs beside Reflection Lake. On the return, the road follows the water past the wetland before the last bend under the trees.',
  AMBO:'Look left for the cone on Route 66. The flags mark the turn onto gravel before the climb between the black walls of the breach.',
  KELS:'The shortest desert stage runs toward the dunes. The long view across the wash gives the pack room to spread out.',
  ARTD:'The longest stage crosses open desert before the road bends through the hills of Artists Drive in Death Valley.'
};
