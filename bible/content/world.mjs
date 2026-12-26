import {trips,courses} from '../src/game.mjs';
import {page, section as h, gallery, link, fold, facts, num, media, columns} from '../src/blocks.mjs';
import {trace} from '../src/trace.mjs';

const stages={'amboy-crater':'AMBO','kelso-dunes':'KELS','artists-drive':'ARTD'};
function itinerary(trip,i){
  const rows=trip.stops.map((stop,j)=>{
    const stage=stages[stop.id];
    const course=courses.find(c=>c.code===(stage||stop.race));
    const choices=[
      course ? link('racing/rules#'+course.code.toLowerCase(), 'Race'):'',
      stage||stop.explore ? link('explore/free-roam','Explore'):''
    ].filter(Boolean);
    return [num(j+1)+'  '+stop.name, choices.join(' · ') || 'Map preview'];
  });
  return fold(trip.name,media('menus/trip-'+num(i+1),trip.name+' · Regional itinerary')+facts(rows));
}

export default [
  page('world/map','National map, road trips & itineraries',
    `The map holds ${trips.length} road trips, each with four stops. Pick an itinerary for the shape of a trip, Quick Race for a starting grid or Explore for a place to linger.`,
    gallery([
      ['menus/united-states','Road trips · The national map'],
      ['menus/trip-01','Mojave Madness · The four stops in order'],
      ['menus/amboy-crater-region','Amboy Crater · The terrain around the stop'],
      ['menus/amboy-crater-stage','The Crater · A point-to-point stage at Amboy'],
      ['utah/00-atlas','Southern Utah · The local atlas and scenic drives']
    ]),
    h('From a route to the road',
      'Open Road trips at the desk. Select Mojave Madness and follow the pins from Hidden Valley through Amboy Crater and Kelso Dunes to Artists Drive. The line between pins gives the visiting order. Each stop opens its own part of the world.',
      'A flag marks a playable race. X starts it, Y enters Explore where available, and A opens the terrain view at a surveyed Mojave stop. On the Fieldbook photo map, a pin can take you back to the camera position of a saved photograph.'),
    h('Itineraries',
      'Each itinerary below shows the map as it appears in the game. A map preview identifies a place on the trip without launching an activity.',
      `<div class="folds">${trips.map(itinerary).join('')}</div>`),
    ['docs/road-trips/catalog.json','apple/Platform/RoadTrips.swift','apple/Platform/RoadSurveyView.swift','apple/Platform/ExploreMap.swift']),
  page('world/real-places','Reconstructing real places from public data',
    'A trail record tells us where a path goes. Elevation data gives it a grade. Aerial imagery and ground photographs show us what a driver should see on the way around.',
    gallery([
      ['utah/00-view','Moki Dugway · The road follows a shelf in the cliff.'],
      ['utah/00-hud','Moki Dugway · The same approach from the kart.'],
      ['utah/02-view','Muley Point · The far terrain carries the view beyond the rim.']
    ]),
    h('From a trail to a circuit',
      'At Hidden Valley, the team used the closed part of National Park Service trail record 32593. The trace follows the nature loop and leaves out the parking approach. It measures 1,367 metres. The graded racing line measures 1,316 metres.',
      trace(),
      'The dashed line follows the source trail. The solid line smooths tight turns and opens sightlines for passing. The two share a coordinate system, so a change in the racing line is visible against the original bend.'),
    h('What each source contributes',
      facts([
        ['Public maps','Park Service and USGS lines locate entrances, routes, junctions and boundaries. The survey team checks the actual direction of travel against imagery.'],
        ['Elevation','USGS 3DEP grids establish grades, washes and distant ridges. Classified LiDAR points help separate a rock shoulder or roof from the surrounding ground.'],
        ['Aerial imagery','USDA NAIP images reveal gaps in the canopy, the edges of paving and the shape of traffic islands. These details guide the placement of modeled objects.'],
        ['Ground photographs','Park albums, campsite photographs and dated inventories resolve which way a sign faces, where a shelter opens and how a rock looks from the road.']
      ])),
    h('The road under the wheels',
      'At Cedar Mesa, nine one-metre elevation tiles establish the near terrain. Lower-resolution tiles extend the horizon. The team shaped twelve rock towers separately to keep their narrow profiles visible and adjusted bends on Moki Dugway to sit on the road shelf.',
      columns(
        media('utah/03-view','Castle Butte · The tower silhouette'),
        media('utah/08-view','Moki Ascent · Road cuts and distant terrain')
      ),
      `The road surface must meet the tires at the height the player sees. The camera and ${link('driving/landing','landing system')} also use the ground beneath the kart. The routes describe the game world. For a visit in person, use official park maps.`),
    ['docs/park-terrain.md','geography/hidden-valley.geojson','geography/line.csv','geography/ortho/naip.json','geography/fieldwork/cedar-mesa/README.md','web/gpu/parks/sources.md'])
];
