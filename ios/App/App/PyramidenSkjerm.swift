import SwiftUI
import UIKit
import WebKit

/// Pyramiden som native skjerm: mørk filt og messing. Pyramiden av kort snus nedenfra og opp, vinduet renner ut,
/// påstandene kommer inn med hodet og LØGN!-knappen, og kortene dine ligger med baksiden opp – hold fingeren på dem
/// for å kikke.
/// Fase 3: skjermen leser rommet selv (LekKobling/RomKlient), regner ut tekstene som rom.js pyData gjør, og sender
/// «legg på et kort» og LØGN! rett til rommet. Nettsiden driver fortsatt klokka (pyDriv snur neste kort) og har lyden og
/// sluttknappen. Med eldre rom.js (eller før rommet er hentet) brukes skjermen nettsiden sendte, som før.
struct PyKort: Identifiable { let id: Int; let v: String; let f: String; let rod: Bool; let snudd: Bool; let naa: Bool; let n: String }
struct PyRad: Identifiable { let id: Int; let naa: Bool; let kort: [PyKort] }
struct PyPast: Identifiable { let id: String; let navn: String; let png: String; let tekst: String; let domm: String; let kanLogn: Bool }
struct PyHand: Identifiable { let id: String; let navn: String; let png: String; let kort: [PyKort]; let tom: String }

struct PyData {
    let ferdig: Bool, tittel: String, chip: String, igjen: String, naa: Double, vindu: Double, snuddVed: Double
    let rader: [PyRad], pastander: [PyPast], tom: String
    let hand: [PyKort]?, handTekst: String, velgTekst: String, legg: String, avbryt: String, lagt: Bool, kanLegge: Bool
    let avsl: [String: Any], best: String, bestNavn: String, bestTekst: String, hender: [PyHand]
    let slutt: [[String: Any]], stua: String, mer: String

    init(_ d: [String: Any]) {
        func s(_ k: String) -> String { d[k] as? String ?? "" }
        func b(_ k: String) -> Bool { d[k] as? Bool ?? false }
        func n(_ k: String) -> Double { (d[k] as? NSNumber)?.doubleValue ?? 0 }
        func kort(_ l: Any?) -> [PyKort] {
            (l as? [[String: Any]] ?? []).enumerated().map { i, k in
                PyKort(id: (k["i"] as? NSNumber)?.intValue ?? i, v: k["v"] as? String ?? "", f: k["f"] as? String ?? "", rod: k["rod"] as? Bool ?? false, snudd: k["snudd"] as? Bool ?? true, naa: k["naa"] as? Bool ?? false, n: k["n"] as? String ?? "")
            }
        }
        ferdig = b("ferdig"); tittel = s("tittel"); chip = s("chip"); igjen = s("igjen"); naa = n("naa"); vindu = n("vindu"); snuddVed = n("snuddVed")
        rader = (d["rader"] as? [[String: Any]] ?? []).map { r in PyRad(id: (r["rad"] as? NSNumber)?.intValue ?? 0, naa: r["naa"] as? Bool ?? false, kort: kort(r["kort"])) }
        pastander = (d["pastander"] as? [[String: Any]] ?? []).map { p in
            PyPast(id: p["id"] as? String ?? "", navn: p["navn"] as? String ?? "", png: p["png"] as? String ?? "", tekst: p["tekst"] as? String ?? "", domm: p["domm"] as? String ?? "", kanLogn: p["kanLogn"] as? Bool ?? false)
        }
        tom = s("tom")
        hand = d["hand"] is NSNull || d["hand"] == nil ? nil : kort(d["hand"])
        handTekst = s("handTekst"); velgTekst = s("velgTekst"); legg = s("legg"); avbryt = s("avbryt"); lagt = b("lagt"); kanLegge = b("kanLegge")
        avsl = d["avsl"] as? [String: Any] ?? [:]
        best = s("best"); bestNavn = s("bestNavn"); bestTekst = s("bestTekst")
        hender = (d["hender"] as? [[String: Any]] ?? []).map { h in PyHand(id: h["id"] as? String ?? "", navn: h["navn"] as? String ?? "", png: h["png"] as? String ?? "", kort: kort(h["kort"]), tom: h["tom"] as? String ?? "") }
        slutt = d["slutt"] as? [[String: Any]] ?? []; stua = d["stua"] as? String ?? "Stua"; mer = d["mer"] as? String ?? "Mer"
    }
}

extension PyData {
    /// Raden i pyramiden for et kort (pyRad i rom.js): 1 nederst, 5 på toppen
    static func rad(_ pos: Int) -> Int { pos < 5 ? 1 : pos < 9 ? 2 : pos < 12 ? 3 : pos < 14 ? 4 : 5 }

    /// Skjermen bygd rett fra rommet: `spill` er serverens visning av Pyramiden (ekstraVisning i rom.ts).
    /// Samme utregning som pyData i rom.js. `avsl` er LØGN!-øyeblikket som vises akkurat nå (styres av modellen),
    /// `sist` det nettsiden sendte sist (sluttknappen). Ingenting hvis rommet ikke viser Pyramiden.
    static func fraRom(_ t: RomTilstand, hoder: [String: [String: String]], sist: [String: Any], avsl av: JSONVerdi?) -> [String: Any]? {
        guard let s = t.spill, s["type"]?.tekst == "pyramiden" else { return nil }
        let en = t.lang == "en"
        func T(_ no: String, _ eng: String) -> String { en ? eng : no }
        let meg = t.meg ?? ""
        func navn(_ id: String?) -> String { t.spiller(id)?.navn ?? "?" }
        func duNavn(_ id: String?) -> String { id == meg ? T("Du", "You") : navn(id) }
        func drikker(_ id: String?, _ n: Int) -> String {
            let hvem: String = id == meg ? T("Du drikker ", "You drink ") : navn(id) + T(" drikker ", " drinks ")
            return hvem + "\(n)."
        }
        func kortet(_ k: JSONVerdi?, _ i: Int) -> [String: Any] {
            var x: [String: Any] = [:]
            x["i"] = NSNumber(value: i)
            if let k, let v = k["v"]?.tall, let f = k["f"]?.tekst {
                x["v"] = kortVerdi(Int(v), en: en); x["f"] = f; x["rod"] = rodFarge(f); x["snudd"] = true
            } else {
                x["v"] = ""; x["f"] = ""; x["rod"] = false; x["snudd"] = false
            }
            return x
        }
        func hode(_ id: String) -> [String: Any] {
            var h: [String: Any] = [:]
            h["id"] = id; h["png"] = figurPng(hoder, id)
            return h
        }

        let pos = Int(s["pos"]?.tall ?? 0), naaI = pos - 1
        let ferdig: Bool = s["ferdig"]?.bool ?? false
        let rad = PyData.rad(naaI)
        let past: [JSONVerdi] = s["pastander"]?.liste ?? []
        let naaKort: JSONVerdi? = naaI >= 0 ? s["pyr"]?[naaI] : nil

        var d: [String: Any] = [:]
        d["ferdig"] = ferdig; d["tittel"] = T("Pyramiden", "The pyramid"); d["naa"] = NSNumber(value: t.naa)
        d["vindu"] = NSNumber(value: s["vindu"]?.tall ?? 0); d["snuddVed"] = NSNumber(value: s["snuddVed"]?.tall ?? 0)
        var chip: String = T("Toppen er snudd", "The top is flipped"), igjen = ""
        if !ferdig {
            chip = T("Rad ", "Row ") + "\(rad)" + T(" · del ut ", " · hand out ") + "\(rad)"
            igjen = "\(15 - pos)" + T(" kort igjen", " cards left")
        }
        d["chip"] = chip; d["igjen"] = igjen
        d["stua"] = T("Stua", "Lounge"); d["mer"] = T("Mer", "More")

        // Pyramiden: toppen øverst, kortene snus nedenfra og opp
        let plasser: [[Int]] = [[14], [12, 13], [9, 10, 11], [5, 6, 7, 8], [0, 1, 2, 3, 4]]
        var rader: [[String: Any]] = []
        for (ri, r) in plasser.enumerated() {
            var kort: [[String: Any]] = []
            for i in r {
                var k = kortet(i < pos ? s["pyr"]?[i] : nil, i)
                let erNaa: Bool = i == naaI && !ferdig
                let antall: String = erNaa && !past.isEmpty ? "\(past.count)" : ""
                k["naa"] = erNaa; k["n"] = antall
                kort.append(k)
            }
            var x: [String: Any] = [:]
            let radNaa: Bool = 5 - ri == rad && !ferdig
            x["rad"] = NSNumber(value: 5 - ri); x["naa"] = radNaa; x["kort"] = kort
            rader.append(x)
        }
        d["rader"] = rader

        var pastander: [[String: Any]] = []
        var minPast = false
        for p in past {
            let id: String = p["id"]?.tekst ?? ""
            if id == meg { minPast = true }
            let avgjort: String = p["avgjort"]?.tekst ?? ""
            let n = Int(p["rad"]?.tall ?? 0)
            var tekst: String
            if id == meg {
                var kortTekst = ""
                if let v = p["kort"]?["v"]?.tall, let f = p["kort"]?["f"]?.tekst { kortTekst = kortVerdi(Int(v), en: en) + f }
                tekst = T("Du la på ", "You laid ") + kortTekst + T(" – delte ut ", " – handed out ") + "\(n)"
            } else {
                tekst = T("la på et kort og deler ut ", "laid a card and hands out ") + "\(n)"
            }
            if let ropte = p["av"]?.tekst { tekst += " · " + duNavn(ropte) + T(" ropte løgn", " called it") }
            var x = hode(id)
            let kanLogn: Bool = id != meg && avgjort.isEmpty
            var domm = ""
            if avgjort == "sant" { domm = T("Sant", "True") } else if avgjort == "bløff" { domm = T("Bløff", "Bluff") }
            x["navn"] = duNavn(id); x["kanLogn"] = kanLogn; x["domm"] = domm
            x["tekst"] = tekst
            pastander.append(x)
        }
        d["pastander"] = pastander

        var kortNavn = ""
        if let v = naaKort?["v"]?.tall {
            let bilde: [Int: String] = en ? [11: "jack", 12: "queen", 13: "king", 14: "ace"] : [11: "knekt", 12: "dame", 13: "konge", 14: "ess"]
            kortNavn = bilde[Int(v)] ?? "\(Int(v))"
        }
        d["tom"] = T("Ingen har lagt på ennå. Har du en ", "Nobody has laid a card yet. Got a ") + kortNavn + "?"

        let hand: [JSONVerdi]? = s["minHand"]?.liste
        if let hand {
            var l: [[String: Any]] = []
            for (i, k) in hand.enumerated() { l.append(kortet(k, i)) }
            d["hand"] = l
        }
        let handTekst: String
        if hand == nil { handTekst = T("Du er med fra neste pyramide.", "You’re in from the next pyramid.") }
        else if hand!.isEmpty { handTekst = T("Tom hånd – fint spilt!", "Empty hand – well played!") }
        else { handTekst = T("Hold fingeren på kortene for å kikke", "Hold your finger on the cards to peek") }
        d["handTekst"] = handTekst
        d["velgTekst"] = T("Velg kortet du legger på", "Pick the card to lay")
        let legg: String = minPast ? T("Du har lagt på", "You’ve laid a card") : T("Legg på et kort", "Lay a card")
        let kanLegge: Bool = !minPast && !(hand ?? []).isEmpty && !ferdig
        d["legg"] = legg; d["avbryt"] = T("Avbryt", "Cancel"); d["lagt"] = minPast; d["kanLegge"] = kanLegge

        // LØGN!: kortet snus stort et lite øyeblikk, for alle
        if let av, av.objekt != nil {
            let ropte: String? = av["av"]?.tekst, paa: String? = av["id"]?.tekst
            let sant: Bool = av["sant"]?.bool ?? false
            let n = Int(av["n"]?.tall ?? 0)
            var x: [String: Any] = [:]
            let hvem: String = paa == meg ? T("deg", "you") : navn(paa)
            let over: String = duNavn(ropte) + T(" ropte løgn på ", " called out ") + hvem
            let domm: String = sant ? T("Sant", "True") : T("Bløff", "Bluff")
            var tekst: String = duNavn(paa)
            if sant { tekst += T(" hadde den. ", " had it. ") + drikker(ropte, n) } else { tekst += T(" bløffet! ", " bluffed! ") + drikker(paa, n) }
            x["over"] = over; x["kort"] = kortet(av["kort"], 0); x["sant"] = sant; x["domm"] = domm; x["tekst"] = tekst
            d["avsl"] = x
        }

        if ferdig {
            // Største bløffer: flest bløff uten å bli tatt
            var best: String? = nil, bestN = 0
            for (id, v) in (s["lurt"]?.objekt ?? [:]).sorted(by: { $0.key < $1.key }) {
                let n = Int(v.tall ?? 0)
                if best == nil || n > bestN { best = id; bestN = n }
            }
            d["best"] = T("Største bløffer", "Biggest bluffer")
            var bestNavn: String = T("Ingen – for ærlige folk!", "Nobody – too honest!"), bestTekst = ""
            if let best {
                bestNavn = duNavn(best)
                let ord: String = bestN == 1 ? T(" bløff", " bluff") : T(" bløffer", " bluffs")
                bestTekst = "\(bestN)" + ord + T(" uten å bli tatt", " without getting caught")
            }
            d["bestNavn"] = bestNavn; d["bestTekst"] = bestTekst
            // Alles hender til slutt, i samme rekkefølge som i rommet
            let fasit: [String: JSONVerdi] = s["fasit"]?.objekt ?? [:]
            var hender: [[String: Any]] = []
            var rekkefolge: [String] = t.spillere.map { $0.id }.filter { fasit[$0] != nil }
            for id in fasit.keys.sorted() where !rekkefolge.contains(id) { rekkefolge.append(id) }
            for id in rekkefolge {
                var kort: [[String: Any]] = []
                for (i, k) in (fasit[id]?.liste ?? []).enumerated() { kort.append(kortet(k, i)) }
                var x = hode(id)
                x["navn"] = duNavn(id); x["kort"] = kort; x["tom"] = T("tom hånd", "empty hand")
                hender.append(x)
            }
            d["hender"] = hender
            // Sluttknappen («Spill igjen») lager nettsiden
            if (sist["ferdig"] as? Bool) == true, let slutt = sist["slutt"] { d["slutt"] = slutt }
        }
        return d
    }
}

/// Klokkene nettsiden drev for de native lekene (pyDriv, prDriv, brDriv, vlDriv og «tid ute» i rom.js): den telefonen
/// som er våken, ber rommet gå videre. Serveren holder takten selv, så det gjør ingenting om flere telefoner spør.
@MainActor
final class LekKlokke {
    private var jobb: Task<Void, Never>? = nil
    private var fristSendt: Double = 0
    private var fristSendtVed: Double = 0

    /// nonisolated: lekemodellene lager den som standardverdi for en egenskap
    nonisolated init() {}

    /// Kaller `tikk` hvert `sek` sekund til `stopp()`. Går klokka allerede, skjer ingenting.
    func start(hvert sek: Double, _ tikk: @escaping @MainActor () -> Void) {
        guard jobb == nil else { return }
        let nano: UInt64 = UInt64(sek * 1_000_000_000)
        jobb = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: nano)
                if Task.isCancelled { return }
                tikk()
            }
        }
    }

    func stopp() { jobb?.cancel(); jobb = nil; fristSendt = 0; fristSendtVed = 0 }

    /// «Tid ute» skal sendes nå: klokka viser 0 halvannet sekund før fristen, og serveren godtar spørsmålet fra 0,8 s før.
    /// Står fristen fortsatt et par sekunder etterpå (spurte for tidlig, eller svaret kom ikke fram), spørres det igjen.
    func fristUte(_ frist: Double, naaMs: Double) -> Bool {
        guard frist > 0, naaMs >= frist - 600 else { return false }
        if frist == fristSendt, naaMs - fristSendtVed < 2500 { return false }
        fristSendt = frist; fristSendtVed = naaMs
        return true
    }
}

@MainActor
@Observable
final class PyModell: HarFigurer {
    var d: PyData? = nil
    let blokker = KortModell()
    @ObservationIgnored private(set) var avvik: Double = 0
    private let kobling = LekKobling("py")
    /// Det nettsiden sendte sist – reserven til rommet er hentet, og kilden til sluttknappen
    @ObservationIgnored private var sist: [String: Any] = [:]
    /// LØGN!-øyeblikkene som er sett (nr), det som vises nå, og til når (telefonens klokke, ms)
    @ObservationIgnored private var avslSett: Set<Int> = []
    @ObservationIgnored private var avslNaa: JSONVerdi? = nil
    @ObservationIgnored private var avslTil: Double = 0
    @ObservationIgnored private var avslTimer: Task<Void, Never>? = nil
    /// Rommet er tegnet én gang: LØGN! som lå der fra før vises ikke på nytt
    @ObservationIgnored private var startet = false
    /// Rommet klokka sist ble stilt etter: servertiden i et svar gjelder bare idet svaret kommer
    @ObservationIgnored private var klokkeVersjon = -1
    /// Klokka nettsiden drev (pyDriv): ett kort i pyramiden hvert tiende sekund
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
            for k in ["pastander", "hender"] {
                for h in d[k] as? [[String: Any]] ?? [] { ut.append((id: h["id"] as? String ?? "", oi: false, png: h["png"] as? String ?? "")) }
            }
            return ut
        }
        bygg()
    }

    /// Leken er over på denne telefonen
    func slipp() {
        kobling.slipp(); klokke.stopp(); avslTimer?.cancel(); avslTimer = nil
        d = nil; sist = [:]; avslSett = []; avslNaa = nil; avslTil = 0; startet = false; klokkeVersjon = -1
    }

    /// Rommet når det er hentet og viser Pyramiden – ellers skjermen nettsiden sendte
    private func bygg() {
        var dict: [String: Any]? = nil
        if let t = kobling.tilstand("pyramiden") {
            klokke.start(hvert: 1) { [weak self] in self?.tikk() }
            if t.versjon != klokkeVersjon {
                klokkeVersjon = t.versjon
                if t.naa > 0 { avvik = t.naa - Date().timeIntervalSince1970 * 1000 }
            }
            let naa = Date().timeIntervalSince1970 * 1000
            if let av = t.spill?["avsl"], av.objekt != nil {
                let nr = Int(av["nr"]?.tall ?? 0)
                if !avslSett.contains(nr) {
                    avslSett.insert(nr)
                    if startet {
                        avslNaa = av; avslTil = naa + 2800
                        avslTimer?.cancel()
                        avslTimer = Task { [weak self] in
                            try? await Task.sleep(nanoseconds: 2_900_000_000)
                            if Task.isCancelled { return }
                            self?.bygg()
                        }
                    }
                }
            }
            startet = true
            if naa >= avslTil { avslNaa = nil }
            dict = PyData.fraRom(t, hoder: kobling.hoder, sist: sist, avsl: avslNaa)
        }
        if dict == nil, !sist.isEmpty { dict = sist }
        guard let dict else { return }
        let ny = PyData(dict)
        blokker.sett(["blokker": ny.slutt, "naa": NSNumber(value: naaMs())])
        d = ny
    }

    func naaMs() -> Double { Date().timeIntervalSince1970 * 1000 + avvik }

    /// Neste kort snus når vinduet er ute – verten først, de andre halvannet sekund etter (pyDriv i rom.js)
    private func tikk() {
        guard let t = kobling.tilstand("pyramiden"), let s = t.spill, s["ferdig"]?.bool != true else { return }
        let snudd: Double = s["snuddVed"]?.tall ?? 0
        let vindu: Double = s["vindu"]?.tall ?? 0
        let vent: Double = t.jegErVert ? 0 : 1500
        guard vindu > 0, naaMs() - snudd >= vindu + vent else { return }
        let handling: [String: Any] = ["handling": "snu"]
        Task { _ = try? await kobling.rom.gjor(handling) }
    }

    /// «Legg på et kort», LØGN! og «Spill igjen» går rett til rommet. Stua, Mer, Del ut og rommets sluttvalg eier nettsiden.
    func trykk(_ g: String, _ attrs: [String: String] = [:]) {
        Haptikk.trykk()
        let h: [String: Any]
        if g == "py-legg", let i = Int(attrs["i"] ?? "") { h = ["handling": g, "i": i] }
        else if g == "utfordre", let paa = attrs["paa"], !paa.isEmpty { h = ["handling": g, "paa": paa] }
        else if let s = sluttHandling(g) { h = s }
        else { kobling.trykkNett(g, attrs); return }
        Task {
            let ok = await kobling.gjor(h, ellers: g, attrs)
            if !ok { Haptikk.melding(.error) }
        }
    }
}

struct PyramidenSkjerm: View {
    var m: PyModell
    @State private var kikk = false
    @State private var velg = false
    private var kort: Color { Tema.kort }
    private let krem = Color(red: 0.957, green: 0.922, blue: 0.867)
    private let vin = Color(red: 0.353, green: 0.106, blue: 0.149)
    private let vinMork = Color(red: 0.102, green: 0.039, blue: 0.055)
    private let messing = Color(red: 0.788, green: 0.635, blue: 0.29)

    var body: some View {
        ZStack {
            papir.ignoresSafeArea()
            if let d = m.d {
                VStack(spacing: 0) {
                    topp(d)
                    VStack(alignment: .leading, spacing: 12) {
                            bord(d)
                            if d.ferdig { BlokkListe(m: m.blokker) }
                            Spacer(minLength: 0)
                        }.padding(.horizontal, 16).padding(.bottom, 12)
                }
                if !d.avsl.isEmpty { avsl(d.avsl) }
            }
        }
        .foregroundColor(blekk)
        .onChange(of: m.d?.lagt) { _ in velg = false }
    }

    private func topp(_ d: PyData) -> some View {
        HStack(spacing: 8) {
            Spacer()
            DelUtKnapp { m.trykk("del-ut") }
            liten(d.stua, "sofa.fill") { m.trykk("stua-ark") }
            liten(d.mer, "ellipsis") { m.trykk("mer-ark") }
        }
        .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 2)
    }

    // MARK: Bordet – alt ligger på den mørke filten
    private func bord(_ d: PyData) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(d.tittel.uppercased()).font(.archivo(11, vekt: 900)).foregroundColor(messing)
                Text(d.chip).font(.archivo(17, vekt: 900)).foregroundColor(krem)
                Spacer()
                if !d.igjen.isEmpty { Text(d.igjen).font(.archivo(12, vekt: 700)).foregroundColor(krem.opacity(0.7)) }
            }
            pyramide(d)
            if d.ferdig {
                slutt(d)
            } else {
                vindu(d)
                pastander(d)
                hand(d)
            }
        }
        .padding(14).padding(.bottom, 4)
        .background(RoundedRectangle(cornerRadius: 18).fill(RadialGradient(colors: [vin, Color(red: 0.204, green: 0.063, blue: 0.102), vinMork], center: UnitPoint(x: 0.5, y: 0.22), startRadius: 20, endRadius: 520)))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(morkBlekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 18).fill(morkBlekk).offset(x: 5, y: 5))
    }

    /// Pyramiden: fem rader, radnummeret til venstre, kortet som gjelder nå er markert
    private func pyramide(_ d: PyData) -> some View {
        VStack(spacing: 5) {
            ForEach(d.rader) { r in
                HStack(spacing: 5) {
                    Text("\(r.id)").font(.archivo(12, vekt: 900)).foregroundColor(r.naa ? gul : messing.opacity(0.7)).frame(width: 16)
                    ForEach(r.kort) { k in
                        ZStack(alignment: .topTrailing) {
                            spillkort(k, w: 34, h: 48, apen: k.snudd)
                                .overlay(k.naa ? RoundedRectangle(cornerRadius: 5).stroke(gul, lineWidth: 3).padding(-3) : nil)
                            if !k.n.isEmpty {
                                Text(k.n).font(.archivo(10, vekt: 900)).foregroundColor(morkBlekk).frame(width: 18, height: 18)
                                    .background(Circle().fill(gul)).overlay(Circle().stroke(morkBlekk, lineWidth: 1.5)).offset(x: 7, y: -7)
                            }
                        }
                        .rotation3DEffect(.degrees(k.snudd ? 0 : 180), axis: (x: 0, y: 1, z: 0))
                        .animation(.spring(response: 0.5, dampingFraction: 0.75), value: k.snudd)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    /// Et spillkort: åpent med verdi og farge, ellers rutete bakside i vinrødt og messing
    private func spillkort(_ k: PyKort, w: CGFloat, h: CGFloat, apen: Bool) -> some View {
        ZStack {
            if apen {
                RoundedRectangle(cornerRadius: w * 0.14).fill(krem)
                VStack(spacing: 0) {
                    Text(k.v).font(.system(size: w * 0.42, weight: .black))
                    Text(k.f).font(.system(size: w * 0.4, weight: .black))
                }.foregroundColor(k.rod ? kortRod : vinMork)
            } else {
                RoundedRectangle(cornerRadius: w * 0.14).fill(Color(red: 0.165, green: 0.039, blue: 0.071))
                RoundedRectangle(cornerRadius: w * 0.14).stroke(messing.opacity(0.5), lineWidth: 1.5).padding(4)
                Text("♦").font(.system(size: w * 0.35)).foregroundColor(messing.opacity(0.4))
            }
            RoundedRectangle(cornerRadius: w * 0.14).stroke(apen ? vinMork : messing, lineWidth: 2)
        }
        .frame(width: w, height: h)
    }

    /// Vinduet: hvor lenge det er igjen før neste kort snus (servertid, nettsiden snur)
    private func vindu(_ d: PyData) -> some View {
        TimelineView(.periodic(from: .now, by: 0.2)) { _ in
            let andel = d.vindu > 0 ? max(0, min(1, 1 - (m.naaMs() - d.snuddVed) / d.vindu)) : 0
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(messing.opacity(0.22))
                    Capsule().fill(messing).frame(width: g.size.width * CGFloat(andel))
                }
            }.frame(height: 4)
        }
    }

    /// Påstandene: hvem la på, hva de sier, og LØGN!
    @ViewBuilder private func pastander(_ d: PyData) -> some View {
        if d.pastander.isEmpty {
            Text(d.tom).font(.archivo(14, vekt: 600)).foregroundColor(krem.opacity(0.75))
        } else {
            ScrollView(showsIndicators: false) { VStack(spacing: 8) {
                ForEach(d.pastander) { p in
                    HStack(spacing: 10) {
                        hode(p.png).frame(width: 36, height: 40)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(p.navn).font(.archivo(14, vekt: 900)).foregroundColor(krem)
                            Text(p.tekst).font(.archivo(12, vekt: 600)).foregroundColor(krem.opacity(0.75)).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        if !p.domm.isEmpty {
                            Text(p.domm.uppercased()).font(.archivo(12, vekt: 900)).foregroundColor(morkBlekk).padding(.horizontal, 9).padding(.vertical, 4)
                                .background(Capsule().fill(p.domm.lowercased().hasPrefix("s") ? mint : oransje))
                        } else if p.kanLogn {
                            Button(action: { m.trykk("utfordre", ["paa": p.id]) }) {
                                Text("LØGN!").font(.archivo(14, vekt: 900)).foregroundColor(morkBlekk).padding(.horizontal, 12).frame(height: 38)
                                    .background(RoundedRectangle(cornerRadius: 9).fill(oransje)).overlay(RoundedRectangle(cornerRadius: 9).stroke(morkBlekk, lineWidth: 2.5))
                                    .background(RoundedRectangle(cornerRadius: 9).fill(morkBlekk).offset(x: 3, y: 3))
                            }.buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.06)))
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            } }.frame(maxHeight: 190)
        }
    }

    private func hode(_ png: String) -> some View { Figur(png) }

    // MARK: Hånda – baksiden opp; hold fingeren på for å kikke, «Legg på et kort» → velg et
    @ViewBuilder private func hand(_ d: PyData) -> some View {
        if let h = d.hand, !h.isEmpty {
            Text(velg ? d.velgTekst : d.handTekst).font(.archivo(12, vekt: 800)).foregroundColor(messing).textCase(.uppercase)
            GeometryReader { g in
                let n = h.count, w: CGFloat = 70, steg = n > 1 ? min(w + 8, (g.size.width - w) / CGFloat(n - 1)) : 0
                ZStack(alignment: .topLeading) {
                    ForEach(h) { k in
                        spillkort(k, w: w, h: 104, apen: kikk || velg)
                            .rotationEffect(.degrees(Double(k.id) - Double(n - 1) / 2) * 3, anchor: .bottom)
                            .offset(x: CGFloat(k.id) * steg, y: velg ? -8 : 0)
                            .onTapGesture { if velg { m.trykk("py-legg", ["i": String(k.id)]) } }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in if !velg && !kikk { kikk = true } }.onEnded { _ in kikk = false })
            }
            .frame(height: 112)
            Button(action: { withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { velg.toggle() } }) {
                Text((velg ? d.avbryt : d.legg).uppercased()).font(.archivo(16, vekt: 900)).frame(maxWidth: .infinity).frame(height: 52)
                    .foregroundColor(velg ? krem : morkBlekk)
                    .background(RoundedRectangle(cornerRadius: 12).fill(velg ? Color.white.opacity(0.1) : d.lagt ? messing.opacity(0.4) : messing))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(velg ? messing : morkBlekk, lineWidth: 2.5))
            }.buttonStyle(.plain).disabled(d.lagt || !d.kanLegge)
        } else {
            Text(d.handTekst).font(.archivo(13, vekt: 700)).foregroundColor(krem.opacity(0.8))
        }
    }

    // MARK: LØGN! ropt – kortet snus stort for alle i et øyeblikk
    private func avsl(_ a: [String: Any]) -> some View {
        let k = a["kort"] as? [String: Any] ?? [:]
        let kortet = PyKort(id: 0, v: k["v"] as? String ?? "", f: k["f"] as? String ?? "", rod: k["rod"] as? Bool ?? false, snudd: true, naa: false, n: "")
        let sant = a["sant"] as? Bool ?? false
        return ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 12) {
                Text(a["over"] as? String ?? "").font(.archivo(14, vekt: 800)).foregroundColor(krem).multilineTextAlignment(.center)
                spillkort(kortet, w: 110, h: 160, apen: true)
                Text((a["domm"] as? String ?? "").uppercased()).font(.archivo(22, vekt: 900)).foregroundColor(morkBlekk).padding(.horizontal, 14).padding(.vertical, 6)
                    .background(Capsule().fill(sant ? mint : oransje))
                Text(a["tekst"] as? String ?? "").font(.archivo(16, vekt: 900)).foregroundColor(krem).multilineTextAlignment(.center)
            }
            .padding(24)
            .background(RoundedRectangle(cornerRadius: 20).fill(vin)).overlay(RoundedRectangle(cornerRadius: 20).stroke(messing, lineWidth: 3))
            .padding(28)
        }
        .transition(.scale(scale: 0.9).combined(with: .opacity))
    }

    // MARK: Slutten – største bløffer og hendene
    @ViewBuilder private func slutt(_ d: PyData) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(d.best.uppercased()).font(.archivo(11, vekt: 900)).foregroundColor(messing)
            Text(d.bestNavn).font(.archivo(26, vekt: 900)).foregroundColor(krem)
            if !d.bestTekst.isEmpty { Text(d.bestTekst).font(.archivo(13, vekt: 600)).foregroundColor(krem.opacity(0.75)) }
        }
        ForEach(d.hender) { h in
            HStack(spacing: 10) {
                hode(h.png).frame(width: 32, height: 36)
                Text(h.navn).font(.archivo(14, vekt: 900)).foregroundColor(krem).frame(width: 70, alignment: .leading)
                if h.kort.isEmpty { Text(h.tom).font(.archivo(12, vekt: 600)).foregroundColor(krem.opacity(0.7)) }
                else { HStack(spacing: 4) { ForEach(h.kort) { k in spillkort(k, w: 26, h: 36, apen: true) } } }
                Spacer()
            }
        }
    }
}
