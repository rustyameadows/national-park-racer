import {page,section as h,link,media,gallery,facts,columns,table,fold} from '../src/blocks.mjs';

const ui='apple/Platform/',manual='apple/README.md';
const bind=(rows,label)=>table(['Action','Keyboard or mouse','Controller'],rows,label);
const desk=bind([
  ['Course','A / D or ← / →','D-pad left / right'],
  ['Driver','W / S or ↑ / ↓','D-pad up / down'],
  ['Start a race','Return','A on Race opens setup'],
  ['Watch','Tab','Y'],
  ['Explore','E','RT'],
  ['Split screen','2','A on Split screen'],
  ['Road trips','M','RT, then View in the picker. Zero 2 · Select at the desk.'],
  ['Model Studio','Z','R3'],
  ['Course atlas','C','View'],
  ['Race rules','I','X'],
  ['Rivals','Q or right-click','B'],
  ['Starting grid','F3','LT'],
  ['Day or night','N','LB'],
  ['Weather','F','RB'],
  ['Controls','F1 or /','Menu'],
  ['Item guide','P','L3']
],'Shortcuts from the desk');
const race=bind([
  ['Accelerate / brake','W / S','A / B'],
  ['Steer','A / D','Left stick or D-pad'],
  ['Drift','Hold Space in a turn','Hold RB in a turn'],
  ['Boost','Shift','Either trigger or Y'],
  ['Use item','E','LB'],
  ['Look around','Drag or arrows','Right stick'],
  ['Center view','R or middle-click','R3'],
  ['Change view','Z','D-pad up'],
  ['Look back','Hold X','Hold X'],
  ['Auto driver','G','D-pad down'],
  ['Auto gas','T','D-pad right on Resume'],
  ['Open map','M or click minimap','View'],
  ['Pause','P or Escape','Menu'],
  ['Restart','F2','Y in pause'],
  ['Toggle items','I in pause','X in pause'],
  ['Back to desk','B in pause or results','Select Return to desk in pause, or B at results']
],'Solo race bindings');
const explore=bind([
  ['Charge and jump','Hold Space, release','Hold LB or RB, release'],
  ['Trick','Tap Space in the air','Tap a bumper in the air'],
  ['Step out / get in','V','L3'],
  ['Walk or fly','WASD','Left stick'],
  ['Run or fly faster','Shift','Either trigger'],
  ['Free camera','Tab','Hold D-pad up'],
  ['Rise / descend','E / Q','RB / LB'],
  ['Zoom out / in while paused','− / +','LB / RB'],
  ['Zoom in flight','Wheel or + / −','D-pad up / down'],
  ['Pin / land','Space / Return','Y / A'],
  ['Return from flight','Tab','B'],
  ['Guide','G','Tap D-pad down'],
  ['Journal or sites','L','Hold D-pad down'],
  ['Map','M','View'],
  ['Activities','Y','Pause, then Y'],
  ['Back to road or trail','T in Activities','L3 in Activities'],
  ['Undo travel','U in Activities','R3 in Activities'],
  ['Fieldbook','J','Activities, Photographs'],
  ['Postcard','O','X in flight, on a tour or paused']
],'Travel and photography bindings');

export default [
  page('interface/menus','Menus, HUD & notifications',
    'The desk holds the choices that shape a session. Once the kart moves, the interface follows the activity, with the road kept clear through the middle.',
    gallery([
      ['menus/desk','Desk · Race, Split screen, Explore, Driver, Settings and Controls.'],
      ['menus/drivers','Driver selection · Fern and the Field camera.'],
      ['menus/race-setup','Race setup · Conditions and rules before the start.'],
      ['menus/united-states','Road trips · Choose an itinerary on the national map.'],
      ['roam/mend-activities-pro3','Mendocino Headlands · In Activities, L3 returns to the road and R3 undoes the last trip.']
    ]),
    h('From the desk',
      `Open the ${link('interface','screen index')} to compare the keyboard, full-size controller and 8BitDo Zero 2 versions of the desk.`,
      'Return starts a race using the current choices. Space opens the selected desk card. On a full-size controller, use the left stick and A to open a card. The D-pad changes course and driver from the desk itself. Yellow marks the active choice.',
      `The same driver follows you into Race and Explore. In ${link('playing-together/split-screen','split screen')}, each player picks a driver on their own side of the lobby.`),
    h('Reading the race',
      gallery([
        ['racefilm/yose','Yosemite · Position, lap and Firefly Trail at left, clock and speed at right.'],
        ['racefilm/jotr','Joshua Tree · Watch adds a prompt to take over.'],
        ['races/jotr-catch','A pin reveals the Canopy symbol above the kart.'],
        ['menus/results','Results · The final standings, the next race at Tioga Pass and the option to explore Yosemite.']
      ]),
      'Speed reads in miles per hour. The three boost charges sit with the speedometer. A circuit shows laps, while an open stage shows distance remaining. The route map keeps the next bend in view. A pickup fills the item slot and plays a short cue.'),
    h('Notices in Explore',
      'In free drive the corners hold the place, the bag and the speed. On foot, the driving prompts give way to walking controls. A short message confirms a change of view, a location or a return.',
      columns(media('places/skul-drive','Arrival · The pin is reached.'),media('utah/rooster-roll','Discovery · A new stamp and a personal best.')),
      `The ${link('explore/tricks','Freestyle card')} appears with the jump. Measurements stay for 0.75 seconds after contact. A discovery shows its patch for 3.25 seconds. If several stamps land together, the most specific place gets priority and a small plus count covers the others. The banked score has its own 2.25-second notice.`),
    h('Prompts and sound',
      `Control hints follow the active device. Trip settings include hints, sound and vibration. The ${link('sound/karts','race sounds')} echo changes of position, charge and lap. In Explore, a ${link('sound/environment','radio call or patch cue')} can draw attention to a discovery while the player watches the terrain.`,
      media('menus/settings','Trip settings · Auto gas, sound, control hints, rendering and vibration.')),
    [ui+'Dashboard.swift',ui+'Overlay.swift',ui+'RaceOverlay.swift',ui+'Outings.swift','apple/World/Freestyle.swift']),

  page('interface/controls','Game controllers, keyboard & mouse',
    'The controls screen follows the device in use. Its first sheet covers driving and racing. The second covers Explore and the free camera.',
    gallery([
      ['menus/controls','Controls · Driving and racing.'],
      ['menus/zero-2','Test controller · The 8BitDo Zero 2 layout with its printed letters.'],
      ['menus/zero-2-camera','Controls · Compact camera and exploration shortcuts.']
    ]),
    h('Full-size controllers',
      `The ${link('interface#mac-controls','settings and controls screens')} show each input sheet, the controller tester and the extra auto gas option for split screen.`,
      'Connect over Bluetooth or USB. Open Controls from the desk with Menu, F1 or /. Use either bumper or Tab to change sheets. Test controller shows the sticks, triggers and buttons. Press A there to test vibration on supported hardware.',
      'The tables use Xbox labels. Follow the prompts for your controller. L3 and R3 mean clicking a stick. View can appear as Create, Share, Select or −. Menu can appear as Options, Start or +.',
      `<div class="folds">${fold('At the desk',desk)}${fold('In a race',race,true)}${fold('Explore and free camera',explore)}</div>`),
    h('Pause',
      `Press Menu or Start. In a ${link('interface/screens/race-pause-pro-3','race')} or ${link('interface/screens/visit-pause-pro-3','Explore')}, the highlight starts on Resume. Move up or down with the D-pad or left stick. Press A to choose. B returns from a submenu. On the pause screen, B or Start resumes play. To leave, choose Return to desk.`,
      `Move left or right on ${link('interface/screens/visit-pause-zero-2','Light or Weather')} to change the setting. In Explore, move up once from Resume to reach Explore activities. The left shoulder zooms out and the right shoulder zooms in. On the keyboard use P or Escape to pause, the arrows to move and Return to select.`),
    h('Choosing a controller',
      `Open Controls → Test controller. Tap the D-pad on the controller you want to set up. Open ${link('interface/screens/tester-choose','Choose controller')} with both shoulders together, Tab or a click. Highlight the matching picture and press Start or Return. Automatic restores detection and clears the button match.`,
      gallery([
        ['menus/choose-controller','Choose controller · The checkmark shows the current layout. Yellow marks the choice under the cursor.'],
        ['menus/8bitdo-pro-3','8BitDo Pro 3 · A lights up on the right. R2 shows the trigger reading.'],
        ['menus/match-buttons','Match buttons · A has registered. B is next.']
      ]),
      `An ${link('interface/screens/tester-pro-3','8BitDo Pro 3')} can appear as “Pro Controller” in Switch mode. Select its picture to keep both sticks and use its printed labels. With the standard caps, A is on the right and B is at the bottom. Press each button to check the picture and the live grid.`,
      `If the letters disagree, open ${link('interface/screens/tester-match','Match buttons')} with Select, View or M. Press and release the printed buttons in the order shown. All four take effect together. Start or Escape cancels. During matching, the R key restores the default order for that model.`,
      `A layout follows the controller when ${link('playing-together/split-screen','players swap seats')}. “Layout saved on this Mac” means the choice can be restored on reconnect. When the Mac cannot tell pads apart, “Layout for this connection” means each pad keeps its choice for the current session.`),
    h('8BitDo Zero 2',
      'Start the Zero 2 in Mac mode with A + Start. At the desk, press Start and open Test controller. If the game first shows a PlayStation layout, the lower face button, printed B, can enter the tester. A click works too.',
      'Press L and R together or use Tab. Select the 8BitDo Zero 2 picture and press Start. Check that the printed letters light up. Start or Escape leaves the tester. On a different compact controller with A at the bottom, use D-pad · ABXY. Automatic restores detection.',
      gallery([['menus/zero-2','8BitDo Zero 2 · R and A lit in the tester.'],['menus/zero-2-controls','Driving and racing · The shoulder for drift is R.'],['menus/zero-2-camera','Explore · Either shoulder jumps.']]),
      'The D-pad steers, walks and flies. Up and down also work as pedals. At the desk X opens Explore, Y starts Watch and Select opens Road trips. Hold Select before pressing the second button for a shortcut.',
      table(['Zero 2 input','During play'],[
        ['A / B','Gas / brake and reverse. Select / back in menus.'],
        ['X / Y','Look back / boost while driving.'],
        ['L / R','Item / drift in a race. Either button charges and jumps in Explore.'],
        ['Start / Select','Pause / map.'],
        ['In pause','Choose with the D-pad. A selects and B resumes. In Explore, L and R zoom out and in.'],
        ['Select + A / B','Get in or out / center the view.'],
        ['Select + X','Tap X for the view. Hold X for free camera.'],
        ['Select + Y','Tap Y for the guide or automatic driver. Hold Y for the journal or sites.'],
        ['X + D-pad','Look on foot or in flight. Move the map cursor or pan the map.'],
        ['L / R in flight','Descend / rise. Hold both for speed. Select with X or Y zooms.'],
        ['X / Y in flight','Postcard / pin. A lands and B returns.'],
        ['Select + A / B in Activities','Back to road or trail / undo travel.'],
        ['Select + A / B on the atlas','Find me / fit the whole park.'],
        ['Select + L / R on the trail map','Open the atlas / travel to the cursor.']
      ],'8BitDo Zero 2 and compact controls'),
      columns(media('flight/jotr-compact-drive','Compact driving prompts · Hidden Valley.'),media('flight/jotr-compact-flight','Compact free camera · X and the D-pad look around.'))),
    h('Keyboard, mouse & assists',
      facts([
        ['Menus','Use arrows and Return. In a picker, Escape goes back. At the desk itself Escape quits the game. Hold Fn with F1–F3 if the keys control system functions.'],
        ['Mouse','Scroll on the left of the desk for courses and on the right for drivers. Right-click cycles rival difficulty. In Explore, C frees the view from the drag button. Escape releases the mouse first.'],
        ['Auto gas','Release the brake to accelerate. You still steer, drift and spend items. Each split-screen seat can set this independently.'],
        ['Automatic driver','G or D-pad down hands over steering and item use. Take control again in place.'],
        ['Hints and feedback','Settings controls button hints, sound and vibration. During a race K toggles sound, U toggles vibration and H hides the overlay. An active controller disconnect or a loss of window focus pauses play.']
      ]),
      media('menus/controller','The full-size tester · Waiting for input.')),
    [ui+'GamePad.swift',ui+'Dashboard.swift',ui+'Application.swift','apple/Parkbound/KartControls.swift',manual])
];
