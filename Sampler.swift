import Foundation

// Owned by a single sampling task. Both CPU and clock counters use Mach ticks.
final class Sampler {
    private struct Counter {
        let start, ticks, nanojoules: UInt64
    }
    private var previous = [Int32: Counter]()
    private var last: UInt64 = 0

    func scan(_ apps: [Int32: String]) -> [Group] {
        let uid = getuid()
        let bytes = proc_listpids(UInt32(PROC_UID_ONLY), uid, nil, 0)
        var ids = [Int32](repeating: 0, count: max(128, Int(bytes)/4 + 64))
        let length = Int32(ids.count * 4)
        let used = proc_listpids(UInt32(PROC_UID_ONLY), uid, &ids, length)
        let now = mach_absolute_time()
        let elapsed = Double(max(1, now - last))
        var scale = mach_timebase_info_data_t()
        mach_timebase_info(&scale)
        let ns = elapsed * Double(scale.numer) / Double(scale.denom)
        var next = [Int32: Counter]()
        var samples = [Sample]()
        var path = [CChar](repeating: 0, count: 4096)
        for pid in Set(ids.prefix(max(0, Int(used)/4))) where pid > 0 {
            var info = proc_bsdinfo()
            let size = Int32(MemoryLayout.size(ofValue: info))
            guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size,
                  proc_pidpath(pid, &path, 4096) > 0 else { continue }
            var usage = rusage_info_v6()
            let result = withUnsafeMutablePointer(to: &usage) {
                proc_pid_rusage(pid, RUSAGE_INFO_V6, UnsafeMutableRawPointer($0).assumingMemoryBound(to: rusage_info_t?.self))
            }
            guard result == 0 else { continue }
            let value = Counter(start: usage.ri_proc_start_abstime, ticks: usage.ri_user_time + usage.ri_system_time, nanojoules: usage.ri_energy_nj)
            next[pid] = value
            var cpu = 0.0, power = 0.0
            if let old = previous[pid], old.start == value.start {
                cpu = 100 * Double(value.ticks - min(value.ticks, old.ticks)) / elapsed
                power = 1000 * Double(value.nanojoules - min(value.nanojoules, old.nanojoules)) / ns
            }
            samples.append(Sample(pid, Int32(info.pbi_ppid), String(cString: path), usage.ri_phys_footprint, cpu, power))
        }
        previous = next
        last = now
        return grouped(samples, apps: apps)
    }
}
