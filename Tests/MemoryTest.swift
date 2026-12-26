import Foundation
@main struct MemoryTest {
    static func main() {
        func room(_ free: UInt64?, _ gpu: UInt64?, _ pressure: Int32? = 1) -> UInt64? {
            MemoryStats(free: free, gpu: gpu, budget: 28, pressure: pressure).headroom
        }
        precondition(room(20, 3) == 20)
        precondition(room(20, 21) == 7)
        precondition(room(20, 30) == 0)
        precondition(room(20, nil) == nil && room(nil, 1) == nil)
        precondition(room(20, 2, 4) == 0 && room(20, 2, nil) == nil)
        print("Headroom limits, pressure and missing counters passed")
        let live = MemoryReader().sample()
        print(live)
        precondition(live.used != nil && live.swap != nil && live.headroom != nil)
        precondition(live.used! <= ProcessInfo.processInfo.physicalMemory)
    }
}
