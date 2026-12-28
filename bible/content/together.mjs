import {page,section as h,link,media,gallery,facts,table} from '../src/blocks.mjs';

export default [
  page('playing-together/split-screen','Split screen & player setup',
    'Two players race side by side with ten rivals. Gold drives on the left and mint on the right. Both seats share the course, the weather and the start.',
    gallery([
      ['split/split-day','Joshua Tree · Maple and Fern take different lines through the same pack.'],
      ['texas/split-elen-separated','Santa Elena Canyon · Two positions on the last stage of Far West Texas.'],
      ['ridge/split-linn-separated','Linn Cove · Each driver can be on a different section of the stage.'],
      ['split/split-golden','Bryce Canyon · Golden hour on the rim.'],
      ['split/split-rain','Yosemite · Each driver has a separate view through the rain.']
    ]),
    h('Set up the race',
      'Choose Split screen at the desk, or press 2. Pick the course, rivals, starting grid, rules, time of day and weather. Choose players opens the lobby. Each side shows its driver, controls and auto gas setting.',
      gallery([
        ['menus/two-controllers','Two controllers · Pad 1 on the left and Pad 2 on the right.'],
        ['menus/shared-keyboard','One keyboard · WASD on the left and arrows on the right.'],
        ['menus/split-setup','Race setup · Shared rules before choosing players.']
      ])),
    h('The next race',
      `On ${link('world/trips/blue-ridge-run','Blue Ridge Run')}, the next destination appears after both players finish. It keeps the seats together and starts a fresh race at the next stop. The gold and mint clocks add each driver’s own finish times.`,
      media('menus/grsm-split-record','Fighting Creek · The last race and the complete trip for each seat.'),
      `On ${link('world/trips/island-time','Island Time')}, start at ʻAkaka Falls for the full trip. Race around the gardens at Hilo, then take on the two longer stages. Each driver can be on a different bend as the road drops to the Pacific.`,
      gallery([['island/split-cocr-separated','Hōlei Pali · Two views on the same course.'],
        ['menus/cocr-split-record','Chain of Craters · Individual times and the full trip.']]),
      `On ${link('world/trips/grand-staircase','The Grand Staircase')}, start together at Bryce Canyon. After three laps the races switch to point-to-point stages. One driver can be on the ridge while the other is still climbing. On Burr Trail the first driver’s time holds while the other takes the last turns.`,
      gallery([['staircase/split-brca-lap','Navajo Loop · Two drivers on the circuit'],
        ['staircase/split-hogb-separated','The Hogback · Different sections of the climb'],
        ['staircase/split-lcyn-separated','Long Canyon · Two chase cameras between the walls'],
        ['staircase/split-burr-firstfinish','Burr Trail · One driver across the finish'],
        ['menus/burr-split-record','Capitol Reef · Each driver’s total for all four races']]),
      `For ${link('world/trips/california-dreamin','California Dreamin’')}, start together at Redwood. The first two races count laps. On Highway 1 and the descent to North Beach, the clock stops separately for each driver as they cross the line.`,
      gallery([['california/split-mend-lap','Mendocino · Two drivers on the same circuit.'],
        ['menus/leoc-arrival','Leo Carrillo · The final race for both drivers.'],
        ['california/split-leoc-separated','Leo Carrillo · Two parts of the descent.'],
        ['california/split-leoc-firstfinish','North Beach · One time recorded with the other driver still racing.'],
        ['menus/leoc-split-record','Leo Carrillo · Both drivers’ times for the trip.']]),
      `On ${link('world/trips/grand-canyon-country','Grand Canyon Country')}, start at Walnut Canyon. The second race is three laps of Lava Flow Trail. At Grandview, one driver can cross the line while the other is still in the trees.`,
      gallery([['canyon/split-wupa-separated','Wupatki · Two points on the Doney climb.'],
        ['menus/grca-arrival','Grand Canyon South Rim · The last stop for both drivers.'],
        ['canyon/split-grca-firstfinish','Grandview Point · One driver finishes while the second continues.']]),
      `On ${link('world/trips/far-west-texas','Far West Texas')}, start at Boquillas Canyon. After Ross Maxwell, choose Next to take both drivers to Santa Elena. The final screen shows each driver’s time for the river stage and the sum of their four stages.`,
      gallery([['menus/elen-arrival','Santa Elena Canyon · The fourth starting line.'],
        ['menus/elen-split-record','Two finish times and the totals for both drivers.']])),
    h('Assign the seats',
      facts([
        ['Two controllers','Use left and right or the bumpers to choose a driver. X toggles auto gas. A readies that seat. Tab or Y swaps the controllers and clears both ready checks.'],
        ['One controller','The other player uses WASD and the mouse on either side of the screen. Space or Return readies the keyboard seat.'],
        ['One keyboard','The left side uses WASD, the right side uses the arrows. The two ready keys are separate.']
      ]),
      `When both cards say Ready, confirm again or press Menu to start. A compact pad keeps its ${link('interface/controls#8bitdo-zero-2','Zero 2 layout')} after a seat swap.`),
    h('Sharing a keyboard',
      table(['Action','Left player','Right player'],[
        ['Choose driver','A / D','← / →'],['Ready','Space','Return'],
        ['Accelerate / brake','W / S','↑ / ↓'],['Steer','A / D','← / →'],
        ['Drift','Space','Comma'],['Boost','Shift','Period'],['Use item','E','Slash'],
        ['Change view','Z','J'],['Look back','Hold X','Hold L'],['Auto gas','T','I']
      ],'Bindings when sharing a single keyboard')),
    h('One race, two cameras',
      'Each player controls their camera, items and boosts. D-pad down on a full-size controller hands only that player’s seat to the automatic driver. Either controller can pause the race or open the shared map.',
      'A disconnected controller pauses play. Reconnect it to the vacant seat or resume with the keyboard. Release held buttons before setting off again.',
      media('split/split-firstfinish','Mount Rainier · Player one has finished. Player two is still driving.')),
    h('At the finish',
      `The first player’s time stops at the line. The second can finish the run before the results appear. Both seats qualify for the ${link('progression/records','course record')}.`,
      media('split/split-finish','Both finish times and the full standings.')),
    ['apple/Platform/Dashboard.swift','apple/Platform/GamePad.swift','apple/Platform/Application.swift','apple/Parkbound/SplitVerification.swift','apple/README.md'])
];
