import AppKit
import SignKit
import StationKit
let cat = try StationCatalog.bundled()
let all = cat.lines.flatMap { cat.stations(lineID: $0.id) }
func ratio(_ a: RGB, _ b: RGB) -> Double { let x = max(a.luminance,b.luminance)+0.05, y = min(a.luminance,b.luminance)+0.05; return x/y }
struct R: Sendable { var w: [String:Int] = [:]; var ex: [String:String] = [:] }
let n = all.count, chunks = 6
let t0 = Date()
let results = await withTaskGroup(of: R.self) { g in
  for c in 0..<chunks { g.addTask { var r = R()
    for i in stride(from: c, to: n, by: chunks) { let s = all[i]; let t = cat.style(for: s).template
      for (f, size) in [("mag", SignSize.magnet), ("long", SignSize.long(for: t))] {
        let a = SignRenderer.artwork(for: cat.design(for: s, size: size))
        for m in a.warnings { let k = f+" "+m.message.replacing(/[0-9.]+/, with: "#"); r.w[k, default: 0] += 1; r.ex[k] = s.name.kanji+"/"+t.rawValue }
      } }
    return r } }
  var o = R(); for await r in g { o.w.merge(r.w, uniquingKeysWith: +); o.ex.merge(r.ex) { a, _ in a } }; return o }
print("rendered", n*2, "in", Date().timeIntervalSince(t0))
for f in ["mag", "long"] { print(f, "smaller than 6 pt:", results.w.filter { $0.key.hasPrefix(f+" Smaller") }.values.reduce(0, +)) }
for (k,v) in results.w.sorted(by: { $0.value > $1.value }).prefix(25) { print(v, k, results.ex[k]!) }
// palette contrast, one line per distinct look
var seen = Set<String>()
for s in all { let st = cat.style(for: s), p = st.palette, op = cat.operatorBy(id: s.signOperatorID)!
  for (what, a, b) in [("text/bg", p.text, p.background), ("bandText/band", p.bandText, p.band), ("band/bg", p.band, p.background), ("mark/bg", p.mark, p.background)] {
    let lim = what == "text/bg" ? 4.5 : what == "bandText/band" ? 2.0 : 1.25
    if ratio(a,b) < lim, seen.insert("\(op.id)\(what)\(p.band.hex)").inserted { print("CONTRAST", op.shortEn, st.template.rawValue, what, a.hex, b.hex, String(format:"%.2f", ratio(a,b)), s.name.kanji) } } }
// contact sheets: one interchange-ish station per operator, magnet
var picks: [Station] = []
for o in cat.operators { if let s = all.filter({ $0.signOperatorID == o.id }).max(by: { cat.previous(of: $0).count + cat.next(of: $0).count + ($0.number == nil ? 0 : 1) < cat.previous(of: $1).count + cat.next(of: $1).count + ($1.number == nil ? 0 : 1) }) { picks.append(s) } }
print("operators drawn", picks.count)
let W = 300.0, H = 200.0, cols = 9
for (pi, start) in stride(from: 0, to: picks.count, by: 54).enumerated() {
  let part = Array(picks[start..<min(start+54, picks.count)]); let rows = (part.count+cols-1)/cols
  let w = Int(Double(cols)*(W+14)+14), h = Int(Double(rows)*(H+34)+14)
  let c = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
  c.setFillColor(CGColor(gray:0.8,alpha:1)); c.fill(CGRect(x:0,y:0,width:w,height:h)); c.translateBy(x:0,y:Double(h)); c.scaleBy(x:1,y:-1)
  NSGraphicsContext.current = NSGraphicsContext(cgContext:c,flipped:true)
  for (i,s) in part.enumerated() { let x = 14+Double(i%cols)*(W+14), y = 26+Double(i/cols)*(H+34)
    ("\(s.signOperatorID) "+cat.operatorBy(id:s.signOperatorID)!.shortEn as NSString).draw(at:NSPoint(x:x,y:y-17),withAttributes:[.font:NSFont.systemFont(ofSize:12)])
    SignRenderer.artwork(for: cat.design(for:s,size:.magnet)).draw(in:c,rect:CGRect(x:x,y:y,width:W,height:H)) }
  try NSBitmapImageRep(cgImage:c.makeImage()!).representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:CommandLine.arguments[1]+"/ops\(pi).png"))
}
