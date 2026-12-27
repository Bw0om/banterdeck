import SwiftUI
import UIKit
import WebKit

/// Ring of Fire som native skjerm: ringen av kort rundt kongekoppen, snurring med fingeren, og trekket med stø hånd
/// ut gjennom sporet (utenfor sporet bygger spenningen seg – ryker den, ryker ringen). Rundt ringen står tallene
/// (kort igjen, konger, hva ringen tåler), hvem som trekker og det som gjelder nå. Det kortene setter i gang
/// (fossefall, alarm, regler, bombe …) leses rett fra rommet (`spill.rof`, `spill.kb`) og sendes rett dit.
struct RofData {
    let nr: Int, tatt: Set<Int>, min: Bool, ferdig: Bool, igjen: Int, konger: Int, ringBrutt: Bool, bruddPlass: Int, halv: Double
    /// Noe pågår med kortet som ligger ute: bare verten kan dra neste
    let laast: Bool
    let holderNavn: String, holderT: Double, holderSp: Double
    let bruddNr: Int, bruddNavn: String
    let tur: String, turUnder: String, turId: String, greit: String, neste: String
    let igjenMerke: String, kongerMerke: String, ringTall: String, ringMerke: String, koppMerke: String
    let kort: [String: Any]?
    let slot: String, spenning: String, rok: String, drikkerOpp: String

    init(_ d: [String: Any]) {
        nr = d["nr"] as? Int ?? 0; tatt = Set(d["tatt"] as? [Int] ?? []); min = d["min"] as? Bool ?? false; ferdig = d["ferdig"] as? Bool ?? false
        igjen = d["igjen"] as? Int ?? 0; konger = d["konger"] as? Int ?? 0; ringBrutt = d["ringBrutt"] as? Bool ?? false; bruddPlass = d["bruddPlass"] as? Int ?? -1
        halv = (d["halv"] as? NSNumber)?.doubleValue ?? 30
        laast = d["laast"] as? Bool ?? false
        let h = d["holder"] as? [String: Any]
        holderNavn = h?["navn"] as? String ?? ""; holderT = (h?["t"] as? NSNumber)?.doubleValue ?? 0; holderSp = (h?["sp"] as? NSNumber)?.doubleValue ?? 0
        let b = d["brudd"] as? [String: Any]
        bruddNr = b?["nr"] as? Int ?? 0; bruddNavn = b?["navn"] as? String ?? ""
        tur = d["tur"] as? String ?? ""; turUnder = d["turUnder"] as? String ?? ""; turId = d["turId"] as? String ?? ""
        greit = d["greit"] as? String ?? "Greit"; neste = d["neste"] as? String ?? ""
        igjenMerke = d["igjenMerke"] as? String ?? "KORT IGJEN"; kongerMerke = d["kongerMerke"] as? String ?? "KONGER"
        ringTall = d["ringTall"] as? String ?? ""; ringMerke = d["ringMerke"] as? String ?? "RINGEN"; koppMerke = d["koppMerke"] as? String ?? "KONGEKOPPEN"
        kort = d["kort"] as? [String: Any]
        slot = d["slot"] as? String ?? "UT HER"; spenning = d["spenning"] as? String ?? "SPENNING"; rok = d["rok"] as? String ?? "RINGEN RØK!"; drikkerOpp = d["drikkerOpp"] as? String ?? ""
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

    /// «Ringen tåler»: sporets bredde i prosent av det romsligste, samme tall som nettsiden viser
    static func taaler(_ halv: Double) -> Int { Int((Swift.min(1.0, halv / 30.0) * 100.0).rounded()) }

    /// Skjermen bygd rett fra rommet: `spill` er rommets kortlek med ringen (rom.ts).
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
        let halv: Double = RofData.halvbredde(brutt: ringBrutt, tatt: tatt.count, nr: nr, spillere: t.spillere.count)
        // Fossefall, alarm eller bombe pågår: bare verten kan dra neste kort
        let opptatt: Bool = s["rof"]?["opptatt"]?.bool ?? false
        let laast: Bool = opptatt && !t.jegErVert

        var d: [String: Any] = [:]
        d["nr"] = nr; d["tatt"] = tatt; d["min"] = minTur; d["ferdig"] = ferdig; d["laast"] = laast
        d["igjen"] = igjen; d["konger"] = konger; d["ringBrutt"] = ringBrutt; d["bruddPlass"] = bruddPlass
        d["halv"] = NSNumber(value: halv)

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

        // Tallene øverst
        d["igjenMerke"] = T("KORT IGJEN", "CARDS LEFT"); d["kongerMerke"] = T("KONGER", "KINGS"); d["koppMerke"] = T("KONGEKOPPEN", "KING’S CUP")
        d["ringTall"] = ringBrutt ? T("BRUTT", "BROKEN") : "\(RofData.taaler(halv)) %"
        d["ringMerke"] = ringBrutt ? T("RINGEN", "THE RING") : T("RINGEN TÅLER", "RING HOLDS")

        // Hvem som trekker, og hva som skjer nå
        var nestemann: Bool = false
        if let i = t.spillere.firstIndex(where: { $0.id == turId }), t.spillere.count > 1 {
            nestemann = t.spillere[(i + 1) % t.spillere.count].id == meg
        }
        let tur: String
        let under: String
        if ferdig {
            tur = T("Siste kort", "Last card"); under = T("Ringen er tom", "The ring is empty")
        } else if minTur {
            tur = laast ? T("Din tur", "Your turn") : T("Din tur – dra et kort", "Your turn – pull a card")
            if laast { under = T("Vent til dere er ferdige med kortet", "Wait until you are done with the card") }
            else if ringBrutt { under = T("Ringen er brutt. Trykk på den – den snurrer og velger kortet for deg.", "The ring is broken. Tap it – it spins and picks the card for you.") }
            else { under = T("Snurr ringen. Hold på det gule kortet og følg sporet ut – stø hånd.", "Spin the ring. Hold the yellow card and follow the lane out – steady hand.") }
        } else {
            tur = navn(turId) + T(" trekker", " draws")
            if !holderNavn.isEmpty {
                under = ringBrutt ? holderNavn + T(" snurrer ringen …", " is spinning the ring …") : holderNavn + T(" drar … ryker ringen, drikker de opp.", " is pulling … if the ring breaks, they finish their drink.")
            } else if nestemann {
                under = T("Du er nestemann", "You’re next")
            } else if ringBrutt {
                under = T("Ringen er brutt av ", "The ring was broken by ") + bruddNavn + T(" og snurrer selv nå", " and spins by itself now")
            } else {
                under = T("Ryker ringen, drikker ", "If the ring breaks, ") + navn(turId) + T(" opp glasset", " finishes their drink")
            }
        }
        d["tur"] = tur; d["turUnder"] = under; d["turId"] = ferdig ? "" : turId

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
        d["greit"] = minTur && !laast ? T("Greit – din tur", "Got it – your turn") : T("Greit", "Got it")
        let visNeste: Bool = !minTur && !turId.isEmpty && !ferdig
        d["neste"] = visNeste ? T("Neste: ", "Next: ") + navn(turId) : ""

        d["slot"] = T("UT HER", "OUT HERE"); d["spenning"] = T("SPENNING", "TENSION"); d["rok"] = T("RINGEN RØK!", "THE RING BROKE!")
        d["drikkerOpp"] = T(" drikker opp glasset", " finishes their drink")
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
    /// Rommet slik lekene leser det (navn, hoder, `spill.rof` og `spill.kb`) – nil til rommet er hentet
    var k: LekKontekst? = nil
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
    var holderFoss = false          // fingeren er nede på fossefall-knappen
    var alarmLukket = ""            // alarmen (alarmNokkel) du har sett resultatet av
    @ObservationIgnored weak var nett: WKWebView? { didSet { kobling.nett = nett } }
    /// Telefonens avvik fra servertiden (til bomba)
    @ObservationIgnored private(set) var avvik: Double = 0
    @ObservationIgnored private var klokkeVersjon = -1
    @ObservationIgnored private var sistMerke = ""
    @ObservationIgnored private var sistKbFase = ""
    @ObservationIgnored private var sistAlarm = ""
    @ObservationIgnored private var alarmVenter = ""
    @ObservationIgnored private var modus = ""                     // «dra» | «snurr» | «fri» | ""
    @ObservationIgnored private var a0 = 0.0
    @ObservationIgnored private var v0 = 0.0
    @ObservationIgnored private var sistMeld: TimeInterval = 0
    @ObservationIgnored private var sistKnirk: TimeInterval = 0
    @ObservationIgnored private var sistBrudd = -1
    @ObservationIgnored private var fri: (fra: Double, lengde: Double, t0: TimeInterval, varighet: Double, nr: Int)? = nil
    @ObservationIgnored private var friTimer: Task<Void, Never>?
    private let kobling = LekKobling("rof")
    /// Ber rommet smelle bomba når lunta er brent ned (som i Kategorier)
    private let vakt = RomVakt()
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
        kobling.slipp(); friTimer?.cancel(); friTimer = nil; fri = nil; vakt.stopp()
        d = nil; k = nil; sist = [:]; modus = ""; drar = false; skjelv = false; ute = false; draT = 0; sp = 0; skjultNr = -1; sistBrudd = -1
        holderFoss = false; alarmLukket = ""; alarmVenter = ""; sistAlarm = ""; sistMerke = ""; sistKbFase = ""; klokkeVersjon = -1
    }

    /// Rommet når det er hentet og viser ringen – ellers skjermen nettsiden sendte
    private func bygg() {
        var dict: [String: Any]? = nil
        var kontekst: LekKontekst? = nil
        if let t = kobling.tilstand("kort") {
            dict = RofData.fraRom(t, sist: sist)
            if dict != nil, let s = t.spill {
                kontekst = LekKontekst(t: t, s: s, hoder: kobling.hoder)
                // Klokka stilles bare med fersk servertid
                if t.versjon != klokkeVersjon {
                    klokkeVersjon = t.versjon
                    if t.naa > 0 { avvik = t.naa - Date().timeIntervalSince1970 * 1000 }
                }
            }
        }
        if dict == nil, !sist.isEmpty { dict = sist }
        guard let dict else { return }
        let ny = RofData(dict)
        if let g = d, g.nr != ny.nr { drar = false; modus = ""; draT = 0; sp = 0; ute = false }
        // Ringen røk (hos noen andre): banner og buzz
        if ny.bruddNr > 0 && sistBrudd >= 0 && ny.bruddNr != sistBrudd { visRok(ny.bruddNavn + ny.drikkerOpp, ny.rok) }
        sistBrudd = ny.bruddNr
        d = ny
        k = kontekst
        folg(kontekst)
        oppdaterValgt(stille: true)
    }

    /// Det som følger rommet: bomba som smeller, alarmen som går, og kortet som skal fram igjen når noe nytt skjer med det
    private func folg(_ k: LekKontekst?) {
        let akt: JSONVerdi? = k?.s["rof"]?["akt"]
        let kb: JSONVerdi? = k?.s["kb"]
        let aktFase: String = akt?["fase"]?.tekst ?? ""
        let foss: Bool = akt?["type"]?.tekst == "foss"
        let fossGaar: Bool = foss && (aktFase == "klar" || aktFase == "gaar")
        let kbFase: String = kb?["fase"]?.tekst ?? ""
        if holderFoss && !fossGaar { holderFoss = false }

        // Bomba: den telefonen som er våken, sier fra når tiden er ute (serveren sjekker selv)
        let smell: Double = kbFase == "gaar" && kobling.direkte ? (kb?["smell"]?.tall ?? 0) : 0
        vakt.pass("kb-smell", ved: smell, naa: Date().timeIntervalSince1970 * 1000 + avvik, slingring: 250...850)
        if kbFase == "bom" && sistKbFase == "gaar" { lyd("bom") }
        sistKbFase = kbFase

        // Fossefallet eller bomba har byttet fase: kortet du la bort, kommer fram igjen
        let merke: String = (foss ? aktFase : "") + "|" + kbFase
        if merke != sistMerke {
            sistMerke = merke
            if merke != "|" && skjultNr != -1 { skjultNr = -1 }
        }

        // Alarmen (tommel eller himmel): dunk idet den går, og resultatet legger seg bort av seg selv
        let nokkel: String = alarmNokkel
        if nokkel != sistAlarm {
            sistAlarm = nokkel
            if !nokkel.isEmpty && aktFase == "gaar" { tung.notificationOccurred(.warning); lyd("naa") }
        }
        if !nokkel.isEmpty && aktFase == "ferdig" && nokkel != alarmLukket && nokkel != alarmVenter {
            alarmVenter = nokkel
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                guard let self, self.alarmLukket != nokkel else { return }
                self.alarmLukket = nokkel
            }
        }
    }

    /// Alarmen som står i rommet nå («» = ingen): trekket, typen og hvem som satte den i gang
    var alarmNokkel: String {
        guard let a = k?.s["rof"]?["akt"], a["type"]?.tekst == "alarm" else { return "" }
        let sort: String = a["sort"]?.tekst ?? ""
        let fra: String = a["fra"]?.tekst ?? ""
        return "\(d?.nr ?? 0):" + sort + ":" + fra
    }

    /// Kortet som ligger ute, har noe mer enn teksten (fossefall, halve rommet, regel, bombe, makker)
    var harMekanikk: Bool {
        guard let k = k else { return false }
        let rof: JSONVerdi? = k.s["rof"]
        if rof?["akt"]?["type"]?.tekst == "foss" { return true }
        if rof?["halv"]?.objekt != nil { return true }
        if rof?["bombe"]?.objekt != nil { return true }
        if !(rof?["skriv"]?.tekst ?? "").isEmpty { return true }
        if k.s["kb"]?.objekt != nil { return true }
        return !(k.s["velgMakker"]?.tekst ?? "").isEmpty
    }

    /// Kortet kan ikke legges bort ennå: fossefallet eller bomba går, eller det er du som skal gjøre noe
    var aktiv: Bool {
        guard let k = k else { return false }
        let rof: JSONVerdi? = k.s["rof"]
        let meg: String = k.meg
        let akt: JSONVerdi? = rof?["akt"]
        let fase: String = akt?["fase"]?.tekst ?? ""
        if akt?["type"]?.tekst == "foss" && fase != "ferdig" { return true }
        if k.s["kb"]?["fase"]?.tekst == "gaar" { return true }
        if meg.isEmpty { return false }
        if rof?["skriv"]?.tekst == meg { return true }
        if rof?["bombe"]?["hvem"]?.tekst == meg { return true }
        return k.s["velgMakker"]?.tekst == meg
    }

    /// Hodet til en spiller
    func png(_ id: String) -> String { figurPng(kobling.hoder, id) }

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
        guard let d = d, d.min, !d.ferdig, !d.laast else { return }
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
        holdt = sx; vri = max(-18, Swift.min(18, (p.x - sx.x) * 0.8))
        skjelv = sp > 0.6
        if over > 0 { tikk.selectionChanged(); if naa - sistKnirk > 0.24 { sistKnirk = naa; lyd("knirk") } }
        if sp >= 1 { trekk(brutt: true); return }
        if draT >= 0.97 { trekk(brutt: false); return }
        meld(tving: false)
    }
    func slipp() {
        if modus == "snurr" { modus = ""; laas(); return }
        guard modus == "dra" else { return }
        // Slapp taket før kortet var ute: kortet glir tilbake i ringen
        modus = ""; drar = false; skjelv = false; draT = 0; sp = 0; holdt = Rof.punkt(0)
        meld(tving: true)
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
        let x = Swift.min(1, (Date().timeIntervalSince1970 - f.t0) / f.varighet), e = 1 - pow(1 - x, 3)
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

    // MARK: Det kortene setter i gang

    /// En handling rett til rommet (`rof-…`), med lyden for et eget, åpent trykk
    func send(_ navn: String, _ felt: [String: Any] = [:], lyd l: String = "") {
        var h: [String: Any] = felt
        h["handling"] = navn
        slag.impactOccurred()
        if !l.isEmpty { lyd(l) }
        let handling: [String: Any] = h
        Task { _ = await kobling.gjor(handling, ellers: "") }
    }

    /// Fossefallet: fingeren går ned på knappen eller slipper den. Sendes bare når det endrer seg.
    func foss(_ ned: Bool) {
        if ned == holderFoss { return }
        holderFoss = ned
        send("rof-foss", ["ned": ned])
    }

    /// Bomba går som i Kategorier: samme handlinger («kb-send», «kb-protest») og samme lyder
    func bombe(_ g: String, _ attrs: [String: String] = [:]) {
        guard let k = k, var h = Kategorier.handling(g, attrs, k) else { return }
        let l: String = h["_lyd"] as? String ?? ""
        h["_lyd"] = nil
        h["handling"] = nil
        send(g, h, lyd: l)
    }

    /// Knekten: regelen skrives i iPhonens dialog og går rett til rommet
    func skrivRegel() {
        guard let k = k else { return }
        let felt = SkriveDialog.Felt(navn: "t", plass: k.T("F.eks. Ingen sier fornavn", "E.g. No first names"), maks: 60, verdi: "")
        SkriveDialog.vis(tittel: k.T("Ny regel", "New rule"), felter: [felt], knapp: k.T("Lagre", "Save"), avbryt: k.T("Avbryt", "Cancel")) { [weak self] svar in
            let t: String = svar["t"] ?? ""
            if t.isEmpty { return }
            self?.send("rof-ny-regel", ["t": t], lyd: "pop")
        }
    }

    /// Rim eller kategori: ordet er valgfritt – «Start bomba» i dialogen starter også med tomt felt
    func skrivBombe(rim: Bool) {
        guard let k = k else { return }
        let plass: String = rim ? k.T("Ordet dere rimer på", "The word to rhyme with") : k.T("Kategorien", "The category")
        let felt = SkriveDialog.Felt(navn: "t", plass: plass, maks: 30, verdi: "")
        SkriveDialog.vis(tittel: rim ? k.T("Rim", "Rhyme") : k.T("Kategori", "Category"), felter: [felt], knapp: k.T("Start bomba", "Start the bomb"), avbryt: k.T("Avbryt", "Cancel")) { [weak self] svar in
            let t: String = svar["t"] ?? ""
            self?.send("rof-bombe", ["t": t], lyd: "pop")
        }
    }

    /// Rommets egne knapper (Mer, «Del ut») – de eier rommet, ikke leken
    func trykk(_ g: String) {
        slag.impactOccurred()
        kobling.trykkNett(g)
    }
    private func js(_ s: String) { nett?.evaluateJavaScript(s, completionHandler: nil) }
}

struct RingSkjerm: View {
    var m: RofModell
    @Environment(\.colorScheme) private var modus
    /// «Brudd!»: regelen du har trykket på (0 = ingen), og teksten som står i spørsmålet
    @State private var bruddRegel: Int = 0
    @State private var bruddTekst: String = ""
    /// Spørsmålsmesteren velger hvem som svarte
    @State private var velgerSvarte: Bool = false
    private var kort: Color { Tema.kort }
    private let blaa = Color(hex: "#7CC6FE")

    var body: some View {
        ZStack {
            papir.ignoresSafeArea()
            if let d = m.d {
                VStack(spacing: 8) {
                    topp()
                    treTall(d)
                    midten(d)
                    turLinje(d)
                    if let k = m.k { gjelder(k) }
                }
                .padding(.bottom, 10)
                if let k = m.k {
                    velgerLag(k)
                    alarmLag(k)
                }
            }
        }
        .foregroundColor(blekk)
        .animation(.easeOut(duration: 0.2), value: m.rok)
    }

    // MARK: Toppen

    private func topp() -> some View {
        HStack(spacing: 8) {
            Text("RING OF FIRE").font(.archivo(15, vekt: 900)).lineLimit(1)
            Spacer()
            DelUtKnapp { m.trykk("del-ut") }
            ikon("ellipsis") { m.trykk("mer-ark") }
        }.padding(.horizontal, 14).padding(.top, 4)
    }
    private func ikon(_ sym: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: sym).font(.system(size: 14, weight: .bold)).frame(width: 36, height: 34)
                .background(Capsule().fill(kort)).overlay(Capsule().stroke(blekk, lineWidth: 2))
                .padding(5).contentShape(Rectangle()).padding(-5)
        }.buttonStyle(.plain)
    }

    /// Tre tall: kort igjen, konger (fire kroner) og hva ringen tåler
    private func treTall(_ d: RofData) -> some View {
        HStack(spacing: 0) {
            rute(d.igjenMerke) { Text("\(d.igjen)").font(.archivo(18, vekt: 900)) }
            Rectangle().fill(morkBlekk).frame(width: 2)
            rute(d.kongerMerke) { kroner(d.konger) }
            Rectangle().fill(morkBlekk).frame(width: 2)
            rute(d.ringMerke) { Text(d.ringTall).font(.archivo(18, vekt: 900)).lineLimit(1).minimumScaleFactor(0.6) }
        }
        .frame(height: 48)
        .foregroundColor(morkBlekk)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.white))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 2.5))
        .padding(.horizontal, 14)
    }
    private func rute<Innhold: View>(_ merke: String, @ViewBuilder innhold: () -> Innhold) -> some View {
        VStack(spacing: 2) {
            innhold().frame(height: 22)
            Text(merke).font(.archivo(9, vekt: 900)).opacity(0.6).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 4).frame(maxWidth: .infinity)
    }
    private func kroner(_ n: Int) -> some View {
        HStack(spacing: 2) {
            ForEach(0..<4, id: \.self) { i in
                Image(systemName: "crown.fill").font(.system(size: 13, weight: .bold)).foregroundColor(i < n ? oransje : Color(hex: "#D8CFC4"))
            }
        }
    }

    // MARK: Ringen

    /// Ringen, og over den kortet som ligger ute (med det kortet setter i gang)
    private func midten(_ d: RofData) -> some View {
        GeometryReader { g in
            let skala = Swift.min(g.size.width / 358, g.size.height / 500)
            let w = 358 * skala, h = 500 * skala
            let visKort: Bool = m.aktiv || (d.kort != nil && m.skjultNr != d.nr && d.holderT <= 0)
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
                if visKort && m.harMekanikk {
                    panel(d).frame(width: max(0, g.size.width - 20), height: g.size.height)
                } else if visKort, let kd = d.kort {
                    kortet(d, kd).frame(width: Swift.min(320, max(0, g.size.width - 40))).padding(.top, h * 0.06)
                }
                if let r = m.rok {
                    Text(r).font(.archivo(20, vekt: 900)).multilineTextAlignment(.center).foregroundColor(.white)
                        .padding(18).background(RoundedRectangle(cornerRadius: 16).fill(morkBlekk)).padding(.top, h * 0.3).transition(.scale.combined(with: .opacity))
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }

    /// Selve ringen: tegnes i 358 × 500 og skaleres
    private func ringen(_ d: RofData, skala: CGFloat) -> some View {
        Canvas { ctx, size in
            ctx.scaleBy(x: skala, y: skala)
            let ink = modus == .dark ? Color(red: 1, green: 0.973, blue: 0.933) : Color(red: 0.086, green: 0.071, blue: 0.059)
            let kanDra: Bool = d.min && !d.laast
            let visSpor = (kanDra || d.holderT > 0) && !d.ringBrutt
            let spen = m.drar ? m.sp : d.holderSp
            // Sporet ut av ringen
            if visSpor {
                var bane = Path(); bane.move(to: Rof.punkt(0)); bane.addCurve(to: CGPoint(x: 179, y: 50), control1: CGPoint(x: 212, y: 150), control2: CGPoint(x: 146, y: 110))
                ctx.stroke(bane, with: .color(Rof.farge(spen).opacity(0.35)), style: StrokeStyle(lineWidth: Swift.min(80, d.halv * 2), lineCap: .round))
                ctx.stroke(bane, with: .color(ink.opacity(0.45)), style: StrokeStyle(lineWidth: 2, dash: [4, 6]))
            }
            if kanDra && !d.ringBrutt {
                let slot = Path(roundedRect: CGRect(x: 153, y: 22, width: 52, height: 34), cornerRadius: 4)
                ctx.stroke(slot, with: .color(ink), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                ctx.draw(Text(d.slot).font(.archivo(10, vekt: 900)).foregroundColor(ink), at: CGPoint(x: 179, y: 40))
            }
            // Kortene i ringen
            for i in 0..<Rof.n where !d.tatt.contains(i) {
                let valgt = i == m.valgt && (kanDra || d.holderT > 0)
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
            // Kongekoppen i midten: en firedel fullere for hver konge
            var kopp = Path(); kopp.move(to: CGPoint(x: 147, y: 276)); kopp.addLine(to: CGPoint(x: 211, y: 276)); kopp.addLine(to: CGPoint(x: 203, y: 356)); kopp.addLine(to: CGPoint(x: 155, y: 356)); kopp.closeSubpath()
            ctx.fill(kopp, with: .color(Color.white))
            let fyllH: CGFloat = 80 * CGFloat(Swift.min(4, max(0, d.konger))) / 4
            if fyllH > 0 {
                var inni = ctx
                inni.clip(to: kopp)
                inni.fill(Path(CGRect(x: 140, y: 356 - fyllH, width: 78, height: fyllH)), with: .color(Color(hex: "#FFD23F")))
                var kant = Path(); kant.move(to: CGPoint(x: 140, y: 356 - fyllH)); kant.addLine(to: CGPoint(x: 218, y: 356 - fyllH))
                inni.stroke(kant, with: .color(Color(red: 0.086, green: 0.071, blue: 0.059)), lineWidth: 3)
            }
            ctx.stroke(kopp, with: .color(ink), lineWidth: 3)
            ctx.draw(Text(d.koppMerke).font(.archivo(10, vekt: 900)).foregroundColor(ink.opacity(0.7)), at: CGPoint(x: 179, y: 374))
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
            let bredde = 244 * Swift.min(1, spen)
            if bredde > 0 { ctx.fill(Path(roundedRect: CGRect(x: 100, y: 470, width: bredde, height: 16), cornerRadius: 8), with: .color(Rof.farge(spen))) }
            ctx.stroke(Path(roundedRect: CGRect(x: 100, y: 470, width: 244, height: 16), cornerRadius: 8), with: .color(ink), lineWidth: 2)
        }
    }

    /// Hvem som trekker, og hva som skjer nå
    private func turLinje(_ d: RofData) -> some View {
        HStack(spacing: 10) {
            if !d.turId.isEmpty { hode(d.turId, 38) }
            VStack(alignment: .leading, spacing: 1) {
                Text(d.tur.uppercased()).font(.archivo(15, vekt: 900)).lineLimit(2).minimumScaleFactor(0.7)
                if !d.turUnder.isEmpty { Text(d.turUnder).font(.archivo(12, vekt: 600)).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .foregroundColor(morkBlekk)
        .background(boks(gul, radius: 14, skygge: 3))
        .padding(.leading, 14).padding(.trailing, 17)
    }

    // MARK: Felles biter

    /// Hodet til en spiller i en rund ramme. `ring`: en farget ring rundt (den det gjelder).
    private func hode(_ id: String, _ px: CGFloat, ring: Color? = nil) -> some View {
        Figur(m.png(id), px)
            .background(Circle().fill(Color.white))
            .clipShape(Circle())
            .overlay(Circle().stroke(morkBlekk, lineWidth: 2))
            .padding(ring == nil ? 0 : 3)
            .background(Circle().fill(ring ?? Color.clear))
    }
    /// Flaten med hard skygge som knapper og bokser står på
    private func boks(_ farge: Color, radius: CGFloat, skygge: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius).fill(morkBlekk).offset(x: skygge, y: skygge)
            RoundedRectangle(cornerRadius: radius).fill(farge)
            RoundedRectangle(cornerRadius: radius).stroke(morkBlekk, lineWidth: 2.5)
        }
    }
    private func storKnapp(_ t: String, farge: Color, hvit: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(.archivo(16, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 8)
                .frame(maxWidth: .infinity).frame(height: 50).foregroundColor(hvit ? Color.white : morkBlekk)
                .background(boks(farge, radius: 12, skygge: 3))
        }.buttonStyle(.plain)
    }
    private func lenke(_ t: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(.archivo(13, vekt: 800)).underline().padding(.vertical, 6).padding(.horizontal, 4)
        }.buttonStyle(.plain)
    }
    /// Hodene å velge mellom (makker, brudd, hvem som svarte): et rutenett som bryter linje
    private func hodeValg(_ k: LekKontekst, uten: String, velg: @escaping (String) -> Void) -> some View {
        let folk: [RomSpiller] = k.t.spillere.filter { $0.id != uten }
        return LazyVGrid(columns: benkKolonner(64), spacing: 8) {
            ForEach(folk) { p in
                Button(action: { velg(p.id) }) {
                    VStack(spacing: 3) {
                        hode(p.id, 46)
                        Text(p.id == k.meg ? k.T("Deg", "You") : p.navn).font(.archivo(12, vekt: 800)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(width: 64)
                }.buttonStyle(.plain)
            }
        }
    }
    private func ks(_ kd: [String: Any], _ n: String) -> String { kd[n] as? String ?? "" }

    // MARK: Kortet som ble trukket

    /// Et vanlig kort: verdi, regel, tekst og «Greit»
    private func kortet(_ d: RofData, _ kd: [String: Any]) -> some View {
        let rod: Bool = kd["rod"] as? Bool ?? false
        let verdi: String = ks(kd, "v") + ks(kd, "s")
        let farge: Color = rod ? Color(hex: "#E2363B") : morkBlekk
        return VStack(spacing: 8) {
            Text(ks(kd, "trakk")).font(.archivo(12, vekt: 800)).opacity(0.7)
            VStack(spacing: 6) {
                HStack { Text(verdi).font(.archivo(18, vekt: 900)).foregroundColor(farge); Spacer() }
                Text(ks(kd, "regel")).font(.archivo(26, vekt: 900)).multilineTextAlignment(.center).foregroundColor(morkBlekk).fixedSize(horizontal: false, vertical: true)
                Text(ks(kd, "tekst")).font(.archivo(14, vekt: 500)).multilineTextAlignment(.center).foregroundColor(morkBlekk).opacity(0.85).fixedSize(horizontal: false, vertical: true)
                HStack { Spacer(); Text(verdi).font(.archivo(18, vekt: 900)).rotationEffect(.degrees(180)).foregroundColor(farge) }
            }
            .padding(16).background(RoundedRectangle(cornerRadius: 16).fill(Color.white)).overlay(RoundedRectangle(cornerRadius: 16).stroke(morkBlekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 16).fill(morkBlekk).offset(x: 5, y: 5))
            greitKnapp(d)
        }
        .padding(12).background(RoundedRectangle(cornerRadius: 18).fill(papir.opacity(0.96)))
        .transition(.scale(scale: 0.9).combined(with: .opacity))
    }
    @ViewBuilder private func greitKnapp(_ d: RofData) -> some View {
        storKnapp(d.greit.uppercased(), farge: gul) { m.lukk() }
        if !d.neste.isEmpty { Text(d.neste).font(.archivo(13, vekt: 700)).opacity(0.75) }
    }

    /// Kortet med noe mer enn teksten: lite kort øverst, det kortet setter i gang under, og knappen nederst
    private func panel(_ d: RofData) -> some View {
        VStack(spacing: 8) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 10) {
                    if let kd = d.kort { rkort(kd) }
                    if let k = m.k { mekanikk(k) }
                }
                .padding(.top, 2).padding(.leading, 2).padding(.trailing, 6).padding(.bottom, 6)
            }
            if let k = m.k { panelBunn(k, d) } else { greitKnapp(d) }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 18).fill(papir))
    }
    private func rkort(_ kd: [String: Any]) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(ks(kd, "v") + ks(kd, "s")).font(.archivo(20, vekt: 900)).foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.6)
                .frame(width: 52, height: 70)
                .background(RoundedRectangle(cornerRadius: 8).fill(oransje)).overlay(RoundedRectangle(cornerRadius: 8).stroke(morkBlekk, lineWidth: 2.5))
            VStack(alignment: .leading, spacing: 3) {
                Text(ks(kd, "trakk")).font(.archivo(11, vekt: 800)).opacity(0.6)
                Text(ks(kd, "regel").uppercased()).font(.archivo(18, vekt: 900)).fixedSize(horizontal: false, vertical: true)
                Text(ks(kd, "tekst")).font(.archivo(12.5, vekt: 500)).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(10).foregroundColor(morkBlekk)
        .background(boks(Color.white, radius: 16, skygge: 4))
    }

    /// Det kortet setter i gang, lest rett fra rommet
    @ViewBuilder private func mekanikk(_ k: LekKontekst) -> some View {
        let rof: JSONVerdi? = k.s["rof"]
        let akt: JSONVerdi? = rof?["akt"]
        let skriver: String = rof?["skriv"]?.tekst ?? ""
        let makker: String = k.s["velgMakker"]?.tekst ?? ""
        if let a = akt, a["type"]?.tekst == "foss" { fossListe(k, a) }
        if let halv = rof?["halv"], halv.objekt != nil { halvRom(k, k.ider(halv["ider"])) }
        if !skriver.isEmpty { skrivRegel(k, skriver) }
        if let b = rof?["bombe"], b.objekt != nil { bombeValg(k, b) }
        if let b = k.s["kb"], b.objekt != nil { bomba(k, b) }
        if !makker.isEmpty { makkerValg(k, makker) }
    }
    @ViewBuilder private func panelBunn(_ k: LekKontekst, _ d: RofData) -> some View {
        let akt: JSONVerdi? = k.s["rof"]?["akt"]
        let fase: String = akt?["fase"]?.tekst ?? ""
        let gaar: Bool = akt?["type"]?.tekst == "foss" && (fase == "klar" || fase == "gaar")
        if gaar, let a = akt {
            fossBunn(k, a, fase: fase)
        } else if !m.aktiv {
            greitKnapp(d)
        }
    }
    private func overskrift(_ t: String) -> some View {
        Text(t).font(.archivo(11, vekt: 900)).opacity(0.65).frame(maxWidth: .infinity, alignment: .leading)
    }
    private func ventetekst(_ t: String) -> some View {
        Text(t).font(.archivo(14, vekt: 800)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity).padding(.vertical, 6)
    }

    // MARK: Fossefall (ess)

    /// Den foran deg i fossefallet («» = du er først, eller du er ikke med)
    private func foran(_ med: [String], _ meg: String) -> String {
        guard let i = med.firstIndex(of: meg), i > 0 else { return "" }
        return med[i - 1]
    }
    private func fossListe(_ k: LekKontekst, _ a: JSONVerdi) -> some View {
        let fase: String = a["fase"]?.tekst ?? ""
        let rekke: [String] = k.ider(a["rekke"])
        let inne: [String] = k.ider(a["inne"])
        let slapp: [String] = k.ider(a["slapp"])
        let straff: [String] = k.ider(a["straff"])
        let med: [String] = fase == "klar" ? rekke : rekke.filter { inne.contains($0) }
        let forrige: String = foran(med, k.meg)
        let jegDrikker: Bool = fase == "gaar" && inne.contains(k.meg) && !slapp.contains(k.meg)
        let kan: Bool = jegDrikker && (forrige.isEmpty || slapp.contains(forrige))
        let kolonner: [GridItem] = Array(repeating: GridItem(.flexible(), spacing: 6), count: med.count > 4 ? 2 : 1)
        var tittel: String = k.T("FOSSEFALLET ER OVER", "THE WATERFALL IS OVER")
        if fase == "klar" { tittel = k.T("HVEM ER KLARE?", "WHO IS READY?") }
        if fase == "gaar" { tittel = k.T("REKKEFØLGEN", "THE ORDER") }
        return VStack(spacing: 6) {
            overskrift(tittel)
            LazyVGrid(columns: kolonner, spacing: 6) {
                ForEach(med, id: \.self) { id in
                    fossRad(k, id, fase: fase, holder: inne.contains(id), stoppet: slapp.contains(id), straff: straff.contains(id), kan: kan && id == k.meg)
                }
            }
        }
    }
    private func fossRad(_ k: LekKontekst, _ id: String, fase: String, holder: Bool, stoppet: Bool, straff: Bool, kan: Bool) -> some View {
        var status: String = k.T("drikker", "drinking")
        var farge: Color = blaa
        var dempet: Bool = false
        if fase == "klar" {
            status = holder ? k.T("holder", "holding") : k.T("venter", "waiting")
            farge = holder ? blaa : Color.white
            dempet = !holder
        } else if straff {
            status = k.T("slapp for tidlig", "let go too early"); farge = rosa
        } else if stoppet {
            status = k.T("stoppet", "stopped"); farge = Color.white; dempet = true
        } else if kan {
            status = k.T("kan slippe nå", "can let go now"); farge = gul
        }
        return HStack(spacing: 8) {
            hode(id, 30)
            VStack(alignment: .leading, spacing: 0) {
                Text(k.duNavn(id)).font(.archivo(14, vekt: 800)).lineLimit(1).minimumScaleFactor(0.7)
                Text(status.uppercased()).font(.archivo(10, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .foregroundColor(morkBlekk)
        .background(RoundedRectangle(cornerRadius: 12).fill(farge)).overlay(RoundedRectangle(cornerRadius: 12).stroke(morkBlekk, lineWidth: 2))
        .opacity(dempet ? 0.6 : 1)
    }
    /// Hold-knappen: fingeren ned = du er med og drikker, slipp = du har stoppet. Den som trakk, eller verten, kan starte og avslutte.
    private func fossBunn(_ k: LekKontekst, _ a: JSONVerdi, fase: String) -> some View {
        let rekke: [String] = k.ider(a["rekke"])
        let inne: [String] = k.ider(a["inne"])
        let slapp: [String] = k.ider(a["slapp"])
        let med: [String] = rekke.filter { inne.contains($0) }
        let jegMed: Bool = inne.contains(k.meg)
        let stoppet: Bool = slapp.contains(k.meg)
        let knapp: Bool = fase == "klar" || (jegMed && !stoppet)
        let fra: String = a["fra"]?.tekst ?? ""
        let sjef: Bool = k.vert || fra == k.meg
        let forrige: String = foran(med, k.meg)
        let kan: Bool = forrige.isEmpty || slapp.contains(forrige)
        var tekst: String = k.T("HOLD INNE\nNÅR DU ER KLAR", "HOLD WHEN\nYOU’RE READY")
        var under: String = k.T("Fossefallet starter når alle holder inne", "The waterfall starts when everyone is holding")
        if fase == "gaar" {
            tekst = k.T("HOLD INNE\nMENS DU DRIKKER", "HOLD WHILE\nYOU DRINK")
            if !jegMed { under = k.T("Du står over dette fossefallet", "You’re sitting this waterfall out") }
            else if stoppet { under = k.T("Du har stoppet", "You have stopped") }
            else if kan { under = k.T("Du kan slippe nå", "You can let go now") }
            else { under = k.T("Slipper du før ", "Let go before ") + k.navn(forrige) + k.T(": 2 ekstra slurker", ": 2 extra sips") }
        }
        return VStack(spacing: 6) {
            if knapp { holdKnapp(tekst) }
            Text(under).font(.archivo(12, vekt: 700)).opacity(0.75).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            if sjef {
                HStack(spacing: 18) {
                    if fase == "klar" { lenke(k.T("Start nå", "Start now")) { m.send("rof-foss-start") } }
                    lenke(k.T("Avslutt", "End it")) { m.send("rof-akt-ferdig") }
                }
            }
        }
    }
    private func holdKnapp(_ tekst: String) -> some View {
        let nede: Bool = m.holderFoss
        let skygge: CGFloat = nede ? 1 : 5
        return Text(tekst).font(.archivo(14, vekt: 900)).multilineTextAlignment(.center).foregroundColor(morkBlekk)
            .frame(width: 132, height: 132)
            .background(ZStack {
                Circle().fill(morkBlekk).offset(x: skygge, y: skygge)
                Circle().fill(nede ? gul : blaa)
                Circle().stroke(morkBlekk, lineWidth: 3)
            })
            .scaleEffect(nede ? 0.96 : 1)
            .padding(.trailing, 5).padding(.bottom, 5)
            .contentShape(Circle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { _ in m.foss(true) }
                .onEnded { _ in m.foss(false) })
            .accessibilityIdentifier("rof-hold")
    }

    // MARK: Halve rommet (4 og 6)

    private func halvRom(_ k: LekKontekst, _ ider: [String]) -> some View {
        VStack(spacing: 6) {
            overskrift(k.T("DE SOM LYSER OPP, DRIKKER ÉN", "THE ONES LIT UP DRINK ONE"))
            LazyVGrid(columns: benkKolonner(58), spacing: 6) {
                ForEach(k.t.spillere) { p in
                    halvHode(k, p, med: ider.contains(p.id))
                }
            }
        }
    }
    private func halvHode(_ k: LekKontekst, _ p: RomSpiller, med: Bool) -> some View {
        VStack(spacing: 2) {
            hode(p.id, 42, ring: med ? gul : Color.clear)
            Text(p.id == k.meg ? k.T("Deg", "You") : p.navn).font(.archivo(11, vekt: med ? 900 : 600)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(width: 58)
        .opacity(med ? 1 : 0.35)
    }

    // MARK: Regel (knekt)

    @ViewBuilder private func skrivRegel(_ k: LekKontekst, _ hvem: String) -> some View {
        if hvem == k.meg {
            skriveFelt(k.T("Skriv regelen din …", "Write your rule …"), knapp: k.T("SKRIV", "WRITE")) { m.skrivRegel() }
        } else if k.vert {
            skriveFelt(k.T("Skriv regelen for ", "Write the rule for ") + k.navn(hvem) + " …", knapp: k.T("SKRIV", "WRITE")) { m.skrivRegel() }
        } else {
            ventetekst(k.navn(hvem) + k.T(" skriver en regel …", " is writing a rule …"))
        }
    }
    /// Ser ut som et felt; trykket åpner iPhonens skrivedialog
    private func skriveFelt(_ tekst: String, knapp: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(tekst).font(.archivo(14, vekt: 800)).lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 10).frame(minHeight: 44)
                    .foregroundColor(morkBlekk)
                    .background(RoundedRectangle(cornerRadius: 12).fill(gul)).overlay(RoundedRectangle(cornerRadius: 12).stroke(morkBlekk, lineWidth: 2.5))
                Text(knapp).font(.archivo(12, vekt: 900)).foregroundColor(lys).padding(.horizontal, 12).frame(height: 44)
                    .background(RoundedRectangle(cornerRadius: 12).fill(morkBlekk))
            }
        }.buttonStyle(.plain)
    }

    // MARK: Rim (9) og kategori (10): bomba

    @ViewBuilder private func bombeValg(_ k: LekKontekst, _ b: JSONVerdi) -> some View {
        let hvem: String = b["hvem"]?.tekst ?? ""
        let rim: Bool = b["sort"]?.tekst == "rim"
        let felt: String = rim ? k.T("Skriv ordet dere rimer på (valgfritt) …", "Write the word to rhyme with (optional) …") : k.T("Skriv kategorien (valgfritt) …", "Write the category (optional) …")
        let start: String = hvem == k.meg ? k.T("START BOMBA", "START THE BOMB") : k.T("START BOMBA FOR ", "START THE BOMB FOR ") + k.navn(hvem).uppercased()
        let venter: String = rim ? k.T(" velger et ord å rime på …", " is picking a word to rhyme with …") : k.T(" velger kategori …", " is picking a category …")
        if hvem == k.meg || k.vert {
            skriveFelt(felt, knapp: k.T("SKRIV", "WRITE")) { m.skrivBombe(rim: rim) }
            storKnapp(start, farge: oransje, hvit: true) { m.send("rof-bombe", lyd: "pop") }
        } else {
            ventetekst(k.navn(hvem) + venter)
        }
    }
    /// Bomba går rundt som i Kategorier (samme `spill.kb`, samme handlinger og samme bombe)
    private func bomba(_ k: LekKontekst, _ b: JSONVerdi) -> some View {
        let holder: String = b["holder"]?.tekst ?? ""
        let bom: Bool = b["fase"]?.tekst == "bom"
        let har: Bool = holder == k.meg
        let ord: String = b["ord"]?.tekst ?? ""
        let rim: Bool = b["sort"]?.tekst == "rim"
        let protest: [String] = k.ider(b["protest"])
        let merke: String = rim ? k.T("RIM PÅ: ", "RHYME WITH: ") : k.T("KATEGORI: ", "CATEGORY: ")
        let ring: Color = bom ? oransje : gul
        return VStack(spacing: 8) {
            if !ord.isEmpty {
                Text(merke + ord.uppercased()).font(.archivo(14, vekt: 900)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            bombeBoks(k, b, holder: holder, bom: bom, har: har)
            if !bom { bombeKnapper(k, holder: holder, har: har, protest: protest) }
            LazyVGrid(columns: benkKolonner(44), spacing: 6) {
                ForEach(k.t.spillere) { p in
                    hode(p.id, 34, ring: p.id == holder ? ring : Color.clear).opacity(p.id == holder ? 1 : 0.6)
                }
            }
        }
    }
    private func bombeBoks(_ k: LekKontekst, _ b: JSONVerdi, holder: String, bom: Bool, har: Bool) -> some View {
        let svar: Int = Int(b["resultat"]?["svar"]?.tall ?? b["svar"]?.tall ?? 0)
        var tittel: String = k.navn(holder).uppercased() + k.T(" HAR BOMBA", " HAS THE BOMB")
        var under: String = k.T("Gjentar noen et ord, trykker dere «Sagt før»", "If someone repeats a word, tap “Said before”")
        if bom {
            let hvem: String = har ? k.T("Du drikker 2", "You drink 2") : k.navn(holder) + k.T(" drikker 2", " drinks 2")
            tittel = "BOM!"
            under = hvem + " · \(svar)" + k.T(" svar", " answers")
        } else if har {
            tittel = k.T("DIN TUR", "YOUR TURN")
            under = k.T("Si ett høyt – og send bomba videre", "Say one out loud – and pass the bomb on")
        }
        let start: Double = b["start"]?.tall ?? 0
        let smell: Double = b["smell"]?.tall ?? 0
        let farge: Color = har && !bom ? gul : Color.white
        return HStack(spacing: 10) {
            BombeVisning(bom: bom, start: start, smell: smell, avvik: m.avvik).frame(width: 64, height: 76)
            VStack(alignment: .leading, spacing: 2) {
                Text(tittel).font(.archivo(22, vekt: 900)).lineLimit(2).minimumScaleFactor(0.6)
                Text(under).font(.archivo(12.5, vekt: 600)).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .foregroundColor(morkBlekk)
        .background(boks(farge, radius: 18, skygge: 4))
    }
    @ViewBuilder private func bombeKnapper(_ k: LekKontekst, holder: String, har: Bool, protest: [String]) -> some View {
        if !protest.isEmpty {
            Text(k.T("Sagt før! ", "Said before! ") + protestNavn(k, protest)).font(.archivo(13, vekt: 800)).fixedSize(horizontal: false, vertical: true)
        }
        if har {
            storKnapp(k.T("SEND VIDERE →", "PASS IT ON →"), farge: oransje, hvit: true) { m.bombe("kb-send", ["fra": holder]) }
        } else {
            if !protest.contains(k.meg) { storKnapp(k.T("SAGT FØR!", "SAID BEFORE!"), farge: rosa) { m.bombe("kb-protest") } }
            if k.vert { lenke(k.T("Send for ", "Pass for ") + k.navn(holder)) { m.bombe("kb-send", ["fra": holder]) } }
        }
    }
    private func protestNavn(_ k: LekKontekst, _ protest: [String]) -> String {
        var navnene: [String] = []
        for id in protest { navnene.append(id == k.meg ? k.T("du", "you") : k.navn(id)) }
        return navnene.joined(separator: ", ")
    }

    // MARK: Makker (8)

    @ViewBuilder private func makkerValg(_ k: LekKontekst, _ hvem: String) -> some View {
        if hvem == k.meg {
            overskrift(k.T("VELG MAKKEREN DIN", "PICK YOUR MATE"))
            hodeValg(k, uten: hvem) { id in m.send("rof-makker", ["paa": id]) }
        } else if k.vert {
            overskrift(k.navn(hvem).uppercased() + k.T(" VELGER MAKKER", " PICKS A MATE"))
            hodeValg(k, uten: hvem) { id in m.send("rof-makker", ["paa": id]) }
        } else {
            ventetekst(k.navn(hvem) + k.T(" velger makker …", " is picking a mate …"))
        }
    }

    // MARK: Alarmen (tommel og himmel)

    @ViewBuilder private func alarmLag(_ k: LekKontekst) -> some View {
        let nokkel: String = m.alarmNokkel
        let vis: Bool = !nokkel.isEmpty && nokkel != m.alarmLukket
        if vis, let a = k.s["rof"]?["akt"] {
            alarm(k, a, nokkel: nokkel)
        }
    }
    private func alarm(_ k: LekKontekst, _ a: JSONVerdi, nokkel: String) -> some View {
        let tommel: Bool = a["sort"]?.tekst == "tommel"
        let fra: String = a["fra"]?.tekst ?? ""
        let ferdig: Bool = a["fase"]?.tekst == "ferdig"
        let trykt: [String] = k.ider(a["trykt"])
        let taper: [String] = k.ider(a["taper"])
        let sjef: Bool = k.vert || fra == k.meg
        var tittel: String = k.T("HIMMEL!", "HEAVEN!")
        if tommel && fra == k.meg { tittel = k.T("DU LA NED\nTOMMELEN!", "YOU PUT YOUR\nTHUMB DOWN!") }
        else if tommel { tittel = k.navn(fra).uppercased() + k.T(" LA NED\nTOMMELEN!", " PUT THEIR\nTHUMB DOWN!") }
        return ZStack {
            oransje.ignoresSafeArea()
            VStack(spacing: 14) {
                if tommel { hode(fra, 54) } else { Text("☝️").font(.system(size: 46)) }
                Text(tittel).font(.archivo(30, vekt: 900)).multilineTextAlignment(.center).foregroundColor(.white)
                    .minimumScaleFactor(0.6).fixedSize(horizontal: false, vertical: true)
                if ferdig { alarmResultat(k, taper) } else { trykkKnapp(k, harTrykt: trykt.contains(k.meg)) }
                alarmListe(k, trykt: trykt, ferdig: ferdig)
                alarmBunn(k, ferdig: ferdig, sjef: sjef, nokkel: nokkel)
            }
            .padding(20)
        }
    }
    @ViewBuilder private func alarmBunn(_ k: LekKontekst, ferdig: Bool, sjef: Bool, nokkel: String) -> some View {
        if ferdig {
            storKnapp(k.T("GREIT", "GOT IT"), farge: gul) { m.alarmLukket = nokkel }.frame(maxWidth: 220)
        } else {
            Text(k.T("SISTEMANN DRIKKER", "LAST ONE DRINKS")).font(.archivo(13, vekt: 900)).foregroundColor(.white)
                .padding(.horizontal, 12).padding(.vertical, 4).background(Capsule().fill(morkBlekk))
            if sjef { lenke(k.T("Avslutt", "End it")) { m.send("rof-akt-ferdig") }.foregroundColor(.white) }
        }
    }
    private func trykkKnapp(_ k: LekKontekst, harTrykt: Bool) -> some View {
        let skygge: CGFloat = harTrykt ? 2 : 7
        return Button(action: { m.send("rof-trykk", lyd: "pop") }) {
            Text(harTrykt ? k.T("INNE!", "IN!") : k.T("TRYKK!", "TAP!")).font(.archivo(34, vekt: 900)).foregroundColor(morkBlekk)
                .lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 10)
                .frame(width: 170, height: 170)
                .background(ZStack {
                    Circle().fill(morkBlekk).offset(x: skygge, y: skygge)
                    Circle().fill(harTrykt ? Color.white : gul)
                    Circle().stroke(morkBlekk, lineWidth: 4)
                })
                .padding(.trailing, 7).padding(.bottom, 7)
        }
        .buttonStyle(.plain).disabled(harTrykt).accessibilityIdentifier("rof-trykk")
    }
    private func alarmResultat(_ k: LekKontekst, _ taper: [String]) -> some View {
        var navnene: [String] = []
        for id in taper { navnene.append(id == k.meg ? k.T("Du", "You") : k.navn(id)) }
        let hvem: String = navnene.joined(separator: k.T(" og ", " and "))
        let tekst: String = taper.isEmpty ? k.T("Alle rakk det!", "Everyone made it!") : hvem + k.T(" var sist – én slurk", " was last – one sip")
        return Text(tekst).font(.archivo(22, vekt: 900)).multilineTextAlignment(.center).foregroundColor(morkBlekk)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16).padding(.vertical, 12)
            .background(boks(gul, radius: 16, skygge: 4))
    }
    /// De som har trykket, i rekkefølge – resten dempet til de trykker
    private func alarmListe(_ k: LekKontekst, trykt: [String], ferdig: Bool) -> some View {
        var resten: [String] = []
        for p in k.t.spillere where !trykt.contains(p.id) { resten.append(p.id) }
        let etter: String = ferdig ? "" : " …"
        return FlytLayout(spacing: 6) {
            ForEach(Array(trykt.enumerated()), id: \.offset) { i, id in
                alarmLapp(k, id, "\(i + 1) · ", "", dempet: false)
            }
            ForEach(resten, id: \.self) { id in
                alarmLapp(k, id, "", etter, dempet: true)
            }
        }
    }
    private func alarmLapp(_ k: LekKontekst, _ id: String, _ foran: String, _ etter: String, dempet: Bool) -> some View {
        HStack(spacing: 5) {
            hode(id, 26)
            Text(foran + k.duNavn(id) + etter).font(.archivo(12, vekt: 800)).lineLimit(1).fixedSize()
        }
        .padding(.leading, 2).padding(.trailing, 9).padding(.vertical, 2)
        .foregroundColor(morkBlekk)
        .background(Capsule().fill(Color.white)).overlay(Capsule().stroke(morkBlekk, lineWidth: 2))
        .opacity(dempet ? 0.55 : 1)
    }

    // MARK: Gjelder nå

    /// Regler (knekt), spørsmålsmester (dame), makkere (8) og tommel (5). Tom = raden skjules.
    @ViewBuilder private func gjelder(_ k: LekKontekst) -> some View {
        let rof: JSONVerdi? = k.s["rof"]
        let regler: [JSONVerdi] = rof?["regler"]?.liste ?? []
        let mester: String = rof?["mester"]?.tekst ?? ""
        let tommel: String = rof?["tommel"]?.tekst ?? ""
        let par: [JSONVerdi] = k.s["makkere"]?.liste ?? []
        let opptatt: Bool = rof?["opptatt"]?.bool ?? false
        let lapper: Bool = !mester.isEmpty || !tommel.isEmpty || !par.isEmpty
        if !regler.isEmpty || lapper {
            VStack(alignment: .leading, spacing: 6) {
                Rectangle().fill(blekk).frame(height: 2)
                Text(k.T("GJELDER NÅ", "IN PLAY NOW")).font(.archivo(10, vekt: 900)).opacity(0.65)
                ForEach(Array(regler.enumerated()), id: \.offset) { _, r in regelLapp(k, r) }
                if lapper {
                    FlytLayout(spacing: 6) {
                        if !mester.isEmpty { mesterLapp(k, mester) }
                        ForEach(Array(par.enumerated()), id: \.offset) { _, p in makkerLapp(k, p) }
                        if !tommel.isEmpty { tommelLapp(k, tommel, opptatt: opptatt) }
                    }
                }
            }
            .padding(.horizontal, 14)
        }
    }
    private func merke(_ t: String) -> some View {
        Text(t).font(.archivo(11, vekt: 900)).foregroundColor(lys).lineLimit(1).minimumScaleFactor(0.6)
            .frame(width: 22, height: 22).background(Circle().fill(morkBlekk))
    }
    private func lapp<Innhold: View>(_ verdi: String, farge: Color, @ViewBuilder innhold: () -> Innhold) -> some View {
        HStack(spacing: 5) {
            merke(verdi)
            innhold()
        }
        .padding(.leading, 2).padding(.trailing, 8).padding(.vertical, 2)
        .foregroundColor(morkBlekk)
        .background(Capsule().fill(farge)).overlay(Capsule().stroke(morkBlekk, lineWidth: 2))
    }
    private func lappTekst(_ t: String) -> some View {
        Text(t).font(.archivo(11.5, vekt: 800)).lineLimit(1).fixedSize()
    }
    /// En regel på full bredde (teksten kan være lang). Trykk = «Brudd!» → velg synderen.
    private func regelLapp(_ k: LekKontekst, _ r: JSONVerdi) -> some View {
        let id: Int = Int(r["id"]?.tall ?? 0)
        let t: String = r["t"]?.tekst ?? ""
        let fra: String = k.navn(r["fra"]?.tekst)
        return Button(action: { Haptikk.valg(); velgerSvarte = false; bruddTekst = "«" + t + "»"; bruddRegel = id }) {
            HStack(spacing: 6) {
                merke(k.T("Kn", "J"))
                VStack(alignment: .leading, spacing: 0) {
                    Text(t).font(.archivo(12.5, vekt: 800)).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Text(k.T("fra ", "from ") + fra).font(.archivo(10, vekt: 600)).opacity(0.6).lineLimit(1)
                }
                Spacer(minLength: 4)
                Text(k.T("BRUDD!", "BROKEN!")).font(.archivo(10, vekt: 900)).foregroundColor(.white).lineLimit(1).fixedSize()
                    .padding(.horizontal, 8).frame(height: 24)
                    .background(Capsule().fill(oransje)).overlay(Capsule().stroke(morkBlekk, lineWidth: 1.5))
            }
            .padding(.leading, 3).padding(.trailing, 5).padding(.vertical, 3)
            .foregroundColor(morkBlekk)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.white)).overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 2))
        }
        .buttonStyle(.plain).accessibilityIdentifier("rof-regel")
    }
    @ViewBuilder private func mesterLapp(_ k: LekKontekst, _ mester: String) -> some View {
        if mester == k.meg {
            Button(action: { Haptikk.valg(); bruddRegel = 0; velgerSvarte = true }) {
                lapp(k.T("D", "Q"), farge: gul) { lappTekst(k.T("Du er spørsmålsmester · noen svarte?", "You’re question master · someone answered?")) }
            }
            .buttonStyle(.plain).accessibilityIdentifier("rof-mester")
        } else {
            lapp(k.T("D", "Q"), farge: Color.white) {
                lappTekst(k.T("Spørsmålsmester", "Question master"))
                hode(mester, 20)
            }
        }
    }
    private func makkerLapp(_ k: LekKontekst, _ p: JSONVerdi) -> some View {
        let a: String = p[0]?.tekst ?? ""
        let b: String = p[1]?.tekst ?? ""
        return lapp("8", farge: Color.white) {
            lappTekst(k.T("Makkere", "Mates"))
            hode(a, 20)
            hode(b, 20)
        }
    }
    @ViewBuilder private func tommelLapp(_ k: LekKontekst, _ tommel: String, opptatt: Bool) -> some View {
        if tommel == k.meg {
            Button(action: { m.send("rof-tommel") }) {
                lapp("5", farge: gul) { lappTekst(k.T("Du har tommelen · legg den ned", "You have the thumb · put it down")) }
            }
            .buttonStyle(.plain).disabled(opptatt).opacity(opptatt ? 0.5 : 1).accessibilityIdentifier("rof-tommel")
        } else {
            lapp("5", farge: Color.white) {
                lappTekst(k.T("Tommel", "Thumb"))
                hode(tommel, 20)
            }
        }
    }

    // MARK: Velg et hode (brudd på en regel, eller hvem som svarte spørsmålsmesteren)

    private func lukkVelger() { bruddRegel = 0; bruddTekst = ""; velgerSvarte = false }
    @ViewBuilder private func velgerLag(_ k: LekKontekst) -> some View {
        if bruddRegel > 0 || velgerSvarte {
            ZStack(alignment: .bottom) {
                Color.black.opacity(0.45).ignoresSafeArea().onTapGesture { lukkVelger() }
                velgerKort(k)
            }
        }
    }
    private func velgerKort(_ k: LekKontekst) -> some View {
        let svarte: Bool = velgerSvarte
        let regel: Int = bruddRegel
        let tittel: String = svarte ? k.T("HVEM SVARTE DEG?", "WHO ANSWERED YOU?") : k.T("BRUDD! HVEM BRØT REGELEN?", "WHO BROKE THE RULE?")
        let under: String = svarte ? k.T("Den du trykker på, får én slurk", "The one you tap gets one sip") : bruddTekst + k.T(" – synderen får én slurk", " – the culprit gets one sip")
        return VStack(spacing: 10) {
            Text(tittel).font(.archivo(17, vekt: 900)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Text(under).font(.archivo(12.5, vekt: 600)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            hodeValg(k, uten: svarte ? k.meg : "") { id in
                if svarte {
                    m.send("rof-svarte", ["hvem": id], lyd: "pop")
                } else {
                    let felt: [String: Any] = ["regel": regel, "hvem": id]
                    m.send("rof-brudd", felt, lyd: "pop")
                }
                lukkVelger()
            }
            lenke(k.T("Avbryt", "Cancel")) { lukkVelger() }
        }
        .padding(14)
        .foregroundColor(morkBlekk)
        .background(boks(Color.white, radius: 18, skygge: 4))
        .padding(.leading, 14).padding(.trailing, 18).padding(.bottom, 16)
    }
}
