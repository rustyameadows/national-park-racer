#ifndef PARKBOUND_EXPLORE_H
#define PARKBOUND_EXPLORE_H
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// All positions are in park metres (+X east, +Y up, +Z south). Heading
// zero faces north (-Z), positive turns right. All angles are radians.
typedef struct PBExplore PBExplore;

// Return the reachable support under (x,z). A height above reachLimit
// blocks movement, as does a non-finite result for an unavailable page.
// At spawn previousFloor and reachLimit are +infinity. The callback is
// synchronous. Its context must remain valid until PBExploreDestroy.
typedef double (*PBGround)(void *context, double x, double z,
                           double previousFloor, double reachLimit);

// Optional material query. It uses the same context as PBGround and is
// sampled on the simulation clock, not at the display refresh rate.
typedef int32_t (*PBSurfaceQuery)(void *context, double x, double z);

typedef struct {
    double throttle;  // 0...1
    double brake;     // 0...1, hold at rest for reverse
    double steer;     // -1...+1, positive turns right
    int32_t boost;    // held
    int32_t jump;     // held, release to jump
    int32_t jumpPressed; // optional edge for a tap between frames
    int32_t surface;  // 0 soil, 2 wood, 4 shallows, 5 paved, 6 gravel
} PBInput;

typedef struct {
    double x, y, z; // y is the tire plane including airtime
    double heading, pitch, roll; // positive pitch nose up, positive roll right side up
    double speed, steer, charge, lift, floorY, distance;
    double wheelFL, wheelFR, wheelRL, wheelRR; // sampled support heights
    double verticalSpeed, spinDistance, landing;
    uint64_t ticks;
    int32_t airborne, boosting, blocked, charging;
} PBPose;

PBExplore *PBExploreCreate(PBGround ground, void *context);
void PBExploreDestroy(PBExplore *session);
void PBExploreSetSurfaceQuery(PBExplore *session, PBSurfaceQuery query);
void PBExploreSetWeather(PBExplore *session, double damp, double frost, double grit);
// Returns 0 if the destination is invalid. The previous session then survives.
int32_t PBExploreReset(PBExplore *session, double x, double z, double heading);
void PBExploreRelease(PBExplore *session);
PBPose PBExploreStep(PBExplore *session, double seconds, PBInput input);
PBPose PBExplorePose(const PBExplore *session);

#ifdef __cplusplus
}
#endif
#endif
