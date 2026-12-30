// Standalone test harness. Run from apple/ with the native C++ core only.
#include "../Core/Explore.h"
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <limits>
#include <numbers>

namespace {
constexpr double dt = 1./120;
void check(bool state, const char *name) {
    if (!state) {
        std::fprintf(stderr,"FAIL: %s\n",name);
        std::exit(1);
    }
}
bool near(double x, double y, double tolerance = 1e-8) {
    return std::abs(x-y) < tolerance;
}
struct Terrain {
    double east = 0, north = 0, step = 0;
    bool unavailable = false;
    int calls = 0;
    double read(double x, double z) const {
        if (unavailable && z < -1) return std::numeric_limits<double>::quiet_NaN();
        return east*x - north*z + (z < -1 ? step : 0);
    }
};
double ground(void *ctx, double x, double z, double previous, double cap) {
    auto &t = *static_cast<Terrain *>(ctx);
    ++t.calls;
    check(!std::isnan(previous) && !std::isnan(cap),"support query has valid limits");
    return t.read(x,z);
}
struct Session {
    Terrain t;
    PBExplore *s = PBExploreCreate(ground,&t);
    Session() { reset(); }
    Session(const Session &) = delete;
    Session &operator=(const Session &) = delete;
    ~Session() { PBExploreDestroy(s); }
    void reset(double x = 0, double z = 0, double heading = 0) {
        check(PBExploreReset(s,x,z,heading),"valid reset");
    }
    PBPose run(int count, PBInput in = {}, double frame = dt) {
        PBPose p = PBExplorePose(s);
        for (int i=0;i<count;++i) p = PBExploreStep(s,frame,in);
        return p;
    }
};
void cadence() {
    Session a;
    check(a.t.calls==5,"centre and four distinct wheel probes at spawn");
    check(a.run(1,{},.15).ticks==12,"150 ms hitch is capped to 100 ms of gameplay");
    check(a.run(1,{},dt*.35).ticks==12 && a.run(1,{},dt*.65).ticks==13,"retain substep remainder");
    check(a.run(1,{},NAN).ticks==13 && a.run(1,{},-1).ticks==13,"ignore invalid time");
    PBPose reference{};
    for (int hz : {30,60,120,240}) {
        a.reset(10323.76,1783.71,2.157);
        PBInput in{};
        in.throttle = 1;
        in.surface = 5;
        in.steer = .37;
        a.run(hz,in,1./hz);
        in.steer = -.2;
        in.jump = 1;
        a.run(hz/2,in,1./hz);
        in.jump = 0;
        PBPose p = a.run(2*hz,in,1./hz);
        check(p.ticks == 420,"3.5 s gives 420 ticks");
        if (hz==30) reference = p;
        check(near(p.x,reference.x) && near(p.z,reference.z) && near(p.speed,reference.speed) &&
              near(p.heading,reference.heading) && near(p.y,reference.y),
              "timed turn and jump replay at 30/60/120/240 Hz");
    }
}
void jumpAndLanding() {
    Session a;
    for (int hz : {30,60,120,240}) {
        double previous = 0;
        for (double hold : {.1,.5,1.}) {
            a.reset();
            PBInput in{};
            in.jump = 1;
            PBPose p = a.run(int(std::round(hold*hz)),in,1./hz);
            check(p.charging && !p.airborne && !p.lift,"launch waits for release");
            double peak = 0;
            in.jump = 0;
            for (int i=0;i<2*hz;++i) {
                in.jumpPressed = i==hz/5;
                p = a.run(1,in,1./hz);
                peak = std::max(peak,p.lift);
            }
            check(!p.airborne && !p.charging && !p.lift && !p.distance,"stationary jump settles in place");
            check(peak>previous,"height increases with charge");
            if (hold==.1) check(near(peak,.846,.012),"tap apex matches tests/explore_air.gd");
            if (hold==1.) check(near(peak,3.59,.018),"charged apex matches tests/explore_air.gd");
            previous = peak;
        }
    }
    a.reset();
    PBInput tap{};
    tap.jumpPressed = 1;
    check(!a.run(1,tap,dt*.35).airborne,"short tap before physics step");
    check(a.run(1,{},dt*.65).airborne,"short tap survives until next tick");
    PBExploreRelease(a.s);
    check(a.run(1).airborne,"release preserves gravity");
    check(!a.run(180).airborne,"airborne release settles");
    a.reset();
    PBInput in{};
    in.jump = 1;
    a.run(100,in);
    PBPose p = a.run(1,{},.150);
    check(p.ticks==112 && p.airborne && p.lift>.9 && p.lift<1.01,"charged release over a stalled frame");
}
void crossShoulder() {
    for (int hz : {30,60,120}) {
        Session s;
        s.t.step = -.19;
        s.reset();
        PBInput run{};
        run.throttle = 1;
        run.boost = run.jump = 1;
        bool lifted=false;
        for (int i=0;i<hz;++i) {
            PBPose p=s.run(1,run,1./hz);
            lifted |= p.rolledOff && p.airborne;
            check(p.charging,"held charge across the lip");
        }
        run.jump=0;
        auto p=s.run(1,run,1./hz);
        check(lifted && p.airborne && !p.rolledOff && p.jumpPower>.99,"launch on open ground");
        s.t.step = -3;
        s.reset();
        run.jump=1;
        p=s.run(hz/2,run,1./hz);
        check(p.airborne && !p.charging,"long fall still cancels charge");
        run.jump=0;
        check(!s.run(hz,run,1./hz).airborne,"no delayed jump from a drop");
    }
}
void driving() {
    Session a;
    PBInput in{};
    in.throttle = 1;
    in.surface = 5;
    PBPose p = a.run(240,in);
    check(near(p.speed,9.4*1.20) && p.z<0 && !p.x,"northward paved speed");
    in.steer = 1;
    p = a.run(36,in);
    check(p.heading>0 && p.x>0,"positive steering turns east");
    in.steer = 0;
    in.boost = 1;
    p = a.run(180,in);
    check(p.boosting && near(p.speed,15.6*1.2,.02),"held boost");
    in.brake = 1;
    p = a.run(300,in);
    check(!p.boosting && std::abs(p.speed)<.01,"brake wins and holds both pedals at rest");
    in.throttle = 0;
    in.boost = 0;
    check(std::abs(a.run(20,in).speed)<.01,"stop detent before reverse");
    check(a.run(120,in).speed < -4,"continued brake selects reverse");
    a.reset();
    in = {};
    in.jump = in.boost = 1;
    in.throttle = 1;
    a.run(60,in);
    PBExploreRelease(a.s);
    p = a.run(240,in);
    check(!p.boosting && !p.charging && !p.airborne && std::abs(p.speed)<.01,"no held inputs after focus loss");
    a.run(1);
    check(a.run(1,in).boosting,"neutral rearms throttle");
    a.reset(50000,50000);
    p = a.run(1,in);
    check(p.z < 50000 && !p.blocked,"first small displacement at 50 km");
}
void landOnSolid() {
    Session a;
    // Land on a raised solid and fall off the far edge. The query can
    // offer a top only once the underside is high enough to clear it.
    PBExploreSetLandingQuery(a.s,[](void *, double, double z, double cap) {
        return std::abs(z) < .7 && cap >= 1.35 ? 1.35 : -std::numeric_limits<double>::infinity();
    });
    a.reset();
    check(a.run(1).floorY==0,"ordinary start stays on terrain");
    PBInput in{};
    in.jump = 1;
    a.run(120,in);
    PBPose p = a.run(240);
    check(near(p.y,1.35) && !p.airborne && near(p.floorY,p.wheelFL),"land above the solid");
    PBExplore *checkpoint=PBExploreCopy(a.s);
    in.jump=0; in.throttle=1;
    bool left=false;
    for (int i=0;i<220;++i) {
        p=a.run(1,in);
        left |= p.airborne && p.y>1 && p.floorY==0;
    }
    check(left && !p.airborne && near(p.y,0) && p.z<-2,"roll clear of the solid");
    check(PBExploreRestore(a.s,checkpoint) && near(a.run(2).y,1.35),"rewind to solid");
    PBExploreSetLandingQuery(a.s,nullptr);
    check(!PBExploreRestore(a.s,checkpoint),"reject a different support provider");
    PBExploreDestroy(checkpoint);
}
void support() {
    Session a;
    a.t.east = .19;
    a.t.north = .28;
    a.reset();
    PBPose p = PBExplorePose(a.s);
    check(near(p.pitch,std::atan(.28)) && near(p.roll,std::atan(.19)),"slope at both axles");
    check(p.wheelFL<p.wheelFR && p.wheelRL<p.wheelRR && p.wheelFL>p.wheelRL,"wheel contact orientation");
    a.reset(0,0,std::numbers::pi/2);
    p = PBExplorePose(a.s);
    check(near(p.pitch,std::atan(.19)) && near(p.roll,-std::atan(.28)),"rotated wheel axes");
    a.t = {};
    a.t.unavailable = true;
    a.reset();
    PBInput in{};
    in.throttle = 1;
    p = a.run(120,in);
    check(p.blocked && p.z > -1 && p.z < -.6 && p.speed==0,"hold last valid wheel support at missing page");
    check(!PBExploreReset(a.s,0,-2,0) && PBExplorePose(a.s).z==p.z,"invalid teleport leaves previous pose intact");
    a.t.unavailable = false;
    check(a.run(100,in).z < -1,"drive on after page becomes available");
    a.t.step = .65;
    a.reset();
    p = a.run(120,in);
    check(p.blocked && p.y==0,"cannot drive straight up a wall");
    in.jumpPressed = 1;
    a.run(1,in);
    in.jumpPressed = 0;
    p = a.run(180,in);
    check(p.z < -2 && near(p.y,.65) && !p.airborne,"hop clears a low ledge and lands on top");
    a.t.step = -2;
    a.reset();
    bool fell = false;
    for (int i=0;i<240;++i) {
        p = a.run(1,in);
        fell |= p.airborne && p.floorY==-2 && p.y>-1;
    }
    check(fell && near(p.y,-2) && !p.airborne,"fall without snapping to ground");
}
} // namespace
int main() {
    check(!PBExploreCreate(nullptr,nullptr),"missing terrain is rejected");
    cadence();
    jumpAndLanding();
    crossShoulder();
    driving();
    landOnSolid();
    support();
    std::puts("PASS Explore: fixed ticks, timed replays, jump heights, braking, steering, input release, wheel support and ledges");
}
