import SwiftUI
import UIKit
import WebKit

/// Drikke-Yatzy som native skjerm: fem terninger på grønn filt, begeret som rister, holdte terninger på kanten,
/// lappen med straffen og den kjente blokka. Skjermen leser rommet selv (YzData.fraRom)
/// og sender kast, hold og føring rett til rommet. Nettsiden under holder lyden og sluttknappene.
struct YzTerning: Identifiable { let id: Int; let v: Int; let hold: Bool; let ring: Bool }
struct YzCelle { let tekst: String; let mulig: String; let aktiv: Bool; let skriv: Bool; let f: String }
struct YzRad: Identifiable { let id: String; let navn: String; let stil: String; let celler: [YzCelle] }

struct YzData {
    let ferdig: Bool, tittel: String, chip: String, minTur: Bool, jeg: Bool, kast: Int, nr: Int, naa: Double
    let terninger: [YzTerning], kanKaste: Bool, kanHolde: Bool, beger: String, holdt: String
    let yatzy: Bool, lapp: String, lappStil: String, stryk: String
    let hode: [String], aktivKol: Int, rader: [YzRad]
    let vinner: String, vinnerTekst: String, taper: String
    let slutt: [[String: Any]], stua: String, mer: String

    init(_ d: [String: Any]) {
        func s(_ k: String) -> String { d[k] as? String ?? "" }
        func b(_ k: String) -> Bool { d[k] as? Bool ?? false }
        func i(_ k: String) -> Int { (d[k] as? NSNumber)?.intValue ?? 0 }
        ferdig = b("ferdig"); tittel = s("tittel"); chip = s("chip"); minTur = b("minTur"); jeg = b("jeg"); kast = i("kast"); nr = i("nr")
        naa = (d["naa"] as? NSNumber)?.doubleValue ?? 0
        terninger = (d["terninger"] as? [[String: Any]] ?? []).enumerated().map { n, t in
            YzTerning(id: n, v: (t["v"] as? NSNumber)?.intValue ?? 1, hold: t["hold"] as? Bool ?? false, ring: t["ring"] as? Bool ?? false)
        }
        kanKaste = b("kanKaste"); kanHolde = b("kanHolde"); beger = s("beger"); holdt = s("holdt")
        yatzy = b("yatzy"); lapp = s("lapp"); lappStil = s("lappStil"); stryk = s("stryk")
        let bl = d["blokk"] as? [String: Any] ?? [:]
        hode = bl["hode"] as? [String] ?? []; aktivKol = (bl["aktiv"] as? NSNumber)?.intValue ?? -1
        rader = (bl["rader"] as? [[String: Any]] ?? []).map { r in
            YzRad(id: r["f"] as? String ?? "", navn: r["navn"] as? String ?? "", stil: r["stil"] as? String ?? "",
                  celler: (r["celler"] as? [[String: Any]] ?? []).map { c in
                    YzCelle(tekst: c["tekst"] as? String ?? "", mulig: c["mulig"] as? String ?? "", aktiv: c["aktiv"] as? Bool ?? false, skriv: c["skriv"] as? Bool ?? false, f: r["f"] as? String ?? "")
                  })
        }
        vinner = s("vinner"); vinnerTekst = s("vinnerTekst"); taper = s("taper")
        slutt = d["slutt"] as? [[String: Any]] ?? []; stua = d["stua"] as? String ?? "Stua"; mer = d["mer"] as? String ?? "Mer"
    }
}

extension YzData {
    /// Feltene i blokka i rekkefølge (YZF i rom.js)
    static func felter(_ en: Bool) -> [(f: String, navn: String)] {
        let no: [String] = ["Enere", "Toere", "Treere", "Firere", "Femmere", "Seksere", "Ett par", "To par", "Tre like", "Fire like", "Liten straight", "Stor straight", "Hus", "Sjanse", "Yatzy"]
        let eng: [String] = ["Ones", "Twos", "Threes", "Fours", "Fives", "Sixes", "One pair", "Two pairs", "Three of a kind", "Four of a kind", "Small straight", "Large straight", "Full house", "Chance", "Yatzy"]
        let koder: [String] = ["1", "2", "3", "4", "5", "6", "p", "pp", "3l", "4l", "ls", "ss", "hus", "sj", "y"]
        var ut: [(f: String, navn: String)] = []
        for (i, k) in koder.enumerated() { ut.append((f: k, navn: en ? eng[i] : no[i])) }
        return ut
    }

    /// Når verten kan stryke et felt for den som somler (serverklokke, ms) – 0 hvis det ikke er aktuelt
    static func strykFra(_ t: RomTilstand) -> Double {
        guard let s = t.spill, s["type"]?.tekst == "yatzy", t.jegErVert else { return 0 }
        if s["ferdig"]?.liste != nil { return 0 }
        let aktiv: String = s["aktiv"]?.tekst ?? ""
        if aktiv == (t.meg ?? "") { return 0 }
        return (s["trekkVed"]?.tall ?? 0) + (s["somle"]?.tall ?? 0)
    }

    /// Skjermen bygd rett fra rommet: `spill` er serverens visning av Yatzy (nyeVisning i rom.ts).
    /// Samme utregning som yzData i rom.js. `sist` er det nettsiden sendte sist (sluttknappene), `naaMs` serverklokka nå.
    /// Ingenting hvis rommet ikke viser Yatzy.
    static func fraRom(_ t: RomTilstand, sist: [String: Any], naaMs: Double) -> [String: Any]? {
        guard let s = t.spill, s["type"]?.tekst == "yatzy" else { return nil }
        let en = t.lang == "en"
        func T(_ no: String, _ eng: String) -> String { en ? eng : no }
        let meg = t.meg ?? ""
        func navn(_ id: String?) -> String { t.spiller(id)?.navn ?? "?" }
        let vert: Bool = t.jegErVert
        let aktiv: String = s["aktiv"]?.tekst ?? ""
        let minTur: Bool = aktiv == meg && !meg.isEmpty
        let jeg: Bool = minTur || vert
        let hvem: String = minTur ? T("Du", "You") : navn(aktiv)
        let kast = Int(s["kast"]?.tall ?? 0), nr = Int(s["nr"]?.tall ?? 0)
        let fe: [JSONVerdi]? = s["ferdig"]?.liste
        let ferdig: Bool = fe != nil && !(fe ?? []).isEmpty
        let felter = YzData.felter(en)
        func feltNavn(_ f: String) -> String { felter.first { $0.f == f }?.navn ?? f }

        // Lappen: straffen i kastet, eller hva som sist ble ført
        var dr: JSONVerdi? = nil
        if let x = s["drikk"], x.objekt != nil, Int(x["nr"]?.tall ?? -1) == nr, kast > 0 { dr = x }
        let drYatzy: Bool = dr?["yatzy"]?.bool ?? false
        let drEner: Bool = dr?["ener"]?.bool ?? false
        let drFire = Int(dr?["fire"]?.tall ?? 0)
        let sf: JSONVerdi? = s["sistFelt"]?.objekt != nil ? s["sistFelt"] : nil
        var lapp = "", stil = ""
        if drYatzy || drFire > 0 || drEner {
            var deler: [String] = []
            if drYatzy {
                let ut: String = T(" deler ut 5 – eller en shot", minTur ? " hand out 5 – or a shot" : " hands out 5 – or a shot")
                deler.append("YATZY! " + hvem + ut)
            } else if drFire > 0 {
                let drikk: String = minTur ? T("drikk ", "drink ") : hvem + T(" drikker ", " drinks ")
                deler.append(T("Fire like – ", "Four of a kind – ") + drikk + "\(drFire)")
            }
            if drEner {
                let drikk: String = minTur ? T("drikk 2", "drink 2") : hvem + T(" drikker 2", " drinks 2")
                deler.append(T("Ener i kastet – ", "A one in the roll – ") + drikk)
            }
            lapp = deler.joined(separator: " · "); stil = drYatzy ? "gull" : "rod"
        } else if kast == 0, let sf {
            let sfId: String = sf["id"]?.tekst ?? "", sfF: String = sf["f"]?.tekst ?? ""
            let drakk = Int(sf["drakk"]?.tall ?? 0)
            let stroket: Bool = sf["stroket"]?.bool ?? false
            let verdi = Int(s["blokker"]?[sfId]?[sfF]?.tall ?? 0)
            let hvemF: String = sfId == meg ? T("Du", "You") : navn(sfId)
            var hva: String
            if stroket { hva = T(" fikk ", " had ") + feltNavn(sfF) + T(" strøket", " scratched") }
            else if drakk > 0 { hva = T(" strøk ", " scratched ") + feltNavn(sfF) }
            else { hva = T(" førte ", " scored ") + "\(verdi)" + T(" på ", " in ") + feltNavn(sfF) }
            var hale = ""
            if drakk > 0 { hale = (sfId == meg ? T(" – drikk ", " – drink ") : T(" – drikker ", " – drinks ")) + "\(drakk)" }
            lapp = hvemF + hva + hale; stil = drakk > 0 ? "rod" : ""
        }

        var chip: String
        if ferdig { chip = (fe?.first?["navn"]?.tekst ?? "") + T(" vant!", " won!") }
        else if minTur {
            if kast == 0 { chip = T("Din tur – rist begeret", "Your turn – shake the cup") }
            else if kast < 3 { chip = T("Hold, trill igjen eller før", "Hold, roll again or score") }
            else { chip = T("Velg et felt", "Pick a box") }
        } else if jeg { chip = T("Du fører for ", "You play for ") + navn(aktiv) }
        else if kast > 0 { chip = navn(aktiv) + T(" · kast ", " · roll ") + "\(kast)" }
        else { chip = navn(aktiv) + T(" rister begeret", " is shaking the cup") }

        var stryk = ""
        let strykFra = YzData.strykFra(t)
        if !ferdig, strykFra > 0, strykFra - naaMs <= 0 { stryk = T("Stryk et felt for ", "Scratch a box for ") + navn(aktiv) }

        // Blokka
        var ider: [String] = []
        for x in s["ider"]?.liste ?? [] { if let id = x.tekst { ider.append(id) } }
        let kan: Bool = !ferdig && jeg && kast > 0
        func verdi(_ id: String, _ f: String) -> Int? {
            guard let v = s["blokker"]?[id]?[f]?.tall else { return nil }
            return Int(v)
        }
        func ovre(_ id: String) -> Int {
            var sum = 0
            for f in ["1", "2", "3", "4", "5", "6"] { sum += verdi(id, f) ?? 0 }
            return sum
        }
        func celle(_ id: String, tekst: String = "", mulig: String = "", skriv: Bool = false) -> [String: Any] {
            var c: [String: Any] = [:]
            let erAktiv: Bool = id == aktiv && !ferdig
            c["aktiv"] = erAktiv; c["mulig"] = mulig; c["skriv"] = skriv; c["tekst"] = tekst
            return c
        }
        func rad(_ f: String, _ navnTekst: String, _ stilR: String, _ celler: [[String: Any]]) -> [String: Any] {
            var r: [String: Any] = [:]
            r["f"] = f; r["navn"] = navnTekst; r["stil"] = stilR; r["celler"] = celler
            return r
        }
        func felt(_ x: (f: String, navn: String)) -> [String: Any] {
            var celler: [[String: Any]] = []
            for id in ider {
                let v = verdi(id, x.f)
                if kan && id == aktiv && v == nil {
                    let m = Int(s["mulige"]?[x.f]?.tall ?? 0)
                    celler.append(celle(id, mulig: "\(m)"))
                } else {
                    var tekst = ""
                    if let v { tekst = v == 0 ? "–" : "\(v)" }
                    let skriv: Bool = kast == 0 && sf?["id"]?.tekst == id && sf?["f"]?.tekst == x.f
                    celler.append(celle(id, tekst: tekst, skriv: skriv))
                }
            }
            return rad(x.f, x.navn, "", celler)
        }
        var rader: [[String: Any]] = []
        for x in felter.prefix(6) { rader.append(felt(x)) }
        var sumC: [[String: Any]] = [], bonusC: [[String: Any]] = [], totalC: [[String: Any]] = []
        for id in ider {
            let o = ovre(id)
            sumC.append(celle(id, tekst: "\(o)"))
            bonusC.append(celle(id, tekst: o >= 63 ? "50" : ""))
            let total = Int(s["summer"]?[id]?.tall ?? 0)
            totalC.append(celle(id, tekst: "\(total)"))
        }
        rader.append(rad("sum", T("Sum", "Sum"), "sum", sumC))
        rader.append(rad("bonus", "Bonus", "bonus", bonusC))
        for x in felter.dropFirst(6) { rader.append(felt(x)) }
        rader.append(rad("total", "Total", "total", totalC))
        var hode: [String] = []
        for id in ider { hode.append(id == meg ? T("Du", "You") : navn(id)) }
        var blokk: [String: Any] = [:]
        let aktivKol: Int = ferdig ? -1 : (ider.firstIndex(of: aktiv) ?? -1)
        blokk["hode"] = hode; blokk["aktiv"] = NSNumber(value: aktivKol); blokk["rader"] = rader

        var terninger: [[String: Any]] = []
        let hold: [JSONVerdi] = s["hold"]?.liste ?? []
        for (i, x) in (s["terninger"]?.liste ?? []).enumerated() {
            let v = Int(x.tall ?? 1)
            let holdt: Bool = kast > 0 && i < hold.count && (hold[i].bool ?? false)
            let ring: Bool = drEner && v == 1
            var tn: [String: Any] = [:]
            tn["v"] = NSNumber(value: v); tn["hold"] = holdt; tn["ring"] = ring
            terninger.append(tn)
        }

        var d: [String: Any] = [:]
        d["ferdig"] = ferdig; d["tittel"] = T("Drikke-Yatzy", "Drinking Yahtzee"); d["chip"] = chip
        d["minTur"] = minTur; d["jeg"] = jeg; d["kast"] = NSNumber(value: kast); d["nr"] = NSNumber(value: nr); d["naa"] = NSNumber(value: naaMs)
        d["terninger"] = terninger
        let kanKaste: Bool = !ferdig && jeg && kast < 3
        let kanHolde: Bool = !ferdig && jeg && kast > 0 && kast < 3
        d["kanKaste"] = kanKaste; d["kanHolde"] = kanHolde
        d["beger"] = T("Trykk på begeret", "Tap the cup"); d["holdt"] = T("Holdt", "Held")
        d["yatzy"] = drYatzy; d["lapp"] = lapp; d["lappStil"] = stil; d["stryk"] = stryk
        d["blokk"] = blokk
        var vinner = "", vinnerTekst = "", taper = ""
        if ferdig, let fe, let forst = fe.first, let sistemann = fe.last {
            vinner = forst["navn"]?.tekst ?? ""
            vinnerTekst = "\(Int(forst["sum"]?.tall ?? 0))" + T(" poeng · deler ut 5", " points · hands out 5")
            taper = (sistemann["navn"]?.tekst ?? "") + T(" tapte og drikker opp.", " lost and finishes their drink.")
            // Sluttknappene («Spill igjen» og kvelden) bygger nettsiden
            if (sist["ferdig"] as? Bool) == true, let slutt = sist["slutt"] { d["slutt"] = slutt }
        }
        d["vinner"] = vinner; d["vinnerTekst"] = vinnerTekst; d["taper"] = taper
        d["stua"] = T("Stua", "Lounge"); d["mer"] = T("Mer", "More")
        return d
    }
}

@MainActor
@Observable
final class YzModell {
    var d: YzData? = nil
    /// Terningene som er i lufta i et nytt kast (settes før de nye tallene vises, så ingen ser dem lande på forhånd)
    var iLufta: Set<Int> = []
    let blokker = KortModell()
    @ObservationIgnored private var avvik: Double = 0
    private let kobling = LekKobling("yz")
    /// Det nettsiden sendte sist – reserven til rommet er hentet, og kilden til sluttknappene
    @ObservationIgnored private var sist: [String: Any] = [:]
    /// Rommet klokka sist ble stilt etter: servertiden i et svar gjelder bare idet svaret kommer
    @ObservationIgnored private var klokkeVersjon = -1
    /// Vekker skjermen når verten får lov til å stryke for den som somler
    @ObservationIgnored private var strykTimer: Task<Void, Never>? = nil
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
        kobling.ta(dict) { _ in [] }   // Yatzy har ingen figurer
        bygg()
    }

    /// Leken er over på denne telefonen
    func slipp() {
        kobling.slipp(); strykTimer?.cancel(); strykTimer = nil
        d = nil; iLufta = []; sist = [:]; klokkeVersjon = -1
    }

    private func naaMs() -> Double { Date().timeIntervalSince1970 * 1000 + avvik }

    /// Rommet når det er hentet og viser Yatzy – ellers skjermen nettsiden sendte
    private func bygg() {
        var dict: [String: Any]? = nil
        if let t = kobling.tilstand("yatzy") {
            if t.versjon != klokkeVersjon {
                klokkeVersjon = t.versjon
                if t.naa > 0 { avvik = t.naa - Date().timeIntervalSince1970 * 1000 }
            }
            let naa = naaMs()
            dict = YzData.fraRom(t, sist: sist, naaMs: naa)
            // Verten: tegn på nytt når minuttet er gått, så «Stryk et felt for …» dukker opp
            strykTimer?.cancel(); strykTimer = nil
            let fra = YzData.strykFra(t)
            if fra > naa {
                let vent = UInt64((fra - naa + 200) * 1_000_000)
                strykTimer = Task { [weak self] in
                    try? await Task.sleep(nanoseconds: vent)
                    if Task.isCancelled { return }
                    self?.bygg()
                }
            }
        }
        if dict == nil, !sist.isEmpty { dict = sist }
        guard let dict else { return }
        let ny = YzData(dict)
        blokker.sett(["blokker": ny.slutt, "naa": NSNumber(value: naaMs())])
        if ny.kast > 0, ny.nr != d?.nr { iLufta = Set(ny.terninger.filter { !$0.hold }.map { $0.id }) }
        d = ny
    }

    /// Kast, hold, føring, stryk og «Spill igjen» går rett til rommet. Stua, Mer og rommets sluttvalg eier nettsiden.
    func trykk(_ g: String, _ attrs: [String: String] = [:]) {
        Haptikk.trykk()
        var handling: [String: Any] = [:]
        if g == "yz-kast" || g == "yz-stryk" {
            handling["handling"] = g
        } else if g == "yz-hold", let i = Int(attrs["i"] ?? "") {
            handling["handling"] = g; handling["i"] = i
        } else if g == "yz-felt", let f = attrs["f"], !f.isEmpty {
            handling["handling"] = g; handling["f"] = f
        } else if let s = sluttHandling(g) {
            handling = s
        } else {
            kobling.trykkNett(g, attrs); return
        }
        // Terninglyden spiller nettsiden selv når den får trykket: her må vi be om den
        if g == "yz-kast", kobling.direkte { kobling.lyd("terning") }
        let h = handling
        Task { _ = await kobling.gjor(h, ellers: g, attrs) }
    }
}

struct YatzySkjerm: View {
    var m: YzModell
    @Environment(\.accessibilityReduceMotion) private var rolig
    @State private var ristP: CGFloat = 1
    private var kort: Color { Tema.kort }
    private let filt = Color(red: 0.118, green: 0.361, blue: 0.227)
    private let filtLys = Color(red: 0.173, green: 0.478, blue: 0.306)
    private let tre = Color(red: 0.42, green: 0.227, blue: 0.118)
    private let messing = Color(red: 0.784, green: 0.573, blue: 0.29)

    var body: some View {
        ZStack {
            papir.ignoresSafeArea()
            if let d = m.d {
                GeometryReader { g in
                    // Brettet krymper litt på små telefoner, så hele blokka får plass uten å bla
                    let brettH = min(232, max(176, g.size.height * 0.3))
                    VStack(spacing: 0) {
                        topp(d)
                        VStack(alignment: .leading, spacing: 8) {
                            if d.ferdig {
                                slutt(d)
                            } else {
                                brett(d, h: brettH)
                                if !d.lapp.isEmpty { lapp(d.lapp, d.lappStil) }
                            }
                            blokk(d)
                            if !d.stryk.isEmpty {
                                Button(action: { m.trykk("yz-stryk") }) {
                                    Text(d.stryk).font(.archivo(13, vekt: 800)).padding(.horizontal, 12).frame(height: 38)
                                        .background(Capsule().fill(kort)).overlay(Capsule().stroke(blekk, lineWidth: 2))
                                }.buttonStyle(.plain)
                            }
                            if d.ferdig { BlokkListe(m: m.blokker) }
                        }.padding(.horizontal, 16).padding(.bottom, 10)
                    }
                }
            }
        }
        .foregroundColor(blekk)
        .onChange(of: m.d?.nr) { _ in kast() }
    }

    /// Et nytt kast: begeret ristes, og terningene trilles ut av det én og én – som på nettet
    private func kast() {
        guard let d = m.d, d.kast > 0 else { m.iLufta = []; return }
        var stille = Transaction(); stille.disablesAnimations = true
        withTransaction(stille) { ristP = 0 }
        withAnimation(.linear(duration: rolig ? 0.01 : 0.42)) { ristP = 1 }
        for (k, i) in m.iLufta.sorted().enumerated() {
            let vent: Double = rolig ? 0 : 0.26 + Double(k) * 0.045
            let modell = m, stille = rolig
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(vent * 1_000_000_000))
                withAnimation(stille ? .easeOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.7)) { _ = modell.iLufta.remove(i) }
            }
        }
    }

    private func topp(_ d: YzData) -> some View {
        Topplinje(tittel: d.tittel, chip: d.chip, uthevet: d.minTur, stua: d.stua, mer: d.mer, trykk: { m.trykk($0) })
    }

    // MARK: Brettet – filt, holdt-kant øverst, terningene, begeret til høyre
    private func brett(_ d: YzData, h: CGFloat) -> some View {
        GeometryReader { g in
            let w = g.size.width
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 14).fill(RadialGradient(colors: [filtLys, filt, Color(red: 0.09, green: 0.28, blue: 0.18)], center: UnitPoint(x: 0.4, y: 0.6), startRadius: 10, endRadius: w))
                RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3)
                // kanten der holdte terninger ligger
                HStack(spacing: 4) {
                    Text(d.holdt.uppercased()).font(.archivo(10, vekt: 900)).foregroundColor(lys.opacity(0.75))
                    Rectangle().fill(messing.opacity(0.5)).frame(height: 2)
                }.padding(.horizontal, 12).padding(.top, 10)
                // kast 1 · 2 · 3
                HStack(spacing: 5) { ForEach(0..<3, id: \.self) { i in Circle().fill(i < d.kast ? gul : lys.opacity(0.25)).frame(width: 8, height: 8) } }
                    .padding(.leading, 12).padding(.top, 50)
                // terningene: i lufta ligger de i begeret, snudd og usynlige – så triller de ut til plassen sin
                ForEach(d.terninger) { t in
                    let p = plass(t, w, h, d.nr)
                    let fly = m.iLufta.contains(t.id)
                    terning(t, kanHolde: d.kanHolde, borte: d.kast == 0)
                        .rotationEffect(.degrees(fly ? p.r + 220 : p.r))
                        .scaleEffect(fly ? 0.9 : 1)
                        .opacity(fly ? 0 : 1)
                        .position(x: fly ? w - 52 : p.x, y: fly ? h * 0.62 : p.y)
                        .animation(.spring(response: 0.45, dampingFraction: 0.65), value: t.hold)
                }
                // begeret
                HStack { Spacer(); beger(d).padding(.trailing, 14) }.padding(.top, h * 0.3)
                if d.yatzy {
                    Text("YATZY!").font(.system(size: 50, weight: .heavy, design: .serif)).italic().foregroundColor(lys)
                        .shadow(color: morkBlekk, radius: 0, x: 3, y: 3).rotationEffect(.degrees(-6))
                        .frame(maxWidth: .infinity, maxHeight: .infinity).transition(.scale.combined(with: .opacity))
                }
            }
        }
        .frame(height: h)
    }

    /// Hvor terningen ligger: holdt → på kanten øverst, ellers i rulleområdet – litt ulikt for hvert kast, så de aldri lander helt likt
    private func plass(_ t: YzTerning, _ w: CGFloat, _ h: CGFloat, _ nr: Int) -> (x: CGFloat, y: CGFloat, r: Double) {
        let hvile: [(CGFloat, CGFloat, Double)] = [(0.08, 110, -10), (0.3, 170, 12), (0.5, 105, -5), (0.68, 165, 16), (0.1, 190, 8)]
        if t.hold { return (24 + CGFloat(t.id) * 52, 34, 0) }
        let b = hvile[t.id % hvile.count]
        let fro = abs((nr &* 7919 &+ t.id &* 104729) % 65536)
        let jx = CGFloat(fro % 21 - 10) / 10 * 0.035, jy = CGFloat((fro / 21) % 17 - 8), jr = Double((fro / 357) % 31 - 15)
        return (24 + (b.0 + jx) * (w - 120), (b.1 + jy) * h / 232, b.2 + jr)
    }

    private func terning(_ t: YzTerning, kanHolde: Bool, borte: Bool) -> some View {
        Button(action: { m.trykk("yz-hold", ["i": String(t.id)]) }) {
            ZStack {
                RoundedRectangle(cornerRadius: 9).fill(lys)
                RoundedRectangle(cornerRadius: 9).stroke(morkBlekk, lineWidth: 2.5)
                if t.ring { RoundedRectangle(cornerRadius: 9).stroke(oransje, lineWidth: 3).padding(-4) }
                prikker(t.v)
            }
            .frame(width: 40, height: 40)
            .shadow(color: morkBlekk.opacity(0.5), radius: 0, x: 2, y: 2)
            .opacity(borte ? 0 : 1)
        }.buttonStyle(.plain).disabled(!kanHolde || borte)
    }

    private func prikker(_ v: Int) -> some View {
        let paa: [Int] = [[], [5], [1, 9], [1, 5, 9], [1, 3, 7, 9], [1, 3, 5, 7, 9], [1, 3, 4, 6, 7, 9]][max(0, min(6, v))]
        return VStack(spacing: 3) {
            ForEach(0..<3, id: \.self) { r in
                HStack(spacing: 3) {
                    ForEach(0..<3, id: \.self) { c in
                        Circle().fill(paa.contains(r * 3 + c + 1) ? (v == 1 ? rust : morkBlekk) : .clear).frame(width: v == 1 ? 11 : 7, height: v == 1 ? 11 : 7)
                    }
                }
            }
        }
    }

    /// Begeret: trykk for å riste og trille
    private func beger(_ d: YzData) -> some View {
        Button(action: { m.trykk("yz-kast") }) {
            VStack(spacing: 4) {
                ZStack {
                    Path { p in p.move(to: CGPoint(x: 8, y: 8)); p.addLine(to: CGPoint(x: 70, y: 8)); p.addLine(to: CGPoint(x: 62, y: 90)); p.addLine(to: CGPoint(x: 16, y: 90)); p.closeSubpath() }
                        .fill(tre).overlay(Path { p in p.move(to: CGPoint(x: 8, y: 8)); p.addLine(to: CGPoint(x: 70, y: 8)); p.addLine(to: CGPoint(x: 62, y: 90)); p.addLine(to: CGPoint(x: 16, y: 90)); p.closeSubpath() }.stroke(morkBlekk, lineWidth: 3))
                    Path { p in p.move(to: CGPoint(x: 8, y: 8)); p.addLine(to: CGPoint(x: 70, y: 8)) }.stroke(morkBlekk, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    Path { p in p.move(to: CGPoint(x: 12, y: 26)); p.addLine(to: CGPoint(x: 66, y: 26)); p.move(to: CGPoint(x: 14, y: 72)); p.addLine(to: CGPoint(x: 64, y: 72)) }.stroke(messing, lineWidth: 4)
                }
                .frame(width: 78, height: 96)
                .modifier(Rist(p: ristP))
                .opacity(d.kanKaste ? 1 : 0.55)
                if d.kanKaste && d.kast == 0 { Text(d.beger.uppercased()).font(.archivo(10, vekt: 900)).foregroundColor(lys).multilineTextAlignment(.center).frame(width: 90) }
            }
        }.buttonStyle(.plain).disabled(!d.kanKaste)
    }

    /// Lappen: «Ener i kastet – drikk 2», skrevet litt skjevt
    private func lapp(_ t: String, _ stil: String) -> some View {
        Text(t).font(.archivo(15, vekt: 900)).foregroundColor(morkBlekk).padding(.horizontal, 12).padding(.vertical, 6)
            .background(Rectangle().fill(stil == "gull" ? gul : stil == "rod" ? Color(red: 1, green: 0.85, blue: 0.8) : lys))
            .overlay(Rectangle().stroke(morkBlekk, lineWidth: 2.5))
            .background(Rectangle().fill(morkBlekk).offset(x: 3, y: 3))
            .rotationEffect(.degrees(-1.5))
            .padding(.vertical, 4)
    }

    // MARK: Blokka – navnene øverst, feltene, summer; mulige felt kan trykkes
    private func blokk(_ d: YzData) -> some View {
        let kol = max(1, d.hode.count), n = d.rader.count + 1
        return GeometryReader { g in
            let rh = max(16, min(30, floor((g.size.height - 8) / CGFloat(n))))
            let navnB = min(96, g.size.width * 0.27)
            let cw = max(28, floor((g.size.width - navnB - 18) / CGFloat(kol)))
            VStack(spacing: 0) {
                rad(navn: "Yatzy", stil: "hode", celler: d.hode.enumerated().map { i, n in YzCelle(tekst: n, mulig: "", aktiv: i == d.aktivKol, skriv: false, f: "") }, rh: rh, navnB: navnB, cw: cw)
                ForEach(d.rader) { r in rad(navn: r.navn, stil: r.stil, celler: r.celler, rh: rh, navnB: navnB, cw: cw) }
            }
            .background(Color(red: 0.984, green: 0.98, blue: 0.957))
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(morkBlekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 4).fill(morkBlekk).offset(x: 4, y: 4))
        }
        .frame(maxHeight: .infinity)
    }

    private func rad(navn: String, stil: String, celler: [YzCelle], rh: CGFloat, navnB: CGFloat, cw: CGFloat) -> some View {
        let sum = stil == "sum" || stil == "bonus" || stil == "total" || stil == "hode"
        let fs = min(13, rh * 0.52)
        return HStack(spacing: 0) {
            Text(navn).font(.archivo(fs - 1, vekt: sum ? 900 : 700)).foregroundColor(morkBlekk).lineLimit(1).minimumScaleFactor(0.7)
                .frame(width: navnB, alignment: .leading).padding(.leading, 8)
            ForEach(Array(celler.enumerated()), id: \.offset) { _, c in
                Group {
                    if !c.mulig.isEmpty {
                        Button(action: { m.trykk("yz-felt", ["f": c.f]) }) {
                            Text(c.mulig).font(.archivo(fs + 1, vekt: 900)).foregroundColor(morkBlekk).frame(width: cw - 6, height: rh - 5)
                                .background(RoundedRectangle(cornerRadius: 6).fill(gul)).overlay(RoundedRectangle(cornerRadius: 6).stroke(morkBlekk, lineWidth: 2))
                        }.buttonStyle(.plain)
                    } else {
                        Text(c.tekst).font(.archivo(stil == "total" ? fs + 2 : fs, vekt: sum ? 900 : 700)).foregroundColor(c.skriv ? rust : morkBlekk)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                }
                .frame(width: cw, height: rh)
                .background(c.aktiv ? gul.opacity(0.22) : .clear)
            }
        }
        .frame(height: rh)
        .background(stil == "hode" ? gul.opacity(0.5) : stil == "total" ? Color(red: 0.95, green: 0.93, blue: 0.86) : .clear)
        .overlay(Rectangle().fill(morkBlekk.opacity(stil == "hode" || sum ? 0.6 : 0.18)).frame(height: 1), alignment: .bottom)
    }

    // MARK: Slutten – vinneren og taperen
    @ViewBuilder private func slutt(_ d: YzData) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(d.vinner).font(.archivo(28, vekt: 900))
            Text(d.vinnerTekst).font(.archivo(15, vekt: 700)).opacity(0.75)
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(mint)).foregroundColor(morkBlekk)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4))
        if !d.taper.isEmpty { lapp(d.taper, "rod") }
    }
}

/// Begeret som ristes: noen raske vipp rundt bunnen som dør ut (p går 0 → 1)
private struct Rist: GeometryEffect {
    var p: CGFloat
    var animatableData: CGFloat { get { p } set { p = newValue } }
    func effectValue(size: CGSize) -> ProjectionTransform {
        let d = 1 - p, b = sin(p * .pi * 6)
        let t = CGAffineTransform(translationX: size.width / 2, y: size.height - abs(b) * 4 * d)
            .rotated(by: b * 0.16 * d)
            .translatedBy(x: -size.width / 2, y: -size.height)
        return ProjectionTransform(t)
    }
}
