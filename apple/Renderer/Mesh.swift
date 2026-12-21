import simd

// Mirror the Metal alignment. Position, normal, RGBA and part start at
// byte offsets 0, 16, 32 and 48. A negative part is attached to the body.
struct MeshVertex: Sendable {
    var position: SIMD3<Float>
    var normal: SIMD3<Float>
    var color: SIMD4<Float>
    var part: Float = -1
    var rootHeight: Float = 0 // signed height in the source plant or pebble
    var uv: SIMD2<Float> = .zero
}

struct SceneMesh: Sendable {
    var vertices: [MeshVertex] = []
    var indices: [UInt32] = []
    var glass: [UInt32] = []
    var hubs: [SIMD3<Float>] = []
    var patches: [MeshPatch] = []
}

typealias V3 = SIMD3<Float>
typealias V4 = SIMD4<Float>
typealias Matrix = simd_float4x4

func translation(_ v: V3) -> Matrix {
    var matrix = matrix_identity_float4x4
    matrix.columns.3 = V4(v, 1)
    return matrix
}

func rotation(_ angle: Float, _ axis: V3) -> Matrix {
    Matrix(simd_quatf(angle: angle, axis: axis))
}

func lookAt(_ eye: V3, _ target: V3) -> Matrix {
    lookAlong(eye,target-eye)
}

/// A one-metre target added to a distant eye loses bits of the camera
/// direction, enough to move a zoomed 4K skyline several pixels per turn.
func lookAlong(_ eye: V3, _ direction: V3) -> Matrix {
    let z = normalize(-direction)
    let x = normalize(cross(V3(0,1,0), z))
    let y = cross(z,x)
    return Matrix(rows: [V4(x, -dot(x,eye)), V4(y, -dot(y,eye)), V4(z, -dot(z,eye)), V4(0,0,0,1)])
}

// Right-handed, -Z forward. Near goes to 1 and infinity to 0.
func perspective(aspect: Float, fov: Float, near: Float = 0.035) -> Matrix {
    let h = 1 / tan(fov * 0.5)
    return Matrix(V4(h / aspect,0,0,0), V4(0,h,0,0), V4(0,0,0,-1), V4(0,0,near,0))
}

/// The largest surveys have a millimetre or more between adjacent Floats.
/// Keep the translation out of the projection until after subtracting the
/// camera. Only use this form with the infinite perspective matrix above.
struct CameraSpace {
    let eye: V3
    let remainder: V3
    let projection: Matrix
    let body: Matrix

    init(clip:Matrix,eye:V4,remainder:V4,model:Matrix,relative:V4) {
        self.eye = V3(eye.x,eye.y,eye.z)
        self.remainder = V3(remainder.x,remainder.y,remainder.z)
        var local = clip
        local.columns.3 = V4(0,0,clip.columns.3.z,0)
        projection = local
        var transform=model
        transform.columns.3=V4(relative.x,relative.y,relative.z,1)
        body=transform
    }

    /// Match each current pixel to the prior frame. The two products have
    /// small translations even when the entire scene is tens of km away.
    func history(from previous:CameraSpace) -> (world:Matrix,kart:Matrix) {
        let move=(eye-previous.eye)+(remainder-previous.remainder)
        let inverse=projection.inverse
        return (previous.projection*translation(move)*inverse,
                previous.projection*previous.body*body.inverse*inverse)
    }
}

func sunlight(_ at: V3, sun: V3, radius: Float, staticRaceMapSize: Int = 0) -> Matrix {
    if staticRaceMapSize > 0 {
        // The cached course pass moves in large steps. Keep its basis and
        // sample lattice fixed in world space across every recenter, as in
        // runtime/main.js. Derive axes directly from the sun to avoid drift
        // from subtracting two large, nearly equal camera coordinates.
        let z = normalize(sun)
        let x = normalize(cross(V3(0,1,0),z))
        let y = cross(z,x)
        let texel = 2 / Float(staticRaceMapSize)
        let cell = radius * texel
        func axis(_ v: V3) -> V4 {
            V4(v/radius, -(dot(v,at)/cell).rounded()*texel)
        }
        // A low desert sun looks almost along the road. Retain the full
        // 91-unit footprint, plus room for elevated and off-screen casters.
        let depth: Float = 300
        return Matrix(rows:[axis(x),axis(y),V4(-z/depth,0.5+dot(z,at)/depth),V4(0,0,0,1)])
    }
    let ortho = Matrix(V4(1/radius,0,0,0), V4(0,1/radius,0,0),
                       V4(0,0,-1/100,0), V4(0,0,0,1))
    return ortho * lookAt(at+sun*50, at)
}
struct MeshPatch: Sendable { var center: V3; var extent: V3; var start: Int; var count: Int }
