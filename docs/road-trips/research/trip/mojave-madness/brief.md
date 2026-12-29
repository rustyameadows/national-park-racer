# Mojave Madness · four race clocks

[Route 01 in the local book](http://127.0.0.1:4178/world/trips/mojave-madness/) · [Catalog](../../../catalog.json) · [Joshua Tree field archive](../../../../../geography/README.md) · [Mojave field archive](../../../../../geography/fieldwork/mojave/README.md)

Begin at Joshua Tree National Park for the full run. Start any later race to time a shorter sequence. Each result offers the next start. The clock excludes the map, travel, loading and any time spent waiting for a second player. The solo result also offers a local Explore departure. Entering Explore leaves the sequence. A retry replaces that stop’s time and a separate start at Artists Drive remains a single stage.

| Stop | Game entry | Change of scene |
| --- | --- | --- |
| Joshua Tree National Park | JOTR · Hidden Valley | Three laps between granite boulders. The next card leaves the trees for an open lava field. |
| Mojave Trails National Monument | AMBO · The Crater | From Route 66 toward the cinder cone. The clock stops on the local stage. |
| Mojave National Preserve | KELS · The Dunes | Pale sand takes the place of basalt. The shorter stage makes a break before the long finish. |
| Death Valley National Park | ARTD · Artists Drive | The final road bends through bands of color. The finish shows a separate cumulative time for each driver. |

The design brief describes a short Amboy lap. The game uses an open stage here. The choice of lighting stays with the player. These are independent course scenes connected by their arrival cards. The trip adds no audio recording or real-world driving directions.

## Repeat the run

```sh
apple/Tests/RoadTripTests.sh
app=apple/.build/DerivedData/Build/Products/Release/Parkbound.app
out="$(mktemp -d)"
"$app/Contents/MacOS/Parkbound" --menu-smoke "$out" --mojave --4k
PARKBOUND_MENUS="$out" REFRESH=mojave node game-guide/tools/export.mjs menus
```

The D-pad check uses a compact controller snapshot. The second test drives all four routes in simulation, checks Next and Explore through the game controller inputs, compares the two clocks to each leg, retries results and checks an independent last race. Inspect the 3840 × 2160 arrival and result screens.
