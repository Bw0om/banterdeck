import SwiftUI
import UIKit
import WebKit

/// Drikke-bingo som native skjerm: brettet med 16 ruter, en klatt lander der du trykker, fire på rad tegner en strek,
/// fullt brett er BINGO.
/// Fase 3: skjermen leser rommet selv (LekKobling/RomKlient), regner ut rekkene som rom.js bgData gjør, og sender klattene
/// og «Bytt brett» rett til rommet. Nettsiden har fortsatt sluttknappen. Med eldre rom.js (eller før rommet er hentet)
/// brukes skjermen nettsiden sendte, som før.
struct BgRute: Identifiable { let id: Int; let tittel: String; let under: String; let merket: Bool }
struct BgLinje: Identifiable { let id: Int; let a: Int; let z: Int }

struct BgData {
    let ferdig: Bool, tittel: String, chip: String, naa: Double
    let ruter: [BgRute], linjer: [BgLinje], rekkeSiden: Double, rekke: String, rekkeUnder: String
    let jegBingo: Bool, domRett: Bool, domTekst: String, bytt: String, spotify: String, spotifyTekst: String
    let slutt: [[String: Any]], stua: String, mer: String

    init(_ d: [String: Any]) {
        func s(_ k: String) -> String { d[k] as? String ?? "" }
        ferdig = d["ferdig"] as? Bool ?? false; tittel = s("tittel"); chip = s("chip"); naa = (d["naa"] as? NSNumber)?.doubleValue ?? 0
        ruter = (d["ruter"] as? [[String: Any]] ?? []).enumerated().map { i, r in BgRute(id: i, tittel: r["tittel"] as? String ?? "", under: r["under"] as? String ?? "", merket: r["merket"] as? Bool ?? false) }
        linjer = (d["linjer"] as? [[String: Any]] ?? []).enumerated().map { i, l in BgLinje(id: (l["k"] as? NSNumber)?.intValue ?? i, a: (l["a"] as? NSNumber)?.intValue ?? 0, z: (l["z"] as? NSNumber)?.intValue ?? 0) }
        rekkeSiden = (d["rekkeSiden"] as? NSNumber)?.doubleValue ?? 99999; rekke = s("rekke"); rekkeUnder = s("rekkeUnder")
        jegBingo = d["jegBingo"] as? Bool ?? false; domRett = d["domRett"] as? Bool ?? false; domTekst = s("domTekst"); bytt = s("bytt"); spotify = s("spotify"); spotifyTekst = s("spotifyTekst")
        slutt = d["slutt"] as? [[String: Any]] ?? []; stua = d["stua"] as? String ?? "Stua"; mer = d["mer"] as? String ?? "Mer"
    }
}

extension BgData {
    /// De ti rekkene på brettet: fire bortover, fire nedover og to på skrå (BG_LINJER i rom.js)
    static let rekker: [[Int]] = {
        var l: [[Int]] = []
        for r in 0..<4 { l.append([r * 4, r * 4 + 1, r * 4 + 2, r * 4 + 3]); l.append([r, r + 4, r + 8, r + 12]) }
        l.append([0, 5, 10, 15]); l.append([3, 6, 9, 12])
        return l
    }()

    /// Hvilke rekker som er fulle på mitt brett (nummer i `rekker`)
    static func fulle(_ t: RomTilstand) -> [Int] {
        let m: [Bool] = (t.spill?["mineMerker"]?.liste ?? []).map { $0.bool ?? false }
        var ut: [Int] = []
        for (k, l) in rekker.enumerated() where l.allSatisfy({ $0 < m.count && m[$0] }) { ut.append(k) }
        return ut
    }

    /// Skjermen bygd rett fra rommet: `spill` er serverens visning av bingoen (visning i rom.ts).
    /// Samme utregning som bgData i rom.js. `rekkeSiden` er millisekunder siden siste nye rekke her på telefonen,
    /// `sist` det nettsiden sendte sist (sluttknappen). Ingenting hvis rommet ikke viser bingo.
    static func fraRom(_ t: RomTilstand, sist: [String: Any], rekkeSiden: Double, naaMs: Double) -> [String: Any]? {
        guard let s = t.spill, s["type"]?.tekst == "bingo" else { return nil }
        let en = t.lang == "en"
        func T(_ no: String, _ eng: String) -> String { en ? eng : no }
        let meg = t.meg ?? ""
        let ferdig: Bool = s["ferdig"]?.bool ?? false
        let merker: [Bool] = (s["mineMerker"]?.liste ?? []).map { $0.bool ?? false }
        let bingo: [String] = (s["bingo"]?.liste ?? []).compactMap { $0.tekst }
        let jegBingo: Bool = bingo.contains(meg)

        var ruter: [[String: Any]] = []
        for (i, x) in (s["mittBrett"]?.liste ?? []).enumerated() {
            var r: [String: Any] = [:]
            r["tittel"] = x[1]?.tekst ?? ""; r["under"] = x[0]?.tekst ?? ""; r["merket"] = i < merker.count && merker[i]
            ruter.append(r)
        }
        var linjer: [[String: Any]] = []
        for k in fulle(t) {
            let l = rekker[k]
            var x: [String: Any] = [:]
            x["k"] = NSNumber(value: k); x["a"] = NSNumber(value: l[0]); x["z"] = NSNumber(value: l[3])
            linjer.append(x)
        }
        var domTekst = ""
        if ferdig {
            let vinner: String = bingo.first.flatMap { t.spiller($0)?.navn } ?? "?"
            domTekst = jegBingo ? T("Alle andre drikker opp", "Everyone else finishes their drink") : "Bingo for " + vinner + T(" – drikk opp!", " – finish your drink!")
        }
        let spotify: String = t.jegErVert ? (s["spotify"]?.tekst ?? "") : ""

        var d: [String: Any] = [:]
        d["ferdig"] = ferdig; d["tittel"] = T("Drikke-bingo", "Drinking bingo"); d["chip"] = ferdig ? "Bingo!" : (s["tittel"]?.tekst ?? "")
        // `naa` er når skjermen ble bygd: «Rekke!» går bort av seg selv fire sekunder etter rekka
        d["naa"] = NSNumber(value: naaMs)
        d["ruter"] = ruter; d["linjer"] = linjer
        d["rekkeSiden"] = NSNumber(value: rekkeSiden); d["rekke"] = T("Rekke!", "Line!"); d["rekkeUnder"] = T("Del ut 2 slurker", "Hand out 2 sips")
        d["jegBingo"] = jegBingo; d["domRett"] = jegBingo; d["domTekst"] = domTekst
        d["bytt"] = !ferdig && !merker.contains(true) ? T("Bytt brett", "New board") : ""
        d["spotify"] = spotify; d["spotifyTekst"] = T("Spilleliste", "Playlist")
        d["stua"] = T("Stua", "Lounge"); d["mer"] = T("Mer", "More")
        // Sluttknappen («Spill igjen») lager nettsiden
        if ferdig, (sist["ferdig"] as? Bool) == true, let slutt = sist["slutt"] { d["slutt"] = slutt }
        return d
    }
}

@MainActor
@Observable
final class BgModell {
    var d: BgData? = nil
    let blokker = KortModell()
    @ObservationIgnored private(set) var avvik: Double = 0
    private let kobling = LekKobling("bg")
    /// Det nettsiden sendte sist – reserven til rommet er hentet, og kilden til sluttknappen
    @ObservationIgnored private var sist: [String: Any] = [:]
    /// Antall fulle rekker per runde, og når den siste kom (telefonens klokke, ms) – «Rekke!» vises i fire sekunder
    @ObservationIgnored private var rekkeAntall: [Int: Int] = [:]
    @ObservationIgnored private var rekkeTid: Double = 0
    /// Rommet klokka sist ble stilt etter: servertiden i et svar gjelder bare idet svaret kommer
    @ObservationIgnored private var klokkeVersjon = -1
    @ObservationIgnored weak var nett: WKWebView? { didSet { blokker.nett = nett; kobling.nett = nett } }

    init() {
        kobling.endret = { [weak self] in self?.bygg() }
        // Sluttknappene («Spill igjen») tegnes som blokker: trykkene skal hit, ikke til nettsidens knapper
        blokker.rom = { [weak self] g, attrs in
            let m = self
            Task { @MainActor in m?.trykk(g, attrs) }
        }
    }

    func sett(_ dict: [String: Any]) {
        sist = dict
        // Nettsidens klokke er fersk akkurat nå
        if let naa = (dict["naa"] as? NSNumber)?.doubleValue, naa > 0 { avvik = naa - Date().timeIntervalSince1970 * 1000 }
        kobling.ta(dict) { _ in [] }
        bygg()
    }

    /// Leken er over på denne telefonen
    func slipp() { kobling.slipp(); d = nil; sist = [:]; rekkeAntall = [:]; rekkeTid = 0; klokkeVersjon = -1 }

    /// Rommet når det er hentet og viser bingo – ellers skjermen nettsiden sendte
    private func bygg() {
        var dict: [String: Any]? = nil
        if let t = kobling.tilstand("bingo") {
            if t.versjon != klokkeVersjon {
                klokkeVersjon = t.versjon
                if t.naa > 0 { avvik = t.naa - Date().timeIntervalSince1970 * 1000 }
            }
            // En ny full rekke siden sist: «Rekke!» (ikke første gang brettet vises, og ikke når leken er over)
            let runde = Int(t.spill?["runde"]?.tall ?? 1), antall = BgData.fulle(t).count
            let ferdig: Bool = t.spill?["ferdig"]?.bool ?? false
            if let forrige = rekkeAntall[runde], antall > forrige, !ferdig { rekkeTid = Date().timeIntervalSince1970 * 1000 }
            rekkeAntall[runde] = antall
            let siden: Double = rekkeTid > 0 ? Date().timeIntervalSince1970 * 1000 - rekkeTid : 99999
            dict = BgData.fraRom(t, sist: sist, rekkeSiden: siden, naaMs: naaMs())
        }
        if dict == nil, !sist.isEmpty { dict = sist }
        guard let dict else { return }
        let ny = BgData(dict)
        blokker.sett(["blokker": ny.slutt, "naa": NSNumber(value: naaMs())])
        d = ny
    }

    func naaMs() -> Double { Date().timeIntervalSince1970 * 1000 + avvik }
    /// Millisekunder siden skjermen ble bygd (servertid)
    func siden(_ d: BgData) -> Double { d.naa > 0 ? naaMs() - d.naa : 0 }

    /// Klattene, «Bytt brett» og «Spill igjen» går rett til rommet. Stua, Mer og rommets sluttvalg eier nettsiden.
    func trykk(_ g: String, _ attrs: [String: String] = [:]) {
        Haptikk.trykk()
        let h: [String: Any]
        if g == "merk", let i = Int(attrs["i"] ?? "") { h = ["handling": "merk", "i": i] }
        else if g == "bg-nytt" { h = ["handling": "nytt-brett"] }
        else if let s = sluttHandling(g) { h = s }
        else { kobling.trykkNett(g, attrs); return }
        Task {
            let ok = await kobling.gjor(h, ellers: g, attrs)
            if !ok { Haptikk.melding(.error) }
        }
    }
}

/// Sluttknappene («Hva nå?») som er lekens egne og går rett til rommet: «Spill igjen»/«Neste runde» og variantene
/// («Ny skriverunde», «Samme bunke igjen»). nil = rommets valg (planen, «Velg en annen lek», «Avslutt kvelden»).
func sluttHandling(_ g: String) -> [String: Any]? {
    switch g {
    case "runde", "nytt", "rf-igjen": return ["handling": g]
    default: return nil
    }
}

/// Bingoklatten: en ujevn flekk
struct Klatt: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY), R = min(r.width, r.height) / 2
        let n = 9
        for i in 0..<n {
            let a = Double(i) / Double(n) * .pi * 2, rad = R * (0.78 + 0.22 * (i % 2 == 0 ? 1 : 0.6))
            let pt = CGPoint(x: c.x + CGFloat(cos(a)) * rad, y: c.y + CGFloat(sin(a)) * rad)
            if i == 0 { p.move(to: pt) } else { p.addQuadCurve(to: pt, control: CGPoint(x: c.x + CGFloat(cos(a - 0.35)) * R * 1.05, y: c.y + CGFloat(sin(a - 0.35)) * R * 1.05)) }
        }
        p.closeSubpath()
        return p
    }
}

struct BingoSkjerm: View {
    var m: BgModell
    private var kort: Color { Tema.kort }
    private let tusj = Color(red: 0.55, green: 0.2, blue: 0.75)

    var body: some View {
        ZStack {
            papir.ignoresSafeArea()
            if let d = m.d {
                VStack(spacing: 0) {
                    topp(d)
                    VStack(alignment: .leading, spacing: 12) {
                            brett(d)
                            // «Rekke!» i fire sekunder – og den går bort av seg selv, ikke først når neste melding kommer
                            if !d.ferdig && d.rekkeSiden < 4000 {
                                TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                                    if d.rekkeSiden + m.siden(d) < 4000 { rekkeLapp(d) }
                                }
                            }
                            if d.ferdig {
                                dom(d)
                                BlokkListe(m: m.blokker)
                            } else if !d.bytt.isEmpty {
                                Button(action: { m.trykk("bg-nytt") }) {
                                    Text(d.bytt).font(.archivo(14, vekt: 800)).padding(.horizontal, 14).frame(height: 40)
                                        .background(Capsule().fill(kort)).overlay(Capsule().stroke(blekk, lineWidth: 2))
                                }.buttonStyle(.plain)
                            }
                            Spacer(minLength: 0)
                        }.padding(.horizontal, 16).padding(.bottom, 12)
                }
            }
        }
        .foregroundColor(blekk)
    }

    private func topp(_ d: BgData) -> some View {
        Topplinje(tittel: d.tittel, chip: d.chip, stua: d.stua, mer: d.mer, trykk: { m.trykk($0) }) {
            if !d.spotify.isEmpty, let u = URL(string: d.spotify) {
                Button(action: { UIApplication.shared.open(u) }) {
                    Image(systemName: "music.note.list").font(.system(size: 14, weight: .bold)).frame(width: 34, height: 34)
                        .background(Circle().fill(mint)).overlay(Circle().stroke(morkBlekk, lineWidth: 2)).foregroundColor(morkBlekk)
                }.buttonStyle(.plain)
            }
        }
    }

    // MARK: Brettet – 4 × 4 ruter, klatter, streker og Bingo!
    private func brett(_ d: BgData) -> some View {
        GeometryReader { g in
            let w = g.size.width, celle = (w - 3 * 6) / 4
            ZStack(alignment: .topLeading) {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(celle), spacing: 6), count: 4), spacing: 6) {
                    ForEach(d.ruter) { r in
                        Button(action: { m.trykk("merk", ["i": String(r.id)]) }) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 8).fill(kort)
                                RoundedRectangle(cornerRadius: 8).stroke(blekk, lineWidth: 2)
                                if r.merket {
                                    Klatt().fill(tusj.opacity(0.8)).frame(width: celle * 0.86, height: celle * 0.86)
                                        .rotationEffect(.degrees(Double((r.id * 47) % 50 - 25)))
                                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                                }
                                VStack(spacing: 2) {
                                    Text(r.tittel).font(.archivo(r.tittel.count > 18 ? 9 : 11, vekt: 900)).multilineTextAlignment(.center).lineLimit(4).minimumScaleFactor(0.6)
                                    Text(r.under).font(.archivo(9, vekt: 600)).opacity(0.7).lineLimit(2).minimumScaleFactor(0.6)
                                }.padding(5).foregroundColor(r.merket ? .white : blekk)
                            }
                            .frame(width: celle, height: celle)
                            .animation(.spring(response: 0.35, dampingFraction: 0.55), value: r.merket)
                        }.buttonStyle(.plain).disabled(d.ferdig)
                    }
                }
                // strekene for fulle rekker
                if !(d.ferdig && d.jegBingo) {
                    ForEach(d.linjer) { l in
                        let steg = celle + 6
                        let ax = CGFloat(l.a % 4) * steg + celle / 2, ay = CGFloat(l.a / 4) * steg + celle / 2
                        let zx = CGFloat(l.z % 4) * steg + celle / 2, zy = CGFloat(l.z / 4) * steg + celle / 2
                        Path { p in p.move(to: CGPoint(x: ax, y: ay)); p.addLine(to: CGPoint(x: zx, y: zy)) }
                            .stroke(oransje, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                            .transition(.opacity)
                    }
                }
                if d.ferdig && d.jegBingo {
                    Text("Bingo!").font(.archivo(56, vekt: 900)).foregroundColor(gul).shadow(color: morkBlekk, radius: 0, x: 4, y: 4)
                        .rotationEffect(.degrees(-8)).frame(width: w, height: w)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func rekkeLapp(_ d: BgData) -> some View {
        HStack(spacing: 10) {
            Text(d.rekke.uppercased()).font(.archivo(18, vekt: 900))
            Text(d.rekkeUnder).font(.archivo(14, vekt: 700))
        }
        .padding(.horizontal, 14).padding(.vertical, 10).foregroundColor(morkBlekk)
        .background(RoundedRectangle(cornerRadius: 10).fill(gul)).overlay(RoundedRectangle(cornerRadius: 10).stroke(morkBlekk, lineWidth: 2.5))
        .background(RoundedRectangle(cornerRadius: 10).fill(morkBlekk).offset(x: 3, y: 3))
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func dom(_ d: BgData) -> some View {
        Text(d.domTekst).font(.archivo(20, vekt: 900)).multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(16)
            .foregroundColor(morkBlekk)
            .background(RoundedRectangle(cornerRadius: 14).fill(d.domRett ? mint : oransje))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4))
    }
}
