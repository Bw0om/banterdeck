import UIKit

/// Portrettene (hode og overkropp) til lobbyen og spillene. Den delte kjernen (EtasjeMotor.portrett) tegner dem, så
/// figuren er den samme i leiligheten, lobbyen, spillene, på nettsiden og på TV-en.
@MainActor
enum FigurTegner {
    private static var buffer: [String: String] = [:]

    /// Portrettet som PNG (base64, slik `Figur` og `Figurbilder` leser dem). `bredde` i punkter.
    /// `fig`: den lagrede figuren fra rommet (JSON-tekst); uten den tegnes en fast figur ut fra id-en, med gjestens
    /// egne valg (`pynt`: haar, skjegg, fh, fhud, ftopp) oppå. uttrykk: "" (vanlig), "oi" eller "flat".
    static func png(_ id: String, pynt: JSONVerdi? = nil, fig: String = "", uttrykk: String = "", bredde: CGFloat = 96) -> String {
        let valg: String = fig.isEmpty ? figTekst(pynt) : ""
        let nokkel: String = "\(fig.isEmpty ? id + "|" + valg : fig)|\(uttrykk)|\(Int(bredde))"
        if let b = buffer[nokkel] { return b }
        guard let data = EtasjeStyring.felles.motor.portrett(fig: fig, nokkel: id, uttrykk: uttrykk, bredde: bredde, pynt: valg) else { return "" }
        if buffer.count > 400 { buffer.removeAll() }
        let b: String = data.base64EncodedString()
        buffer[nokkel] = b
        return b
    }

    /// Hodene til alle i rommet: id → {n, oi, flat}
    static func hoder(_ t: RomTilstand) -> [String: [String: String]] {
        var ut: [String: [String: String]] = [:]
        for p in t.raa["spillere"]?.liste ?? [] {
            guard let id = p["id"]?.tekst, !id.isEmpty else { continue }
            let figur: String = p["figur"]?.tekst ?? id
            let pynt: JSONVerdi? = p["pynt"]?.objekt == nil ? nil : p["pynt"]
            let fig: String = figTekst(p["fig"])
            ut[id] = ["n": png(figur, pynt: pynt, fig: fig), "oi": png(figur, pynt: pynt, fig: fig, uttrykk: "oi"), "flat": png(figur, pynt: pynt, fig: fig, uttrykk: "flat")]
        }
        return ut
    }

    /// Figuren fra rommet som JSON-tekst med fast rekkefølge (den er også nøkkelen i bildebufferen). "" = ingen lagret figur.
    static func figTekst(_ v: JSONVerdi?) -> String {
        guard let v = v, v.objekt != nil else { return "" }
        let koder = JSONEncoder()
        koder.outputFormatting = [.sortedKeys]
        guard let data = try? koder.encode(v) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    /// Simulator-sjekken: kommer det portretter ut av kjernen?
    static func selvtest() {
        guard SjekkLogg.paa else { return }
        let ny: Int = EtasjeStyring.felles.motor.portrett(fig: "", nokkel: "Vert", uttrykk: "oi", bredde: 96)?.count ?? 0
        let egen: Int = EtasjeStyring.felles.motor.portrett(fig: "{\"hud\":\"#8A5A3A\",\"haar\":{\"t\":\"bolle\",\"f\":\"#1C1B1F\"},\"over\":{\"t\":\"topp\",\"f\":\"#FFD23F\"}}", nokkel: "x", uttrykk: "", bredde: 96)?.count ?? 0
        SjekkLogg.skriv("figur: portrett fra kjernen \(ny) og \(egen) byte" + (ny > 500 && egen > 500 ? "" : " FEIL"))
    }
}

/// Bilder som kommer som base64-PNG (portretter, figuren på Deg, lekebilder)
enum FigurData {
    static func bilde(_ b64: String?) -> UIImage? {
        guard let b = b64, !b.isEmpty, let data = Data(base64Encoded: b) else { return nil }
        return UIImage(data: data, scale: 2)
    }
}

/// Tegner den lille delen av SVG som hodene bruker: path (M L H V Q T C A Z, store og små), circle, ellipse, rect og g,
/// med fill, stroke, stroke-width, stroke-linejoin, stroke-linecap og opacity. Ingen transformasjoner, ingen CSS.
enum SvgTegner {
    private struct Stil {
        var fill: String = "#000000"
        var stroke: String = "none"
        var bredde: CGFloat = 1
        var hjorne: CGLineJoin = .miter
        var ende: CGLineCap = .butt
        var dekk: CGFloat = 1
    }

    static func tegn(_ svg: String, i c: CGContext) {
        var stabel: [Stil] = [Stil()]
        var rest: Substring = Substring(svg)
        while let start = rest.firstIndex(of: "<"), let slutt = rest[start...].firstIndex(of: ">") {
            var tagg: Substring = rest[rest.index(after: start)..<slutt]
            rest = rest[rest.index(after: slutt)...]
            if tagg.hasPrefix("/") {
                if stabel.count > 1 { stabel.removeLast() }
                continue
            }
            let lukket: Bool = tagg.hasSuffix("/")
            if lukket { tagg = tagg.dropLast() }
            let navn: String = String(tagg.prefix { $0 != " " })
            let a: [String: String] = attributter(tagg)
            var stil: Stil = stabel[stabel.count - 1]
            if let f = a["fill"] { stil.fill = f }
            if let s = a["stroke"] { stil.stroke = s }
            if let b = a["stroke-width"], let n = Double(b) { stil.bredde = CGFloat(n) }
            if let j = a["stroke-linejoin"] { stil.hjorne = j == "round" ? .round : j == "bevel" ? .bevel : .miter }
            if let e = a["stroke-linecap"] { stil.ende = e == "round" ? .round : e == "square" ? .square : .butt }
            if let o = a["opacity"], let n = tall(o) { stil.dekk = stil.dekk * n }
            if navn == "g" {
                if !lukket { stabel.append(stil) }
                continue
            }
            func t(_ k: String) -> CGFloat { tall(a[k] ?? "") ?? 0 }
            let sti = CGMutablePath()
            switch navn {
            case "path": bane(a["d"] ?? "", til: sti)
            case "circle": sti.addEllipse(in: CGRect(x: t("cx") - t("r"), y: t("cy") - t("r"), width: t("r") * 2, height: t("r") * 2))
            case "ellipse": sti.addEllipse(in: CGRect(x: t("cx") - t("rx"), y: t("cy") - t("ry"), width: t("rx") * 2, height: t("ry") * 2))
            case "rect":
                let r = CGRect(x: t("x"), y: t("y"), width: t("width"), height: t("height"))
                let rx: CGFloat = min(t("rx"), r.width / 2, r.height / 2)
                if rx > 0 { sti.addRoundedRect(in: r, cornerWidth: rx, cornerHeight: rx) } else { sti.addRect(r) }
            default: continue
            }
            if !lukket { stabel.append(stil) }   // en åpen form uten barn: sluttaggen tar den av igjen
            c.saveGState()
            c.setAlpha(stil.dekk)
            if let f = farge(stil.fill) {
                c.addPath(sti)
                c.setFillColor(f)
                c.fillPath()
            }
            if let s = farge(stil.stroke), stil.bredde > 0 {
                c.addPath(sti)
                c.setStrokeColor(s)
                c.setLineWidth(stil.bredde)
                c.setLineJoin(stil.hjorne)
                c.setLineCap(stil.ende)
                c.strokePath()
            }
            c.restoreGState()
        }
    }

    /// navn="verdi"-parene i en tagg
    private static func attributter(_ tagg: Substring) -> [String: String] {
        var ut: [String: String] = [:]
        var rest: Substring = tagg
        while let lik = rest.range(of: "=\"") {
            let navn: String = String(rest[..<lik.lowerBound].split(separator: " ").last ?? "")
            let etter: Substring = rest[lik.upperBound...]
            guard let slutt = etter.firstIndex(of: "\"") else { break }
            if !navn.isEmpty { ut[navn] = String(etter[..<slutt]) }
            rest = etter[etter.index(after: slutt)...]
        }
        return ut
    }

    /// «.8» og «-.5» er gyldige tall i SVG
    static func tall(_ s: String) -> CGFloat? {
        var t: String = s.trimmingCharacters(in: .whitespaces)
        if t.hasPrefix(".") { t = "0" + t } else if t.hasPrefix("-.") { t = "-0" + t.dropFirst() }
        guard let n = Double(t) else { return nil }
        return CGFloat(n)
    }

    private static func farge(_ s: String) -> CGColor? {
        guard s.hasPrefix("#"), s.count == 7, let n = UInt32(s.dropFirst(), radix: 16) else { return nil }
        return CGColor(red: CGFloat((n >> 16) & 0xFF) / 255, green: CGFloat((n >> 8) & 0xFF) / 255, blue: CGFloat(n & 0xFF) / 255, alpha: 1)
    }

    /// Deler «d» i kommandoer og tall. Tallene kan stå tett («q-6-9-14-9», «1.5.5»).
    private static func biter(_ d: String) -> [(k: Character, tall: [CGFloat])] {
        var ut: [(k: Character, tall: [CGFloat])] = []
        var naa: String = ""
        func ferdig() {
            if !naa.isEmpty, !ut.isEmpty, let n = tall(naa) { ut[ut.count - 1].tall.append(n) }
            naa = ""
        }
        for tegn in d {
            if tegn.isLetter && tegn != "e" && tegn != "E" {
                ferdig()
                ut.append((k: tegn, tall: []))
            } else if tegn == " " || tegn == "," || tegn == "\n" || tegn == "\t" {
                ferdig()
            } else if tegn == "-" {
                if !naa.isEmpty && !naa.hasSuffix("e") && !naa.hasSuffix("E") { ferdig() }
                naa.append(tegn)
            } else if tegn == "." {
                if naa.contains(".") { ferdig() }
                naa.append(tegn)
            } else {
                naa.append(tegn)
            }
        }
        ferdig()
        return ut
    }

    static func bane(_ d: String, til sti: CGMutablePath) {
        var p = CGPoint.zero            // der pennen står
        var start = CGPoint.zero        // starten på delbanen (for Z)
        var kontroll: CGPoint? = nil    // forrige kontrollpunkt for Q/T
        for bit in biter(d) {
            let liten: Bool = bit.k.isLowercase
            let k: Character = Character(bit.k.uppercased())
            let n: [CGFloat] = bit.tall
            func pkt(_ i: Int) -> CGPoint { liten ? CGPoint(x: p.x + n[i], y: p.y + n[i + 1]) : CGPoint(x: n[i], y: n[i + 1]) }
            switch k {
            case "M":
                var i: Int = 0
                while i + 1 < n.count {
                    let q: CGPoint = pkt(i)
                    if i == 0 { sti.move(to: q); start = q } else { sti.addLine(to: q) }
                    p = q; i += 2
                }
                kontroll = nil
            case "L":
                var i: Int = 0
                while i + 1 < n.count { let q: CGPoint = pkt(i); sti.addLine(to: q); p = q; i += 2 }
                kontroll = nil
            case "H":
                for x in n { p = CGPoint(x: liten ? p.x + x : x, y: p.y); sti.addLine(to: p) }
                kontroll = nil
            case "V":
                for y in n { p = CGPoint(x: p.x, y: liten ? p.y + y : y); sti.addLine(to: p) }
                kontroll = nil
            case "Q":
                var i: Int = 0
                while i + 3 < n.count {
                    let c1: CGPoint = pkt(i)
                    let q: CGPoint = pkt(i + 2)
                    sti.addQuadCurve(to: q, control: c1)
                    kontroll = c1; p = q; i += 4
                }
            case "T":
                var i: Int = 0
                while i + 1 < n.count {
                    let c1: CGPoint = kontroll.map { CGPoint(x: 2 * p.x - $0.x, y: 2 * p.y - $0.y) } ?? p
                    let q: CGPoint = pkt(i)
                    sti.addQuadCurve(to: q, control: c1)
                    kontroll = c1; p = q; i += 2
                }
            case "C":
                var i: Int = 0
                while i + 5 < n.count {
                    let c1: CGPoint = pkt(i)
                    let c2: CGPoint = pkt(i + 2)
                    let q: CGPoint = pkt(i + 4)
                    sti.addCurve(to: q, control1: c1, control2: c2)
                    p = q; i += 6
                }
                kontroll = nil
            case "A":
                var i: Int = 0
                while i + 6 < n.count {
                    let q: CGPoint = pkt(i + 5)
                    bue(sti, fra: p, til: q, rx: abs(n[i]), ry: abs(n[i + 1]), vinkel: n[i + 2] * .pi / 180, stor: n[i + 3] != 0, medsols: n[i + 4] != 0)
                    p = q; i += 7
                }
                kontroll = nil
            case "Z":
                sti.closeSubpath()
                p = start
                kontroll = nil
            default: break
            }
        }
    }

    /// En SVG-ellipsebue fra `a` til `b`, lagt til som kubiske kurver (endepunkt → sentrum, SVG 1.1 F.6.5)
    private static func bue(_ sti: CGMutablePath, fra a: CGPoint, til b: CGPoint, rx rx0: CGFloat, ry ry0: CGFloat, vinkel phi: CGFloat, stor: Bool, medsols: Bool) {
        if a == b { return }
        if rx0 == 0 || ry0 == 0 { sti.addLine(to: b); return }
        var rx: CGFloat = rx0
        var ry: CGFloat = ry0
        let cosP: CGFloat = cos(phi)
        let sinP: CGFloat = sin(phi)
        let dx: CGFloat = (a.x - b.x) / 2
        let dy: CGFloat = (a.y - b.y) / 2
        let x1: CGFloat = cosP * dx + sinP * dy
        let y1: CGFloat = -sinP * dx + cosP * dy
        let lambda: CGFloat = (x1 * x1) / (rx * rx) + (y1 * y1) / (ry * ry)
        if lambda > 1 { rx *= sqrt(lambda); ry *= sqrt(lambda) }
        let teller: CGFloat = rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1
        let nevner: CGFloat = rx * rx * y1 * y1 + ry * ry * x1 * x1
        let koef: CGFloat = (stor == medsols ? -1 : 1) * sqrt(max(0, nevner == 0 ? 0 : teller / nevner))
        let cx1: CGFloat = koef * (rx * y1 / ry)
        let cy1: CGFloat = koef * -(ry * x1 / rx)
        let cx: CGFloat = cosP * cx1 - sinP * cy1 + (a.x + b.x) / 2
        let cy: CGFloat = sinP * cx1 + cosP * cy1 + (a.y + b.y) / 2
        func vinkelMellom(_ ux: CGFloat, _ uy: CGFloat, _ vx: CGFloat, _ vy: CGFloat) -> CGFloat {
            atan2(ux * vy - uy * vx, ux * vx + uy * vy)
        }
        let ux: CGFloat = (x1 - cx1) / rx
        let uy: CGFloat = (y1 - cy1) / ry
        let theta: CGFloat = vinkelMellom(1, 0, ux, uy)
        var delta: CGFloat = vinkelMellom(ux, uy, (-x1 - cx1) / rx, (-y1 - cy1) / ry)
        if !medsols && delta > 0 { delta -= 2 * .pi }
        if medsols && delta < 0 { delta += 2 * .pi }
        let deler: Int = max(1, Int(ceil(abs(delta) / (.pi / 2) - 0.0001)))
        let steg: CGFloat = delta / CGFloat(deler)
        let t: CGFloat = 4 / 3 * tan(steg / 4)
        func punkt(_ v: CGFloat) -> CGPoint {
            CGPoint(x: cx + rx * cosP * cos(v) - ry * sinP * sin(v), y: cy + rx * sinP * cos(v) + ry * cosP * sin(v))
        }
        func retning(_ v: CGFloat) -> CGPoint {
            CGPoint(x: -rx * cosP * sin(v) - ry * sinP * cos(v), y: -rx * sinP * sin(v) + ry * cosP * cos(v))
        }
        for i in 0..<deler {
            let v1: CGFloat = theta + steg * CGFloat(i)
            let v2: CGFloat = v1 + steg
            let p1: CGPoint = punkt(v1)
            let p2: CGPoint = punkt(v2)
            let d1: CGPoint = retning(v1)
            let d2: CGPoint = retning(v2)
            sti.addCurve(to: i == deler - 1 ? b : p2, control1: CGPoint(x: p1.x + t * d1.x, y: p1.y + t * d1.y), control2: CGPoint(x: p2.x - t * d2.x, y: p2.y - t * d2.y))
        }
    }
}
