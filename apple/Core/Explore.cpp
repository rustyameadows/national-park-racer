// Explore's first native kart. See explore/{visit,rover,airtime}.gd and
// kart_controls.gd at c3a8f6f. The host supplies a read-only support query.
// The solver owns no files, threads, renderer, or operating-system inputs.
#include "Explore.h"

#include <algorithm>
#include <cmath>
#include <limits>
#include <new>
#include <numbers>

namespace {
constexpr double dt = 1.0 / 120.0;
constexpr double inf = std::numeric_limits<double>::infinity();
constexpr double tau = 2.0 * std::numbers::pi;
// Maple's hub centres in maple.gd, in Explore's park metres.
constexpr double scale = .62 / 1.62;
constexpr double front = .78 * scale, rear = .748 * scale;
constexpr double frontTrack = .590 * scale, rearTrack = .70 * scale;

double smooth(double a, double b, double x) {
    double u = std::clamp((x-a)/(b-a), 0., 1.);
    return u*u*(3-2*u);
}
double approach(double x, double y, double limit) {
    return x + std::clamp(y-x, -limit, limit);
}
double sign(double v) { return (v > 0) - (v < 0); }
double axis(double x, double minimum = 0.) {
    return std::isfinite(x) ? std::clamp(x, minimum, 1.) : 0.;
}

struct Vec {
    double x = 0, z = 0;
    Vec operator+(Vec b) const { return {x+b.x,z+b.z}; }
    Vec operator*(double a) const { return {x*a,z*a}; }
    double dot(Vec b) const { return x*b.x + z*b.z; }
    double length() const { return std::hypot(x,z); }
    Vec right() const { return {-z,x}; }
    Vec rotated(double a) const { return (*this)*std::cos(a) + right()*std::sin(a); }
};
Vec forward(double a) { return {std::sin(a), -std::cos(a)}; }

struct Contacts {
    double center = 0, fl = 0, fr = 0, rl = 0, rr = 0;
    double rise() const { return (fl + fr - rl - rr) / (2*(front+rear)); }
    double camber() const { return (fr-fl+rr-rl) / (2*(frontTrack+rearTrack)); }
};

struct Air {
    double y = 0, vy = 0, peak = 0, age = 0, slopeSpeed = 0, spring = 0;
    double lastPush = -10, lastStep = -10, lastLanding = -10, power = 0;
    double gesture = -1;
    int32_t launchNumber = 0;
    bool active = false, rolledOff = false, rebounding = false;

    bool canJump(double time) const {
        return time-lastPush >= .5 && (!active || (rolledOff && age <= .105));
    }
    void start(double v, bool edge, bool bounce) {
        active = true;
        rolledOff = edge;
        rebounding = bounce;
        peak = y;
        age = spring = 0;
        vy = v;
        if (!bounce) {
            power = 0;
            gesture = -1;
            ++launchNumber;
        }
    }
    // A second press is a rider gesture, never another vertical impulse.
    void salute() {
        if (active && !rebounding && gesture < 0) gesture = age;
    }
    void jump(double time, bool boost, double charge) {
        lastPush = time;
        start((boost ? 5.83 : 5.17) + std::clamp(slopeSpeed*.62,-.58,3.35) + charge*5.48, false, false);
        power = charge;
    }
    void integrate(double time) {
        if (!active && spring > 0 && time-lastLanding >= .058)
            start(spring + std::clamp(slopeSpeed,-5.,8.), false, true);
        if (!active) return;
        age += dt;
        double gravity = 15.8;
        if (vy < 0 && !rebounding) gravity *= 1-.28*smooth(.25,.92,age);
        double endV = std::max(-14., vy-dt*gravity);
        y += .5 * (vy+endV) * dt;
        vy = endV;
        peak = std::max(peak,y);
    }
    // A loss of support must not teleport the kart to the bottom of a drop.
    // Return a nonzero impact only on the primary landing, not spring return.
    double meet(double floor, double rise, double travel, double time, bool stepped) {
        const double rate = travel/dt;
        const double gradeSpeed = std::clamp(rise/dt,-rate,rate);
        if (!active) {
            const bool crest = rate > 2.35 && slopeSpeed-gradeSpeed > 2.1 &&
                (slopeSpeed > 1.15 || gradeSpeed < -2.45);
            if ((rise < -.148 && travel > .00001) ||
                (crest && !stepped && time-lastStep > .09 && time-lastLanding > .092)) {
                start(std::clamp(slopeSpeed,-4.8,5.3),true,false);
                integrate(time);
            } else {
                if (stepped) lastStep = time;
                slopeSpeed = std::lerp(slopeSpeed,stepped ? 0. : gradeSpeed,1-std::exp(-dt*24));
                vy = slopeSpeed;
                y = floor;
                return 0;
            }
        }
        if (rebounding && y-floor > .24) {
            rebounding = false;
            rolledOff = true;
            vy = std::min(vy,3.75);
        }
        if (y > floor+.00001) return 0;
        y = floor;
        active = rolledOff = false;
        const double closing = std::max(0.,gradeSpeed-vy);
        double force = 0;
        if (!rebounding && (age > .09 || closing > 3)) {
            lastLanding = time;
            force = std::clamp((closing-.78)*.098,.10,1.);
            if (closing > 7.65 && peak-y > 1.56)
                spring = std::clamp((closing-5.9)*.45,1.14,2.32);
        }
        rebounding = false;
        vy = slopeSpeed = std::clamp(gradeSpeed,-5.,4.);
        lastStep = time;
        return force;
    }
};

enum Held : unsigned { Gas=1, Brake=2, Left=4, Right=8, Boost=16, Jump=32 };
struct Intent {
    double drive, steer;
    bool fast, park;
    int surface;
};
} // namespace

struct PBExplore {
    PBGround ground;
    void *context;
    PBSurfaceQuery surfaceQuery = nullptr;
    PBHeadroomQuery headroomQuery = nullptr;
    PBLandingQuery landingQuery = nullptr;
    double traction = 1;
    int32_t material = 0;
    double untilSurface = 0;
    bool ready = false;
    PBPose pose{};
    Contacts contact{};
    Air air{};
    Vec velocity{};
    double residual = 0, reverseTime = 0, boostTime = 0, chargeTime = 0;
    double launch = -1, grade = 0, spinRate = 0, blockedFor = 0, launchSpeed = 0;
    unsigned held = 0, locked = 0;

    double time() const { return static_cast<double>(pose.ticks)*dt; }

    // All five samples belong to a single motion proposal. Do not partially
    // publish a new floor if a wheel would roll onto unavailable terrain.
    bool probe(Vec p, double heading, double limit, Contacts &out) const {
        const Vec f = forward(heading), r = f.right();
        auto read = [&](Vec at, double old, double cap, double &dest) {
            dest = ground(context,at.x,at.z,ready ? old : inf,cap);
            return std::isfinite(dest) && dest <= cap+1e-8;
        };
        if (!read(p,contact.center,limit,out.center)) return false;
        auto wheel = [&](double along, double across, double old, double &dest) {
            // On a bank the uphill wheel may already sit above the centre.
            double cap = ready ? std::max(limit,old+.144) : limit;
            return read(p+f*along+r*across,old,cap,dest);
        };
        return wheel(front,-frontTrack,contact.fl,out.fl) &&
               wheel(front, frontTrack,contact.fr,out.fr) &&
               wheel(-rear,-rearTrack,contact.rl,out.rl) &&
               wheel(-rear, rearTrack,contact.rr,out.rr);
    }

    void publish(bool snap = false) {
        pose.y = air.y;
        pose.floorY = contact.center;
        pose.wheelFL = contact.fl;
        pose.wheelFR = contact.fr;
        pose.wheelRL = contact.rl;
        pose.wheelRR = contact.rr;
        pose.airborne = air.active;
        pose.verticalSpeed = air.vy;
        pose.lift = std::max(0.,air.y-contact.center);
        pose.velocityX = velocity.x;
        pose.velocityZ = velocity.z;
        pose.airAge = air.active ? air.age : 0;
        pose.jumpPower = air.power;
        pose.rolledOff = air.rolledOff;
        pose.rebounding = air.rebounding;
        pose.launchNumber = air.launchNumber;
        pose.gesture = -1;
        pose.trick = 0;
        if (air.active && !air.rebounding && air.gesture >= 0) {
            pose.gesture = air.age-air.gesture;
            // rider.gd's attack, hold and landing brace. The visual salute
            // is independent of the airborne body's orientation and velocity.
            const double wind = smooth(0,.21,air.age);
            const double fall = wind*smooth(1.45,7.2,-air.vy);
            const double brace = fall*(1-smooth(.05,1.4,pose.lift));
            pose.trick = smooth(0,.096,pose.gesture)*(1-smooth(.35,.62,pose.gesture))*(1-brace);
        }
        double pitch, roll;
        if (air.active) {
            pitch = std::clamp(std::atan2(air.vy,std::max(6.,std::abs(pose.speed)))*.41,-.41,.29);
            roll = -pose.steer*.129*std::min(1.,std::abs(pose.speed)*.17);
        } else {
            pitch = std::clamp(std::atan(contact.rise()),-.72,.72);
            roll = std::clamp(std::atan(contact.camber()),-.72,.72);
        }
        double blend = snap ? 1 : 1-std::exp(-dt*(air.active ? 10 : 22));
        pose.pitch = std::lerp(pose.pitch,pitch,blend);
        pose.roll = std::lerp(pose.roll,roll,blend);
    }

    void cancelJump() {
        pose.charging = 0;
        pose.charge = chargeTime = 0;
        launch = -1;
    }

    // visit.gd processes the two pedals, charge and gear detent once per
    // input sample. A launch is latched even if that sample has no tick.
    Intent sample(double elapsed, PBInput input) {
        double gas = axis(input.throttle), brake = axis(input.brake), rack = axis(input.steer,-1);
        unsigned raw = (gas > 0 ? Gas : 0u) | (brake > 0 ? Brake : 0u) |
            (rack < 0 ? Left : rack > 0 ? Right : 0u) |
            (input.boost ? Boost : 0u) | (input.jump ? Jump : 0u);
        const unsigned oldLocks = locked;
        locked &= raw;
        const unsigned active = raw & ~locked;
        const unsigned pressed = active & ~held;
        held = raw;
        if (!(active & Gas)) gas = 0;
        if (!(active & Brake)) brake = 0;
        if (!(active & (Left|Right))) rack = 0;
        const bool boosting = active & Boost;
        double move = brake > 0 ? -brake : (boosting ? 1 : gas);
        boostTime = std::max(0.,boostTime-elapsed);
        if (((pressed & Boost) || input.boostPressed) && (move > 0 || pose.speed > .5)) boostTime = 1.38;
        if (move < 0 || (move <= 0 && pose.speed <= .5)) boostTime = 0;
        pose.boosting = move > 0 && (boosting || boostTime > 0);
        if (move < 0) {
            cancelJump();
        } else {
            const bool edge = (pressed & Jump) || (input.jumpPressed && !(oldLocks & Jump));
            if (edge && !pose.charging) {
                if (air.active && !air.canJump(time())) air.salute();
                else pose.charging = 1;
            }
            if (pose.charging) {
                // A held charge survives the short hop off a shoulder or
                // a lava seam. Releasing in flight still uses the ordinary
                // launch window. Never queue a jump for a future landing.
                const bool ripple = (active & Jump) && (air.rolledOff || air.rebounding) &&
                                    air.age < .26 && air.y-contact.center < .40;
                if (air.active && !air.canJump(time()) && !ripple) cancelJump();
                else if (active & Jump) {
                    chargeTime = std::min(.82,chargeTime+elapsed);
                    pose.charge = smooth(.16,.82,chargeTime);
                } else {
                    launch = pose.charge;
                    pose.charging = 0;
                    pose.charge = chargeTime = 0;
                }
            }
        }
        const bool brakeOnly = input.brakeOnly || gas > 0 || boosting;
        const bool canReverse = !brakeOnly && move < -.05 && pose.speed <= .12;
        if (!canReverse) reverseTime = 0;
        else reverseTime += elapsed;
        const bool reverse = canReverse && (pose.speed < -.02 || reverseTime >= .22);
        const bool park = move < 0 && pose.speed <= .12 && !reverse;
        return {park ? 0. : move,rack,pose.boosting != 0,park,input.surface};
    }

    void drive(Intent in, double pace) {
        const Vec f = forward(pose.heading);
        double side = velocity.dot(f.right());
        const bool slide = pose.charging && chargeTime > .16 && in.drive > .05 &&
            std::abs(pose.steer) > .57 && pace > 4;
        const bool reverse = in.drive*pace < -.13;
        const bool brake = in.park || reverse;
        double maxSpeed = in.fast ? 15.6 : 9.4;
        double grip = traction;
        switch (in.surface) {
            case 0: maxSpeed *= .84; grip *= .85; break;
            case 2: maxSpeed *= .88; break;
            case 4: maxSpeed *= .50; grip *= .64; break;
            case 5: maxSpeed *= 1.20; break;
            case 6: maxSpeed *= 1.05; grip *= .91; break;
        }
        double target = in.drive * (in.drive > 0 ? maxSpeed : 4.9);
        double accel = in.fast && in.drive > 0 ? std::lerp(21.,9.6,smooth(.10,.48,std::abs(in.steer))) : 7.5;
        if (slide) { target *= .84; accel = 6; }
        else if (in.park) { target = 0; accel = 28; }
        else if (reverse) accel = 13.5;
        else if (std::abs(in.drive)<.015) accel = 5.3;
        else if (std::abs(pace)>std::abs(target)) accel = 5.8;
        target *= 1-.45*std::clamp(grade*sign(in.drive),-.45,.72);
        const Vec downhill = f*(-contact.rise()) + f.right()*(-contact.camber());
        const double slope = downhill.length(), loose = smooth(.72,1.16,slope);
        const double climb = std::max(0.,-f.dot(downhill)*sign(in.drive)/std::max(1e-10,slope));
        if (!in.park) accel *= 1-loose*(.53+.42*climb);
        if (brake) accel *= traction;
        pace = approach(pace,target,dt*accel*(.7+grip*.3));
        double rack = std::lerp(.71,.152,smooth(.2,11.,std::abs(pace)));
        double yaw = pose.steer*std::clamp(rack*pace,-2.10,2.10);
        if (blockedFor>0 && std::abs(pace)<1.5 && std::abs(in.drive)>.18 && !slide)
            yaw = pose.steer*sign(in.drive)*std::max(std::abs(pace)*rack,std::abs(in.drive)*1.26);
        if (slide || in.park) yaw *= 1.23;
        pose.heading = std::remainder(pose.heading+yaw*dt,tau);
        const Vec next = forward(pose.heading);
        side -= yaw*dt*pace;
        double lateral = slide ? 3.6 : (in.park ? std::lerp(16.,8.,smooth(0,2.4,std::abs(pace))) : 13.8);
        if (!brake && time()-air.lastLanding < .34 && std::abs(side)>1.05) lateral = std::min(lateral,4.65);
        side *= std::exp(-dt*grip*lateral*(1-loose*.88));
        if (in.park && std::abs(pace)<.035 && std::abs(side)<.23) side = 0;
        velocity = next*pace + next.right()*side;
        if (loose > 0) {
            velocity = velocity + downhill*(dt*loose*13.6/std::hypot(1.,slope));
            if (velocity.length()>20) velocity = velocity*(20/velocity.length());
        }
    }

    void tick(Intent in) {
        ++pose.ticks;
        if (surfaceQuery) {
            // Match rover.gd's 62 ms refresh and refresh again on landing.
            untilSurface -= dt;
            if (untilSurface <= 0) {
                material = surfaceQuery(context,pose.x,pose.z,contact.center);
                untilSurface = .062;
            }
            in.surface = material;
        }
        pose.landing = approach(pose.landing,0,dt*4.6);
        blockedFor = std::max(0.,blockedFor-dt);
        pose.steer = approach(pose.steer,in.steer,dt*(std::abs(in.steer)<std::abs(pose.steer) ? 6.4 : 4.6));
        const Vec before = forward(pose.heading);
        const double pace = velocity.dot(before);
        const double oldY = air.y;
        if (launch >= 0 && air.canJump(time())) {
            const bool fast = in.fast && in.drive > .05;
            air.jump(time(),fast,launch);
            if (in.drive > .05) {
                launchSpeed = std::max(pace,(fast ? 5.6 : 3.52)+2.65*launch);
                if (fast) launchSpeed = std::min(19.5,launchSpeed+1.5);
                velocity = velocity + before*(launchSpeed-pace);
            }
        }
        launch = -1;
        air.integrate(time());
        if (air.active) {
            double turn = pose.steer*dt*(.75+.44*smooth(1,9,std::abs(pace)));
            pose.heading = std::remainder(pose.heading+turn,tau);
            bool slow = in.drive < -.05 || (in.park && air.age > .15);
            velocity = velocity.rotated(turn*.47)*std::exp(-dt*(slow ? .98 : .068));
            if (time()-air.lastPush < .215+.48*air.power && in.drive>.05 && blockedFor>0) {
                Vec f = forward(pose.heading);
                velocity = velocity + f*std::max(0.,std::min(launchSpeed,4.15+2.05*air.power)-velocity.dot(f));
            }
        } else drive(in,pace);

        // Permit a descending wheel to land on any support crossed during
        // the sweep. The upper face of a high wall is not a new floor.
        const double limit = air.active ? std::max(oldY,air.y)+.046 :
            air.y+.144+.101*smooth(.45,7.,velocity.length());
        Vec delta = velocity*dt;
        Vec origin{pose.x,pose.z};
        Contacts next;
        pose.blocked = 0;
        if (!probe(origin+delta,pose.heading,limit,next)) {
            pose.blocked = 1;
            blockedFor = .58;
            // Preserve the tangential component when glancing off an edge.
            Vec slide = std::abs(delta.x) > std::abs(delta.z) ? Vec{delta.x,0} : Vec{0,delta.z};
            Vec other{delta.x-slide.x,delta.z-slide.z};
            if (slide.length()>0 && probe(origin+slide,pose.heading,limit,next)) delta = slide;
            else if (other.length()>0 && probe(origin+other,pose.heading,limit,next)) delta = other;
            else { delta = {}; next = contact; }
            velocity = delta*(1/dt);
        }
        // A jump can clear the side of a solid and descend onto its top.
        // Catch that crossing even on the tick a lateral probe is rejected.
        // Keep the top as support until the chassis rolls off its edge.
        if (landingQuery) {
            const double top = landingQuery(context,origin.x+delta.x,origin.z+delta.z,limit);
            if (top > next.center && top <= limit && ((air.active && air.vy <= 0) || top <= contact.center)) {
                next.center = top;
                next.fl = std::max(top,next.fl); next.fr = std::max(top,next.fr);
                next.rl = std::max(top,next.rl); next.rr = std::max(top,next.rr);
            }
        }
        const double rise = next.center-contact.center;
        const double travel = delta.length();
        const double along = delta.dot(forward(pose.heading));
        const bool stepped = rise > .007 && rise > 1.35*travel;
        // Use the solver clock so a charged hop cannot pass through a
        // low opening between frames. Keep steering, momentum and landing
        // detection intact. There is no callback on unrestricted courses.
        if (air.active && headroomQuery) {
            const double room = headroomQuery(context, pose.x+delta.x, pose.z+delta.z);
            if (std::isfinite(room) && air.y > next.center+room) {
                air.y = next.center+std::max(0.,room);
                air.vy = std::min(air.vy, rise/dt);
            }
        }
        double impact = air.meet(next.center,rise,travel,time(),stepped);
        contact = next;
        pose.x += delta.x;
        pose.z += delta.z;
        pose.distance += travel;
        grade = travel > .000001 && !air.active ?
            std::lerp(grade,std::clamp(rise/std::max(.0001,travel)*sign(along),-1.,1.),.08) : 0;
        if (impact>0) {
            if (surfaceQuery) material = surfaceQuery(context,pose.x,pose.z,contact.center);
            pose.landing = impact;
            velocity = velocity*(1-.13*impact*impact);
        }
        if (air.active) spinRate = std::lerp(spinRate,in.drive*std::max(std::abs(spinRate),7.),1-std::exp(-dt*1.6));
        else spinRate = along/dt;
        pose.spinDistance += spinRate*dt;
        pose.speed = velocity.dot(forward(pose.heading));
        publish();
    }
};

PBExplore *PBExploreCreate(PBGround ground, void *context) {
    return ground ? new (std::nothrow) PBExplore{ground,context} : nullptr;
}
void PBExploreDestroy(PBExplore *session) { delete session; }

PBExplore *PBExploreCopy(const PBExplore *session) {
    return session && session->ready ? new (std::nothrow) PBExplore(*session) : nullptr;
}

int32_t PBExploreRestore(PBExplore *session, const PBExplore *checkpoint) {
    if (!session || !checkpoint || !checkpoint->ready ||
        session->context != checkpoint->context || session->ground != checkpoint->ground ||
        session->headroomQuery != checkpoint->headroomQuery ||
        session->landingQuery != checkpoint->landingQuery ||
        session->surfaceQuery != checkpoint->surfaceQuery) return 0;
    // Include contacts, held edges, partial fixed tick, air spring, launch
    // envelope and surface latch. Restoring a pose alone loses all of these.
    *session = *checkpoint;
    return 1;
}

void PBExploreSetHeadroomQuery(PBExplore *s, PBHeadroomQuery query) {
    if (s) s->headroomQuery = query;
}
void PBExploreSetLandingQuery(PBExplore *s, PBLandingQuery query) {
    if (s) s->landingQuery = query;
}
void PBExploreSetSurfaceQuery(PBExplore *s, PBSurfaceQuery query) {
    if (!s) return;
    s->surfaceQuery = query;
    s->untilSurface = 0;
}

void PBExploreSetWeather(PBExplore *s, double damp, double frost, double grit) {
    if (!s) return;
    s->traction = 1.-.16*axis(damp)-.31*axis(frost)-.06*axis(grit);
}

int32_t PBExploreReset(PBExplore *s, double x, double z, double heading) {
    return PBExploreResetBelow(s,x,z,heading,inf);
}

int32_t PBExploreResetBelow(PBExplore *s, double x, double z, double heading, double ceiling) {
    if (std::isnan(ceiling) || ceiling == -inf) return 0;
    if (!s || !std::isfinite(x) || !std::isfinite(z) || !std::isfinite(heading)) return 0;
    PBExplore fresh{s->ground,s->context};
    fresh.surfaceQuery = s->surfaceQuery;
    fresh.headroomQuery = s->headroomQuery;
    fresh.landingQuery = s->landingQuery;
    fresh.traction = s->traction;
    fresh.pose.x = x;
    fresh.pose.z = z;
    fresh.pose.heading = std::remainder(heading,tau);
    if (!fresh.probe({x,z},fresh.pose.heading,ceiling,fresh.contact)) return 0;
    fresh.air.peak = fresh.air.y = fresh.contact.center;
    fresh.ready = true;
    fresh.publish(true);
    *s = fresh;
    return 1;
}

int32_t PBExploreHandoff(PBExplore *s, double x, double z, double heading, PBPose guide) {
    if (!std::isfinite(guide.speed) || !std::isfinite(guide.spinDistance) ||
        !std::isfinite(guide.distance) || !PBExploreResetBelow(s,x,z,heading,guide.floorY+.52)) return 0;
    s->pose.ticks = guide.ticks;
    s->pose.distance = guide.distance;
    s->pose.spinDistance = guide.spinDistance;
    s->pose.speed = s->spinRate = std::clamp(guide.speed,0.,20.);
    s->velocity = forward(s->pose.heading)*s->pose.speed;
    s->publish(true);
    return 1;
}

int32_t PBExploreGuidePose(const PBExplore *s, PBPose *guide, double curvature) {
    if (!s || !guide || !std::isfinite(curvature)) return 0;
    PBExplore preview{s->ground,s->context};
    if (!PBExploreHandoff(&preview,guide->x,guide->z,guide->heading,*guide)) return 0;
    // A bicycle model supplies the front tire angle. Park.metal turns the
    // wheels by 0.328 rad at full lock before the inner/outer adjustment.
    preview.pose.steer = std::clamp(std::atan((front+rear)*curvature)/.328,-1.,1.);
    *guide = preview.pose;
    return 1;
}

void PBExploreRelease(PBExplore *s) {
    if (!s) return;
    s->locked = s->held;
    s->reverseTime = s->boostTime = s->residual = 0;
    s->pose.boosting = 0;
    s->cancelJump();
}

void PBExploreHalt(PBExplore *s) {
    if (!s || !s->ready) return;
    PBExploreRelease(s);
    s->velocity = {};
    s->pose.speed = s->pose.steer = s->pose.landing = 0;
    s->pose.blocked = 0;
    s->grade = s->spinRate = s->blockedFor = s->launchSpeed = s->untilSurface = 0;
    if (!s->air.active) {
        s->air = {};
        s->air.peak = s->air.y = s->contact.center;
    }
    s->publish(true);
}

PBPose PBExploreStep(PBExplore *s, double seconds, PBInput input) {
    return PBExploreTrace(s,seconds,input,nullptr,0);
}
PBPose PBExploreTrace(PBExplore *s, double seconds, PBInput input, PBPose *samples, int32_t capacity) {
    if (!s || !s->ready || !std::isfinite(seconds) || seconds < 0) return PBExplorePose(s);
    // visit.gd's 100 ms live cap precedes rover.gd's 125 ms accumulator.
    double elapsed = std::min(.1,seconds);
    Intent intent = s->sample(elapsed,input);
    s->residual += elapsed;
    while (s->residual >= dt-1e-12) {
        s->residual -= dt;
        s->tick(intent);
        if (samples && capacity > 0) {
            *samples++ = s->pose;
            --capacity;
        }
    }
    return s->pose;
}
PBPose PBExplorePose(const PBExplore *s) { return s ? s->pose : PBPose{}; }
