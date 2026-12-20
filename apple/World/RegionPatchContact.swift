import Foundation

extension RegionPatch {
    func contact() throws -> RegionContact {
        guard code == "JOTR" else { throw ParkContentError.invalid("Unknown regional patch") }
        return try RegionContact(x:x,z:z,alt:alt,type:type,mask:mask,colliders:colliders,valleyBed:valleyBed)
    }
}
