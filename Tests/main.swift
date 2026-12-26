import Foundation
let ff = "/Applications/Firefox.app"
let samples = [Sample(1,0,ff+"/Contents/MacOS/firefox",100,10,2), Sample(2,1,ff+"/Contents/Helper.app/Contents/helper",50,12,4), Sample(3,1,"/usr/bin/tool",10,1,0), Sample(4,0,"/System/Library/CoreServices/Dock.app/Contents/MacOS/Dock",90,0,0), Sample(5,0,"/usr/libexec/foo",100,0,0)]
let rows = grouped(samples + [Sample(6,0,"/Library/Apple/System/Library/Foo.app/Contents/foo",1,0,0)], apps: [:])
precondition(rows.count == 1 && rows[0].id == ff && rows[0].parts.count == 3)
precondition(rows[0].ram == 160 && rows[0].cpu == 23 && rows[0].energy == 6)
print("Grouping, totals and system exclusions passed")
let sampler = Sampler()
let apps = [getpid(): "/Applications/Check.app"]
_ = sampler.scan(apps)
let start = Date()
while Date().timeIntervalSince(start) < 0.5 {}
let live = sampler.scan(apps)
let me = live.first { $0.name == "Check" }!
print("Self CPU",me.cpu,"mW",me.energy)
precondition(me.ram > 0 && (60...110).contains(me.cpu) && me.energy > 0)
