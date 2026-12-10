import UIKit

/// En SVG-bit lest én gang og gjort om til ferdige tegneordre, så den kan tegnes mange ganger uten å leses på nytt.
/// Brukes av etasjene (figurer, møbler, vegger), som har mer enn hodene i `SvgTegner` trenger: transform
/// (translate, scale, rotate, matrix), polygon, tekst, klipping (clipPath), stiplet strek og egen gjennomsiktighet
/// for fyll og strek. Banene (`d`) leses av `SvgTegner.bane`, så det finnes bare én baneleser i appen.
final class SvgListe {
    struct Stil {
        var fill: CGColor? = SvgListe.svart
        var stroke: CGColor? = nil
        var bredde: CGFloat = 1
        var hjorne: CGLineJoin = .miter
        var ende: CGLineCap = .butt
        var dekk: CGFloat = 1
        var fyllDekk: CGFloat = 1
        var strekDekk: CGFloat = 1
        var stipl: [CGFloat] = []
        var stiplFase: CGFloat = 0
    }

    struct Tekst {
        var streng: String
        var x: CGFloat
        var y: CGFloat
        var storrelse: CGFloat
        var vekt: CGFloat
        var midtstilt: Bool
        var stil: Stil
        var t: CGAffineTransform
    }

    enum Ordre {
        case form(CGPath, Stil)
        case tekst(Tekst)
        case klippStart(CGPath)
        case klippSlutt
    }

    private(set) var ordre: [Ordre] = []
    /// Ruta tegningen dekker, i SVG-enheter
    private(set) var ramme: CGRect = .null

    static let svart: CGColor = CGColor(red: 0, green: 0, blue: 0, alpha: 1)

    // MARK: Lesing

    private struct Nivaa {
        var stil: Stil
        var t: CGAffineTransform
        var klipper: Bool = false
        var klippDef: String? = nil
        var tekst: [String: String]? = nil
        var tekstStart: Int = 0
    }

    init(_ svg: String) {
        let b: [UInt8] = Array(svg.utf8)
        let n: Int = b.count
        var stabel: [Nivaa] = [Nivaa(stil: Stil(), t: .identity)]
        var klippbaner: [String: CGPath] = [:]
        var klippSamler: CGMutablePath? = nil
        var i: Int = 0
        while i < n {
            // neste tagg
            while i < n && b[i] != 60 { i += 1 }
            if i >= n { break }
            let start: Int = i
            var j: Int = i + 1
            while j < n && b[j] != 62 { j += 1 }
            if j >= n { break }
            i = j + 1
            var fra: Int = start + 1
            var til: Int = j
            if fra < til && b[fra] == 47 {
                // sluttagg
                if stabel.count > 1 {
                    let nede: Nivaa = stabel.removeLast()
                    if nede.klipper { ordre.append(.klippSlutt) }
                    if let id = nede.klippDef, let sti = klippSamler {
                        klippbaner[id] = sti
                        klippSamler = nil
                    }
                    if let a = nede.tekst {
                        let innhold: String = SvgListe.utenKoder(String(decoding: b[nede.tekstStart..<start], as: UTF8.self))
                        leggTekst(innhold, a, nede)
                    }
                }
                continue
            }
            let lukket: Bool = til > fra && b[til - 1] == 47
            if lukket { til -= 1 }
            var navnSlutt: Int = fra
            while navnSlutt < til && b[navnSlutt] != 32 && b[navnSlutt] != 10 { navnSlutt += 1 }
            let navn: String = String(decoding: b[fra..<navnSlutt], as: UTF8.self)
            fra = navnSlutt
            let a: [String: String] = SvgListe.attributter(b, fra, til)
            let over: Nivaa = stabel[stabel.count - 1]
            var ny: Nivaa = Nivaa(stil: SvgListe.stil(over.stil, a), t: over.t)
            if let tf = a["transform"] { ny.t = SvgListe.transform(tf).concatenating(over.t) }

            if navn == "clipPath" {
                ny.klippDef = a["id"] ?? ""
                klippSamler = CGMutablePath()
                if !lukket { stabel.append(ny) }
                continue
            }
            if navn == "text" {
                ny.tekst = a
                ny.tekstStart = i
                if !lukket { stabel.append(ny) }
                continue
            }
            let sti: CGMutablePath = CGMutablePath()
            var erForm: Bool = true
            func t(_ k: String) -> CGFloat { SvgTegner.tall(a[k] ?? "") ?? 0 }
            switch navn {
            case "path":
                SvgTegner.bane(a["d"] ?? "", til: sti)
            case "polygon":
                let tallene: [CGFloat] = SvgListe.tallrekke(a["points"] ?? "")
                var k: Int = 0
                while k + 1 < tallene.count {
                    let p = CGPoint(x: tallene[k], y: tallene[k + 1])
                    if k == 0 { sti.move(to: p) } else { sti.addLine(to: p) }
                    k += 2
                }
                if tallene.count >= 4 { sti.closeSubpath() }
            case "circle":
                sti.addEllipse(in: CGRect(x: t("cx") - t("r"), y: t("cy") - t("r"), width: t("r") * 2, height: t("r") * 2))
            case "ellipse":
                sti.addEllipse(in: CGRect(x: t("cx") - t("rx"), y: t("cy") - t("ry"), width: t("rx") * 2, height: t("ry") * 2))
            case "rect":
                let r = CGRect(x: t("x"), y: t("y"), width: max(0, t("width")), height: max(0, t("height")))
                let rx: CGFloat = min(t("rx"), r.width / 2, r.height / 2)
                if rx > 0 { sti.addRoundedRect(in: r, cornerWidth: rx, cornerHeight: rx) } else { sti.addRect(r) }
            default:
                erForm = false
            }
            if !erForm {
                // g og alt annet som bare er en ramme rundt barna
                if let k = a["clip-path"], k.hasPrefix("url(#"), k.hasSuffix(")") {
                    let id: String = String(k.dropFirst(5).dropLast(1))
                    if let bane = klippbaner[id] {
                        ordre.append(.klippStart(bane))
                        ny.klipper = true
                    }
                }
                if !lukket {
                    stabel.append(ny)
                } else if ny.klipper {
                    ordre.append(.klippSlutt)
                }
                continue
            }
            if !lukket { stabel.append(ny) }
            var tr: CGAffineTransform = ny.t
            guard let flyttet: CGPath = sti.copy(using: &tr) else { continue }
            if let samler = klippSamler {
                samler.addPath(flyttet)
                continue
            }
            var s: Stil = ny.stil
            // Strekbredden følger forstørrelsen i transformasjonen
            s.bredde = s.bredde * sqrt(abs(tr.a * tr.d - tr.b * tr.c))
            if s.fill == nil && (s.stroke == nil || s.bredde <= 0) { continue }
            ordre.append(.form(flyttet, s))
            let kant: CGFloat = s.stroke == nil ? 0 : s.bredde / 2 + 1
            let boks: CGRect = flyttet.boundingBoxOfPath
            if !boks.isNull && !boks.isInfinite { ramme = ramme.union(boks.insetBy(dx: -kant, dy: -kant)) }
        }
        // Åpne klipp som aldri ble lukket (avkuttet SVG) lukkes her, så tegningen ikke ødelegger det som kommer etter
        var apne: Int = 0
        for o in ordre {
            if case .klippStart = o { apne += 1 }
            if case .klippSlutt = o { apne -= 1 }
        }
        while apne > 0 { ordre.append(.klippSlutt); apne -= 1 }
    }

    private func leggTekst(_ innhold: String, _ a: [String: String], _ nivaa: Nivaa) {
        if innhold.isEmpty { return }
        let storrelse: CGFloat = SvgTegner.tall(a["font-size"] ?? "") ?? 12
        let tekst = Tekst(streng: innhold, x: SvgTegner.tall(a["x"] ?? "") ?? 0, y: SvgTegner.tall(a["y"] ?? "") ?? 0, storrelse: storrelse,
                          vekt: SvgTegner.tall(a["font-weight"] ?? "") ?? 700, midtstilt: a["text-anchor"] == "middle", stil: nivaa.stil, t: nivaa.t)
        ordre.append(.tekst(tekst))
        let bredde: CGFloat = CGFloat(innhold.count) * storrelse * 0.7
        let boks = CGRect(x: tekst.x - (tekst.midtstilt ? bredde / 2 : 0), y: tekst.y - storrelse, width: bredde, height: storrelse * 1.4)
        ramme = ramme.union(boks.applying(nivaa.t).insetBy(dx: -3, dy: -3))
    }

    private static func utenKoder(_ s: String) -> String {
        if !s.contains("&") { return s }
        return s.replacingOccurrences(of: "&amp;", with: "&").replacingOccurrences(of: "&lt;", with: "<").replacingOccurrences(of: "&gt;", with: ">").replacingOccurrences(of: "&quot;", with: "\"")
    }

    /// navn="verdi"-parene i en tagg, lest rett fra bytene
    private static func attributter(_ b: [UInt8], _ fra: Int, _ til: Int) -> [String: String] {
        var ut: [String: String] = [:]
        var i: Int = fra
        while i < til {
            while i < til && (b[i] == 32 || b[i] == 10 || b[i] == 9) { i += 1 }
            let navnStart: Int = i
            while i < til && b[i] != 61 && b[i] != 32 && b[i] != 10 { i += 1 }
            if i >= til { break }
            if b[i] != 61 { continue }
            let navn: String = String(decoding: b[navnStart..<i], as: UTF8.self)
            i += 1
            if i >= til || b[i] != 34 { continue }
            i += 1
            let verdiStart: Int = i
            while i < til && b[i] != 34 { i += 1 }
            ut[navn] = String(decoding: b[verdiStart..<i], as: UTF8.self)
            i += 1
        }
        return ut
    }

    private static func stil(_ over: Stil, _ a: [String: String]) -> Stil {
        var s: Stil = over
        if let f = a["fill"] { s.fill = farge(f) }
        if let k = a["stroke"] { s.stroke = farge(k) }
        if let v = a["stroke-width"], let n = SvgTegner.tall(v) { s.bredde = n }
        if let j = a["stroke-linejoin"] { s.hjorne = j == "round" ? .round : j == "bevel" ? .bevel : .miter }
        if let e = a["stroke-linecap"] { s.ende = e == "round" ? .round : e == "square" ? .square : .butt }
        if let o = a["opacity"], let n = SvgTegner.tall(o) { s.dekk = s.dekk * n }
        if let o = a["fill-opacity"], let n = SvgTegner.tall(o) { s.fyllDekk = n }
        if let o = a["stroke-opacity"], let n = SvgTegner.tall(o) { s.strekDekk = n }
        if let d = a["stroke-dasharray"] { s.stipl = d == "none" ? [] : tallrekke(d) }
        if let d = a["stroke-dashoffset"], let n = SvgTegner.tall(d) { s.stiplFase = n }
        return s
    }

    /// Tall skilt med mellomrom eller komma («1,2 3.5,-4»)
    static func tallrekke(_ s: String) -> [CGFloat] {
        var ut: [CGFloat] = []
        for bit in s.split(whereSeparator: { $0 == " " || $0 == "," || $0 == "\n" || $0 == "\t" }) {
            if let n = SvgTegner.tall(String(bit)) { ut.append(n) }
        }
        return ut
    }

    private static var fargebuffer: [String: CGColor] = [:]
    private static let fargelaas = NSLock()

    /// «#RRGGBB», «#RGB» eller «none»
    static func farge(_ s: String) -> CGColor? {
        if s == "none" { return nil }
        if !s.hasPrefix("#") { return s == "white" ? CGColor(red: 1, green: 1, blue: 1, alpha: 1) : svart }
        fargelaas.lock()
        defer { fargelaas.unlock() }
        if let f = fargebuffer[s] { return f }
        var heks: String = String(s.dropFirst())
        if heks.count == 3 { heks = heks.map { "\($0)\($0)" }.joined() }
        guard heks.count == 6, let n = UInt32(heks, radix: 16) else { return svart }
        let f = CGColor(red: CGFloat((n >> 16) & 0xFF) / 255, green: CGFloat((n >> 8) & 0xFF) / 255, blue: CGFloat(n & 0xFF) / 255, alpha: 1)
        fargebuffer[s] = f
        return f
    }

    /// «translate(3 4) scale(.8)» → én transformasjon. Den første i teksten virker ytterst, som i SVG.
    static func transform(_ s: String) -> CGAffineTransform {
        var ut: CGAffineTransform = .identity
        var rest: Substring = Substring(s)
        while let apen = rest.firstIndex(of: "("), let lukke = rest[apen...].firstIndex(of: ")") {
            let navn: String = rest[..<apen].trimmingCharacters(in: CharacterSet(charactersIn: " ,\n\t"))
            let n: [CGFloat] = tallrekke(String(rest[rest.index(after: apen)..<lukke]))
            rest = rest[rest.index(after: lukke)...]
            var ledd: CGAffineTransform = .identity
            switch navn {
            case "translate":
                if n.count >= 1 { ledd = CGAffineTransform(translationX: n[0], y: n.count > 1 ? n[1] : 0) }
            case "scale":
                if n.count >= 1 { ledd = CGAffineTransform(scaleX: n[0], y: n.count > 1 ? n[1] : n[0]) }
            case "rotate":
                if n.count >= 3 {
                    ledd = CGAffineTransform(translationX: -n[1], y: -n[2]).concatenating(CGAffineTransform(rotationAngle: n[0] * .pi / 180)).concatenating(CGAffineTransform(translationX: n[1], y: n[2]))
                } else if n.count >= 1 {
                    ledd = CGAffineTransform(rotationAngle: n[0] * .pi / 180)
                }
            case "matrix":
                if n.count >= 6 { ledd = CGAffineTransform(a: n[0], b: n[1], c: n[2], d: n[3], tx: n[4], ty: n[5]) }
            default:
                break
            }
            ut = ledd.concatenating(ut)
        }
        return ut
    }

    // MARK: Tegning

    func tegn(i c: CGContext) {
        for o in ordre {
            switch o {
            case .form(let sti, let s):
                if let f = s.fill {
                    c.setAlpha(s.dekk * s.fyllDekk)
                    c.addPath(sti)
                    c.setFillColor(f)
                    c.fillPath()
                }
                if let k = s.stroke, s.bredde > 0 {
                    c.setAlpha(s.dekk * s.strekDekk)
                    c.addPath(sti)
                    c.setStrokeColor(k)
                    c.setLineWidth(s.bredde)
                    c.setLineJoin(s.hjorne)
                    c.setLineCap(s.ende)
                    if s.stipl.count >= 2 { c.setLineDash(phase: s.stiplFase, lengths: s.stipl) }
                    c.strokePath()
                    if s.stipl.count >= 2 { c.setLineDash(phase: 0, lengths: []) }
                }
            case .klippStart(let sti):
                c.saveGState()
                c.addPath(sti)
                c.clip()
            case .klippSlutt:
                c.restoreGState()
            case .tekst(let t):
                tegnTekst(t, i: c)
            }
        }
        c.setAlpha(1)
    }

    private func tegnTekst(_ t: Tekst, i c: CGContext) {
        c.saveGState()
        c.concatenate(t.t)
        c.setAlpha(t.stil.dekk)
        UIGraphicsPushContext(c)
        let skrift: UIFont = SvgListe.skrift(t.storrelse, t.vekt)
        let fyll: UIColor = UIColor(cgColor: t.stil.fill ?? SvgListe.svart)
        let fylt: [NSAttributedString.Key: Any] = [.font: skrift, .foregroundColor: fyll]
        let ns: NSString = NSString(string: t.streng)
        let bredde: CGFloat = ns.size(withAttributes: fylt).width
        let punkt = CGPoint(x: t.x - (t.midtstilt ? bredde / 2 : 0), y: t.y - skrift.ascender)
        if let k = t.stil.stroke, t.stil.bredde > 0 {
            let kant: [NSAttributedString.Key: Any] = [.font: skrift, .strokeColor: UIColor(cgColor: k), .strokeWidth: NSNumber(value: Double(t.stil.bredde / t.storrelse * 100))]
            ns.draw(at: punkt, withAttributes: kant)
        }
        ns.draw(at: punkt, withAttributes: fylt)
        UIGraphicsPopContext()
        c.restoreGState()
    }

    private static var skrifter: [String: UIFont] = [:]
    private static let skriftlaas = NSLock()

    /// Archivo med vekt som i CSS (samme oppskrift som `Font.archivo`), systemskrift om den mangler
    static func skrift(_ storrelse: CGFloat, _ vekt: CGFloat) -> UIFont {
        let nokkel: String = "\(storrelse)|\(vekt)"
        skriftlaas.lock()
        defer { skriftlaas.unlock() }
        if let f = skrifter[nokkel] { return f }
        let wght: Int = 0x77676874
        let variasjon = UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String)
        let d = UIFontDescriptor(fontAttributes: [.name: "Archivo-SemiBold", variasjon: [NSNumber(value: wght): NSNumber(value: Double(vekt))]])
        var f: UIFont = UIFont(descriptor: d, size: storrelse)
        if !f.familyName.hasPrefix("Archivo") { f = UIFont.systemFont(ofSize: storrelse, weight: vekt >= 850 ? .black : vekt >= 750 ? .heavy : .bold) }
        skrifter[nokkel] = f
        return f
    }

    /// Traff punktet noe som er fylt i tegningen?
    func treffer(_ p: CGPoint) -> Bool {
        if !ramme.contains(p) { return false }
        for o in ordre {
            if case .form(let sti, let s) = o, s.fill != nil, sti.contains(p) { return true }
        }
        return false
    }

    /// Tegningen som bilde. `rute` er utsnittet i SVG-enheter (uten: akkurat det tegningen dekker), `tetthet` punkter per enhet.
    func bilde(rute: CGRect? = nil, tetthet: CGFloat) -> (bilde: UIImage, rute: CGRect)? {
        let r: CGRect = (rute ?? ramme).integral
        if r.isNull || r.isInfinite || r.width < 1 || r.height < 1 || r.width > 4000 || r.height > 4000 { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = tetthet
        format.opaque = false
        let ut: UIImage = UIGraphicsImageRenderer(size: r.size, format: format).image { ctx in
            let c: CGContext = ctx.cgContext
            c.translateBy(x: -r.minX, y: -r.minY)
            self.tegn(i: c)
        }
        return (ut, r)
    }
}
