import Foundation

extension RegionPatch {
    func contact() throws -> RegionContact {
        guard (code == "JOTR" && datum == 1270) || DesertDistrict.find(code)?.utm.z == datum else {
            throw ParkContentError.invalid("Unknown regional patch or datum")
        }
        return try RegionContact(x:x,z:z,alt:alt,type:type,mask:mask,colliders:colliders,valleyBed:valleyBed,
                                 code:code,spans:spans,courts:courts,flares:flares)
    }
}
