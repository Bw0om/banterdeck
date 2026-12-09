import SwiftUI
import UIKit
import WebKit

/// President som native skjerm: trappa med titlene, folket rundt bordet med tur-ringen, bordet med bunken,
/// og hånda di der du velger kort og legger. Skjermen leser rommet selv (PrData.fraRom),
/// velger kort og sender «legg»/«pass» rett til rommet. Nettsiden under holder turklokka og sluttknappene.
struct PrKort: Identifiable { let id: Int; let v: String; let f: String; let rod: Bool; let rang: Int }
struct PrTrinn: Identifiable { let id: Int; let navn: String; let farge: String; let png: String; let harNoen: Bool }
struct PrFolk: Identifiable { let id: String; let navn: String; let png: String; let ute: Bool; let tur: Bool; let tekst: String }
struct PrTittel: Identifiable { let id: String; let navn: String; let png: String; let plass: String; let farge: String; let em: String }

struct PrData {
    let ferdig: Bool, tittel: String, chip: String, minTur: Bool, naa: Double, turVed: Double, turTid: Double
    let trapp: [PrTrinn], folk: [PrFolk]
    let bordTekst: String, bord: [PrKort], bordAntall: Int, bordRang: Int, bytte: String
    let hand: [PrKort]?, handTekst: String
    let t: [String: String], kanPasse: Bool, vertPass: String
    let titler: [PrTittel], slutt: [[String: Any]], stua: String, mer: String

    init(_ d: [String: Any]) {
        func s(_ k: String) -> String { d[k] as? String ?? "" }
        func kort(_ l: Any?) -> [PrKort] {
            (l as? [[String: Any]] ?? []).enumerated().map { i, k in PrKort(id: i, v: k["v"] as? String ?? "", f: k["f"] as? String ?? "", rod: k["rod"] as? Bool ?? false, rang: (k["rang"] as? NSNumber)?.intValue ?? 0) }
        }
        ferdig = d["ferdig"] as? Bool ?? false; tittel = s("tittel"); chip = s("chip"); minTur = d["minTur"] as? Bool ?? false
        naa = (d["naa"] as? NSNumber)?.doubleValue ?? 0; turVed = (d["turVed"] as? NSNumber)?.doubleValue ?? 0; turTid = (d["turTid"] as? NSNumber)?.doubleValue ?? 0
        trapp = (d["trapp"] as? [[String: Any]] ?? []).enumerated().map { i, t in PrTrinn(id: i, navn: t["navn"] as? String ?? "", farge: t["farge"] as? String ?? "#FFD23F", png: t["png"] as? String ?? "", harNoen: t["harNoen"] as? Bool ?? false) }
        folk = (d["folk"] as? [[String: Any]] ?? []).map { f in PrFolk(id: f["id"] as? String ?? "", navn: f["navn"] as? String ?? "", png: f["png"] as? String ?? "", ute: f["ute"] as? Bool ?? false, tur: f["tur"] as? Bool ?? false, tekst: f["tekst"] as? String ?? "") }
        bordTekst = s("bordTekst"); bord = kort(d["bord"]); bordAntall = (d["bordAntall"] as? NSNumber)?.intValue ?? 0; bordRang = (d["bordRang"] as? NSNumber)?.intValue ?? 0; bytte = s("bytte")
        hand = d["hand"] is NSNull || d["hand"] == nil ? nil : kort(d["hand"]); handTekst = s("handTekst")
        t = d["t"] as? [String: String] ?? [:]; kanPasse = d["kanPasse"] as? Bool ?? false; vertPass = s("vertPass")
        titler = (d["titler"] as? [[String: Any]] ?? []).map { x in PrTittel(id: x["id"] as? String ?? "", navn: x["navn"] as? String ?? "", png: x["png"] as? String ?? "", plass: x["plass"] as? String ?? "", farge: x["farge"] as? String ?? "#FFD23F", em: x["em"] as? String ?? "") }
        slutt = d["slutt"] as? [[String: Any]] ?? []; stua = d["stua"] as? String ?? "Stua"; mer = d["mer"] as? String ?? "Mer"
    }
}

extension PrData {
    static let farger = ["#FFD23F", "#63E2A8", "#7CC6FE", "#C9B3FF", "#FF9CC2", "#FFB38A"]
    /// Toeren er høyest (prRang i rom.js)
    static func rang(_ v: Int) -> Int { v == 2 ? 15 : v }

    /// Skjermen bygd rett fra rommet: `spill` er serverens visning av President (ekstraVisning i rom.ts).
    /// Samme utregning som prData i rom.js. `sist` er det nettsiden sendte sist (sluttknappene).
    /// Ingenting hvis rommet ikke viser President.
    static func fraRom(_ t: RomTilstand, hoder: [String: [String: String]], sist: [String: Any]) -> [String: Any]? {
        guard let s = t.spill, s["type"]?.tekst == "president" else { return nil }
        let en = t.lang == "en"
        func T(_ no: String, _ eng: String) -> String { en ? eng : no }
        let meg = t.meg ?? ""
        func navn(_ id: String?) -> String { t.spiller(id)?.navn ?? "?" }
        func duNavn(_ id: String?) -> String { id == meg ? T("Du", "You") : navn(id) }
        func plassNavn(_ i: Int, _ n: Int) -> String {
            if i == 0 { return T("President", "President") }
            if i == n - 1 { return T("Rævkjører", "Scumbag") }
            if n > 3 && i == 1 { return T("Visepres.", "Vice pres.") }
            if n > 3 && i == n - 2 { return T("Vise-ræv", "Vice scum") }
            return T("Folket", "People")
        }
        func farge(_ i: Int) -> String { PrData.farger[max(0, min(i, PrData.farger.count - 1))] }
        func kortet(_ k: JSONVerdi) -> [String: Any] {
            let v = Int(k["v"]?.tall ?? 0)
            let f: String = k["f"]?.tekst ?? ""
            var x: [String: Any] = [:]
            x["v"] = kortVerdi(v, en: en); x["f"] = f; x["rod"] = rodFarge(f); x["rang"] = NSNumber(value: PrData.rang(v))
            return x
        }

        let ferdig: Bool = s["fase"]?.tekst == "ferdig"
        let tur: String = s["tur"]?.tekst ?? ""
        let jeg: Bool = tur == meg && !ferdig && !meg.isEmpty
        var ider: [String] = []
        for x in s["ider"]?.liste ?? [] { if let id = x.tekst { ider.append(id) } }
        var ferdige: [String] = []
        for x in s["ferdige"]?.liste ?? [] { if let id = x.tekst { ferdige.append(id) } }
        var pass: Set<String> = []
        for x in s["pass"]?.liste ?? [] { if let id = x.tekst { pass.insert(id) } }
        let n = ider.count
        let bord: [JSONVerdi] = s["bord"]?.liste ?? []
        let bordN = bord.count
        let bordV = Int(bord.first?["v"]?.tall ?? 0)
        let bordVn: String = kortVerdi(bordV, en: en)
        let runde = Int(s["runde"]?.tall ?? 1)

        var d: [String: Any] = [:]
        d["ferdig"] = ferdig; d["minTur"] = jeg
        d["tittel"] = T("President · runde ", "President · round ") + "\(runde)"
        d["naa"] = NSNumber(value: t.naa)
        d["turVed"] = NSNumber(value: s["turVed"]?.tall ?? 0); d["turTid"] = NSNumber(value: s["turTid"]?.tall ?? 0)
        var chip: String
        if ferdig {
            chip = duNavn(ferdige.first) + T(" er President!", " is President!")
        } else if jeg {
            if bordN > 0 { chip = T("Din tur – over ", "Your turn – beat ") + "\(bordN) × " + bordVn + "?" }
            else { chip = T("Din tur – legg ut noe", "Your turn – play anything") }
        } else {
            chip = navn(tur) + T(" har tur", " to play")
        }
        d["chip"] = chip

        // Trappa: Rævkjører nederst til venstre, President øverst til høyre
        var trapp: [[String: Any]] = []
        for i in 0..<n {
            let plass = n - 1 - i
            let hvem: String = plass < ferdige.count ? ferdige[plass] : ""
            var x: [String: Any] = [:]
            x["png"] = hvem.isEmpty ? "" : figurPng(hoder, hvem)
            x["navn"] = plassNavn(plass, n); x["farge"] = farge(plass); x["harNoen"] = !hvem.isEmpty
            trapp.append(x)
        }
        d["trapp"] = trapp

        var folk: [[String: Any]] = []
        for id in ider {
            let ute: Bool = ferdige.contains(id)
            let harTur: Bool = tur == id && !ferdig
            var tekst: String
            if ute { tekst = T("ute", "out") }
            else if pass.contains(id) { tekst = "pass" }
            else if harTur { tekst = T("har tur", "to play") }
            else {
                let antall = Int(s["antall"]?[id]?.tall ?? 0)
                tekst = "\(antall)" + T(" kort", " cards")
            }
            var x: [String: Any] = [:]
            x["id"] = id; x["png"] = figurPng(hoder, id); x["navn"] = duNavn(id)
            x["ute"] = ute; x["tur"] = harTur; x["tekst"] = tekst
            folk.append(x)
        }
        d["folk"] = folk

        // Bordet: hva som sist skjedde (prBordTekst i rom.js)
        let sx: JSONVerdi? = s["sist"]
        let harSist: Bool = sx?.objekt != nil
        var bordTekst = ""
        if !ferdig {
            let sistKort: [JSONVerdi] = sx?["kort"]?.liste ?? []
            let sistId: String? = sx?["id"]?.tekst
            if bordN == 0 {
                let toer: Bool = harSist && Int(sistKort.first?["v"]?.tall ?? 0) == 2
                if toer { bordTekst = duNavn(sistId) + T(" la toer – bordet er feid", " played a two – table cleared") }
                else { bordTekst = T("Bordet er tomt – ", "The table is empty – ") + duNavn(tur) + T(" starter", " starts") }
            } else if harSist {
                if sx?["pass"]?.bool == true { bordTekst = duNavn(sistId) + T(" passer", " passes") }
                else {
                    let sv: String = kortVerdi(Int(sistKort.first?["v"]?.tall ?? 0), en: en)
                    bordTekst = duNavn(sistId) + T(" la ", " played ") + "\(sistKort.count) × " + sv
                }
            }
        }
        d["bordTekst"] = bordTekst
        var bordKort: [[String: Any]] = []
        for k in bord { bordKort.append(kortet(k)) }
        d["bord"] = bordKort; d["bordAntall"] = NSNumber(value: bordN)
        d["bordRang"] = NSNumber(value: bordN > 0 ? PrData.rang(bordV) : 0)
        var bytte = ""
        if let by = s["bytte"], by.objekt != nil, !harSist {
            let bv: String = kortVerdi(Int(by["kort"]?["v"]?.tall ?? 0), en: en)
            let bf: String = by["kort"]?["f"]?.tekst ?? ""
            bytte = duNavn(by["fra"]?.tekst) + T(" ga ", " gave ") + bv + bf + T(" til ", " to ") + duNavn(by["til"]?.tekst)
        }
        d["bytte"] = bytte

        // Hånda di (bare din egen – serveren sender ikke de andres)
        var handTekst = ""
        if let hand = s["minHand"]?.liste {
            var kort: [[String: Any]] = []
            for k in hand { kort.append(kortet(k)) }
            d["hand"] = kort
            if !jeg { handTekst = T("Vent på ", "Wait for ") + navn(tur) + "." }
        } else {
            handTekst = T("Du er med fra neste runde.", "You’re in from the next round.")
        }
        d["handTekst"] = handTekst

        var tekster: [String: String] = [:]
        tekster["legg"] = T("Legg", "Play"); tekster["ugyldig"] = T("Ikke gyldig", "Not valid"); tekster["velgKort"] = T("Velg kort", "Pick cards")
        tekster["velgOver"] = bordN > 0 ? T("Velg ", "Pick ") + "\(bordN)" + T(" like over ", " alike over ") + bordVn : ""
        d["t"] = tekster
        let kanPasse: Bool = jeg && bordN > 0
        let vertPass: String = !jeg && !ferdig && t.jegErVert && bordN > 0 ? T("Pass for ", "Pass for ") + navn(tur) : ""
        d["kanPasse"] = kanPasse; d["vertPass"] = vertPass

        // Slutten: titlene i rekkefølge med hva hver skal drikke eller dele ut
        var titler: [[String: Any]] = []
        if ferdig {
            let dr: JSONVerdi? = s["drikk"]
            let deler = Int(dr?["deler"]?.tall ?? 0)
            var drikker: [String: Int] = [:]
            for x in dr?["drikker"]?.liste ?? [] { if let id = x["id"]?.tekst { drikker[id] = Int(x["n"]?.tall ?? 0) } }
            let nf = ferdige.count
            for (i, id) in ferdige.enumerated() {
                var em = ""
                if i == 0 { em = T("Deler ut ", "Hands out ") + "\(deler)" }
                else if let antall = drikker[id] { em = T("Drikk ", "Drink ") + "\(antall)" }
                var x: [String: Any] = [:]
                x["id"] = id; x["png"] = figurPng(hoder, id); x["navn"] = duNavn(id)
                x["plass"] = plassNavn(i, nf); x["farge"] = farge(i); x["em"] = em
                titler.append(x)
            }
            // Sluttknappene («Neste runde» og kvelden) bygger nettsiden
            if (sist["ferdig"] as? Bool) == true, let slutt = sist["slutt"] { d["slutt"] = slutt }
        }
        d["titler"] = titler
        d["stua"] = T("Stua", "Lounge"); d["mer"] = T("Mer", "More")
        return d
    }
}

@MainActor
@Observable
final class PrModell: HarFigurer {
    var d: PrData? = nil
    let blokker = KortModell()
    @ObservationIgnored private(set) var avvik: Double = 0
    private let kobling = LekKobling("pr")
    /// Det nettsiden sendte sist – reserven til rommet er hentet, og kilden til sluttknappene
    @ObservationIgnored private var sist: [String: Any] = [:]
    /// Rommet klokka sist ble stilt etter: servertiden i et svar gjelder bare idet svaret kommer
    @ObservationIgnored private var klokkeVersjon = -1
    /// Turklokka nettsiden drev (prDriv): 20 sekunder per tur
    private let klokke = LekKlokke()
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
        kobling.ta(dict) { d in
            // Eldre rom.js: figurene ligger i selve skjermdataene
            var ut: [(id: String, oi: Bool, png: String)] = []
            for k in ["folk", "titler"] {
                for h in d[k] as? [[String: Any]] ?? [] { ut.append((id: h["id"] as? String ?? "", oi: false, png: h["png"] as? String ?? "")) }
            }
            return ut
        }
        bygg()
    }

    /// Leken er over på denne telefonen
    func slipp() {
        kobling.slipp(); klokke.stopp()
        d = nil; sist = [:]; klokkeVersjon = -1
    }

    /// Rommet når det er hentet og viser President – ellers skjermen nettsiden sendte
    private func bygg() {
        var dict: [String: Any]? = nil
        if let t = kobling.tilstand("president") {
            klokke.start(hvert: 1) { [weak self] in self?.tikk() }
            if t.versjon != klokkeVersjon {
                klokkeVersjon = t.versjon
                if t.naa > 0 { avvik = t.naa - Date().timeIntervalSince1970 * 1000 }
            }
            dict = PrData.fraRom(t, hoder: kobling.hoder, sist: sist)
        }
        if dict == nil, !sist.isEmpty { dict = sist }
        guard let dict else { return }
        let ny = PrData(dict)
        blokker.sett(["blokker": ny.slutt, "naa": NSNumber(value: naaMs())])
        d = ny
    }

    func naaMs() -> Double { Date().timeIntervalSince1970 * 1000 + avvik }

    /// Turklokka: er tiden ute, ber telefonen rommet passe for den som somler – verten først, de andre halvannet
    /// sekund etter (prDriv i rom.js). Serveren sjekker tiden selv.
    private func tikk() {
        guard let t = kobling.tilstand("president"), let s = t.spill, s["fase"]?.tekst != "ferdig" else { return }
        let turVed: Double = s["turVed"]?.tall ?? 0
        let turTid: Double = s["turTid"]?.tall ?? 0
        let vent: Double = t.jegErVert ? 0 : 1500
        guard turVed > 0, turTid > 0, naaMs() - turVed >= turTid + vent else { return }
        let handling: [String: Any] = ["handling": "pr-tikk"]
        Task { _ = try? await kobling.rom.gjor(handling) }
    }

    /// Legg, pass og «Neste runde» går rett til rommet. Stua, Mer og rommets sluttvalg eier nettsiden.
    func trykk(_ g: String, _ attrs: [String: String] = [:]) {
        Haptikk.trykk()
        if g == "pr-legg" {
            var kort: [Int] = []
            for del in (attrs["kort"] ?? "").split(separator: ",") { if let i = Int(del) { kort.append(i) } }
            guard !kort.isEmpty else { return }
            let handling: [String: Any] = ["handling": "legg", "kort": kort]
            Task { _ = await kobling.gjor(handling, ellers: g, attrs) }
        } else if g == "pass" {
            let handling: [String: Any] = ["handling": "pass"]
            Task { _ = await kobling.gjor(handling, ellers: g, attrs) }
        } else if let handling = sluttHandling(g) {
            Task { _ = await kobling.gjor(handling, ellers: g, attrs) }
        } else {
            kobling.trykkNett(g, attrs)
        }
    }
}

struct PresidentSkjerm: View {
    var m: PrModell
    @State private var valgt: Set<Int> = []
    private var kort: Color { Tema.kort }
    private let bordFarge = Color(red: 0.165, green: 0.161, blue: 0.18)

    var body: some View {
        ZStack {
            papir.ignoresSafeArea()
            if let d = m.d {
                VStack(spacing: 0) {
                    topp(d)
                    VStack(alignment: .leading, spacing: 12) {
                            trapp(d)
                            if d.ferdig {
                                titler(d)
                                BlokkListe(m: m.blokker)
                            } else {
                                folk(d)
                                bord(d)
                                hand(d)
                                knapper(d)
                            }
                            Spacer(minLength: 0)
                        }.padding(.horizontal, 16).padding(.bottom, 12)
                }
            }
        }
        .foregroundColor(blekk)
        .onChange(of: m.d?.minTur) { _ in valgt = [] }
        .onChange(of: m.d?.hand?.count) { _ in valgt = [] }
    }

    private func topp(_ d: PrData) -> some View {
        Topplinje(tittel: d.tittel, chip: d.chip, uthevet: d.minTur, stua: d.stua, mer: d.mer, trykk: { m.trykk($0) })
    }

    private func hode(_ png: String) -> some View { Figur(png) }

    /// Trappa: Rævkjører nederst til venstre, President øverst til høyre – de som er ute står på trinnet sitt
    private func trapp(_ d: PrData) -> some View {
        let n = max(1, d.trapp.count)
        return HStack(alignment: .bottom, spacing: 0) {
            ForEach(d.trapp) { t in
                ZStack(alignment: .top) {
                    Rectangle().fill(Color(hex: t.farge)).overlay(Rectangle().stroke(morkBlekk, lineWidth: 2.5))
                        .frame(height: 30 + CGFloat(t.id) * 60 / CGFloat(max(1, n - 1)))
                    VStack(spacing: 0) {
                        if t.harNoen { hode(t.png).frame(width: 34, height: 38).offset(y: -30).transition(.scale.combined(with: .opacity)) }
                    }
                }
                .overlay(alignment: .bottom) { Text(t.navn).font(.archivo(9, vekt: 900)).foregroundColor(morkBlekk).lineLimit(1).minimumScaleFactor(0.6).padding(.bottom, 4).padding(.horizontal, 2) }
            }
        }
        .frame(height: 118, alignment: .bottom).padding(.top, 10)
        .background(Rectangle().fill(morkBlekk).offset(x: 3, y: 3))
    }

    /// Folket: hodene med navn, tur-ringen som renner ut, og hvor mange kort de har
    private func folk(_ d: PrData) -> some View {
        LazyVGrid(columns: benkKolonner(54, avstand: 4), alignment: .leading, spacing: 8) {   // bryter linje med mange spillere
            ForEach(d.folk) { f in
                VStack(spacing: 2) {
                    ZStack {
                        if f.tur {
                            TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                                let andel = d.turTid > 0 ? max(0, min(1, 1 - (m.naaMs() - d.turVed) / d.turTid)) : 0
                                Circle().trim(from: 0, to: CGFloat(andel)).stroke(gul, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90)).frame(width: 44, height: 44)
                            }
                        }
                        hode(f.png).frame(width: 36, height: 40).opacity(f.ute ? 0.4 : 1)
                    }.frame(width: 46, height: 46)
                    Text(f.navn).font(.archivo(11, vekt: f.tur ? 900 : 700)).lineLimit(1).minimumScaleFactor(0.7)
                    Text(f.tekst).font(.archivo(10, vekt: 600)).opacity(0.65).lineLimit(1).minimumScaleFactor(0.7)
                }.frame(width: 54)
            }
        }
    }

    /// Bordet: bunken i midten, teksten om hva som sist skjedde
    private func bord(_ d: PrData) -> some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 18).fill(bordFarge)
            RoundedRectangle(cornerRadius: 18).stroke(morkBlekk, lineWidth: 3)
            VStack(spacing: 6) {
                Text(d.bordTekst).font(.archivo(12, vekt: 800)).foregroundColor(lys.opacity(0.85)).lineLimit(2).multilineTextAlignment(.center).padding(.top, 10).padding(.horizontal, 10)
                if !d.bytte.isEmpty { Text(d.bytte).font(.archivo(11, vekt: 600)).foregroundColor(lys.opacity(0.7)) }
            }
            ZStack {
                ForEach(d.bord) { k in
                    let i = Double(k.id) - Double(d.bord.count - 1) / 2
                    spillkort(k, w: 64, h: 90).rotationEffect(.degrees(i * 12)).offset(x: CGFloat(i) * 30, y: 0)
                        .transition(.scale(scale: 1.3).combined(with: .opacity))
                }
            }.frame(maxWidth: .infinity).padding(.top, 60)
        }
        .frame(height: 210)
        .background(RoundedRectangle(cornerRadius: 18).fill(morkBlekk).offset(x: 4, y: 4))
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: d.bord.count)
    }

    private func spillkort(_ k: PrKort, w: CGFloat, h: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: w * 0.13).fill(Color.white)
            RoundedRectangle(cornerRadius: w * 0.13).stroke(morkBlekk, lineWidth: 2.5)
            VStack(alignment: .leading, spacing: 0) {
                Text(k.v).font(.system(size: w * 0.3, weight: .black))
                Text(k.f).font(.system(size: w * 0.3, weight: .black))
            }.foregroundColor(k.rod ? kortRod : morkBlekk).padding(w * 0.1)
            Text(k.f).font(.system(size: w * 0.5, weight: .black)).foregroundColor(k.rod ? kortRod : morkBlekk).opacity(0.25)
                .frame(width: w, height: h, alignment: .bottomTrailing).padding(w * 0.1)
        }
        .frame(width: w, height: h)
    }

    /// Hånda: trykk for å velge, valgte kort løfter seg
    @ViewBuilder private func hand(_ d: PrData) -> some View {
        if let h = d.hand {
            GeometryReader { g in
                let n = h.count, w: CGFloat = 64, steg = n > 1 ? min(34, (g.size.width - w) / CGFloat(n - 1)) : 0
                ZStack(alignment: .topLeading) {
                    ForEach(h) { k in
                        let v = valgt.contains(k.id)
                        spillkort(k, w: w, h: 92)
                            .overlay(v ? RoundedRectangle(cornerRadius: 8).stroke(gul, lineWidth: 3) : nil)
                            .offset(x: CGFloat(k.id) * steg, y: v ? -16 : 0)
                            .onTapGesture { if d.minTur { withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { if v { valgt.remove(k.id) } else { valgt.insert(k.id) } } } }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.frame(height: 118).padding(.top, 8)
        } else {
            Text(d.handTekst).font(.archivo(14, vekt: 600)).opacity(0.7)
        }
    }

    /// Legg / Pass – gyldigheten regnes her, med samme regel som nettsiden
    @ViewBuilder private func knapper(_ d: PrData) -> some View {
        if d.minTur, let h = d.hand {
            let sv = h.filter { valgt.contains($0.id) }
            let gyldig = !sv.isEmpty && sv.allSatisfy { $0.v == sv[0].v } && (d.bordAntall == 0 || (sv.count == d.bordAntall && sv[0].rang > d.bordRang))
            let tekst = gyldig ? (d.t["legg"] ?? "Legg") + " \(sv.count) × " + sv[0].v : !sv.isEmpty ? (d.t["ugyldig"] ?? "") : d.bordAntall > 0 ? (d.t["velgOver"] ?? "") : (d.t["velgKort"] ?? "")
            HStack(spacing: 10) {
                Button(action: {
                    let ider = sv.map { String($0.id) }.joined(separator: ",")
                    valgt = []
                    m.trykk("pr-legg", ["kort": ider])
                }) {
                    Text(tekst.uppercased()).font(.archivo(17, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity).frame(height: 58)
                        .foregroundColor(gyldig ? morkBlekk : blekk.opacity(0.6))
                        .background(RoundedRectangle(cornerRadius: 12).fill(gyldig ? gul : kort.opacity(0.6))).overlay(RoundedRectangle(cornerRadius: 12).stroke(gyldig ? morkBlekk : blekk.opacity(0.4), lineWidth: 3))
                        .background(RoundedRectangle(cornerRadius: 12).fill(morkBlekk).offset(x: gyldig ? 4 : 0, y: gyldig ? 4 : 0))
                }.buttonStyle(.plain).disabled(!gyldig)
                Button(action: { valgt = []; m.trykk("pass") }) {
                    Text("PASS").font(.archivo(17, vekt: 900)).frame(width: 96, height: 58).foregroundColor(d.kanPasse ? morkBlekk : blekk.opacity(0.6))
                        .background(RoundedRectangle(cornerRadius: 12).fill(d.kanPasse ? oransje : kort.opacity(0.6))).overlay(RoundedRectangle(cornerRadius: 12).stroke(d.kanPasse ? morkBlekk : blekk.opacity(0.4), lineWidth: 3))
                        .background(RoundedRectangle(cornerRadius: 12).fill(morkBlekk).offset(x: d.kanPasse ? 4 : 0, y: d.kanPasse ? 4 : 0))
                }.buttonStyle(.plain).disabled(!d.kanPasse)
            }
        } else {
            HStack(spacing: 8) {
                Text(d.handTekst.isEmpty ? d.chip : d.handTekst).font(.archivo(14, vekt: 600)).opacity(0.7)
                if !d.vertPass.isEmpty {
                    Button(action: { m.trykk("pass") }) { Text(d.vertPass).font(.archivo(14, vekt: 700)).underline().opacity(0.8) }.buttonStyle(.plain)
                }
            }
        }
    }

    /// Slutten: titlene i rekkefølge med hva hver skal drikke eller dele ut
    private func titler(_ d: PrData) -> some View {
        VStack(spacing: 8) {
            ForEach(d.titler) { x in
                HStack(spacing: 10) {
                    hode(x.png).frame(width: 34, height: 38)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(x.navn).font(.archivo(15, vekt: 900))
                        Text(x.plass).font(.archivo(12, vekt: 700)).opacity(0.7)
                    }
                    Spacer()
                    if !x.em.isEmpty { Text(x.em).font(.archivo(14, vekt: 900)) }
                }
                .padding(.horizontal, 12).padding(.vertical, 8).foregroundColor(morkBlekk)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: x.farge))).overlay(RoundedRectangle(cornerRadius: 10).stroke(morkBlekk, lineWidth: 2.5))
            }
        }
    }
}
