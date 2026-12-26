import Foundation
import Metal
import IOKit

struct MemoryStats {
    var free, gpu, budget: UInt64?
    var pressure: Int32?
    var used, swap: UInt64?

    // Both budgets refer to the same physical pool. Never add them.
    var headroom: UInt64? {
        guard let free, let gpu, let budget, budget > 0, let pressure else { return nil }
        switch pressure {
        case 1: return min(free, budget - min(budget, gpu))
        case 2, 4: return 0
        default: return nil
        }
    }
}

final class MemoryReader {
    private let device = MTLCreateSystemDefaultDevice()

    private func gpuUsage() -> UInt64? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AGXAccelerator"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        let stats = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any]
        return (stats?["In use system memory"] as? NSNumber)?.uint64Value
    }

    func sample() -> MemoryStats {
        var result = MemoryStats(gpu: gpuUsage(), budget: device?.recommendedMaxWorkingSetSize)
        var level: Int32 = 0
        var size = MemoryLayout.size(ofValue: level)
        if sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 { result.pressure = level }
        var swap = xsw_usage()
        size = MemoryLayout.size(ofValue: swap)
        if sysctlbyname("vm.swapusage", &swap, &size, nil, 0) == 0 { result.swap = swap.xsu_used }

        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        var vm = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: vm) / MemoryLayout<integer_t>.size)
        let status = withUnsafeMutablePointer(to: &vm) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        if status == KERN_SUCCESS {
            let page = UInt64(getpagesize())
            let anon = vm.internal_page_count - min(vm.internal_page_count, vm.purgeable_count)
            result.used = (UInt64(anon) + UInt64(vm.wire_count) + UInt64(vm.compressor_page_count)) * page
            result.free = UInt64(vm.free_count - min(vm.free_count, vm.speculative_count)) * page
        }
        return result
    }
}
