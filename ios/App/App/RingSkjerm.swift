import SwiftUI
import UIKit
import WebKit

/// Ring of Fire som native skjerm: ringen av kort rundt kongekoppen, snurring med fingeren, og trekket med stø hånd
/// ut gjennom sporet (utenfor sporet bygger spenningen seg – ryker den, ryker ringen). Skjermen leser rommet selv
/// (RofData.fraRom), eier bevegelsen og sender trekket rett til rommet. Nettsiden under holder lyden.
struct RofData {
    let nr: Int, tatt: Set<Int>, min: Bool, ferdig: Bool, igjen: Int, konger: Int, ringBrutt: Bool, bruddPlass: Int, halv: Double
    let holderNavn: String, holderT: Double, holderSp: Double
    let bruddNr: Int, bruddNavn: String
    let tur: String, igjenTekst: String, kongerTekst: String, kortI: String, hint: String, greit: String, neste: String
    let kort: [String: Any]?, makker: [String: Any]?, makkere: String
    let slot: String, spenning: String, rok: String, drikkerOpp: String, stua: String, mer: String

    init(_ d: [String: Any]) {
        nr = d["nr"] as? Int ?? 0; tatt = Set(d["tatt"] as? [Int] ?? []); min = d["min"] as? Bool ?? false; ferdig = d["ferdig"] as? Bool ?? false
        igjen = d["igjen"] as? Int ?? 0; konger = d["konger"] as? Int ?? 0; ringBrutt = d["ringBrutt"] as? Bool ?? false; bruddPlass = d["bruddPlass"] as? Int ?? -1
        halv = (d["halv"] as? NSNumber)?.doubleValue ?? 30
        let h = d["holder"] as? [String: Any]
        holderNavn = h?["navn"] as? String ?? ""; holderT = (h?["t"] as? NSNumber)?.doubleValue ?? 0; holderSp = (h?["sp"] as? NSNumber)?.doubleValue ?? 0
        let b = d["brudd"] as? [String: Any]
        bruddNr = b?["nr"] as? Int ?? 0; bruddNavn = b?["navn"] as? String ?? ""
        tur = d["tur"] as? String ?? ""; igjenTekst = d["igjenTekst"] as? String ?? ""; kongerTekst = d["kongerTekst"] as? String ?? ""; kortI = d["kortI"] as? String ?? ""
        hint = d["hint"] as? String ?? ""; greit = d["greit"] as? String ?? "Greit"; neste = d["neste"] as? String ?? ""
        kort = d["kort"] as? [String: Any]; makker = d["makker"] as? [String: Any]; makkere = d["makkere"] as? String ?? ""
        slot = d["slot"] as? String ?? "UT HER"; spenning = d["spenning"] as? String ?? "SPENNING"; rok = d["rok"] as? String ?? "RINGEN RØK!"; drikkerOpp = d["drikkerOpp"] as? String ?? ""
        stua = d["stua"] as? String ?? "Stua"; mer = d["mer"] as? String ?? "Mer"
    }
}

extension RofData {
    /// Sporets halvbredde: romslig i første runde, smalere jo færre kort som er igjen. Brutt ring = kan ikke ryke. (rofHalv i rom.js)
    static func halvbredde(brutt: Bool, tatt: Int, nr: Int, spillere: Int) -> Double {
        if brutt { return 999 }
        let igjen = Double(Rof.n - tatt)
        let forste: Bool = nr < spillere
        return (forste ? 30.0 : 26.0) - 14.0 * (1.0 - igjen / Double(Rof.n))
    }

    /// Skjermen bygd rett fra rommet: `spill` er rommets kortlek med ringen (rom.ts). Samme utregning som rofData i rom.js.
    /// `sist` er det nettsiden sendte sist: der står det om verten har valgt «Trekk for …» i Mer-arket.
    /// Ingenting hvis rommet ikke viser ringen.
    static func fraRom(_ t: RomTilstand, sist: [String: Any]) -> [String: Any]? {
        guard let s = t.spill, s["type"]?.tekst == "kort", s["ring"]?.bool == true else { return nil }
        let en = t.lang == "en"
        func T(_ no: String, _ eng: String) -> String { en ? eng : no }
        let meg = t.meg ?? ""
        func navn(_ id: String?) -> String { t.spiller(id)?.navn ?? "?" }
        let nr = Int(s["nr"]?.tall ?? 0)
        var tatt: [Int] = []
        for x in s["tatt"]?.liste ?? [] { if let v = x.tall { tatt.append(Int(v)) } }
        let ferdig: Bool = s["ferdig"]?.bool ?? false
        let turId: String = s["turId"]?.tekst ?? ""
        // Verten trekker for den som har tur: valgt i nettsidens Mer-ark, gjelder bare dette trekket
        let sistNr: Int = (sist["nr"] as? NSNumber)?.intValue ?? -1
        let trekkerFor: Bool = t.jegErVert && (sist["min"] as? Bool ?? false) && sistNr == nr
        let minTur: Bool = !ferdig && ((turId == meg && !meg.isEmpty) || trekkerFor)
        let igjen: Int = Int(s["igjen"]?.tall ?? Double(Rof.n - tatt.count))
        let konger = Int(s["konger"]?.tall ?? 0)
        let ringBrutt: Bool = s["ringBrutt"]?.bool ?? false
        let bruddPlass: Int = Int(s["bruddPlass"]?.tall ?? -1)

        var d: [String: Any] = [:]
        d["lek"] = "ring-of-fire"; d["nr"] = nr; d["tatt"] = tatt; d["min"] = minTur; d["ferdig"] = ferdig
        d["igjen"] = igjen; d["konger"] = konger; d["ringBrutt"] = ringBrutt; d["bruddPlass"] = bruddPlass
        d["halv"] = NSNumber(value: RofData.halvbredde(brutt: ringBrutt, tatt: tatt.count, nr: nr, spillere: t.spillere.count))

        // Noen andre er i gang med et trekk
        var holderNavn = ""
        if let h = s["holder"], h.objekt != nil, h["hvem"]?.tekst != meg, (h["t"]?.tall ?? 0) > 0 {
            holderNavn = navn(h["hvem"]?.tekst)
            var x: [String: Any] = [:]
            x["navn"] = holderNavn; x["t"] = NSNumber(value: h["t"]?.tall ?? 0); x["sp"] = NSNumber(value: h["sp"]?.tall ?? 0)
            d["holder"] = x
        }
        let bruddNavn: String = s["brudd"]?["navn"]?.tekst ?? ""
        if let b = s["brudd"], b.objekt != nil {
            var x: [String: Any] = [:]
            x["nr"] = Int(b["nr"]?.tall ?? 0); x["navn"] = bruddNavn
            d["brudd"] = x
        }

        var tur: String
        if ferdig { tur = T("Siste kort", "Last card") }
        else if minTur { tur = T("Din tur", "Your turn") }
        else { tur = navn(turId) + T(" trekker", " draws") }
        d["tur"] = tur
        d["igjenTekst"] = "\(igjen)" + T(" igjen", " left")
        d["kongerTekst"] = T("Konger", "Kings") + " \(konger)/4"
        d["kortI"] = "\(igjen)" + T(" kort i ringen", " cards in the ring")

        if let k = s["kort"], k.objekt != nil {
            func felt(_ n: String) -> String {
                if let x = k[n]?.tekst { return x }
                if let x = k[n]?.tall { return "\(Int(x))" }
                return ""
            }
            let hvem: String = felt("hvem")
            var x: [String: Any] = [:]
            x["v"] = felt("v"); x["s"] = felt("s"); x["regel"] = felt("regel"); x["tekst"] = felt("tekst")
            x["rod"] = k["rod"]?.bool ?? false; x["hvem"] = hvem; x["trakk"] = hvem + T(" trakk", " drew")
            d["kort"] = x
        }
        d["greit"] = minTur ? T("Greit – din tur", "Got it – your turn") : T("Greit", "Got it")
        let visNeste: Bool = !minTur && !turId.isEmpty && !ferdig
        d["neste"] = visNeste ? T("Neste: ", "Next: ") + navn(turId) : ""

        var hint: String
        if ringBrutt {
            if minTur { hint = "💥 " + T("Ringen er brutt. Trykk på ringen – den snurrer og velger kortet for deg.", "The ring is broken. Tap the ring – it spins and picks the card for you.") }
            else if !holderNavn.isEmpty { hint = holderNavn + T(" snurrer ringen …", " is spinning the ring …") }
            else { hint = "💥 " + T("Ringen er brutt av ", "The ring was broken by ") + bruddNavn + T(". Ringen snurrer selv nå.", ". The ring spins by itself now.") }
        } else if minTur {
            hint = T("Snurr ringen. Hold på det gule kortet og følg sporet ut – stø hånd.", "Spin the ring. Hold the yellow card and follow the lane out – steady hand.")
        } else if !holderNavn.isEmpty {
            hint = holderNavn + T(" drar … ryker ringen, drikker de opp.", " is pulling … if the ring breaks, they finish their drink.")
        } else {
            hint = T("Ryker ringen, drikker ", "If the ring breaks, ") + navn(turId) + T(" opp glasset.", " finishes their drink.")
        }
        d["hint"] = hint

        // Åtteren: den som trakk, velger makker
        if let vm = s["velgMakker"]?.tekst, !vm.isEmpty {
            var x: [String: Any] = [:]
            var valg: [[String: Any]] = []
            if vm == meg || t.jegErVert {
                x["tittel"] = "🤝 " + (vm == meg ? T("Velg makkeren din", "Pick your mate") : navn(vm) + T(" velger makker", " picks a mate"))
                for sp in t.spillere where sp.id != vm {
                    var v: [String: Any] = [:]
                    v["id"] = sp.id; v["navn"] = sp.navn
                    valg.append(v)
                }
            } else {
                x["tittel"] = "🤝 " + navn(vm) + T(" velger makker …", " is picking a mate …")
            }
            x["valg"] = valg
            d["makker"] = x
        }
        var par: [String] = []
        for m in s["makkere"]?.liste ?? [] { par.append(navn(m[0]?.tekst) + " ↔ " + navn(m[1]?.tekst)) }
        d["makkere"] = par.isEmpty ? "" : "🤝 " + par.joined(separator: " · ")

        d["slot"] = T("UT HER", "OUT HERE"); d["spenning"] = T("SPENNING", "TENSION"); d["rok"] = T("RINGEN RØK!", "THE RING BROKE!")
        d["drikkerOpp"] = T(" drikker opp glasset", " finishes their drink")
        d["stua"] = T("Stua", "Lounge"); d["mer"] = T("Mer", "More"); d["naa"] = NSNumber(value: t.naa)
        return d
    }
}

/// Geometrien er den samme som nettsidens SVG (358 × 500), så alt ser likt ut på TV-en og for de andre
enum Rof {
    static let n = 52, steg = 360.0 / 52.0, cx = 179.0, cy = 318.0, r = 118.0
    static let spor: [(Double, Double)] = [(179, 190), (212, 150), (146, 110), (179, 50)]
    static func norm(_ a: Double) -> Double { var a = a.truncatingRemainder(dividingBy: 360); if a > 180 { a -= 360 }; if a < -180 { a += 360 }; return a }
    static func punkt(_ t: Double) -> CGPoint {
        let u = 1 - t, p = spor
        return CGPoint(x: u*u*u*p[0].0 + 3*u*u*t*p[1].0 + 3*u*t*t*p[2].0 + t*t*t*p[3].0, y: u*u*u*p[0].1 + 3*u*u*t*p[1].1 + 3*u*t*t*p[2].1 + t*t*t*p[3].1)
    }
    static func naermest(_ p: CGPoint) -> (Double, Double) {
        var best = 0.0, bd = 1e9
        for i in 0...60 { let t = Double(i) / 60, q = punkt(t), d = (q.x - p.x) * (q.x - p.x) + (q.y - p.y) * (q.y - p.y); if d < bd { bd = d; best = t } }
        return (best, bd.squareRoot())
    }
    static func farge(_ sp: Double) -> Color { sp < 0.5 ? Color(hex: "#63E2A8") : sp < 0.8 ? Color(hex: "#FFD23F") : Color(hex: "#FF5B1F") }
}

@MainActor
@Observable
final class RofModell {
    var d: RofData? = nil
    var vinkel: Double = 0          // ringens rotasjon (rofA)
    var valgt: Int = -1             // kortet øverst
    var drar = false                // holder i kortet
    var draT: Double = 0
    var sp: Double = 0
    var vri: Double = 0
    var holdt: CGPoint = CGPoint(x: 179, y: 190)
    var skjelv = false
    var skjultNr = -1               // kortet lagt bort for dette trekket
    var rok: String? = nil          // «RINGEN RØK!»-banneret
    var ute = false                 // kortet er ute (liten pause før serveren svarer)
    @ObservationIgnored weak var nett: WKWebView? { didSet { kobling.nett = nett } }
    @ObservationIgnored private var modus = ""                     // «dra» | «snurr» | «fri» | ""
    @ObservationIgnored private var a0 = 0.0
    @ObservationIgnored private var v0 = 0.0
    @ObservationIgnored private var snurrNr = -1
    @ObservationIgnored private var sistMeld: TimeInterval = 0
    @ObservationIgnored private var sistKnirk: TimeInterval = 0
    @ObservationIgnored private var sistBrudd = -1
    @ObservationIgnored private var fri: (fra: Double, lengde: Double, t0: TimeInterval, varighet: Double, nr: Int)? = nil
    @ObservationIgnored private var friTimer: Task<Void, Never>?
    private let kobling = LekKobling("rof")
    /// Det nettsiden sendte sist – reserven til rommet er hentet
    @ObservationIgnored private var sist: [String: Any] = [:]
    private let tikk = UISelectionFeedbackGenerator(), slag = UIImpactFeedbackGenerator(style: .medium), tung = UINotificationFeedbackGenerator()

    init() { kobling.endret = { [weak self] in self?.bygg() } }

    func sett(_ dict: [String: Any]) {
        sist = dict
        kobling.ta(dict) { _ in [] }   // ringen har ingen figurer
        bygg()
    }

    /// Leken er over på denne telefonen
    func slippRom() {
        kobling.slipp(); friTimer?.cancel(); friTimer = nil; fri = nil
        d = nil; sist = [:]; modus = ""; drar = false; skjelv = false; ute = false; draT = 0; sp = 0; skjultNr = -1; sistBrudd = -1
    }

    /// Rommet når det er hentet og viser ringen – ellers skjermen nettsiden sendte
    private func bygg() {
        var dict: [String: Any]? = nil
        if let t = kobling.tilstand("kort") { dict = RofData.fraRom(t, sist: sist) }
        if dict == nil, !sist.isEmpty { dict = sist }
        guard let dict else { return }
        let ny = RofData(dict)
        if let g = d, g.nr != ny.nr { drar = false; modus = ""; draT = 0; sp = 0; ute = false }
        // Ringen røk (hos noen andre): banner og buzz
        if ny.bruddNr > 0 && sistBrudd >= 0 && ny.bruddNr != sistBrudd { visRok(ny.bruddNavn + ny.drikkerOpp, ny.rok) }
        sistBrudd = ny.bruddNr
        d = ny
        oppdaterValgt(stille: true)
    }

    func visRok(_ tekst: String, _ tittel: String) {
        rok = tittel + "\n" + tekst; tung.notificationOccurred(.error)
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            self?.rok = nil
        }
    }

    func topp(_ tatt: Set<Int>) -> Int {
        var best = -1, bestA = 999.0
        for i in 0..<Rof.n where !tatt.contains(i) { let a = abs(Rof.norm(Double(i) * Rof.steg + vinkel)); if a < bestA { bestA = a; best = i } }
        return best
    }
    private func oppdaterValgt(stille: Bool = false) {
        guard let d = d else { return }
        let ny = topp(d.tatt)
        if ny != valgt { valgt = ny; if !stille { tikk.selectionChanged(); lyd("tikk") } }
    }
    private func laas() {
        guard let d = d else { return }
        let p = topp(d.tatt); if p >= 0 { vinkel += Rof.norm(-(Double(p) * Rof.steg + vinkel)) }
        valgt = p
    }

    // MARK: Fingeren (i 358 × 500-koordinater)
    func start(_ p: CGPoint) {
        guard let d = d, d.min, !d.ferdig else { return }
        if d.ringBrutt { friStart(); return }
        let n = Rof.naermest(p), v = topp(d.tatt)
        if v >= 0 && n.0 < 0.12 && n.1 < 34 {
            modus = "dra"; drar = true; draT = 0; sp = 0; vri = 0; holdt = Rof.punkt(0)
            slag.impactOccurred(); lyd("grip")
            meld(tving: true)
        } else {
            modus = "snurr"; a0 = vinkel; v0 = vinkelTil(p)
        }
    }
    func flytt(_ p: CGPoint) {
        guard let d = d else { return }
        if modus == "snurr" { vinkel = a0 + Rof.norm(vinkelTil(p) - v0); oppdaterValgt(); return }
        guard modus == "dra" else { return }
        let n = Rof.naermest(p), t = n.0, avstand = n.1, naa = Date().timeIntervalSince1970
        // Utenfor sporet bygger spenningen seg opp, innenfor slipper den sakte
        let over = max(0, avstand - d.halv) / d.halv
        sp = max(0, sp + over * 0.14 - 0.012)
        draT = max(draT, t)
        let sx = Rof.punkt(draT)
        holdt = sx; vri = max(-18, min(18, (p.x - sx.x) * 0.8))
        skjelv = sp > 0.6
        if over > 0 { tikk.selectionChanged(); if naa - sistKnirk > 0.24 { sistKnirk = naa; lyd("knirk") } }
        if sp >= 1 { trekk(brutt: true); return }
        if draT >= 0.97 { trekk(brutt: false); return }
        meld(tving: false)
    }
    func slipp() {
        guard let d = d else { return }
        if modus == "snurr" { modus = ""; laas(); return }
        guard modus == "dra" else { return }
        // Slapp taket før kortet var ute: kortet glir tilbake i ringen
        modus = ""; drar = false; skjelv = false; draT = 0; sp = 0; holdt = Rof.punkt(0)
        meld(tving: true)
        _ = d
    }
    private func vinkelTil(_ p: CGPoint) -> Double { atan2(p.y - Rof.cy, p.x - Rof.cx) * 180 / .pi }

    private func trekk(brutt: Bool) {
        guard let d = d, modus != "" else { return }
        let p = valgt
        modus = ""; skjelv = false; drar = false
        if brutt { tung.notificationOccurred(.error); lyd("knus"); visRok("", d.rok) } else { ute = true; slag.impactOccurred(); lyd("pop") }
        skjultNr = -1
        if kobling.direkte {
            // Nettsiden skal ikke rope «ringen røk» en gang til for mitt eget trekk
            js("window.__mvRof && window.__mvRof.trukket && window.__mvRof.trukket()")
            let handling: [String: Any] = ["handling": "rof-trekk", "plass": p, "brutt": brutt, "nr": d.nr]
            Task { _ = await kobling.gjor(handling, ellers: "") }
        } else {
            js("window.__mvRof && window.__mvRof.trekk(\(p), \(brutt), \(d.nr))")
        }
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard let self else { return }
            self.draT = 0; self.sp = 0; self.holdt = Rof.punkt(0)
        }
    }

    /// Ringen er brutt: ett trykk, så snurrer ringen av seg selv, bremser og stopper på et kort
    private func friStart() {
        guard fri == nil, let d = d else { return }
        fri = (fra: vinkel, lengde: 720 + Double.random(in: 0...720), t0: Date().timeIntervalSince1970, varighet: 2.4 + Double.random(in: 0...0.6), nr: d.nr)
        modus = "fri"; lyd("grip")
        holder(0.01, 0, d.nr)
        friTimer?.cancel()
        friTimer = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 16_000_000)
                guard let self, !Task.isCancelled, self.friSteg() else { return }
            }
        }
    }
    /// Ett steg av snurringen – usant når den er ferdig
    private func friSteg() -> Bool {
        guard let f = fri, let d = d, d.nr == f.nr else { fri = nil; modus = ""; return false }
        let x = min(1, (Date().timeIntervalSince1970 - f.t0) / f.varighet), e = 1 - pow(1 - x, 3)
        vinkel = f.fra + f.lengde * e
        oppdaterValgt()
        if x < 1 { return true }
        fri = nil
        laas()
        let p = valgt
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard let self else { return }
            guard let d2 = self.d, d2.nr == f.nr, p >= 0 else { self.modus = ""; return }
            self.modus = "fri"; self.valgt = p; self.trekk(brutt: false)
        }
        return false
    }

    /// Forteller de andre hvor langt kortet er kommet og hvor stram ringen er
    private func holder(_ t: Double, _ sp: Double, _ nr: Int) {
        let t2 = (t * 100).rounded() / 100, sp2 = (sp * 100).rounded() / 100
        if kobling.direkte {
            let handling: [String: Any] = ["handling": "rof-holder", "t": t2, "sp": sp2, "nr": nr]
            Task { _ = try? await kobling.rom.gjor(handling) }
        } else {
            js("window.__mvRof && window.__mvRof.holder(\(String(format: "%.2f", t2)), \(String(format: "%.2f", sp2)), \(nr))")
        }
    }

    private func meld(tving: Bool) {
        guard let d = d else { return }
        let naa = Date().timeIntervalSince1970
        if !tving && naa - sistMeld < 0.4 { return }
        sistMeld = naa
        holder(draT, sp, d.nr)
    }
    func lukk() { guard let d = d else { return }; skjultNr = d.nr; ute = false; slag.impactOccurred()
        // Siste kort lagt bort når ringen er ferdig: rommet går videre til «Hva nå?» (appens eget rom), ellers sier nettsiden fra
        if RomStyring.delt.aktiv { RomStyring.delt.ringLukket(d.nr) } else { js("window.__mvRof && window.__mvRof.lukk()") }
    }
    /// Appen spiller lyden selv (Lyd.swift). «knirk» (ringen som tøyes) har ingen lydfil ennå og er stille i appen.
    func lyd(_ n: String) { Lyd.spill(n) }
    func trykk(_ g: String, _ attrs: [String: String] = [:]) {
        slag.impactOccurred()
        // Makkervalget går rett til rommet. Stua, Mer og «Del ut» eier nettsiden.
        if g == "rof-makker", let paa = attrs["paa"], !paa.isEmpty {
            let handling: [String: Any] = ["handling": "rof-makker", "paa": paa]
            Task { _ = await kobling.gjor(handling, ellers: g, attrs) }
        } else {
            kobling.trykkNett(g, attrs)
        }
    }
    private func js(_ s: String) { nett?.evaluateJavaScript(s, completionHandler: nil) }
}

struct RingSkjerm: View {
    var m: RofModell
    @Environment(\.colorScheme) private var modus
    private var kort: Color { Tema.kort }
    private let gul = Color(hex: "#FFD23F"), oransje = Color(hex: "#FF5B1F"), rosa = Color(hex: "#FF9CC2"), mint = Color(hex: "#63E2A8"), morkBlekk = Color(red: 0.086, green: 0.071, blue: 0.059)

    var body: some View {
        ZStack {
            papir.ignoresSafeArea()
            if let d = m.d {
                VStack(spacing: 6) {
                    topp(d)
                    GeometryReader { g in
                        let skala = min(g.size.width / 358, g.size.height / 500)
                        let w = 358 * skala, h = 500 * skala
                        ZStack(alignment: .top) {
                            ringen(d, skala: skala)
                                .frame(width: w, height: h)
                                .offset(x: m.skjelv ? CGFloat.random(in: -2...2) : 0, y: m.skjelv ? CGFloat.random(in: -1...1) : 0)
                                .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .local)
                                    .onChanged { v in
                                        let p = CGPoint(x: v.location.x / skala, y: v.location.y / skala)
                                        if v.translation == .zero && !m.drar { m.start(p) } else { m.flytt(p) }
                                    }
                                    .onEnded { _ in m.slipp() })
                            if let k = d.kort, m.skjultNr != d.nr, d.holderT <= 0 {
                                kortet(d, k).frame(width: w * 0.86).padding(.top, h * 0.06)
                            }
                            if let r = m.rok {
                                Text(r).font(.archivo(20, vekt: 900)).multilineTextAlignment(.center).foregroundColor(.white)
                                    .padding(18).background(RoundedRectangle(cornerRadius: 16).fill(morkBlekk)).padding(.top, h * 0.3).transition(.scale.combined(with: .opacity))
                            }
                        }
                        .frame(width: g.size.width, height: g.size.height)
                    }
                    Text(d.hint).font(.archivo(13, vekt: 500)).opacity(0.75).multilineTextAlignment(.center).padding(.horizontal, 16).fixedSize(horizontal: false, vertical: true)
                    makker(d)
                }
                .padding(.bottom, 10)
            }
        }
        .foregroundColor(blekk)
        .animation(.easeOut(duration: 0.2), value: m.rok)
    }

    private func topp(_ d: RofData) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Ring of Fire").font(.archivo(12, vekt: 700)).opacity(0.65)
                Text(d.tur).font(.archivo(16, vekt: 900)).foregroundColor(d.min ? Color(hex: "#C63C11") : blekk)
            }
            Spacer()
            Text(d.igjenTekst).font(.archivo(12, vekt: 800)).padding(.horizontal, 9).padding(.vertical, 5).background(Capsule().fill(kort)).overlay(Capsule().stroke(blekk.opacity(0.3), lineWidth: 1.5))
            Text(d.kongerTekst).font(.archivo(12, vekt: 800)).padding(.horizontal, 9).padding(.vertical, 5).background(Capsule().fill(rosa)).foregroundColor(morkBlekk)
            DelUtKnapp { m.trykk("del-ut") }
            ikon("sofa.fill") { m.trykk("stua-ark") }
            ikon("ellipsis") { m.trykk("mer-ark") }
        }.padding(.horizontal, 14).padding(.top, 4)
    }
    private func ikon(_ sym: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: sym).font(.system(size: 14, weight: .bold)).frame(width: 36, height: 34)
                .background(Capsule().fill(kort)).overlay(Capsule().stroke(blekk, lineWidth: 2))
        }.buttonStyle(.plain)
    }
    private func liten(_ t: String, _ sym: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) { Image(systemName: sym).font(.system(size: 12, weight: .bold)); Text(t).font(.archivo(12, vekt: 800)) }
                .padding(.horizontal, 9).frame(height: 30).background(Capsule().fill(kort)).overlay(Capsule().stroke(blekk, lineWidth: 1.5))
        }.buttonStyle(.plain)
    }

    /// Selve ringen: tegnes i 358 × 500 og skaleres
    private func ringen(_ d: RofData, skala: CGFloat) -> some View {
        Canvas { ctx, size in
            ctx.scaleBy(x: skala, y: skala)
            let ink = modus == .dark ? Color(red: 1, green: 0.973, blue: 0.933) : Color(red: 0.086, green: 0.071, blue: 0.059)
            let visSpor = (d.min || d.holderT > 0) && !d.ringBrutt
            let spen = m.drar ? m.sp : d.holderSp
            // Sporet ut av ringen
            if visSpor {
                var bane = Path(); bane.move(to: Rof.punkt(0)); bane.addCurve(to: CGPoint(x: 179, y: 50), control1: CGPoint(x: 212, y: 150), control2: CGPoint(x: 146, y: 110))
                ctx.stroke(bane, with: .color(Rof.farge(spen).opacity(0.35)), style: StrokeStyle(lineWidth: min(80, d.halv * 2), lineCap: .round))
                ctx.stroke(bane, with: .color(ink.opacity(0.45)), style: StrokeStyle(lineWidth: 2, dash: [4, 6]))
            }
            if d.min && !d.ringBrutt {
                let slot = Path(roundedRect: CGRect(x: 153, y: 22, width: 52, height: 34), cornerRadius: 4)
                ctx.stroke(slot, with: .color(ink), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                ctx.draw(Text(d.slot).font(.archivo(10, vekt: 900)).foregroundColor(ink), at: CGPoint(x: 179, y: 40))
            }
            // Kortene i ringen
            for i in 0..<Rof.n where !d.tatt.contains(i) {
                let valgt = i == m.valgt && (d.min || d.holderT > 0)
                var k = ctx
                k.translateBy(x: Rof.cx, y: Rof.cy); k.rotate(by: .degrees(Double(i) * Rof.steg + m.vinkel)); k.translateBy(x: -Rof.cx, y: -Rof.cy)
                let rect = CGRect(x: 168, y: valgt ? 175 : 183, width: 22, height: 34)
                let synlig = !(valgt && (m.drar || d.holderT > 0))
                if synlig {
                    k.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(valgt ? Color(hex: "#FFD23F") : Color(hex: "#D7263D")))
                    k.stroke(Path(roundedRect: rect, cornerRadius: 3), with: .color(ink), lineWidth: valgt ? 2.5 : 1.5)
                }
            }
            if d.ringBrutt && d.bruddPlass >= 0 {
                var k = ctx
                k.translateBy(x: Rof.cx, y: Rof.cy); k.rotate(by: .degrees(Double(d.bruddPlass) * Rof.steg)); k.translateBy(x: -Rof.cx, y: -Rof.cy)
                k.draw(Text("💥").font(.system(size: 22)), at: CGPoint(x: 179, y: 180))
            }
            // Koppen i midten, fylt med konger
            var kopp = Path(); kopp.move(to: CGPoint(x: 155, y: 280)); kopp.addLine(to: CGPoint(x: 203, y: 280)); kopp.addLine(to: CGPoint(x: 197, y: 352)); kopp.addLine(to: CGPoint(x: 161, y: 352)); kopp.closeSubpath()
            ctx.fill(kopp, with: .color(Color(hex: "#F2D27A")))
            let fyll = CGRect(x: 160, y: 354 - CGFloat(min(4, d.konger)) * 17, width: 38, height: CGFloat(min(4, d.konger)) * 17)
            if d.konger > 0 { ctx.fill(Path(fyll), with: .color(Color(hex: "#FF5B1F"))) }
            ctx.stroke(kopp, with: .color(ink), lineWidth: 3)
            ctx.draw(Text(d.kortI).font(.archivo(12, vekt: 700)).foregroundColor(ink.opacity(0.7)), at: CGPoint(x: 179, y: 396))
            // Kortet på vei ut (mitt eller noen andres)
            let hp: CGPoint? = m.drar ? m.holdt : (d.holderT > 0 ? Rof.punkt(d.holderT) : nil)
            if let p = hp {
                var k = ctx
                k.translateBy(x: p.x, y: p.y); k.rotate(by: .degrees(m.drar ? m.vri : 0)); k.translateBy(x: -p.x, y: -p.y)
                let rect = CGRect(x: p.x - 14, y: p.y - 22, width: 28, height: 44)
                k.fill(Path(roundedRect: rect, cornerRadius: 4), with: .color(Color(hex: "#FFD23F")))
                k.stroke(Path(roundedRect: rect, cornerRadius: 4), with: .color(ink), lineWidth: 2.5)
            }
            // Spenningsmåleren nederst
            let navn = d.holderT > 0 && !m.drar ? d.holderNavn.uppercased() : d.spenning
            ctx.draw(Text(navn).font(.archivo(11, vekt: 900)).foregroundColor(ink), in: CGRect(x: 14, y: 471, width: 84, height: 16))
            ctx.fill(Path(roundedRect: CGRect(x: 100, y: 470, width: 244, height: 16), cornerRadius: 8), with: .color(ink.opacity(0.12)))
            let bredde = 244 * min(1, spen)
            if bredde > 0 { ctx.fill(Path(roundedRect: CGRect(x: 100, y: 470, width: bredde, height: 16), cornerRadius: 8), with: .color(Rof.farge(spen))) }
            ctx.stroke(Path(roundedRect: CGRect(x: 100, y: 470, width: 244, height: 16), cornerRadius: 8), with: .color(ink), lineWidth: 2)
        }
    }

    /// Kortet som ble trukket: verdi, regel, tekst og «Greit»
    private func kortet(_ d: RofData, _ k: [String: Any]) -> some View {
        let rod = k["rod"] as? Bool ?? false
        return VStack(spacing: 8) {
            Text(k["trakk"] as? String ?? "").font(.archivo(12, vekt: 800)).opacity(0.7)
            VStack(spacing: 6) {
                HStack { Text("\(k["v"] as? String ?? "")\(k["s"] as? String ?? "")").font(.archivo(18, vekt: 900)).foregroundColor(rod ? Color(hex: "#E2363B") : morkBlekk); Spacer() }
                Text(k["regel"] as? String ?? "").font(.archivo(26, vekt: 900)).multilineTextAlignment(.center).foregroundColor(morkBlekk)
                Text(k["tekst"] as? String ?? "").font(.archivo(14, vekt: 500)).multilineTextAlignment(.center).foregroundColor(morkBlekk).opacity(0.85)
                HStack { Spacer(); Text("\(k["v"] as? String ?? "")\(k["s"] as? String ?? "")").font(.archivo(18, vekt: 900)).rotationEffect(.degrees(180)).foregroundColor(rod ? Color(hex: "#E2363B") : morkBlekk) }
            }
            .padding(16).background(RoundedRectangle(cornerRadius: 16).fill(.white)).overlay(RoundedRectangle(cornerRadius: 16).stroke(morkBlekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 16).fill(morkBlekk).offset(x: 5, y: 5))
            Button(action: { m.lukk() }) {
                Text(d.greit.uppercased()).font(.archivo(16, vekt: 900)).frame(maxWidth: .infinity).frame(height: 50).foregroundColor(morkBlekk)
                    .background(ZStack { RoundedRectangle(cornerRadius: 12).fill(morkBlekk).offset(x: 3, y: 3); RoundedRectangle(cornerRadius: 12).fill(gul); RoundedRectangle(cornerRadius: 12).stroke(morkBlekk, lineWidth: 2.5) })
            }.buttonStyle(.plain)
            if !d.neste.isEmpty { Text(d.neste).font(.archivo(13, vekt: 700)).opacity(0.75) }
        }
        .padding(12).background(RoundedRectangle(cornerRadius: 18).fill(papir.opacity(0.96)))
        .transition(.scale(scale: 0.9).combined(with: .opacity))
    }

    @ViewBuilder private func makker(_ d: RofData) -> some View {
        if let mk = d.makker {
            VStack(spacing: 6) {
                Text(mk["tittel"] as? String ?? "").font(.archivo(13, vekt: 800))
                let valg = mk["valg"] as? [[String: Any]] ?? []
                if !valg.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(valg.enumerated()), id: \.offset) { _, p in
                                Button(action: { m.trykk("rof-makker", ["paa": p["id"] as? String ?? ""]) }) {
                                    Text(p["navn"] as? String ?? "").font(.archivo(14, vekt: 800)).padding(.horizontal, 12).frame(height: 36)
                                        .background(Capsule().fill(gul)).overlay(Capsule().stroke(morkBlekk, lineWidth: 2)).foregroundColor(morkBlekk)
                                }.buttonStyle(.plain)
                            }
                        }.padding(.horizontal, 16)
                    }
                }
            }
        }
        if !d.makkere.isEmpty { Text(d.makkere).font(.archivo(12, vekt: 600)).opacity(0.7).padding(.horizontal, 16) }
    }
}
