import SwiftUI
import UIKit
import AVFoundation
import WebKit

/// Veddeløpet som native skjerm: fire ess galopperer på grønn bane, sidekortene snus ett og ett, du vedder på en bane
/// og setter innsats. Skjermen leser rommet selv (VlData.fraRom) og sender veddemålet rett til rommet.
/// Nettsiden under driver løpet og holder musikken, kommentatoren og sluttknappene.
struct VlSide: Identifiable { let id: Int; let snudd: Bool; let v: String; let f: String; let rod: Bool }
struct VlHode: Identifiable { let id: String; let png: String; let oi: Bool }
struct VlBane: Identifiable { let id: String; let navn: String; let pos: Int; let rod: Bool; let valgt: Bool; let vant: Bool; let hoder: [VlHode] }

struct VlData {
    let fase: String, runde: Int, n: Int, naa: Double
    let tittel: String, chip: String, hjelp: String
    let sider: [VlSide], baner: [VlBane]
    let sats: Int, satsTekst: String, status: String, statusHoder: [VlHode]
    let frist: Double, fristTekst: String, start: String
    let sist: [String: Any], dom: [String: Any]
    let slutt: [[String: Any]]
    let stua: String, mer: String

    init(_ d: [String: Any]) {
        fase = d["fase"] as? String ?? ""; runde = (d["runde"] as? NSNumber)?.intValue ?? 1; n = (d["n"] as? NSNumber)?.intValue ?? 0; naa = (d["naa"] as? NSNumber)?.doubleValue ?? 0
        tittel = d["tittel"] as? String ?? ""; chip = d["chip"] as? String ?? ""; hjelp = d["hjelp"] as? String ?? ""
        sider = (d["sider"] as? [[String: Any]] ?? []).enumerated().map { i, s in
            VlSide(id: i, snudd: s["snudd"] as? Bool ?? false, v: s["v"] as? String ?? "", f: s["f"] as? String ?? "", rod: s["rod"] as? Bool ?? false)
        }
        func hoder(_ l: Any?) -> [VlHode] { (l as? [[String: Any]] ?? []).map { VlHode(id: $0["id"] as? String ?? "", png: $0["png"] as? String ?? "", oi: $0["oi"] as? Bool ?? false) } }
        baner = (d["baner"] as? [[String: Any]] ?? []).map { b in
            VlBane(id: b["f"] as? String ?? "", navn: b["navn"] as? String ?? "", pos: (b["pos"] as? NSNumber)?.intValue ?? 0, rod: b["rod"] as? Bool ?? false,
                   valgt: b["valgt"] as? Bool ?? false, vant: b["vant"] as? Bool ?? false, hoder: hoder(b["hoder"]))
        }
        sats = (d["sats"] as? NSNumber)?.intValue ?? 2; satsTekst = d["satsTekst"] as? String ?? ""
        status = d["status"] as? String ?? ""; statusHoder = hoder(d["statusHoder"])
        frist = (d["frist"] as? NSNumber)?.doubleValue ?? 0; fristTekst = d["fristTekst"] as? String ?? ""; start = d["start"] as? String ?? ""
        sist = d["sist"] as? [String: Any] ?? [:]; dom = d["dom"] as? [String: Any] ?? [:]
        slutt = d["slutt"] as? [[String: Any]] ?? []
        stua = d["stua"] as? String ?? "Stua"; mer = d["mer"] as? String ?? "Mer"
    }
}

/// Det skjermen husker fra trekk til trekk i et løp (vlTrukket, vlAntSnudd og vlFaltPaa i rom.js), med nøkkel «runde:trekk»
struct VlMinne {
    var trukket: [String: String] = [:]
    var antSnudd: [String: Int] = [:]
    var faltPaa: [String: String] = [:]
}

extension VlData {
    static let farger: [String] = ["♥", "♠", "♦", "♣"]
    static func navn(_ f: String, en: Bool) -> String {
        let no: [String: String] = ["♥": "Hjerter", "♠": "Spar", "♦": "Ruter", "♣": "Kløver"]
        let eng: [String: String] = ["♥": "Hearts", "♠": "Spades", "♦": "Diamonds", "♣": "Clubs"]
        return (en ? eng : no)[f] ?? ""
    }

    /// Teksten under det siste kortet og stemningen som farger raden (vlSistTekst i rom.js)
    static func sistTekst(_ s: JSONVerdi, en: Bool, minne: inout VlMinne) -> (tekst: String, stemning: String) {
        func T(_ no: String, _ eng: String) -> String { en ? eng : no }
        let f: String = s["sist"]?["f"]?.tekst ?? ""
        func posAv(_ x: String) -> Int { Int(s["pos"]?[x]?.tall ?? 0) }
        let p = min(8, posAv(f))
        let n: String = VlData.navn(f, en: en)
        let lite: String = n.lowercased()
        let r = Int(s["runde"]?.tall ?? 1), nr = Int(s["n"]?.tall ?? 0)
        let nok = "\(r):\(nr)", forr = "\(r):\(nr - 1)"
        var ant = 0
        for x in s["snudd"]?.liste ?? [] { if x.bool == true { ant += 1 } }
        let k: JSONVerdi? = ant > 0 ? s["bane"]?[ant - 1] : nil
        minne.trukket[nok] = f; minne.antSnudd[nok] = ant
        if minne.faltPaa[nok] == nil {
            var falt = ""
            if let forrige = minne.antSnudd[forr], ant > forrige, let kf = k?["f"]?.tekst { falt = kf }
            minne.faltPaa[nok] = falt
        }
        let falt: String = minne.faltPaa[nok] ?? ""
        var maks = 0, minst = Int.max
        for x in VlData.farger where x != f { maks = max(maks, posAv(x)); minst = min(minst, posAv(x)) }
        let ferdig: Bool = s["fase"]?.tekst == "ferdig"
        if ferdig && s["vinner"]?.tekst == f { return (n + T(" i mål!", " crosses the line!"), "maal") }
        if falt == f { return (n + T(" fram – og rett tilbake!", " up – and straight back!"), "ned") }
        if !falt.isEmpty {
            let faltNavn: String = VlData.navn(falt, en: en).lowercased()
            return (n + T(" fram – ", " up – ") + faltNavn + T(" faller tilbake!", " falls back!"), "ned")
        }
        if minne.faltPaa[forr] == f { return (n + T(" reiser seg igjen!", " bounces back!"), "opp") }
        if p == 7 { return (n + T(" er ett steg fra mål!", " is one step from the finish!"), "opp") }
        if p == maks + 1 { return (n + T(" tar ledelsen!", " takes the lead!"), "leder") }
        if p - maks >= 2 { return (n + T(" drar ifra!", " pulls away!"), "leder") }
        if minne.trukket[forr] == f {
            let valg: [String] = [n + T(" igjen!", " again!"), T("Og igjen ", "And again, ") + lite + "!", n + T(" vil ikke stoppe!", " won’t stop!")]
            return (valg[nr % 3], "opp")
        }
        if p - 1 < minst { return (n + T(" henter inn!", " is catching up!"), "opp") }
        if p == maks { return (n + T(" er oppe på siden!", " draws level!"), "fram") }
        let valg: [String] = [n + T(" rykker fram", " moves up"), T("Fart i " + lite, n + " speeds up"), n + T(" tar et steg", " takes a step"), T("Der kommer ", "Here comes ") + lite + "!"]
        return (valg[nr % 4], "fram")
    }

    /// Skjermen bygd rett fra rommet: `spill` er serverens visning av Veddeløpet (ekstraVisning i rom.ts).
    /// Samme utregning som vlData i rom.js. `sats` er innsatsen som står på skjermen, `sist` det nettsiden
    /// sendte sist (sluttknappene). Ingenting hvis rommet ikke viser Veddeløpet.
    static func fraRom(_ t: RomTilstand, hoder: [String: [String: String]], sist: [String: Any], sats: Int, minne: inout VlMinne) -> [String: Any]? {
        guard let s = t.spill, s["type"]?.tekst == "veddelopet" else { return nil }
        let en = t.lang == "en"
        func T(_ no: String, _ eng: String) -> String { en ? eng : no }
        let f: String = s["fase"]?.tekst ?? "vedd"
        let vinner: String = s["vinner"]?.tekst ?? ""
        let vm: [String: JSONVerdi] = s["veddemaal"]?.objekt ?? [:]
        // De som har veddet, i samme rekkefølge som i rommet
        var veddet: [String] = []
        for sp in t.spillere where vm[sp.id] != nil { veddet.append(sp.id) }
        for id in vm.keys.sorted() where !veddet.contains(id) { veddet.append(id) }
        let antVeddet = veddet.count, alle = t.spillere.count
        let mv: JSONVerdi? = s["mittVeddemaal"]?.objekt != nil ? s["mittVeddemaal"] : nil
        let minFarge: String = mv?["farge"]?.tekst ?? ""
        func hode(_ id: String, _ oi: Bool) -> [String: Any] {
            var h: [String: Any] = [:]
            h["id"] = id; h["png"] = figurPng(hoder, id, oi: oi); h["oi"] = oi
            return h
        }

        var d: [String: Any] = [:]
        d["fase"] = f; d["runde"] = NSNumber(value: Int(s["runde"]?.tall ?? 1)); d["n"] = NSNumber(value: Int(s["n"]?.tall ?? 0))
        d["naa"] = NSNumber(value: t.naa)
        d["tittel"] = T("Veddeløpet", "The horse race")
        var chip: String, hjelp = ""
        if f == "vedd" {
            chip = antVeddet >= alle ? T("Klar … ferdig …", "Ready … set …") : T("Vedd på en hest", "Bet on a horse")
            hjelp = T("Trykk på banen du tror vinner.", "Tap the lane you think wins.")
        } else if f == "lop" {
            chip = T("Løpet går!", "They’re off!")
            hjelp = T("Ett kort i sekundet. Sidekortene sender en hest ett steg tilbake.", "One card a second. Side cards send a horse one step back.")
        } else {
            chip = VlData.navn(vinner, en: en) + T(" vant!", " won!")
        }
        d["chip"] = chip; d["hjelp"] = hjelp

        var sider: [[String: Any]] = []
        let snuddL: [JSONVerdi] = s["snudd"]?.liste ?? []
        for (i, k) in (s["bane"]?.liste ?? []).enumerated() {
            let kf: String = k["f"]?.tekst ?? ""
            let harKort: Bool = !kf.isEmpty
            let snudd: Bool = harKort || (i < snuddL.count && snuddL[i].bool == true)
            var x: [String: Any] = [:]
            x["snudd"] = snudd; x["f"] = kf; x["rod"] = harKort && rodFarge(kf)
            x["v"] = harKort ? kortVerdi(Int(k["v"]?.tall ?? 0), en: en) : ""
            sider.append(x)
        }
        d["sider"] = sider

        var baner: [[String: Any]] = []
        for x in VlData.farger {
            let vant: Bool = vinner == x
            var hodene: [[String: Any]] = []
            for id in veddet where vm[id]?["farge"]?.tekst == x { hodene.append(hode(id, f == "ferdig" && !vant)) }
            var bn: [String: Any] = [:]
            bn["f"] = x; bn["navn"] = VlData.navn(x, en: en); bn["pos"] = NSNumber(value: min(8, Int(s["pos"]?[x]?.tall ?? 0)))
            bn["rod"] = rodFarge(x); bn["valgt"] = minFarge == x; bn["vant"] = vant; bn["hoder"] = hodene
            baner.append(bn)
        }
        d["baner"] = baner

        d["sats"] = NSNumber(value: sats); d["satsTekst"] = T("Innsats", "Stake")
        var status: String = T("Alle har veddet – løpet starter …", "Everyone’s in – the race starts …")
        if antVeddet < alle {
            let av: String = T(" av ", " of "), har: String = T(" har veddet", " have bet")
            status = "\(antVeddet)" + av + "\(alle)" + har
        }
        d["status"] = status
        var statusHoder: [[String: Any]] = []
        if f == "vedd" { for id in veddet { statusHoder.append(hode(id, false)) } }
        d["statusHoder"] = statusHoder
        let frist: Double = f == "vedd" ? (s["frist"]?.tall ?? 0) : 0
        d["frist"] = NSNumber(value: frist); d["fristTekst"] = T("sekunder til løpet starter", "seconds until the race starts")
        let kanStarte: Bool = f == "vedd" && t.jegErVert && antVeddet > 0 && antVeddet < alle
        d["start"] = kanStarte ? T("Start løpet nå", "Start the race now") : ""

        if f != "vedd", let sk = s["sist"], sk.objekt != nil {
            let sf: String = sk["f"]?.tekst ?? ""
            let info = VlData.sistTekst(s, en: en, minne: &minne)
            var x: [String: Any] = [:]
            x["v"] = kortVerdi(Int(sk["v"]?.tall ?? 0), en: en); x["f"] = sf; x["rod"] = rodFarge(sf)
            x["tekst"] = info.tekst; x["stemning"] = info.stemning
            d["sist"] = x
        }
        if f == "ferdig", let mv {
            let slurker = Int(mv["slurker"]?.tall ?? 0)
            let rett: Bool = vinner == minFarge
            let tekst: String = rett ? T("Du vant! Del ut ", "You won! Hand out ") + "\(slurker * 2)" : T("Du tapte – drikk ", "You lost – drink ") + "\(slurker)"
            var x: [String: Any] = [:]
            x["rett"] = rett; x["tekst"] = tekst
            d["dom"] = x
        }
        // Sluttknappene («Spill igjen» og kvelden) bygger nettsiden
        if f == "ferdig", (sist["fase"] as? String) == "ferdig", let slutt = sist["slutt"] { d["slutt"] = slutt }
        d["stua"] = T("Stua", "Lounge"); d["mer"] = T("Mer", "More")
        return d
    }
}

@MainActor
@Observable
final class VlModell: HarFigurer {
    var d: VlData? = nil
    /// Knappene på slutten (Spill igjen, Velg en annen lek …) kommer som blokker og tegnes av BlokkListe
    let blokker = KortModell()
    @ObservationIgnored private(set) var avvik: Double = 0
    private let kobling = LekKobling("vl")
    /// Musikken og kommentatoren (vertens telefon er høyttaleren når ingen TV er koblet til)
    @ObservationIgnored private let kommentator = VlKommentator()
    /// Det nettsiden sendte sist – reserven til rommet er hentet, og kilden til sluttknappene
    @ObservationIgnored private var sist: [String: Any] = [:]
    /// Innsatsen som står på skjermen (1–10) – følger veddemålet ditt når du har veddet
    @ObservationIgnored private var sats = 2
    @ObservationIgnored private var minne = VlMinne()
    /// Rommet klokka sist ble stilt etter: servertiden i et svar gjelder bare idet svaret kommer
    @ObservationIgnored private var klokkeVersjon = -1
    /// Klokka nettsiden drev: «tid ute» for veddingen, og vertens telefon snur ett kort om gangen i løpet (vlDriv)
    private let klokke = LekKlokke()
    /// Når denne telefonen sist ba om et kort (telefonens klokke, ms) – 0 utenom løpet
    @ObservationIgnored private var sistSnu: Double = 0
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
        // Til rommet er hentet, er det nettsiden som holder innsatsen
        if !kobling.direkte, let n = (dict["sats"] as? NSNumber)?.intValue { sats = max(1, min(10, n)) }
        kobling.ta(dict) { d in
            // Eldre rom.js: figurene ligger i selve skjermdataene
            var ut: [(id: String, oi: Bool, png: String)] = []
            var lister: [[[String: Any]]] = [d["statusHoder"] as? [[String: Any]] ?? []]
            for b in d["baner"] as? [[String: Any]] ?? [] { lister.append(b["hoder"] as? [[String: Any]] ?? []) }
            for l in lister {
                for h in l { ut.append((id: h["id"] as? String ?? "", oi: h["oi"] as? Bool ?? false, png: h["png"] as? String ?? "")) }
            }
            return ut
        }
        bygg()
    }

    /// Leken er over på denne telefonen
    func slipp() {
        kobling.slipp(); klokke.stopp(); sistSnu = 0
        kommentator.stopp()
        d = nil; sist = [:]; sats = 2; minne = VlMinne(); klokkeVersjon = -1
    }

    /// Rommet når det er hentet og viser Veddeløpet – ellers skjermen nettsiden sendte
    private func bygg() {
        var dict: [String: Any]? = nil
        if let t = kobling.tilstand("veddelopet") {
            klokke.start(hvert: 0.65) { [weak self] in self?.tikk() }
            if t.versjon != klokkeVersjon {
                klokkeVersjon = t.versjon
                if t.naa > 0 { avvik = t.naa - Date().timeIntervalSince1970 * 1000 }
            }
            // Har du veddet, er det veddemålet som gjelder
            if t.spill?["fase"]?.tekst == "vedd", let n = t.spill?["mittVeddemaal"]?["slurker"]?.tall { sats = max(1, min(10, Int(n))) }
            dict = VlData.fraRom(t, hoder: kobling.hoder, sist: sist, sats: sats, minne: &minne)
            if let s = t.spill, s["type"]?.tekst == "veddelopet" {
                let tv: JSONVerdi = t.raa["skjermPin"] ?? .null
                kommentator.oppdater(s, aktiv: Lyd.paa && t.jegErVert && tv == .null)
            }
        }
        if dict == nil, !sist.isEmpty { dict = sist }
        guard let dict else { return }
        let ny = VlData(dict)
        blokker.sett(["blokker": ny.slutt, "naa": NSNumber(value: Date().timeIntervalSince1970 * 1000 + avvik)])
        d = ny
    }

    func igjen(_ frist: Double) -> Int { max(0, Int(ceil((frist - 1500 - (Date().timeIntervalSince1970 * 1000 + avvik)) / 1000))) }

    /// Veddingen: «tid ute» når fristen er gått. Løpet: vertens telefon ber om ett kort hvert 2,6 sekund (vlDriv i rom.js).
    /// Serveren holder takten selv.
    private func tikk() {
        guard let t = kobling.tilstand("veddelopet"), let s = t.spill else { sistSnu = 0; return }
        let fase: String = s["fase"]?.tekst ?? ""
        let lokal: Double = Date().timeIntervalSince1970 * 1000
        if fase == "lop", t.jegErVert {
            if sistSnu == 0 { sistSnu = lokal; return }
            guard lokal - sistSnu >= 2600 else { return }
            sistSnu = lokal
            let handling: [String: Any] = ["handling": "snu"]
            Task { _ = try? await kobling.rom.gjor(handling) }
            return
        }
        sistSnu = 0
        if fase == "vedd", klokke.fristUte(s["frist"]?.tall ?? 0, naaMs: lokal + avvik) {
            let handling: [String: Any] = ["handling": "tid-ute"]
            Task { _ = try? await kobling.rom.gjor(handling) }
        }
    }

    /// Veddemålet, innsatsen, vertens «Start løpet nå» og «Spill igjen» går rett til rommet. Stua, Mer og rommets
    /// sluttvalg eier nettsiden, som også holder musikken og kommentatoren.
    func trykk(_ g: String, _ attrs: [String: String] = [:]) {
        Haptikk.trykk()
        guard kobling.direkte, let t = kobling.tilstand("veddelopet") else { kobling.trykkNett(g, attrs); return }
        if g == "vl-vedd", let farge = attrs["farge"], !farge.isEmpty {
            let handling: [String: Any] = ["handling": "vedd", "farge": farge, "slurker": sats]
            Task { _ = await kobling.gjor(handling, ellers: g, attrs) }
        } else if g == "vl-sats" {
            sats = max(1, min(10, sats + (Int(attrs["d"] ?? "") ?? 0)))
            if let farge = t.spill?["mittVeddemaal"]?["farge"]?.tekst {
                let handling: [String: Any] = ["handling": "vedd", "farge": farge, "slurker": sats]
                // Nettsidens knapp ville endret innsatsen én gang til: her er det bare rommet som får beskjed
                Task { _ = try? await kobling.rom.gjor(handling) }
            }
            bygg()
        } else if g == "vl-start" {
            let handling: [String: Any] = ["handling": "vl-start"]
            Task { _ = await kobling.gjor(handling, ellers: g, attrs) }
        } else if let handling = sluttHandling(g) {
            Task { _ = await kobling.gjor(handling, ellers: g, attrs) }
        } else {
            kobling.trykkNett(g, attrs)
        }
    }
}

struct VeddelopSkjerm: View {
    var m: VlModell
    @Environment(\.accessibilityReduceMotion) private var rolig
    private var kort: Color { Tema.kort }
    private let gress = Color(red: 0.184, green: 0.42, blue: 0.227)
    private let sand = Color(red: 0.914, green: 0.875, blue: 0.788)

    var body: some View {
        ZStack {
            papir.ignoresSafeArea()
            if let d = m.d {
                VStack(spacing: 0) {
                    topp(d)
                    VStack(alignment: .leading, spacing: 12) {
                            if !d.hjelp.isEmpty { Text(d.hjelp).font(.archivo(15, vekt: 800)).opacity(0.65) }
                            banen(d)
                            if d.fase == "vedd" { vedd(d) }
                            if !d.sist.isEmpty { sist(d) }
                            if d.fase == "ferdig" { ferdig(d) }
                            Spacer(minLength: 0)
                        }.padding(.horizontal, 16).padding(.bottom, 12)
                }
            }
        }
        .foregroundColor(blekk)
    }

    private func topp(_ d: VlData) -> some View {
        Topplinje(tittel: d.tittel, chip: d.chip, uthevet: d.fase == "vedd", stua: d.stua, mer: d.mer, trykk: { m.trykk($0) })
    }

    // MARK: Banen – grønt gress, sidekortene øverst, fire baner under
    private func banen(_ d: VlData) -> some View {
        VStack(spacing: 8) {
            GeometryReader { g in
                let steg = (g.size.width - 60) / 8
                ZStack(alignment: .topLeading) {
                    ForEach(d.sider) { s in
                        sidekort(s).frame(width: 26, height: 38).offset(x: 9 + CGFloat(s.id + 1) * steg - 13)
                    }
                }
            }.frame(height: 40)
            VStack(spacing: 6) {
                ForEach(d.baner) { b in
                    if d.fase == "vedd" {
                        Button(action: { m.trykk("vl-vedd", ["farge": b.id]) }) { bane(b, d) }.buttonStyle(.plain)
                    } else { bane(b, d) }
                }
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12).fill(gress))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(morkBlekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 12).fill(morkBlekk).offset(x: 5, y: 5))
    }

    /// Sidekortet: rød bakside, snus til framsiden når det er trukket
    private func sidekort(_ s: VlSide) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 5).fill(kortRod).overlay(RoundedRectangle(cornerRadius: 5).stroke(morkBlekk, lineWidth: 2.5))
                .opacity(s.snudd ? 0 : 1)
            RoundedRectangle(cornerRadius: 5).fill(Color.white).overlay(RoundedRectangle(cornerRadius: 5).stroke(morkBlekk, lineWidth: 2.5))
                .overlay(Text(s.f).font(.system(size: 15, weight: .black)).foregroundColor(s.rod ? kortRod : morkBlekk))
                .opacity(s.snudd ? 1 : 0)
        }
        .rotation3DEffect(.degrees(s.snudd ? 0 : 180), axis: (x: 0, y: 1, z: 0))
        .animation(.spring(response: 0.5, dampingFraction: 0.7), value: s.snudd)
    }

    /// Én bane: hesten (et ess) rykker fram, målstreken, rosett til vinneren, hodene til dem som veddet
    private func bane(_ b: VlBane, _ d: VlData) -> some View {
        GeometryReader { g in
            let steg = (g.size.width - 80) / 8
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 8).fill(b.vant ? mint : b.valgt ? Color(red: 1, green: 0.945, blue: 0.722) : sand)
                RoundedRectangle(cornerRadius: 8).stroke(morkBlekk, lineWidth: 3)
                if b.valgt && !b.vant { RoundedRectangle(cornerRadius: 8).stroke(gul, lineWidth: 4).padding(-4) }
                // målstreken
                VStack(spacing: 0) { ForEach(0..<5, id: \.self) { i in Rectangle().fill(i % 2 == 0 ? lys : morkBlekk) } }
                    .frame(width: 4).padding(.vertical, 4).offset(x: g.size.width - 44)
                hest(b, lop: d.fase == "lop")
                    .offset(x: 6 + CGFloat(min(8, b.pos)) * steg)
                    .animation(.spring(response: 0.52, dampingFraction: 0.72), value: b.pos)
                if b.vant {
                    Text("1").font(.archivo(16, vekt: 900)).frame(width: 34, height: 34).foregroundColor(morkBlekk)
                        .background(Circle().fill(gul)).overlay(Circle().stroke(morkBlekk, lineWidth: 3))
                        .offset(x: g.size.width - 48 - 34)
                        .transition(.scale.combined(with: .opacity))
                }
                HStack { Spacer(); VStack(spacing: -10) { ForEach(b.hoder) { h in hode(h) } }.padding(.trailing, 4) }
            }
        }
        .frame(height: 56)
    }

    private func hode(_ h: VlHode) -> some View {
        Figur(h.png)
        .frame(width: 24, height: 26).opacity(h.oi ? 0.8 : 1)
    }

    /// Hesten: et ess i fargen, galopperer under løpet. Klokka (20 bilder i sekundet) går bare mens løpet pågår –
    /// før og etter står essene stille, så telefonen ikke tegner fire baner om igjen hele kvelden.
    @ViewBuilder private func hest(_ b: VlBane, lop: Bool) -> some View {
        if lop && !rolig {
            TimelineView(.periodic(from: .now, by: 0.05)) { tl in ess(b, t: tl.date.timeIntervalSince1970) }
        } else {
            ess(b, t: nil)
        }
    }
    private func ess(_ b: VlBane, t: Double?) -> some View {
        let i = ["♥": 0, "♠": 1, "♦": 2, "♣": 3][b.id] ?? 0
        let tempo = [1.0, 1.31, 0.83, 1.17][i], takt = [0.0, 1.9, 3.4, 4.8][i]
        let sving = [5.0, 3.2, 6.5, 4.2][i], hoyde: CGFloat = [4, 6, 3, 5][i]
        let x = (t ?? 0) * .pi * 2 * tempo + takt
        let hopp = t != nil ? CGFloat(abs(sin(x))) * -hoyde : 0
        let vink = t != nil ? sin(x * (i % 2 == 0 ? 1 : 0.5) + 0.6) * sving : 0
        return VStack(spacing: 1) {
            Text("A").font(.system(size: 13, weight: .black))
            Text(b.id).font(.system(size: 20, weight: .black))
        }
        .frame(width: 32, height: 44).foregroundColor(b.rod ? kortRod : morkBlekk)
        .background(RoundedRectangle(cornerRadius: 5).fill(Color.white)).overlay(RoundedRectangle(cornerRadius: 5).stroke(morkBlekk, lineWidth: 2.5))
        .rotationEffect(.degrees(vink)).offset(y: hopp)
    }

    // MARK: Vedding – innsats, hvem har veddet, frist, vertens «Start løpet nå»
    @ViewBuilder private func vedd(_ d: VlData) -> some View {
        HStack(spacing: 12) {
            Text(d.satsTekst.uppercased()).font(.archivo(15, vekt: 900)).frame(maxWidth: .infinity, alignment: .leading)
            satsKnapp("−", lys) { m.trykk("vl-sats", ["d": "-1"]) }
            Text("\(d.sats)").font(.archivo(40, vekt: 900)).frame(width: 52)
            satsKnapp("+", gul) { m.trykk("vl-sats", ["d": "1"]) }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 10).fill(kort))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(blekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.black).offset(x: 4, y: 4))
        HStack(spacing: 10) {
            HStack(spacing: -8) { ForEach(d.statusHoder) { h in hode(h).frame(width: 30, height: 32) } }
            Text(d.status).font(.archivo(14, vekt: 800))
        }
        if d.frist > 0 {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                Text("\(m.igjen(d.frist)) \(d.fristTekst)").font(.archivo(13, vekt: 700)).opacity(0.65)
            }
        }
        if !d.start.isEmpty { stor(d.start) { m.trykk("vl-start") } }
    }

    private func satsKnapp(_ t: String, _ farge: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(.archivo(26, vekt: 900)).frame(width: 48, height: 48).foregroundColor(morkBlekk)
                .background(RoundedRectangle(cornerRadius: 8).fill(farge)).overlay(RoundedRectangle(cornerRadius: 8).stroke(morkBlekk, lineWidth: 3))
                .background(RoundedRectangle(cornerRadius: 8).fill(morkBlekk).offset(x: 3, y: 3))
        }.buttonStyle(.plain)
    }

    private func stor(_ t: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t.uppercased()).font(.archivo(18, vekt: 900)).frame(maxWidth: .infinity).frame(height: 60).foregroundColor(morkBlekk)
                .background(RoundedRectangle(cornerRadius: 14).fill(gul)).overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3))
                .background(RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4))
        }.buttonStyle(.plain)
    }

    // MARK: Siste trekk – kortet og «Hjerter rykker fram»
    private func sist(_ d: VlData) -> some View {
        let v = d.sist["v"] as? String ?? "", f = d.sist["f"] as? String ?? "", rod = d.sist["rod"] as? Bool ?? false
        // Stemningen farger raden: gul når noen tar ledelsen eller reiser seg, rosa når noen faller tilbake, mint i mål
        let stemning = d.sist["stemning"] as? String ?? ""
        let farge: Color? = stemning == "leder" || stemning == "opp" ? gul : stemning == "ned" ? Color(red: 1, green: 0.82, blue: 0.78) : stemning == "maal" ? mint : nil
        return HStack(spacing: 14) {
            VStack(spacing: 0) {
                Text(v).font(.system(size: 14, weight: .black)).frame(maxWidth: .infinity, alignment: .leading)
                Text(f).font(.system(size: 22, weight: .black))
                Text(v).font(.system(size: 14, weight: .black)).frame(maxWidth: .infinity, alignment: .trailing).rotationEffect(.degrees(180))
            }
            .padding(5).frame(width: 44, height: 60).foregroundColor(rod ? kortRod : morkBlekk)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color.white)).overlay(RoundedRectangle(cornerRadius: 6).stroke(morkBlekk, lineWidth: 2.5))
            Text((d.sist["tekst"] as? String ?? "").uppercased()).font(.archivo(20, vekt: 900)).lineLimit(2).minimumScaleFactor(0.7)
                .foregroundColor(farge == nil ? blekk : morkBlekk)
            Spacer(minLength: 0)
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 12).fill(farge ?? Color.clear))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(farge == nil ? Color.clear : morkBlekk, lineWidth: 2.5))
        .id("\(d.runde)-\(d.n)")
        .transition(rolig ? .opacity : .asymmetric(insertion: .scale(scale: 0.9, anchor: .leading).combined(with: .opacity), removal: .opacity))
        .animation(.spring(response: 0.32, dampingFraction: 0.62), value: d.n)
    }

    // MARK: Mål – dommen (vant/tapte) og hva nå
    @ViewBuilder private func ferdig(_ d: VlData) -> some View {
        if let t = d.dom["tekst"] as? String, !t.isEmpty {
            let rett = d.dom["rett"] as? Bool ?? false
            Text(t).font(.archivo(22, vekt: 900)).multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(16)
                .foregroundColor(morkBlekk)
                .background(RoundedRectangle(cornerRadius: 14).fill(rett ? mint : oransje))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3))
                .background(RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4))
        }
        BlokkListe(m: m.blokker)
    }
}

// MARK: Kommentatoren

/// Musikken og kommentatoren i Veddeløpet (public/lyd/veddelop/, laget med ElevenLabs). Samme regler som
/// lagVlKommentator i rom.js: én replikk om gangen, aldri samme to ganger på rad, det som endrer løpet venter heller et
/// øyeblikk enn å bli borte, og målgangen spilles i kø (vinner → jubel → seier). Vertens telefon er høyttaleren –
/// men ikke når en TV er koblet til, for da er det TV-en.
@MainActor
final class VlKommentator: NSObject, AVAudioPlayerDelegate {
    private static let navn: [String: String] = ["♥": "hjerter", "♠": "spar", "♦": "ruter", "♣": "klover"]
    private static let farger: [String] = ["♥", "♠", "♦", "♣"]
    private static let antall: [String: Int] = [
        "start": 8, "fram": 6, "tilbake": 4, "leder": 5, "jevnt": 5, "vinner": 4, "seier": 5, "fyll": 8, "igjen": 3, "ifra": 2, "innspurt": 2,
        "henter": 1, "side": 1, "heia": 8, "tomaal": 4, "nese": 4, "reiser": 2, "frati": 2, "mister": 3, "stille": 3, "comeback": 1, "halv": 2,
        "inn": 6, "tidlig": 4, "varsel": 4, "rad": 6, "bytte": 6, "likt": 4, "nei": 2, "opplop": 2, "favleder": 2, "favsliter": 2, "favvinner": 2,
        "outsider": 2, "skrell": 2, "klar": 2, "startmaal": 2, "tapere": 2, "lang": 2, "rolig": 2, "rop": 2, "kom": 2, "vaakner": 2, "ettkort": 2,
        "stall": 2, "foran": 2,
    ]
    private let volum: Float = 0.9
    private var musikk: AVAudioPlayer? = nil
    private var stemme: AVAudioPlayer? = nil
    private var ko: [String] = []
    private var brukt: [String] = []
    private var pause: Date = .distantPast
    private var viktig: (navn: String, t: Date)? = nil
    private var vakt: Task<Void, Never>? = nil

    // Det han husker om løpet
    private var runde = 0, fase = "", leder = "", jevnt = false, sistSagt = false, ifra = "", tomaal = false, halv = false
    private var n = -1, snudd = 0, falt = "", forrigeF = "", rad = 0, kortNr = 0
    private var pos: [String: Int] = [:], innspurt: Set<String> = [], varSist: Set<String> = [], stilleSagt: Set<String> = [], flyttet: [String: Int] = [:]
    private var bytter = 0, forsteLeder = "", opplop = false, favLeder = false, favSliter = false, outsider = false, lang = false
    private var likt: Set<Int> = [], varsel = false, foranSagt = "", ettkort: Set<String> = [], vaaknet: Set<String> = []

    private func nytt(_ r: Int) {
        runde = r; fase = ""; leder = ""; jevnt = false; sistSagt = false; ifra = ""; tomaal = false; halv = false
        n = -1; snudd = 0; falt = ""; forrigeF = ""; rad = 0; kortNr = 0
        pos = [:]; innspurt = []; varSist = []; stilleSagt = []; flyttet = [:]
        bytter = 0; forsteLeder = ""; opplop = false; favLeder = false; favSliter = false; outsider = false; lang = false
        likt = []; varsel = false; foranSagt = ""; ettkort = []; vaaknet = []
    }

    /// Hvem folk har veddet på: antall per farge, alle til sammen, og favoritten (flest, minst to)
    private func innsats(_ s: JSONVerdi) -> (n: [String: Int], alle: Int, fav: String) {
        var n: [String: Int] = [:]
        var alle = 0
        for (_, v) in s["veddemaal"]?.objekt ?? [:] {
            let farge: String = v["farge"]?.tekst ?? ""
            if VlKommentator.farger.contains(farge) { n[farge, default: 0] += 1; alle += 1 }
        }
        let flest: Int = n.values.max() ?? 0
        let topp: [String] = VlKommentator.farger.filter { (n[$0] ?? 0) == flest }
        return (n, alle, flest >= 2 && topp.count == 1 ? topp[0] : "")
    }

    private func varianter(_ navn: String) -> [String] {
        let forste: String = String(navn.split(separator: "-").first ?? "")
        guard let ant = VlKommentator.antall[forste] else { return [navn] }
        let bokstaver: [String] = ["a", "b", "c", "d", "e", "f", "g", "h"]
        return (0..<ant).map { navn + "-" + bokstaver[$0] }
    }

    private func velg(_ liste: [String]) -> String {
        var friske: [String] = liste.filter { !brukt.contains($0) }
        if friske.isEmpty { friske = liste.filter { $0 != brukt.last } }
        return friske.randomElement() ?? ""
    }

    var opptatt: Bool { stemme != nil || !ko.isEmpty || Date() < pause }

    private func spiller(_ navn: String) -> AVAudioPlayer? {
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        guard let url = Bundle.main.url(forResource: navn, withExtension: "mp3", subdirectory: "public/lyd/veddelop") else {
            SjekkLogg.skriv("lyd: fant ikke veddelop/\(navn).mp3")
            return nil
        }
        return try? AVAudioPlayer(contentsOf: url)
    }

    private func spill(_ navn: String) {
        guard !navn.isEmpty else { return }
        brukt.append(navn)
        if brukt.count > 10 { brukt.removeFirst() }
        guard let a = spiller(navn) else { ferdig(nil); return }
        a.volume = volum
        a.delegate = self
        stemme = a
        a.play()
        // En fil som aldri sier fra at den er ferdig, skal ikke stenge kommentatoren for resten av løpet
        vakt?.cancel()
        let lengde: Double = a.duration > 0 ? a.duration + 1.5 : 12
        vakt = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(lengde))
            if Task.isCancelled { return }
            self?.ferdig(a)
        }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in self?.ferdig(player) }
    }

    private func ferdig(_ a: AVAudioPlayer?) {
        if let a, stemme !== a { return }
        vakt?.cancel()
        stemme = nil
        pause = Date().addingTimeInterval(0.25)
        var neste = ""
        if !ko.isEmpty { neste = ko.removeFirst() }
        else if let v = viktig, Date().timeIntervalSince(v.t) < 2.5 { neste = v.navn; viktig = nil }
        else { viktig = nil }
        guard !neste.isEmpty else { return }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard let self, self.stemme == nil else { return }
            self.spill(neste)
        }
    }

    @discardableResult private func si(_ navn: String) -> Bool {
        if navn.isEmpty || opptatt { return false }
        spill(navn)
        return true
    }

    /// Det som endrer løpet: sies nå, eller rett etter replikken som går (den nyeste vinner, og den blir ikke gammel)
    private func viktigSi(_ navn: String) {
        guard !navn.isEmpty else { return }
        if stemme != nil || !ko.isEmpty { viktig = (navn, Date()); return }
        let vent: Double = max(0, pause.timeIntervalSinceNow)
        pause = Date().addingTimeInterval(1)
        Task { @MainActor [weak self] in
            if vent > 0 { try? await Task.sleep(for: .seconds(vent)) }
            guard let self, self.stemme == nil else { return }
            self.spill(navn)
        }
    }

    private func musikkPaa(_ paa: Bool) {
        if paa {
            if musikk == nil, let m = spiller("musikk") { m.numberOfLoops = -1; musikk = m }
            guard let m = musikk else { return }
            if !m.isPlaying { m.volume = volum * 0.45; m.play() }
            return
        }
        guard let m = musikk, m.isPlaying else { return }
        m.setVolume(0, fadeDuration: 0.5)
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(550))
            guard let self, self.fase != "lop" else { return }
            m.stop()
            m.currentTime = 0
        }
    }

    /// Alt stille med en gang: leken er avsluttet, lyden skrudd av, eller appen gikk i bakgrunnen
    func stopp() {
        ko = []; viktig = nil; pause = .distantPast
        vakt?.cancel()
        if let m = musikk { m.stop(); m.currentTime = 0 }
        if let a = stemme { stemme = nil; a.stop() }
        fase = ""
    }

    private func lederAv(_ p: [String: Int]) -> (best: Int, leder: String, delt: Bool) {
        var best = -1, hvem = "", delt = false
        for x in VlKommentator.farger {
            let v: Int = p[x] ?? 0
            if v > best { best = v; hvem = x; delt = false } else if v == best { delt = true }
        }
        return (best, hvem, delt)
    }

    private func fil(_ type: String, _ farge: String) -> String { type + "-" + (VlKommentator.navn[farge] ?? "") }

    private func kort(_ ny: [String: Int], f: String, bane: [JSONVerdi], inns: (n: [String: Int], alle: Int, fav: String)) {
        kortNr += 1
        let farger: [String] = VlKommentator.farger
        let forrige: [String: Int] = pos
        let naa = lederAv(ny), foer = lederAv(forrige)
        let best: Int = naa.best, delt: Bool = naa.delt
        let p: Int = f.isEmpty ? 0 : (ny[f] ?? 0)
        // Sidekortet som ble snudd i dette trekket: den fargen går ett steg tilbake (også om den nettopp gikk fram)
        let ant: Int = bane.filter { $0 != .null }.count
        var tilbake = ""
        if ant > snudd, ant >= 1, ant <= bane.count {
            let t: String = bane[ant - 1]["f"]?.tekst ?? ""
            if !t.isEmpty, (ny[t] ?? 0) < (forrige[t] ?? 0) + (t == f ? 1 : 0) { tilbake = t }
        }
        snudd = ant
        // Hesten som har stått lenge og endelig rører seg (må leses før «flyttet» oppdateres)
        let sov: Bool = !f.isEmpty && kortNr >= 7 && kortNr - (flyttet[f] ?? 0) >= 6 && !vaaknet.contains(f)
        for x in farger where (ny[x] ?? 0) > (forrige[x] ?? 0) { flyttet[x] = kortNr }
        pos = ny
        let faltFor: String = falt
        falt = tilbake
        rad = (!f.isEmpty && f == forrigeF) ? rad + 1 : 1
        forrigeF = f
        let andre: [String] = farger.filter { $0 != f }
        let nest: Int = andre.map { ny[$0] ?? 0 }.max() ?? 0
        let laSist: Bool = !f.isEmpty && andre.allSatisfy { (forrige[f] ?? 0) < (forrige[$0] ?? 0) }
        let verst: Int = farger.map { ny[$0] ?? 0 }.min() ?? 0
        let sisteListe: [String] = farger.filter { (ny[$0] ?? 0) == verst }
        if best >= 3, sisteListe.count == 1 { varSist.insert(sisteListe[0]) }
        let sistAlene: Bool = sisteListe.count == 1 && best - verst >= 3
        let vedMaal: Int = farger.filter { (ny[$0] ?? 0) >= 7 }.count

        // 1) Sidekortet: fram og rett tilbake, lederen faller, eller bare tilbake
        if !tilbake.isEmpty {
            if tilbake == f { viktigSi(velg(varianter(fil("frati", f)))); return }
            if (forrige[tilbake] ?? 0) >= 7 { if tilbake == leder { leder = "" }; viktigSi(velg(varianter("nei"))); return }
            if tilbake == foer.leder, !foer.delt, foer.best >= 2 { leder = ""; viktigSi(velg(varianter(fil("mister", tilbake)))); return }
            viktigSi(velg(varianter(fil("tilbake", tilbake)))); return
        }
        // 2) Hesten som falt tilbake i forrige trekk, går rett videre
        if !f.isEmpty, faltFor == f { viktigSi(velg(varianter(fil("reiser", f)))); return }
        if vedMaal >= 2, !tomaal { tomaal = true; viktigSi(velg(varianter("tomaal"))); return }
        if !f.isEmpty, p >= 7, !innspurt.contains(f) { innspurt.insert(f); viktigSi(velg(varianter(fil("innspurt", f)))); return }
        if best >= 2, !delt, naa.leder != leder {
            leder = naa.leder; bytter += 1
            if bytter == 1 { forsteLeder = leder }
            if inns.fav == leder, best >= 3, !favLeder { favLeder = true; viktigSi(velg(varianter("favleder"))); return }
            if inns.alle >= 2, (inns.n[leder] ?? 0) == 0, best >= 4, !outsider { outsider = true; viktigSi(velg(varianter("outsider"))); return }
            if bytter >= 3, Double.random(in: 0..<1) < 0.5 { viktigSi(velg(varianter("bytte"))); return }
            viktigSi(velg(varianter(fil("leder", leder)))); return
        }
        if best >= 6, !opplop { opplop = true; if best == 6 { viktigSi(velg(varianter("opplop"))); return } }
        if best >= 2, best == verst, !likt.contains(best) { likt.insert(best); viktigSi(velg(varianter("likt"))); return }
        if best >= 6, delt, !jevnt { jevnt = true; viktigSi(velg(varianter("jevnt"))); return }
        // Halvveis: sies én gang, når den første hesten er midt på banen
        if best == 4, !halv { halv = true; if si(velg(varianter("halv"))) { return } }
        if !f.isEmpty, f == naa.leder, !delt, p - nest >= 2, ifra != f { if si(velg(varianter(fil("ifra", f)))) { ifra = f }; return }
        if sistAlene, !sistSagt { if si(fil("sist", sisteListe[0])) { sistSagt = true }; return }
        if rad == 4 { if si(velg(varianter("rad"))) { return } }
        if !inns.fav.isEmpty, !favSliter, best >= 4, (ny[inns.fav] ?? 0) == verst, best - verst >= 3 {
            if si(velg(varianter("favsliter"))) { favSliter = true; return }
        }
        // Ett steg fra mål, men kortet kommer ikke
        if let venter = farger.first(where: { (ny[$0] ?? 0) == 7 && !ettkort.contains($0) && kortNr - (flyttet[$0] ?? 0) >= 3 }) {
            if si(velg(varianter(fil("ettkort", venter)))) { ettkort.insert(venter); return }
        }
        // Bare én hest holder igjen neste sidekort
        if best >= 4, verst < 7, sisteListe.count == 1, verst < bane.count, bane[verst] == .null, !varsel, Double.random(in: 0..<1) < 0.6 {
            if si(velg(varianter("varsel"))) { varsel = true; return }
        }
        if kortNr >= 26, !lang { if si(velg(varianter("lang"))) { lang = true; return } }
        // 3) En hest som ikke har rørt seg på lenge
        if kortNr >= 8, let stille = farger.first(where: { !stilleSagt.contains($0) && kortNr - (flyttet[$0] ?? 0) >= 7 }) {
            if si(velg(varianter(fil("stille", stille)))) { stilleSagt.insert(stille); return }
        }
        guard !f.isEmpty else { return }
        // 4) Et vanlig steg: henter inn, oppe på siden, igjen – eller han heier
        var linjer: [String]
        let bak: [String] = farger.filter { $0 != naa.leder }
        let toP: Int = bak.map { ny[$0] ?? 0 }.max() ?? 0
        let toer: [String] = delt ? [] : bak.filter { (ny[$0] ?? 0) == toP }
        let par: String = toer.count == 1 ? (VlKommentator.navn[naa.leder] ?? "") + "-" + (VlKommentator.navn[toer[0]] ?? "") : ""
        let terning: Double = Double.random(in: 0..<1)
        if sov { vaaknet.insert(f); linjer = varianter(fil("vaakner", f)) }
        else if laSist, p >= 2 { linjer = varianter(fil("henter", f)) }
        // Stillingen: hvem som ligger foran hvem, når det er klart og ikke nettopp sagt
        else if !par.isEmpty, best >= 3, best < 6, foranSagt != par, terning < 0.5 { foranSagt = par; linjer = varianter("foran-" + par) }
        else if delt, p == best, best >= 2, best < 6 { linjer = varianter(fil("side", f)) }
        else if rad >= 2 { linjer = varianter(fil("igjen", f)) + (rad >= 3 ? ["fyll-a", "fyll-b", "fyll-c"] : []) }
        // Buen: rolig i åpningen, korte rop i oppløpet, og stillingen innimellom
        else if best >= 6 { linjer = varianter(fil("rop", f)) + varianter(fil("kom", f)) + (terning < 0.3 ? varianter("heia") : []) }
        else if best < 3 { linjer = terning < 0.25 ? varianter("tidlig") : varianter(fil("rolig", f)) }
        else if terning > 0.7 { linjer = varianter(Double.random(in: 0..<1) < 0.6 ? "heia" : "fyll") }
        else { linjer = varianter(fil("fram", f)) }
        si(velg(linjer))
    }

    private func maal(_ vinner: String, _ p: [String: Int], inns: (n: [String: Int], alle: Int, fav: String)) {
        ko = []; viktig = nil
        musikkPaa(false)
        if let a = stemme { stemme = nil; a.stop() }
        let nestBest: Int = VlKommentator.farger.filter { $0 != vinner }.map { p[$0] ?? 0 }.max() ?? 0
        var rekke: [String] = []
        if !vinner.isEmpty { rekke.append(velg(varianter(fil("vinner", vinner)))) }
        // Til slutt: comeback (vinneren lå sist), neselengde (to ved mål), ellers seiersropet
        rekke.append("jubel")
        if !vinner.isEmpty, varSist.contains(vinner) { rekke.append(fil("comeback", vinner) + "-a") }
        else if nestBest >= 7 { rekke.append(velg(varianter("nese"))) }
        // Så det mest spesielle først: skrell, favoritten, start til mål, soleklart – ellers seiersropet
        else if !vinner.isEmpty, inns.alle >= 2, (inns.n[vinner] ?? 0) == 0 { rekke.append(velg(varianter("skrell"))) }
        else if !vinner.isEmpty, inns.fav == vinner { rekke.append(velg(varianter("favvinner"))) }
        else if !vinner.isEmpty, bytter == 1, forsteLeder == vinner { rekke.append(velg(varianter("startmaal"))) }
        else if nestBest <= 4 { rekke.append(velg(varianter("klar"))) }
        else { rekke.append(velg(varianter("seier"))) }
        if let stall = VlKommentator.farger.first(where: { $0 != vinner && (p[$0] ?? 0) == 0 }) { rekke.append(velg(varianter(fil("stall", stall)))) }
        if !vinner.isEmpty, inns.alle > (inns.n[vinner] ?? 0) { rekke.append(velg(varianter("tapere"))) }
        ko = Array(rekke.dropFirst())
        spill(rekke[0])
    }

    /// Kalles hver gang rommet er tegnet på nytt. `aktiv`: lyden er på, denne telefonen er verten, og ingen TV er koblet til.
    func oppdater(_ s: JSONVerdi, aktiv: Bool) {
        guard aktiv else {
            if !fase.isEmpty || stemme != nil || musikk?.isPlaying == true { stopp() }
            return
        }
        let r = Int(s["runde"]?.tall ?? 1)
        let f: String = s["fase"]?.tekst ?? ""
        var ny: [String: Int] = [:]
        for (k, v) in s["pos"]?.objekt ?? [:] { ny[k] = Int(v.tall ?? 0) }
        let nNaa = Int(s["n"]?.tall ?? 0)
        let bane: [JSONVerdi] = s["bane"]?.liste ?? []
        if r != runde { nytt(r) }
        if f == "lop" {
            musikkPaa(true)
            if fase != "lop" {
                pos = ny; n = nNaa; snudd = bane.filter { $0 != .null }.count
                si(velg(varianter("start")))
            } else if nNaa != n {
                n = nNaa
                kort(ny, f: s["sist"]?["f"]?.tekst ?? "", bane: bane, inns: innsats(s))
            }
        } else if f == "ferdig", fase == "lop" {
            maal(s["vinner"]?.tekst ?? "", ny, inns: innsats(s))
        } else if f == "vedd", fase != "vedd" {
            musikkPaa(false)
            si(velg(varianter("inn")))
        } else {
            musikkPaa(false)
        }
        fase = f
    }
}
