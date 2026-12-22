import AppKit
@testable import SignKit   // build with -Xswiftc -enable-testing
import StationKit
// Balance of the name area. All numbers are % of the sign's width; + = leans right.
let cat = try StationCatalog.bundled()
let all = cat.lines.flatMap { cat.stations(lineID: $0.id) }
struct M: Sendable { var t: TemplateID, long: Bool, i: Int, badge: Bool, block, lead, comp, edge: Double }
func measure(_ s: Station, _ i: Int, long: Bool) -> M? {
  let t = cat.style(for: s).template
  let a = SignRenderer.artwork(for: cat.design(for: s, size: long ? .long(for: t) : .magnet)); let W = a.size.width
  let ink = a.inks
  let names = ink.filter { [.name,.kana,.romaji].contains($0.region) }
  guard let lead = names.max(by: { $0.bounds.height < $1.bounds.height })?.bounds else { return nil }
  let near = ink.filter { $0.region == .number && $0.bounds.minY < lead.maxY && $0.bounds.maxY > lead.minY && ($0.bounds.midY - lead.midY).magnitude < lead.height*0.7 }.map(\.bounds)
  // A badge in the top corner makes a pair with the mark in the other one; it isn't part of the name.
  let own = ink.first { $0.region == .mark }?.bounds
  let beside = near.filter { b in !(own.map { ($0.midX < W/2) != (b.midX < W/2) && abs($0.minY - b.minY) < a.size.height*0.08 && min(b.minX, W-b.maxX) < W*0.08 } ?? false) }
  let group = beside.reduce(lead) { $0.union($1) }
  let rest = names.map(\.bounds).filter { $0 != lead }
  // companion rows: union of inks at the same height
  var rows: [CGRect] = []
  for r in rest { if let k = rows.firstIndex(where: { abs($0.midY - r.midY) < max($0.height, r.height)*0.6 }) { rows[k] = rows[k].union(r) } else { rows.append(r) } }
  let comp = rows.map { ($0.midX/W - 0.5)*100 }.max { abs($0) < abs($1) } ?? 0
  let block = (names.map(\.bounds) + beside).reduce(lead) { $0.union($1) }
  return M(t: t, long: long, i: i, badge: !beside.isEmpty, block: (group.midX/W-0.5)*100, lead: (lead.midX/W-0.5)*100, comp: comp, edge: min(block.minX, W-block.maxX)/W*100)
}
let ms = await withTaskGroup(of: [M].self) { g in
  for c in 0..<6 { g.addTask { stride(from: c, to: all.count, by: 6).flatMap { i in [measure(all[i], i, long: false), measure(all[i], i, long: true)].compactMap { $0 } } } }
  var o: [M] = []; for await r in g { o += r }; return o }
func pc(_ v: [Double], _ p: Double) -> Double { let s = v.map(abs).sorted(); return s.isEmpty ? 0 : s[min(s.count-1, Int(Double(s.count)*p))] }
// Off: name group more than 4 % (wide signs 6 %) or a companion line more than 1 % beside the axis.
func isOff(_ m: M) -> Bool { abs(m.block) > (m.long ? 6.05 : 4) || abs(m.comp) > 1 }
print("template             n    badge|group p50 p90 max |lead p90 |companions p90 max| off ")
for long in [false,true] { print(long ? "LONG" : "MAGNET")
  for t in TemplateID.allCases { let x = ms.filter { $0.t == t && $0.long == long }; if x.isEmpty { continue }
    let off = x.filter(isOff).count
    print(String(format: "%-20@ %5d %3d%% | %5.1f %5.1f %5.1f | %5.1f | %5.1f %5.1f | %3d%%", t.rawValue as NSString, x.count, x.filter(\.badge).count*100/x.count, pc(x.map(\.block),0.5), pc(x.map(\.block),0.9), pc(x.map(\.block),1), pc(x.map(\.lead),0.9), pc(x.map(\.comp),0.9), pc(x.map(\.comp),1), off*100/x.count)) }
  let x = ms.filter { $0.long == long }; print("ALL off:", x.filter(isOff).count, "of", x.count, "| lines >1%:", x.filter { abs($0.comp) > 1 }.count, "| margin <4%:", x.filter { $0.edge < 4 }.count) }
// worst and typical (p70) per template
func sheet(_ long: Bool, _ file: String) throws {
  var picks: [M] = []
  for t in TemplateID.allCases { let x = ms.filter { $0.t == t && $0.long == long }.sorted { max(abs($0.block),abs($0.comp)) > max(abs($1.block),abs($1.comp)) }; if x.isEmpty { continue }
    for q in [0.0, 0.03, 0.15, 0.5] { picks.append(x[min(x.count-1, Int(Double(x.count)*q))]) } }
  let H = long ? 100.0 : 190.0, W0 = long ? 470.0 : 285.0, cols = long ? 4 : 8, rows = (picks.count+cols-1)/cols
  let w = Int(Double(cols)*(W0+14)+14), h = Int(Double(rows)*(H+30)+10)
  let c = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
  c.setFillColor(CGColor(gray:0.8,alpha:1)); c.fill(CGRect(x:0,y:0,width:w,height:h)); c.translateBy(x:0,y:Double(h)); c.scaleBy(x:1,y:-1)
  NSGraphicsContext.current = NSGraphicsContext(cgContext:c,flipped:true)
  for (i,p) in picks.enumerated() { let x = 14+Double(i%cols)*(W0+14), y = 24+Double(i/cols)*(H+30), s = all[p.i]
    let a = SignRenderer.artwork(for: cat.design(for:s,size: long ? .long(for:p.t) : .magnet)); let k = min(W0/a.size.width, H/a.size.height)
    (String(format:"%@  group %+.0f  lines %+.0f", p.t.rawValue, p.block, p.comp) as NSString).draw(at:NSPoint(x:x,y:y-16),withAttributes:[.font:NSFont.systemFont(ofSize:12)])
    a.draw(in:c,rect:CGRect(x:x,y:y,width:a.size.width*k,height:a.size.height*k)) }
  try NSBitmapImageRep(cgImage:c.makeImage()!).representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:file)) }
try sheet(false, CommandLine.arguments[1]+"/mag.png"); try sheet(true, CommandLine.arguments[1]+"/long.png")
