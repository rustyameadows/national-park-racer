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
// At ordinary spawn both heights are +infinity. A remount can cap all five
// probes at the current deck. The callback is
// synchronous. Its context must remain valid until PBExploreDestroy.
typedef double (*PBGround)(void *context, double x, double z,
                           double previousFloor, double reachLimit);

// Optional per-tick clearance for the complete kart and rider. Return the
// maximum lift above wheel support, or infinity when there is no ceiling.
typedef double (*PBHeadroomQuery)(void *context, double x, double z);
// Optional top of a solid under the kart footprint. Used only while moving.
// The side of a solid still blocks wheels that approach below its top.
typedef double (*PBLandingQuery)(void *context, double x, double z, double reachLimit);
// Optional material query sampled at the current supporting height.
typedef int32_t (*PBSurfaceQuery)(void *context, double x, double z, double floorY);

typedef struct {
    double throttle;  // 0...1
    double brake;     // 0...1, hold at rest for reverse
    double steer;     // -1...+1, positive turns right
    int32_t boost;    // held
    int32_t jump;     // held, release to jump
    int32_t jumpPressed; // optional edge for a tap between frames
    int32_t surface;  // 0 soil, 2 wood, 4 shallows, 5 paved, 6 gravel
    int32_t brakeOnly; // opposite pedals park rather than selecting reverse
    int32_t boostPressed, itemPressed; // independent trigger edges and queued taps
} PBInput;

typedef struct {
    double x, y, z; // y is the tire plane including airtime
    double heading, pitch, roll; // positive pitch nose up, positive roll right side up
    double speed, steer, charge, lift, floorY, distance;
    double wheelFL, wheelFR, wheelRL, wheelRR; // sampled support heights
    double verticalSpeed, spinDistance, landing;
    uint64_t ticks;
    int32_t airborne, boosting, blocked, charging;
    double velocityX, velocityZ; // signed park metres per second
    double airAge, jumpPower, gesture, trick; // gesture age is -1 until requested
    int32_t launchNumber, rebounding, rolledOff;
    // Driver presentation only. Neither angle enters the wheel solver.
    double stuntRoll, stuntFlip;
} PBPose;

PBExplore *PBExploreCreate(PBGround ground, void *context);
void PBExploreDestroy(PBExplore *session);
// In-memory checkpoints belong to the same live terrain provider. The caller
// owns each copy and releases it with PBExploreDestroy. Never serialize them.
PBExplore *PBExploreCopy(const PBExplore *session);
int32_t PBExploreRestore(PBExplore *session, const PBExplore *checkpoint);
void PBExploreSetHeadroomQuery(PBExplore *session, PBHeadroomQuery query);
void PBExploreSetLandingQuery(PBExplore *session, PBLandingQuery query);
void PBExploreSetSurfaceQuery(PBExplore *session, PBSurfaceQuery query);
void PBExploreSetWeather(PBExplore *session, double damp, double frost, double grit);
// Returns 0 if the destination is invalid. The previous session then survives.
int32_t PBExploreReset(PBExplore *session, double x, double z, double heading);
// Remount on the same level below overhead roads and bridge decks.
int32_t PBExploreResetBelow(PBExplore *session, double x, double z, double heading, double ceiling);
// Transfer a moving guided kart onto validated wheel supports. Carry only
// longitudinal motion and the odometers, never stale input or airborne state.
int32_t PBExploreHandoff(PBExplore *session, double x, double z, double heading, PBPose guide);
// Visually seat a guided kart on the same five wheel contacts as free
// driving without changing the live solver, its clock or the player's input.
int32_t PBExploreGuidePose(const PBExplore *session, PBPose *guide, double curvature);
void PBExploreRelease(PBExplore *session);
// Park for foot travel or flight without resetting placement or the clock.
// If the kart was airborne, gravity resumes on the next simulation tick.
void PBExploreHalt(PBExplore *session);
PBPose PBExploreStep(PBExplore *session, double seconds, PBInput input);
// Sample controls once as usual. Also copy each completed 120 Hz pose in
// order for scoring. A 100 ms update produces at most 12 completed ticks.
// The final tick count minus the initial one gives the number of samples.
enum { PBExploreMaxTicks = 12 };
PBPose PBExploreTrace(PBExplore *session, double seconds, PBInput input,
                      PBPose *samples, int32_t capacity);
PBPose PBExplorePose(const PBExplore *session);

#ifdef __cplusplus
}
#endif
#endif
