import UIKit

/// Hodene tegnet i appen, uten nettsiden. Samme utregning som nettsidens `utseende` og `hodeHtml` (src/klient/stua.js):
/// id-en bestemmer farger, frisyre og munn, og spillerens egne valg (pynt) legges oppå. Tabellene ligger i
/// HodeData.swift, som lages av scripts/bygg-figur.mjs – så hodene er like på nettet, TV-en og i appen.
/// Hodene er bygd av noen få SVG-former (path, circle, ellipse, rect, g), og `SvgTegner` nederst tegner akkurat dem.
struct FigurUtseende: Equatable {
    var topp: String
    var hud: String
    var haarfarge: String
    var frisyre: String
    var munn: String
}

@MainActor
enum FigurTegner {
    /// Ruta hodet tegnes i (viewBox i hodeSvgNy): 60 bred, 92 høy, med origo midt i ansiktet
    private static let rute = CGRect(x: -30, y: -42, width: 60, height: 92)
    private static var buffer: [String: String] = [:]

    /// FNV-1a over UTF-16-enhetene, som `hash` i stua.js
    static func hash(_ s: String) -> UInt32 {
        var h: UInt32 = 2166136261
        for u in s.utf16 {
            h ^= UInt32(u)
            h = h &* 16777619
        }
        return h
    }

    /// Utseendet til en figur. `pynt`: spillerens egne valg (haar, fh, fhud, ftopp) fra rommet.
    static func utseende(_ id: String, pynt: JSONVerdi? = nil) -> FigurUtseende {
        let h: UInt32 = hash(id)
        func v(_ n: Int, _ s: UInt32) -> Int { Int((h >> s) % UInt32(n)) }
        let topp: String = HodeData.topp[v(HodeData.topp.count, 0)]
        var haarfarge: String = HodeData.haarfarge[v(HodeData.haarfarge.count, 5)]
        if haarfarge == topp { haarfarge = HodeData.blekk }
        var u = FigurUtseende(topp: topp, hud: HodeData.hud[v(HodeData.hud.count, 9)], haarfarge: haarfarge,
                              frisyre: HodeData.haartype[v(HodeData.haartype.count, 13)], munn: HodeData.munntype[v(HodeData.munntype.count, 21)])
        if let p = pynt {
            if let f = p["haar"]?.tekst, HodeData.valg.contains(f) { u.frisyre = f }
            if let f = p["fh"]?.tekst, !f.isEmpty { u.haarfarge = f }
            if let f = p["fhud"]?.tekst, !f.isEmpty { u.hud = f }
            if let f = p["ftopp"]?.tekst, !f.isEmpty { u.topp = f }
        }
        return u
    }

    /// SVG-innholdet i et hode. uttrykk: "" (vanlig), "oi" (store øyne, åpen munn, svettedråpe) eller "flat".
    static func hodeSvg(_ u: FigurUtseende, uttrykk: String = "") -> String {
        let b: String = HodeData.blekk
        let oi: Bool = uttrykk == "oi"
        let frisyre: String = HodeData.haar[u.frisyre] != nil ? u.frisyre : (HodeData.alias[u.frisyre] ?? "kort")
        let munn: String = oi ? (HodeData.munn["oi"] ?? "") : uttrykk == "flat" ? (HodeData.munn["flat"] ?? "") : (HodeData.munn[u.munn] ?? HodeData.munn["smil"] ?? "")
        let ry: String = oi ? "8" : "6.5"
        let r: String = oi ? "2.2" : "3.2"
        var s: String = (HodeData.bak[frisyre] ?? "").replacingOccurrences(of: "{h}", with: u.haarfarge)
        s += "<path d=\"M-27 50q1-26 27-26t27 26z\" fill=\"\(u.topp)\" stroke=\"\(b)\" stroke-width=\"3\" stroke-linejoin=\"round\"/>"
        s += "<path d=\"M-7 25q7 6 14 0\" fill=\"none\" stroke=\"\(b)\" stroke-width=\"2.6\" stroke-linecap=\"round\"/>"
        s += "<circle cx=\"0\" cy=\"0\" r=\"22\" fill=\"\(u.hud)\" stroke=\"\(b)\" stroke-width=\"3\"/>"
        s += (HodeData.haar[frisyre] ?? "").replacingOccurrences(of: "{h}", with: u.haarfarge)
        s += "<circle cx=\"-15\" cy=\"9\" r=\"4\" fill=\"#FF9CC2\" opacity=\".8\"/><circle cx=\"15\" cy=\"9\" r=\"4\" fill=\"#FF9CC2\" opacity=\".8\"/>"
        if oi { s += "<path d=\"M-14 -7q6-4 11-1M3 -8q5-3 11 1\" fill=\"none\" stroke=\"\(b)\" stroke-width=\"2.4\" stroke-linecap=\"round\"/>" }
        s += "<ellipse cx=\"-8\" cy=\"4\" rx=\"6\" ry=\"\(ry)\" fill=\"#FFFFFF\" stroke=\"\(b)\" stroke-width=\"2.5\"/><ellipse cx=\"8\" cy=\"4\" rx=\"6\" ry=\"\(ry)\" fill=\"#FFFFFF\" stroke=\"\(b)\" stroke-width=\"2.5\"/>"
        s += "<circle cx=\"-8\" cy=\"4\" r=\"\(r)\" fill=\"\(b)\"/><circle cx=\"8\" cy=\"4\" r=\"\(r)\" fill=\"\(b)\"/><circle cx=\"-6.8\" cy=\"2.6\" r=\"1.1\" fill=\"#FFFFFF\"/><circle cx=\"9.2\" cy=\"2.6\" r=\"1.1\" fill=\"#FFFFFF\"/>"
        s += munn
        if oi { s += "<path d=\"M25 -12q4 5 0 8q-4-3 0-8z\" fill=\"#7CC6FE\" stroke=\"\(b)\" stroke-width=\"2\"/>" }
        return s
    }

    /// Hodet som PNG (base64, slik `Figur` og `Figurbilder` leser dem). `bredde` i punkter; bildet lages i dobbel oppløsning.
    /// `fig`: den nye figuren fra rommet (JSON-tekst). Da – og for alle uten lagret figur – tegner den delte kjernen hode og
    /// overkropp, så figuren er den samme i leiligheten, lobbyen og spillene. Det gamle hodet er bare reserve.
    static func png(_ id: String, pynt: JSONVerdi? = nil, fig: String = "", uttrykk: String = "", bredde: CGFloat = 96) -> String {
        let valg: String = fig.isEmpty ? figTekst(pynt) : ""
        let nyNokkel: String = "ny|\(fig.isEmpty ? id + "|" + valg : fig)|\(uttrykk)|\(Int(bredde))"
        if let b = buffer[nyNokkel] { return b }
        if let data = EtasjeStyring.felles.motor.portrett(fig: fig, nokkel: id, uttrykk: uttrykk, bredde: bredde, pynt: valg) {
            if buffer.count > 400 { buffer.removeAll() }
            let b: String = data.base64EncodedString()
            buffer[nyNokkel] = b
            return b
        }
        let u: FigurUtseende = utseende(id, pynt: pynt)
        let nokkel: String = "\(u.topp)|\(u.hud)|\(u.haarfarge)|\(u.frisyre)|\(u.munn)|\(uttrykk)|\(Int(bredde))"
        if let b = buffer[nokkel] { return b }
        let storrelse = CGSize(width: bredde, height: (bredde * rute.height / rute.width).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        format.opaque = false
        let svg: String = hodeSvg(u, uttrykk: uttrykk)
        let bilde: UIImage = UIGraphicsImageRenderer(size: storrelse, format: format).image { ctx in
            let c: CGContext = ctx.cgContext
            c.scaleBy(x: storrelse.width / rute.width, y: storrelse.height / rute.height)
            c.translateBy(x: -rute.minX, y: -rute.minY)
            SvgTegner.tegn(svg, i: c)
        }
        let b64: String = bilde.pngData()?.base64EncodedString() ?? ""
        buffer[nokkel] = b64
        return b64
    }

    /// Hodene til alle i rommet: id → {n, oi, flat} – det samme nettsiden sendte i «hoder» (kortRom i rom.js)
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

    /// Simulator-sjekken: regner appen ut det samme utseendet som nettsiden, og kommer det et bilde ut?
    static func selvtest() {
        guard SjekkLogg.paa else { return }
        var feil: [String] = []
        for (id, fasit) in HodeData.prover {
            let u: FigurUtseende = utseende(id)
            let mitt: String = [u.topp, u.hud, u.haarfarge, u.frisyre, u.munn].joined(separator: "|")
            if mitt != fasit { feil.append("\(id): \(mitt) ≠ \(fasit)") }
        }
        let bytes: Int = Data(base64Encoded: png("Vert", uttrykk: "oi"))?.count ?? 0
        let ny: Int = EtasjeStyring.felles.motor.portrett(fig: "", nokkel: "Vert", uttrykk: "oi", bredde: 96)?.count ?? 0
        let egen: Int = EtasjeStyring.felles.motor.portrett(fig: "{\"hud\":\"#8A5A3A\",\"haar\":{\"t\":\"bolle\",\"f\":\"#1C1B1F\"},\"over\":{\"t\":\"topp\",\"f\":\"#FFD23F\"}}", nokkel: "x", uttrykk: "", bredde: 96)?.count ?? 0
        SjekkLogg.skriv("figur: portrett fra kjernen \(ny) og \(egen) byte" + (ny > 500 && egen > 500 ? "" : " FEIL"))
        SjekkLogg.skriv("figur: utseende " + (feil.isEmpty ? "OK" : "FEIL " + feil.joined(separator: "; ")) + ", png \(bytes) byte" + (bytes > 500 ? "" : " FEIL"))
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
