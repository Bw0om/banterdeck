import SwiftUI
import UIKit

/// Leiligheten: rommet med figuren din og møblene, tegnet i appen. Hovedsiden er din egen leilighet med bare deg i.
/// Gjennom døra (eller «Besøk») kommer du til andres leiligheter – når som helst, også når de ikke er hjemme.
/// Rommene ligger ennå ikke på serveren: det som er ditt, lagres på telefonen, og de andre leilighetene er prøverom.

struct EtasjeRad: Identifiable {
    let id: String, navn: String, eier: String, dor: String
    let etg: Int, liker: Int, besok: Int
    let her: Bool
}

/// En gruppe leiligheter å besøke: «I lobbyen», «Tilfeldige», «Populære», «Lite besøkt»
struct EtasjeGruppe: Identifiable {
    let id: String, navn: String, tom: String
    let rom: [EtasjeRad]

    /// Lista fra serveren (/api/leilighet): ekte leiligheter med ekte besøkstall
    static func fra(_ d: [String: Any]) -> [EtasjeGruppe] {
        let navn: [(String, String, String)] = [("lobby", "I lobbyen", "Ingen andre i lobbyen har leilighet ennå."), ("tilfeldige", "Tilfeldige", "Ingen andre har leilighet ennå."),
                                                ("populaere", "Populære", "Ingen leiligheter har fått besøk ennå."), ("lite", "Lite besøkt", "Ingen andre har leilighet ennå.")]
        return navn.map { (g: (String, String, String)) -> EtasjeGruppe in
            let raa: [[String: Any]] = d[g.0] as? [[String: Any]] ?? []
            let rom: [EtasjeRad] = raa.compactMap { (r: [String: Any]) -> EtasjeRad? in
                guard let pid = r["pid"] as? String else { return nil }
                return EtasjeRad(id: pid, navn: r["navn"] as? String ?? "", eier: "", dor: "apen", etg: 0,
                                 liker: (r["liker"] as? NSNumber)?.intValue ?? 0, besok: (r["besok"] as? NSNumber)?.intValue ?? 0, her: false)
            }
            return EtasjeGruppe(id: g.0, navn: g.1, tom: g.2, rom: rom)
        }
    }

    static func les(_ json: String) -> [EtasjeGruppe] {
        guard let data = json.data(using: .utf8), let d = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return [] }
        let grupper: [[String: Any]] = d["grupper"] as? [[String: Any]] ?? []
        return grupper.compactMap { (g: [String: Any]) -> EtasjeGruppe? in
            guard let id = g["id"] as? String else { return nil }
            let raa: [[String: Any]] = g["rom"] as? [[String: Any]] ?? []
            let rom: [EtasjeRad] = raa.compactMap { (r: [String: Any]) -> EtasjeRad? in
                guard let romId = r["id"] as? String else { return nil }
                func tall(_ k: String) -> Int { (r[k] as? NSNumber)?.intValue ?? 0 }
                return EtasjeRad(id: romId, navn: r["navn"] as? String ?? romId, eier: r["eier"] as? String ?? "", dor: r["dor"] as? String ?? "apen",
                                 etg: tall("etg"), liker: tall("liker"), besok: tall("besok"), her: (r["her"] as? NSNumber)?.boolValue ?? false)
            }
            return EtasjeGruppe(id: id, navn: g["navn"] as? String ?? id, tom: g["tom"] as? String ?? "", rom: rom)
        }
    }
}

/// En ting med navn og antall (i Sekken, på hylla eller i et bytte)
struct EtasjeTing: Identifiable {
    let id: String, navn: String
    let n: Int
    /// Varen bildet hentes for, når `id` er noe annet (plassen på hylla)
    var vare: String = ""
    var bildeId: String { vare.isEmpty ? id : vare }
    /// Nummererte opplag: numrene på eksemplarene, og hvor mange som finnes i alt
    var nr: [Int] = []
    var av: Int = 0
    /// I et bytte: alle numrene du eier av denne tingen, når du kan velge hvilket som går
    var egne: [Int] = []
    /// «nr. 12 av 250» – tom for ting uten opplag
    var nrTekst: String {
        if nr.isEmpty || av <= 0 { return "" }
        let tall: String = nr.map { String($0) }.joined(separator: ", ")
        return "nr. " + tall + " av " + String(av)
    }

    static func les(_ raa: Any?) -> [EtasjeTing] {
        let rader: [[String: Any]] = raa as? [[String: Any]] ?? []
        return rader.compactMap { (d: [String: Any]) -> EtasjeTing? in
            guard let id = d["id"] as? String else { return nil }
            var t = EtasjeTing(id: id, navn: d["navn"] as? String ?? id, n: (d["n"] as? NSNumber)?.intValue ?? 1)
            let numre: [NSNumber] = d["nr"] as? [NSNumber] ?? []
            t.nr = numre.map { $0.intValue }
            t.av = (d["av"] as? NSNumber)?.intValue ?? 0
            let egne: [NSNumber] = d["egne"] as? [NSNumber] ?? []
            t.egne = egne.map { $0.intValue }
            return t
        }
    }
}

/// Noe som kan være låst: en tittel, et dansetrinn, et merke eller et kjæledyr
struct EtasjeLaas: Identifiable {
    let id: String, navn: String, hvordan: String, farge: String
    let har: Bool, valgt: Bool
    let pris: Int
}

enum EtasjeArk: Int, Identifiable {
    case besok, kort, bytte, profil, garderobe
    var id: Int { rawValue }
}

struct EtasjeBytte {
    var navn: String = ""
    var mitt: [EtasjeTing] = [], deres: [EtasjeTing] = [], sekk: [EtasjeTing] = []
    var kr: Int = 0, saldo: Int = 0
    var okMeg: Bool = false, okDem: Bool = false

    init?(_ json: String) {
        guard let data = json.data(using: .utf8), let d = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        func tall(_ k: String) -> Int { (d[k] as? NSNumber)?.intValue ?? 0 }
        navn = d["navn"] as? String ?? ""
        mitt = EtasjeTing.les(d["mitt"]); deres = EtasjeTing.les(d["deres"]); sekk = EtasjeTing.les(d["sekk"])
        kr = tall("kr"); saldo = tall("saldo")
        okMeg = tall("okMeg") == 1; okDem = tall("okDem") == 1
    }
}

struct EtasjeProfil {
    var titler: [EtasjeLaas] = [], dans: [EtasjeLaas] = [], dyr: [EtasjeLaas] = [], merker: [EtasjeLaas] = []
    var mottoer: [String] = [], farger: [String] = [], venner: [String] = []
    var hylle: [EtasjeTing] = []
    var motto: Int = 0, niva: Int = 1, saldo: Int = 0
    var stat: [Int] = [0, 0, 0]
    var farge: String = "", poeng: String = "", melding: String = ""
    /// Hvor langt du har kommet mot neste nivå (0–1)
    var del: Double = 0
    var bilde: UIImage? = nil

    init?(_ json: String) {
        guard let data = json.data(using: .utf8), let d = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        func tall(_ k: String) -> Int { (d[k] as? NSNumber)?.intValue ?? 0 }
        func heltall(_ v: Any?) -> Int { (v as? NSNumber)?.intValue ?? 0 }
        let valgtTittel: Int = tall("tittel")
        let raaTitler: [[Any]] = d["titler"] as? [[Any]] ?? []
        for (i, t) in raaTitler.enumerated() where t.count >= 3 {
            titler.append(EtasjeLaas(id: String(i), navn: t[0] as? String ?? "", hvordan: t[2] as? String ?? "", farge: "", har: heltall(t[1]) == 1, valgt: i == valgtTittel, pris: 0))
        }
        let raaDans: [[Any]] = d["dans"] as? [[Any]] ?? []
        for (i, t) in raaDans.enumerated() where t.count >= 5 {
            dans.append(EtasjeLaas(id: String(i), navn: t[0] as? String ?? "", hvordan: t[2] as? String ?? "", farge: "", har: heltall(t[1]) == 1, valgt: heltall(t[4]) == 1, pris: heltall(t[3])))
        }
        let raaMerker: [[Any]] = d["merker"] as? [[Any]] ?? []
        for (i, t) in raaMerker.enumerated() where t.count >= 4 {
            merker.append(EtasjeLaas(id: String(i), navn: t[0] as? String ?? "", hvordan: t[3] as? String ?? "", farge: t[1] as? String ?? "", har: heltall(t[2]) == 1, valgt: false, pris: 0))
        }
        let raaDyr: [[String: Any]] = d["dyr"] as? [[String: Any]] ?? []
        for t in raaDyr {
            dyr.append(EtasjeLaas(id: t["id"] as? String ?? "", navn: t["navn"] as? String ?? "", hvordan: "", farge: "", har: heltall(t["eid"]) == 1, valgt: heltall(t["valgt"]) == 1, pris: heltall(t["pris"])))
        }
        mottoer = d["mottoer"] as? [String] ?? []
        farger = d["farger"] as? [String] ?? []
        venner = d["venner"] as? [String] ?? []
        let raaHylle: [Any] = d["hylle"] as? [Any] ?? []
        for (i, h) in raaHylle.enumerated() {
            let ting: [String: Any]? = h as? [String: Any]
            hylle.append(EtasjeTing(id: String(i), navn: ting?["navn"] as? String ?? "Tom plass", n: ting == nil ? 0 : 1, vare: ting?["id"] as? String ?? "ingen"))
        }
        motto = tall("motto"); niva = tall("niva"); saldo = tall("saldo")
        if let st = d["stat"] as? [NSNumber], st.count == 3 { stat = st.map { $0.intValue } }
        farge = d["farge"] as? String ?? ""
        poeng = d["poeng"] as? String ?? ""
        del = (d["del"] as? NSNumber)?.doubleValue ?? 0
        melding = d["melding"] as? String ?? ""
        bilde = EtasjeMotor.figurbilde(d["figur"] as? String ?? "")
    }
}

struct EtasjeKort: Identifiable {
    let id: String, navn: String, tittel: String, motto: String
    let niva: Int
    var venn: Bool
    let bilde: UIImage?
    var merker: [EtasjeLaas] = []
    var hylle: [EtasjeTing] = []
    var gaver: [EtasjeTing] = []

    init?(_ json: String) {
        guard let data = json.data(using: .utf8), let d = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let id = d["id"] as? String else { return nil }
        self.id = id
        navn = d["navn"] as? String ?? id
        tittel = d["tittel"] as? String ?? ""
        motto = d["motto"] as? String ?? ""
        niva = (d["niva"] as? NSNumber)?.intValue ?? 0
        venn = (d["venn"] as? NSNumber)?.boolValue ?? false
        bilde = EtasjeMotor.figurbilde(d["figur"] as? String ?? "")
        let raaMerker: [[String]] = d["merker"] as? [[String]] ?? []
        for (i, m) in raaMerker.enumerated() where m.count == 2 {
            merker.append(EtasjeLaas(id: String(i), navn: m[0], hvordan: "", farge: m[1], har: true, valgt: false, pris: 0))
        }
        hylle = EtasjeTing.les(d["hylle"])
        gaver = EtasjeTing.les(d["gaver"])
    }
}

struct EtasjeValg: Identifiable {
    let id: String, navn: String
}

struct EtasjeVare: Identifiable {
    let id: String, navn: String, under: String
    let sjelden: Int
    let ny: Bool, valgt: Bool
    /// En sjelden ting du ikke har ennå: vises nedtonet med hvordan den fås, og kan ikke velges
    var laast: Bool = false
}

/// Valgene under «Rommet»: størrelse, farger, mønster og hvem som slipper til
struct EtasjeRomvalg {
    var nx: Int = 0, ny: Int = 0, utvPris: Int = 0
    /// Største størrelse rommet kan få (ROMMAKS i kjernen)
    var maks: Int = 16
    /// «rom»: vegg og gulv gjelder rommet spilleren trykket på (innervegger), «kan»: det finnes flere rom, «»: ett rom
    var sone: String = ""
    var vegg: String = "", veggM: String = "", gulv: String = "", gulvM: String = "", innredere: String = "", dor: String = ""
    var veggF: [String] = [], gulvF: [String] = []
    /// Mønstrene kommer fra kjernen, så nye mønstre ikke trenger en ny app
    var veggMV: [EtasjeValg] = [], gulvMV: [EtasjeValg] = []
    var mitt: Bool = false
}

/// Katalogen slik kjernen har sortert den: faner, stiler, varene i fanen og varen som er valgt
struct EtasjeKatalog {
    var fane: String = "ny"
    var stil: String = ""
    var faner: [EtasjeValg] = []
    var stiler: [EtasjeValg] = []
    var varer: [EtasjeVare] = []
    var info: String = ""
    var visNavn: String = ""
    var visTekst: String = ""
    var visPris: Int = 0
    var rom: EtasjeRomvalg? = nil

    init() {}

    init(_ json: String) {
        guard let data = json.data(using: .utf8), let d = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }
        func par(_ k: String) -> [EtasjeValg] {
            let rader: [[String]] = d[k] as? [[String]] ?? []
            return rader.compactMap { (p: [String]) -> EtasjeValg? in p.count == 2 ? EtasjeValg(id: p[0], navn: p[1]) : nil }
        }
        fane = d["fane"] as? String ?? "ny"
        stil = d["stil"] as? String ?? ""
        faner = par("faner")
        stiler = par("stiler")
        info = d["info"] as? String ?? ""
        let raa: [[String: Any]] = d["varer"] as? [[String: Any]] ?? []
        varer = raa.compactMap { (v: [String: Any]) -> EtasjeVare? in
            guard let id = v["id"] as? String else { return nil }
            return EtasjeVare(id: id, navn: v["navn"] as? String ?? id, under: v["under"] as? String ?? "", sjelden: (v["sj"] as? NSNumber)?.intValue ?? 0,
                              ny: (v["ny"] as? NSNumber)?.intValue == 1, valgt: (v["valgt"] as? NSNumber)?.intValue == 1, laast: (v["laast"] as? NSNumber)?.intValue == 1)
        }
        if let v = d["vis"] as? [String: Any] {
            visNavn = v["navn"] as? String ?? ""
            visTekst = v["tekst"] as? String ?? ""
            visPris = (v["pris"] as? NSNumber)?.intValue ?? 0
        }
        if let r = d["rom"] as? [String: Any] {
            func tall(_ k: String) -> Int { (r[k] as? NSNumber)?.intValue ?? 0 }
            func tekst(_ k: String) -> String { r[k] as? String ?? "" }
            var valg = EtasjeRomvalg()
            valg.nx = tall("nx"); valg.ny = tall("ny"); valg.utvPris = tall("utv"); valg.maks = tall("maks") > 0 ? tall("maks") : 16
            valg.sone = tekst("sone")
            valg.vegg = tekst("vegg"); valg.veggM = tekst("veggM"); valg.gulv = tekst("gulv"); valg.gulvM = tekst("gulvM")
            valg.innredere = tekst("innredere"); valg.dor = tekst("dorL")
            valg.veggF = r["veggF"] as? [String] ?? []
            valg.gulvF = r["gulvF"] as? [String] ?? []
            func parR(_ k: String) -> [EtasjeValg] {
                let rader: [[String]] = r[k] as? [[String]] ?? []
                return rader.compactMap { (p: [String]) -> EtasjeValg? in p.count == 2 ? EtasjeValg(id: p[0], navn: p[1]) : nil }
            }
            valg.veggMV = parR("veggMV"); valg.gulvMV = parR("gulvMV")
            valg.mitt = tall("mitt") == 1
            rom = valg
        }
    }
}

@Observable
final class EtasjeStyring {
    /// Én leilighet for hele appen: kortet på Deg-fanen og den store skjermen viser det samme rommet
    static let felles = EtasjeStyring()

    var status: String = ""
    var tittel: String = ""
    var liker: Int = 0
    var likt: Bool = false
    var mitt: Bool = true
    var gave: String = ""
    var fraser: [String] = []
    var gester: [EtasjeValg] = []
    var besok: [EtasjeGruppe] = []
    var besokGruppe: String = "lobby"
    var besokLaster: Bool = false
    /// En kort beskjed fra serveren (ikke råd, ingen kontakt). Forsvinner av seg selv.
    var varsel: String = ""
    var kort: EtasjeKort? = nil
    var bytte: EtasjeBytte? = nil
    var profil: EtasjeProfil? = nil
    var gard: EtasjeGarderobe? = nil
    /// Figuren din som bilde (til Deg-fanen)
    var figur: UIImage? = nil
    /// Arket som står oppe: besøkslista, et profilkort, byttevinduet, din egen profil eller garderoben
    var ark: EtasjeArk? = nil
    /// Skjermen som viser arkene: «hjem» (forsiden) eller «etasje» (den store skjermen fra Deg)
    var arkEier: String = "hjem"
    var innred: Bool = false
    /// Du er på fest: rommet er vertens leilighet med alle som er i rommet
    var iFest: Bool = false
    var saldo: Int = 0
    var valgt: EtasjeValgt? = nil
    var prover: Int = 0
    var proveSum: Int = 0
    var katalog = EtasjeKatalog()
    var minier: [String: UIImage] = [:]
    var sok: String = ""

    @ObservationIgnored private var bestilt: Set<String> = []
    @ObservationIgnored let motor = EtasjeMotor()
    @ObservationIgnored private let flater = NSHashTable<EtasjeFlate>.weakObjects()
    @ObservationIgnored private var klokke: Timer?
    @ObservationIgnored private var forrige: CFTimeInterval = 0
    @ObservationIgnored private var raskTil: CFTimeInterval = 0
    /// Hvor mange steg på rad kjernen har gitt nøyaktig samme bilde
    @ObservationIgnored private var likeBilder: Int = 0
    /// Noe i rommet går i kjernens løkke (24 bilder i sekundet, alle ferdigtegnet etter første runde)
    @ObservationIgnored private var animerer: Bool = false
    @ObservationIgnored private var siste: EtasjeBilde?
    @ObservationIgnored private var kortId: String = ""
    @ObservationIgnored private var henterBesok: Bool = false
    @ObservationIgnored private var bytteNokkel: String = ""
    @ObservationIgnored private var hentetValg: Bool = false
    @ObservationIgnored private var sattNavn: String = ""
    /// Leiligheten er hentet fra serveren. Før det sendes ingenting dit, så gammelt innhold på telefonen aldri skriver over kontoen.
    @ObservationIgnored private var serverLest: Bool = false
    @ObservationIgnored private var henterServer: Bool = false
    @ObservationIgnored private var sistSendt: String = ""
    /// Hvor mange gaver og bytter serveren har ført på kontoen da Sekken sist ble lest (-1 = ikke lest). Sendes med når
    /// leiligheten lagres, så en telefon med gammel Sekk ikke lagrer over det nye.
    @ObservationIgnored private var rev: Int = -1
    @ObservationIgnored private var sistFig: String = ""
    @ObservationIgnored private var besokPid: String = ""
    @ObservationIgnored private var varselNr: Int = 0
    @ObservationIgnored private var festSist: String = ""
    /// Vertens leilighet slik den sist ble sendt til kjernen (gjester): gjøres bare om når den er endret
    @ObservationIgnored private var festRomKilde: JSONVerdi? = nil
    @ObservationIgnored private var festRomAny: Any? = nil
    @ObservationIgnored private var festRomV: String = ""
    @ObservationIgnored private var festSendt: String = ""
    @ObservationIgnored private var festKlokke: Timer?
    /// Hjemme sammen: leiligheten serveren har deg i ("" = ingen) – din egen eller en venns
    @ObservationIgnored private var hjemPid: String = ""
    @ObservationIgnored private var hjemEier: Bool = false
    @ObservationIgnored private var hjemNavn: String = ""
    /// Navnene på dem som er i leiligheten sammen med deg (adresse → navn)
    @ObservationIgnored private var hjemFolkNavn: [String: String] = [:]
    @ObservationIgnored private var hjemRom: [String: Any]? = nil
    @ObservationIgnored private var hjemRomNr: Int = -1
    @ObservationIgnored private var hjemPratNr: Int = -1
    /// Vennens leilighet som sa nei (ikke venner, låst dør eller fullt): det spørres ikke igjen i dette besøket
    @ObservationIgnored private var hjemNekt: String = ""
    @ObservationIgnored private var hjemKlokke: Timer?
    @ObservationIgnored private var hjemTeller: Int = 0
    /// Hvor mange svar på rad som ikke hadde noe nytt (ingen har gått, ingen har sagt noe)
    @ObservationIgnored private var hjemRolig: Int = 0
    @ObservationIgnored private var hjemSpor: Bool = false
    @ObservationIgnored private var hjemGen: Int = 0
    /// Scenen viser de andre (kjernen er i «fest» uten at det er en fest)
    @ObservationIgnored private var hjemFest: Bool = false
    /// Hvor mange andre som er i leiligheten sammen med deg akkurat nå, utenom fest
    var hjemAndre: Int = 0
    /// Det som er sagt i leiligheten du er i
    var hjemPrat: [PratMelding] = []
    /// Du skriver i rommet: tastaturet er oppe, og utkastet står i bobla over figuren din
    var skriver = false

    private init() {
        NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in self?.lagre(); self?.hjemPause() }
    }

    /// En flate er kommet på skjermen: den får siste bilde med en gang, og klokka starter hvis den sto
    func meld(_ flate: EtasjeFlate) {
        flater.add(flate)
        if let b = siste { flate.bilde = b }
        start()
    }

    func start() {
        if !hentetValg {
            hentetValg = true
            motor.kall("valg") { [weak self] tekst in
                guard let data = tekst.data(using: .utf8), let d = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }
                self?.fraser = d["fraser"] as? [String] ?? []
                let par: [[String]] = d["gester"] as? [[String]] ?? []
                self?.gester = par.compactMap { $0.count == 2 ? EtasjeValg(id: $0[0], navn: $0[1]) : nil }
            }
            hentFigur()
        }
        hentFraServer()
        if klokke == nil { planlegg(0.01) }
    }

    private func planlegg(_ etter: TimeInterval) {
        klokke?.invalidate()
        let t = Timer(timeInterval: etter, repeats: false) { [weak self] _ in self?.tikk() }
        RunLoop.main.add(t, forMode: .common)
        klokke = t
    }

    /// Klokka går bare så fort som det trengs – det er dette som holder telefonen kald: 30 bilder i sekundet mens noen
    /// går eller rører seg, 24 når noe går i løkka (dans, møbler som rører seg), 10 når noe annet endrer seg,
    /// 2 når bildet har vært helt likt en stund, og ingenting når rommet
    /// ikke er på skjermen. Et trykk (vekk) eller noe nytt i bildet setter farten opp igjen med en gang.
    private func tikk() {
        klokke = nil
        let alle: [EtasjeFlate] = flater.allObjects
        if !alle.contains(where: { $0.synlig }) {
            forrige = 0
            // Ligger en flate bak noe annet (en annen fane, et ark), ser vi etter igjen om litt. Er alle borte, stopper klokka helt.
            if alle.contains(where: { $0.window != nil }) { planlegg(0.6) }
            return
        }
        let naa: CFTimeInterval = CACurrentMediaTime()
        // Taket må være over et rolig steg (0,5 s), ellers går tida i kjernen saktere når alt står stille
        let ms: Double = forrige == 0 ? 33 : min(600, (naa - forrige) * 1000)
        let tatt: Bool = motor.steg(ms) { [weak self] b in
            guard let self else { return }
            if let b { self.likeBilder = 0; self.animerer = b.anim; self.ta(b) } else { self.likeBilder += 1 }
        }
        if tatt { forrige = naa }
        planlegg(naa < raskTil ? 1.0 / 30.0 : animerer && likeBilder < 5 ? 1.0 / 24.0 : likeBilder >= 5 ? 0.5 : 1.0 / 10.0)
    }

    /// Kjernens lyder → lydene appen har fra før (Lyd.swift). Bare egne, åpne handlinger og det alle i rommet ser.
    private static let lydnavn: [String: String] = [
        "kjop": "kaching", "sett": "kortlegg", "bytt": "bytt", "gave": "mynt", "klikk": "grip", "blip": "pop", "klirr": "slurk", "pling": "ding", "plask": "vann",
    ]

    private func ta(_ b: EtasjeBilde) {
        siste = b
        if b.rorer { raskTil = CACurrentMediaTime() + 0.5 }
        for flate in flater.allObjects { flate.bilde = b }
        if !b.lyder.isEmpty {
            let navn: [String] = b.lyder.compactMap { Self.lydnavn[$0] }
            if !navn.isEmpty { Task { @MainActor in for n in Set(navn) { Lyd.spill(n) } } }
        }
        if status != b.status { status = b.status }
        if tittel != b.tittel { tittel = b.tittel }
        if liker != b.liker { liker = b.liker }
        if likt != b.likt { likt = b.likt }
        if mitt != b.mitt { mitt = b.mitt }
        if gave != b.gave { gave = b.gave }
        if innred != b.innred { innred = b.innred }
        if saldo != b.saldo { saldo = b.saldo }
        if valgt != b.valgt { valgt = b.valgt }
        if prover != b.prover { prover = b.prover }
        if proveSum != b.proveSum { proveSum = b.proveSum }
        // Du gikk ut døra: da kommer lista over leiligheter å besøke
        if b.oppgang && !henterBesok && ark == nil { aapneBesok() }
        // Byttevinduet følger kjernen: åpner når et bytte starter, oppdateres når tilbudet endres, lukker når det er over
        if b.bytte != bytteNokkel {
            bytteNokkel = b.bytte
            if b.bytte.isEmpty {
                if ark == .bytte { ark = nil }
            } else {
                motor.kall("bytte") { [weak self] tekst in
                    guard let ny = EtasjeBytte(tekst) else { return }
                    self?.bytte = ny
                    self?.ark = .bytte
                }
            }
        }
        if b.kort != kortId {
            kortId = b.kort
            if b.kort.isEmpty {
                if ark == .kort && b.bytte.isEmpty { ark = nil }
            } else {
                hentKort(vis: true)
            }
        }
    }

    /// Et trykk skal synes med en gang, også når klokka gikk sakte
    private func vekk() {
        raskTil = CACurrentMediaTime() + 0.6
        likeBilder = 0
        if klokke != nil { planlegg(0.01) }
    }

    // MARK: Serveren – leiligheten hører til kontoen

    private func visVarsel(_ tekst: String) {
        varsel = tekst
        varselNr += 1
        let nr: Int = varselNr
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in
            if self?.varselNr == nr { self?.varsel = "" }
        }
    }

    private static func tekst(_ d: [String: Any]) -> String? {
        var ren: [String: Any] = d
        ren.removeValue(forKey: "status")
        guard JSONSerialization.isValidJSONObject(ren), let data = try? JSONSerialization.data(withJSONObject: ren) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Serveren eier saldoen, klesskapet og Sekken: det den sier, leses inn i kjernen
    private func lesInn(_ d: [String: Any]) {
        guard let tekst = Self.tekst(d) else { return }
        if let r = d["rev"] as? NSNumber { rev = r.intValue }
        if let pid = d["pid"] as? String, !pid.isEmpty { Task { @MainActor in Konto.delt.settKundenr(pid) } }
        besokPid = ""
        motor.kall("last", [tekst])
        hentFigur()
        vekk()
    }

    /// Henter leiligheten til kontoen. Uten kontakt brukes det som ligger på telefonen, og det prøves igjen neste gang.
    func hentFraServer() {
        if serverLest || henterServer { return }
        henterServer = true
        Task { @MainActor in
            defer { self.henterServer = false }
            guard Konto.delt.innlogget else { return }
            let d: [String: Any] = await Konto.delt.api("api/konto/leilighet")
            if d["feil"] != nil || d["v"] == nil { return }
            self.serverLest = true
            self.lesInn(d)
            Venner.delt.start()
            Trygg.delt.hent()
            self.hjemStart()
        }
    }

    /// En gave eller et bytte har endret Sekken på serveren: det som gjelder, leses inn (`d`, eller hentes på nytt).
    /// Er du i en fest eller på besøk, venter det – neste lagring blir da avvist som utdatert og leser inn det riktige.
    func oppfrisk(_ d: [String: Any]?) {
        guard !iFest, besokPid.isEmpty else { return }
        sistSendt = ""
        if let d, d["v"] != nil { lesInn(d) } else { serverLest = false; hentFraServer() }
    }

    /// Står leiligheten på skjermen akkurat nå?
    var noenSynlig: Bool { flater.allObjects.contains(where: { $0.synlig }) }

    /// Lagrer på telefonen og sender leiligheten til serveren. Den kontrollerer kjøpene og trekker vorskronene;
    /// sier den nei (ikke råd), leses det som gjelder inn igjen.
    func lagre() {
        motor.lagre { [weak self] tekst in self?.send(tekst) }
    }

    private func send(_ tekst: String) {
        if !serverLest || tekst == sistSendt { return }
        guard let data = tekst.data(using: .utf8), let kropp = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }
        Task { @MainActor in
            guard Konto.delt.innlogget else { return }
            var sendes: [String: Any] = kropp
            if self.rev >= 0 { sendes["rev"] = self.rev }
            let d: [String: Any] = await Konto.delt.api("api/konto/leilighet", post: sendes)
            if (d["ok"] as? NSNumber)?.boolValue == true {
                self.sistSendt = tekst
                // Sitter du i et rom, får de andre se den nye figuren, og verten sin nyinnredede leilighet og kjæledyret,
                // med en gang (serveren henter dem fra kontoen)
                let del: (Any?) -> String = { v in
                    let data: Data? = (v as? [String: Any]).flatMap { try? JSONSerialization.data(withJSONObject: $0, options: [.sortedKeys]) }
                    return data.map { String(decoding: $0, as: UTF8.self) } ?? ""
                }
                let dyr: String = (kropp["prof"] as? [String: Any])?["dyr"] as? String ?? ""
                let figNaa: String = del(kropp["fig"]) + "|" + del(kropp["rom"]) + "|" + dyr
                if figNaa != self.sistFig {
                    let forste: Bool = self.sistFig.isEmpty
                    self.sistFig = figNaa
                    if !forste && RomKlient.delt.kode.count == 5 { _ = try? await RomKlient.delt.gjor(["handling": "min-pynt"]) }
                    // Venner som er på besøk akkurat nå, får se den nye innredningen
                    if !forste && self.hjemEier && !self.hjemPid.isEmpty && self.hjemAndre > 0 {
                        let _: [String: Any] = await Konto.delt.api("api/hjem", post: ["hva": "ny", "pid": self.hjemPid])
                    }
                }
                return
            }
            guard let gjelder = d["leilighet"] as? [String: Any] else { return }   // ingen kontakt: prøves igjen ved neste lagring
            let feil: String = d["feil"] as? String ?? ""
            // Utdatert: en gave eller et bytte kom i mellomtiden. Da er det ikke noe galt – det riktige leses bare inn.
            if feil != "utdatert" { self.visVarsel(feil == "saldo" ? "Du har ikke nok vorskroner. Det du ikke hadde råd til, er tatt bort."
                           : feil == "laast" ? "Det kan ikke kjøpes. Leiligheten er satt tilbake."
                           : "Leiligheten kunne ikke lagres og er satt tilbake til sist lagret.") }
            self.lesInn(gjelder)
        }
    }

    // MARK: Besøk

    /// Lista over leiligheter å besøke kommer fra serveren: de som er i rommet (lobbyen) ditt, og noen å utforske
    func aapneBesok() {
        if henterBesok { return }
        henterBesok = true
        besokLaster = true
        motor.kall("besok")
        ark = .besok
        Task { @MainActor in
            let kode: String = RomKlient.delt.kode
            let d: [String: Any] = await Konto.delt.api("api/leilighet", sporring: kode.count == 5 ? ["rom": kode] : [:])
            self.henterBesok = false
            self.besokLaster = false
            self.besok = d["feil"] == nil ? EtasjeGruppe.fra(d) : []
            if let forste = self.besok.first(where: { !$0.rom.isEmpty }), !(self.besok.first(where: { $0.id == self.besokGruppe })?.rom.isEmpty == false) {
                self.besokGruppe = forste.id
            }
        }
    }

    /// Gå inn i en annens leilighet. Serveren teller besøket (ett per konto per dag).
    func gaaInn(_ pid: String) {
        Haptikk.trykk()
        ark = nil
        hjemUt()
        Task { @MainActor in
            let d: [String: Any] = await Konto.delt.api("api/leilighet", sporring: ["id": pid])
            guard d["feil"] == nil, let tekst = Self.tekst(d) else {
                self.visVarsel("Fikk ikke åpnet leiligheten. Prøv igjen.")
                return
            }
            self.besokPid = pid
            self.motor.kall("besokRom", [tekst])
            self.vekk()
        }
    }

    /// Lik leiligheten du er på besøk i. Tallet kommer fra serveren.
    func lik() {
        let pid: String = besokPid
        if pid.isEmpty { return }
        Haptikk.trykk()
        Task { @MainActor in
            let d: [String: Any] = await Konto.delt.api("api/leilighet", post: ["id": pid, "lik": true])
            guard d["feil"] == nil, let liker = (d["liker"] as? NSNumber)?.intValue, self.besokPid == pid else { return }
            self.motor.kall("settLik", [liker, (d["likt"] as? NSNumber)?.boolValue == true])
            self.vekk()
        }
    }

    /// Hjem til din egen leilighet
    func hjem() {
        ark = nil
        if !besokPid.isEmpty { hjemUt() }
        besokPid = ""
        motor.kall("hjem")
        vekk()
    }

    /// Den store skjermen lukkes: innredningen avsluttes, du går hjem, og alt lagres. Da viser Deg-fanen leiligheten din igjen.
    func forlat() {
        if innred { motor.kall("innred", [false]) }
        hjem()
        lagre()
    }

    // MARK: Festen

    /// Festen (lobbyen) foregår i vertens leilighet: alle i rommet er figurer der. De andre går dit serveren sier,
    /// og ruta du selv går til, sendes til de andre.
    @MainActor func fest(_ t: RomTilstand) {
        guard let jeg = t.meg, !jeg.isEmpty else { return }
        if hjemFest || !hjemPid.isEmpty { hjemUt() }   // en ekte fest går foran
        var folk: [[String: Any]] = []
        // De som har mistet linja til rommet, går ut av festen (du selv blir alltid stående)
        let borte: Set<String> = Set((t.raa["stua"]?["borte"]?.liste ?? []).compactMap { $0.tekst })
        for p in t.raa["spillere"]?.liste ?? [] {
            guard let id = p["id"]?.tekst, !id.isEmpty else { continue }
            if borte.contains(id) && id != jeg { continue }
            var rad: [String: Any] = ["id": id, "navn": p["navn"]?.tekst ?? "", "nokkel": p["figur"]?.tekst ?? id, "meg": id == jeg]
            if let f = p["fig"], f.objekt != nil { rad["fig"] = f.somAny }
            if let py = p["pynt"], py.objekt != nil { rad["pynt"] = py.somAny }
            if p["nett"]?.bool == true { rad["nett"] = true }   // med over nett: kloden ved hodet
            folk.append(rad)
        }
        let stua: JSONVerdi? = t.raa["stua"]
        var d: [String: Any] = ["vertErMeg": t.jegErVert, "vert": t.vert, "vertNavn": t.spiller(t.vert)?.navn ?? "", "folk": folk, "romV": t.kode]
        if let pos = stua?["lpos"], pos.objekt != nil { d["pos"] = pos.somAny }
        if !t.jegErVert, let rom = stua?["leil"], rom.objekt != nil {
            if rom != festRomKilde {
                festRomKilde = rom
                festRomAny = rom.somAny
                festRomV = String(FigurTegner.figTekst(rom).hashValue)
            }
            d["rom"] = festRomAny ?? rom.somAny
            d["romV"] = t.kode + "|" + festRomV
        }
        guard JSONSerialization.isValidJSONObject(d), let data = try? JSONSerialization.data(withJSONObject: d, options: [.sortedKeys]) else { return }
        let tekst: String = String(decoding: data, as: UTF8.self)
        if tekst == festSist { return }
        festSist = tekst
        if !iFest { iFest = true; festSendt = "" }
        motor.kall("fest", [tekst])
        vekk()
        if festKlokke == nil {
            let k = Timer(timeInterval: 1.5, repeats: true) { [weak self] _ in self?.meldMaal() }
            RunLoop.main.add(k, forMode: .common)
            festKlokke = k
        }
    }

    /// Det du holder på å skrive, står i bobla over figuren din (bare hos deg). nil = ferdig eller avbrutt.
    func skriv(_ tekst: String?) {
        if let tekst { motor.kall("skriv", [tekst]) } else { motor.kall("skrivSlutt") }
        vekk()
    }

    /// Figuren du peker på når dere er hjemme sammen: adressen deres, og leiligheten dere står i (i en fest er det plassen i rommet)
    func tryggHjem(_ id: String) -> TryggMaal? {
        guard hjemFest, !hjemPid.isEmpty, !id.isEmpty else { return nil }
        return TryggMaal(navn: hjemFolkNavn[id] ?? "", pid: id, hjem: hjemPid)
    }

    /// Fingeren ble holdt på en annen spillers figur (eller bobla deres): rapporter, blokker eller se profilen
    func holdtFigur(_ id: String, fra visning: UIView, punkt: CGPoint, profil: @escaping () -> Void) {
        Task { @MainActor in
            guard let m = Trygg.maal(figur: id, navn: "") else { return }
            TryggVis.meny(m, fra: visning, punkt: punkt, profil: profil)
        }
    }

    /// Noen i festen sier noe: boble over figuren deres
    func festSi(_ id: String, _ tekst: String, erMeg: Bool) {
        guard iFest else { return }
        motor.kall("festSi", [id, tekst, erMeg])
        vekk()
    }

    /// Leken stiller figurene opp i rommet: «rundt» (Pekeleken: [[den det gjelder, de som går bort …]])
    /// eller «sider» (Jeg har aldri: [[venstre gruppe], [høyre gruppe]]). Se festStill i kjernen.
    func festStill(_ type: String, _ grupper: [[String]]) {
        guard iFest, let d = try? JSONSerialization.data(withJSONObject: grupper),
              let tekst = String(data: d, encoding: .utf8) else { return }
        motor.kall("festStill", [type, tekst])
        vekk()
    }

    /// Festen er over for deg (du gikk, eller rommet er borte): hjem til din egen leilighet, alene
    func festSlutt() {
        guard iFest, !hjemFest else { return }
        iFest = false
        festSist = ""
        festSendt = ""
        festKlokke?.invalidate()
        festKlokke = nil
        motor.kall("festSlutt")
        vekk()
    }

    /// Ruta du står på eller er på vei til, sendes til de andre når den endrer seg
    private func meldMaal() {
        guard iFest, flater.allObjects.contains(where: { $0.synlig }) else { return }
        // true: står du stille, kommer retningen med som tredje tall, så de andre ser at du snudde deg
        motor.kall("festMaal", [true]) { [weak self] tekst in
            guard let hva = self, hva.iFest, !tekst.isEmpty, tekst != hva.festSendt,
                  let data = tekst.data(using: .utf8), let p = (try? JSONSerialization.jsonObject(with: data)) as? [NSNumber], p.count >= 2 else { return }
            hva.festSendt = tekst
            if hva.hjemFest {
                let pid: String = hva.hjemPid
                if pid.isEmpty { return }
                let kropp: [String: Any] = ["hva": "gaa", "pid": pid, "x": p[0].intValue, "y": p[1].intValue]
                hva.hjemRolig = 0
                Task { @MainActor in let _: [String: Any] = await Konto.delt.api("api/hjem", post: kropp) }
                return
            }
            // lett: svaret er bare skrittet, ikke hele rommet
            var h: [String: Any] = ["handling": "leil-gaa", "lett": true, "x": p[0].intValue, "y": p[1].intValue]
            if p.count > 2 { h["r"] = p[2].intValue }
            // Kom ikke plassen fram, sendes den på nytt ved neste runde – ellers står du feil hos dem som blir med senere
            Task { @MainActor [weak self] in
                do { _ = try await RomKlient.delt.gjor(h) } catch { if self?.festSendt == tekst { self?.festSendt = "" } }
            }
        }
    }

    // MARK: Hjemme sammen (utenom fest)

    /// Venner kan være i samme leilighet uten at det er fest: eieren og eierens venner ser hverandre gå, og det som
    /// blir sagt står som bobler. Serveren holder styr på hvem som er inne; telefonen melder seg jevnlig mens
    /// leiligheten står på skjermen – sjeldnere når du er alene, og sjeldnere når ingen har rørt seg på en stund.
    func hjemStart() {
        if hjemKlokke != nil { return }
        let k = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.hjemTikk() }
        }
        RunLoop.main.add(k, forMode: .common)
        hjemKlokke = k
        Task { @MainActor in await self.hjemTikk() }
    }

    @MainActor private func hjemTikk() async {
        hjemTeller += 1
        guard !hjemSpor, Konto.delt.innlogget, serverLest else { return }
        if iFest && !hjemFest { return }
        guard noenSynlig, UIApplication.shared.applicationState == .active else { return }
        let hos: String = besokPid
        let gen: Int = hjemGen
        if hjemPid.isEmpty {
            if !hos.isEmpty && hos == hjemNekt { return }
            var kropp: [String: Any] = ["hva": "inn"]
            if !hos.isEmpty { kropp["pid"] = hos }
            hjemSpor = true
            let d: [String: Any] = await Konto.delt.api("api/hjem", post: kropp)
            hjemSpor = false
            let pid: String = d["pid"] as? String ?? ""
            if gen != hjemGen || besokPid != hos || (iFest && !hjemFest) {
                // Du gikk videre mens svaret var på vei
                if !pid.isEmpty { let _: [String: Any] = await Konto.delt.api("api/hjem", post: ["hva": "ut", "pid": pid]) }
                return
            }
            if let f = d["feil"] as? String {
                if !hos.isEmpty && ["ikke-venn", "last", "fullt", "finnes-ikke"].contains(f) { hjemNekt = hos }
                return
            }
            if pid.isEmpty { return }
            hjemPid = pid
            hjemEier = (d["erEier"] as? NSNumber)?.boolValue == true
            hjemNavn = d["navn"] as? String ?? ""
            hjemRom = d["rom"] as? [String: Any]
            hjemRomNr = (d["romNr"] as? NSNumber)?.intValue ?? 0
            hjemLes(d)
            return
        }
        // Alene: det holder å si fra av og til
        if hjemAndre == 0 && hjemTeller % (hjemEier ? 7 : 3) != 0 { return }
        // Med andre i rommet: hvert 2. sekund mens noe skjer. Etter ti rolige sekunder holder det med hvert 6.,
        // til noen går eller sier noe – da er farten oppe igjen med en gang.
        if hjemAndre > 0 && hjemRolig >= 5 && hjemTeller % 3 != 0 { return }
        hjemSpor = true
        let d: [String: Any] = await Konto.delt.api("api/hjem", post: ["hva": "puls", "pid": hjemPid])
        hjemSpor = false
        if gen != hjemGen || hjemPid.isEmpty { return }
        if let f = d["feil"] as? String {
            if f == "ute" { hjemPid = "" }   // serveren har glemt deg (lenge i bakgrunnen): neste runde kommer du inn igjen
            return
        }
        // Eieren har innredet: gjesten henter rommet på nytt
        if !hjemEier, let nr = (d["romNr"] as? NSNumber)?.intValue, nr != hjemRomNr { hjemPid = ""; return }
        if hjemLes(d) { hjemRolig = 0 } else { hjemRolig += 1 }
    }

    /// Det serveren sier om leiligheten du er i: hvem som er her, hvor de står, og hva som er sagt
    /// Svarer om noe var nytt: noen kom, gikk, flyttet seg eller sa noe.
    @discardableResult
    @MainActor private func hjemLes(_ d: [String: Any]) -> Bool {
        var nytt: Bool = false
        let raa: [[String: Any]] = d["folk"] as? [[String: Any]] ?? []
        var folk: [[String: Any]] = []
        var minId: String = ""
        for p in raa {
            guard let id = p["id"] as? String, !id.isEmpty else { continue }
            let meg: Bool = (p["meg"] as? NSNumber)?.boolValue == true
            if meg { minId = id }
            var rad: [String: Any] = ["id": id, "navn": p["navn"] as? String ?? "", "nokkel": id, "meg": meg]
            hjemFolkNavn[id] = p["navn"] as? String ?? ""
            if let f = p["fig"] as? [String: Any] { rad["fig"] = f }
            folk.append(rad)
        }
        let andre: Int = folk.count - (minId.isEmpty ? 0 : 1)
        if hjemAndre != andre { hjemAndre = andre; nytt = true }

        var liste: [PratMelding] = []
        var bobler: [(String, String)] = []
        var siste: Int = max(hjemPratNr, 0)
        for p in d["prat"] as? [[String: Any]] ?? [] {
            guard let nr = (p["nr"] as? NSNumber)?.intValue, let t = p["t"] as? String else { continue }
            let fra: String = p["fra"] as? String ?? ""
            // Blokkerte synes ikke i praten
            if fra != minId && Trygg.delt.erSkjult(pid: fra) { siste = max(siste, nr); continue }
            if fra != minId { Trygg.delt.husk(fra, nr: nr, tekst: t) }
            liste.append(PratMelding(id: nr, navn: p["navn"] as? String ?? "", tekst: t, meg: fra == minId))
            if hjemPratNr >= 0 && nr > hjemPratNr && fra != minId { bobler.append((fra, t)) }
            siste = max(siste, nr)
        }
        hjemPratNr = siste
        if liste != hjemPrat { hjemPrat = liste; nytt = true }

        if andre <= 0 {
            // Alene igjen: eieren får leiligheten sin som vanlig. En gjest blir stående der han er.
            if hjemEier { hjemFestAv() }
            return nytt
        }
        var scene: [String: Any] = ["vertErMeg": hjemEier, "vert": hjemPid, "vertNavn": hjemNavn, "folk": folk,
                                    "pos": d["pos"] as? [String: Any] ?? [:], "romV": "hjem|" + hjemPid + "|" + String(hjemRomNr)]
        if !hjemEier, let rom = hjemRom { scene["rom"] = rom }
        guard JSONSerialization.isValidJSONObject(scene), let data = try? JSONSerialization.data(withJSONObject: scene, options: [.sortedKeys]) else { return nytt }
        let tekst: String = String(decoding: data, as: UTF8.self)
        if tekst != festSist {
            festSist = tekst
            nytt = true
            if !hjemFest { hjemFest = true; iFest = true; festSendt = "" }
            motor.kall("fest", [tekst])
            vekk()
        }
        if festKlokke == nil {
            let k = Timer(timeInterval: 1.5, repeats: true) { [weak self] _ in self?.meldMaal() }
            RunLoop.main.add(k, forMode: .common)
            festKlokke = k
        }
        for b in bobler { motor.kall("festSi", [b.0, b.1, false]) }
        if !bobler.isEmpty { vekk() }
        return nytt
    }

    /// Si noe til de som er i leiligheten: boble over figuren din, og meldingen går til de andre
    func hjemSi(_ t: String) {
        let pid: String = hjemPid
        if pid.isEmpty { return }
        hjemRolig = 0
        if hjemFest { motor.kall("festSi", ["", t, true]); vekk() }
        Task { @MainActor in
            let d: [String: Any] = await Konto.delt.api("api/hjem", post: ["hva": "si", "pid": pid, "tekst": t])
            if d["feil"] == nil { if self.hjemPid == pid { self.hjemLes(d) } }
            else if let m = d["melding"] as? String, !m.isEmpty { self.visVarsel(m) }
        }
    }

    /// Scenen tilbake til vanlig (uten de andre). Serveren har deg fortsatt inne.
    private func hjemFestAv() {
        guard hjemFest else { return }
        hjemFest = false
        iFest = false
        festSist = ""
        festSendt = ""
        festKlokke?.invalidate()
        festKlokke = nil
        motor.kall("festSlutt")
        vekk()
    }

    /// Du går fra leiligheten du er i (hjem, på besøk et annet sted, eller inn i en fest)
    private func hjemUt() {
        let pid: String = hjemPid
        hjemGen += 1
        hjemFestAv()
        hjemPid = ""
        hjemEier = false
        hjemRom = nil
        hjemRomNr = -1
        hjemPratNr = -1
        hjemNekt = ""
        hjemRolig = 0
        if hjemAndre != 0 { hjemAndre = 0 }
        if !hjemPrat.isEmpty { hjemPrat = [] }
        if skriver { skriver = false }
        if !pid.isEmpty { Task { @MainActor in let _: [String: Any] = await Konto.delt.api("api/hjem", post: ["hva": "ut", "pid": pid]) } }
    }

    /// Appen legges bort: de andre ser at du gikk. Du kommer inn igjen av deg selv når appen åpnes.
    private func hjemPause() {
        let pid: String = hjemPid
        if pid.isEmpty { return }
        hjemPid = ""
        Task { @MainActor in let _: [String: Any] = await Konto.delt.api("api/hjem", post: ["hva": "ut", "pid": pid]) }
    }

    // MARK: Garderoben

    func aapneGarderobe() {
        Haptikk.valg()
        hentGarderobe(fane: gard?.fane ?? "haar", valg: nil) { [weak self] in self?.ark = .garderobe }
    }

    /// Henter garderoben (etter et trykk, hvis `valg` er satt). Kan også brukes uten at leiligheten er åpen.
    func hentGarderobe(fane: String? = nil, valg: [String: Any]? = nil, ferdig: (() -> Void)? = nil) {
        motor.garderobe(fane: fane ?? gard?.fane ?? "haar", valg: valg) { [weak self] g in
            self?.gard = g
            self?.saldo = g.saldo
            ferdig?()
        }
        vekk()
    }

    /// Garderoben lukkes: det du prøvde uten å kjøpe, tas av igjen, og figuren lagres
    func gardFerdig() {
        motor.kall("gardFerdig")
        hentFigur()
        lagre()
        vekk()
    }

    /// Navnet ditt, slik det står over figuren
    func settNavn(_ navn: String) {
        if navn == sattNavn { return }
        // En annen konto på samme telefon: da hentes den kontoens leilighet
        if !sattNavn.isEmpty { serverLest = false; sistSendt = "" }
        sattNavn = navn
        hentFraServer()
        motor.kall("navn", [navn])
        vekk()
    }

    func hentFigur() {
        motor.figur { [weak self] bilde in self?.figur = bilde }
    }

    private func hentKort(vis: Bool) {
        motor.kall("kort") { [weak self] tekst in
            guard let ny = EtasjeKort(tekst) else { return }
            self?.kort = ny
            if vis { self?.ark = .kort }
        }
    }

    /// Arket ble dratt ned av spilleren: da skal kjernen også lukke det som sto oppe
    func arkLukket() {
        lagre()
        if ark != .kort && !kortId.isEmpty && bytteNokkel.isEmpty { motor.kall("kortValg", ["lukk"]) }
        if ark != .bytte && !bytteNokkel.isEmpty { motor.kall("klikk", ["bytte", ["b": "avbryt"]]) }
    }

    func aapneProfil() {
        Haptikk.valg()
        motor.kall("profil") { [weak self] tekst in
            guard let ny = EtasjeProfil(tekst) else { return }
            self?.profil = ny
            self?.ark = .profil
        }
        friskFrem()
    }

    /// Nivå, merker og titler regnes ut på serveren (den teller leker, seire og kvelder). Leses på nytt når profilen
    /// åpnes, så det du nettopp har spilt, er med.
    private func friskFrem() {
        Task { @MainActor in
            guard Konto.delt.innlogget else { return }
            let d: [String: Any] = await Konto.delt.api("api/konto/leilighet")
            guard d["feil"] == nil, let f = d["frem"] as? [String: Any], JSONSerialization.isValidJSONObject(f),
                  let data = try? JSONSerialization.data(withJSONObject: f) else { return }
            self.motor.kall("frem", [String(decoding: data, as: UTF8.self)])
            self.motor.kall("profil") { [weak self] tekst in
                if let ny = EtasjeProfil(tekst), self?.ark == .profil { self?.profil = ny }
            }
        }
    }

    func profilValg(_ data: [String: String]) {
        Haptikk.valg()
        motor.kall("klikk", ["profil", data])
        vekk()
        motor.kall("profil") { [weak self] tekst in
            if let ny = EtasjeProfil(tekst) { self?.profil = ny }
        }
    }

    func bytteValg(_ data: [String: String]) {
        Haptikk.trykk()
        motor.kall("klikk", ["bytte", data])
    }

    func giGave(_ id: String) {
        Haptikk.melding(.success)
        motor.kall("klikk", ["fkort", ["gi": id]])
    }

    func trykk(_ p: CGPoint, _ merke: String) {
        Haptikk.trykk()
        motor.kall("trykk", [Double(p.x), Double(p.y), merke])
        vekk()
        if innred { hentKatalog() }
        if iFest { meldMaal() }
    }

    /// Fingeren holdes på rommet: alle navnene vises til den slippes
    func alleNavn(_ paa: Bool) {
        if paa { Haptikk.valg() }
        motor.kall("alleNavn", [paa])
        vekk()
    }

    // MARK: Innredning

    func settInnred(_ paa: Bool) {
        Haptikk.valg()
        motor.kall("innred", [paa])
        vekk()
        if paa { hentKatalog() } else { lagre() }
    }

    /// Henter katalogen på nytt. Kjernen svarer i rekkefølge, så dette kan trygt kalles rett etter et trykk.
    func hentKatalog(fane: String? = nil, stil: String? = nil) {
        motor.kall("katalog", [fane ?? katalog.fane, stil ?? katalog.stil, sok]) { [weak self] tekst in self?.katalog = EtasjeKatalog(tekst) }
    }

    /// Et trykk i katalogen («butikk»), på det valgte møbelet («valgt») eller på prøvelinja («prove»)
    func innredValg(_ hvor: String, _ data: [String: String]) {
        Haptikk.trykk()
        motor.kall("klikk", [hvor, data])
        vekk()
        hentKatalog()
    }

    func trengerMini(_ id: String) {
        if minier[id] != nil || bestilt.contains(id) { return }
        bestilt.insert(id)
        motor.mini(id) { [weak self] bilde in
            if let bilde = bilde { self?.minier[id] = bilde }
        }
    }
    func si(_ i: Int) { Haptikk.valg(); motor.kall("klikk", ["prat", ["si": String(i)]]); vekk() }
    func gjor(_ id: String) { Haptikk.valg(); motor.kall("klikk", ["prat", ["gjor": id]]); vekk() }
    func aapneGave() { Haptikk.melding(.success); motor.kall("klikk", ["gave", ["aapne": "1"]]) }
    func kortValg(_ h: String) {
        motor.kall("kortValg", [h])
        if h == "venn" { hentKort(vis: false) }
    }
}

// MARK: - Flata rommet tegnes på

/// Rommet vises som ferdige bilder i hvert sitt lag. Skjermkortet setter dem sammen, og et lag røres bare når tingen
/// har flyttet seg eller ser annerledes ut. Før ble hele skjermen tegnet på nytt 30 ganger i sekundet – det var det som
/// gjorde telefonen varm.
final class EtasjeFlate: UIView {
    var bilde: EtasjeBilde? { didSet { oppdater() } }
    var trykk: ((CGPoint, String) -> Void)?
    weak var styring: EtasjeStyring?

    private let rot = CALayer()
    private let veggLag = CALayer()
    private let gulvLag = CALayer()
    private let merkeLag = CALayer()
    private let tingLag = CALayer()
    private let skiltLag = CALayer()
    private var lag: [CALayer] = []
    private var vist: [Int] = []
    private var vistVb: CGSize = .zero
    private var vistFlate: CGSize = .zero
    /// Zoom (1 = hele rommet, opptil 3) og hvor langt bildet er dratt, i skjermpunkter. Store rom (opptil 16 × 16) blir
    /// små på telefonen: klyp for å zoome inn, dra for å se deg rundt. Zoomet inn følger bildet figuren din til du drar
    /// selv – trykker du for å gå, følger det igjen. TV-en viser alltid hele leiligheten.
    private var zoom: CGFloat = 1
    private var forskyv: CGPoint = .zero
    private var folg: Bool = true
    private var vistZoom: CGFloat = 1
    private var vistForskyv: CGPoint = .zero
    private static let maksZoom: CGFloat = 3

    init(trykkbar: Bool) {
        super.init(frame: .zero)
        isOpaque = false
        backgroundColor = .clear
        clipsToBounds = true
        rot.anchorPoint = .zero
        layer.addSublayer(rot)
        for l in [veggLag, gulvLag, merkeLag, tingLag, skiltLag] {
            l.anchorPoint = .zero
            rot.addSublayer(l)
        }
        if trykkbar {
            addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(trykket(_:))))
            // Holder du fingeren på rommet, står alle navnene til du slipper
            let hold = UILongPressGestureRecognizer(target: self, action: #selector(holdt(_:)))
            hold.minimumPressDuration = 0.38
            hold.cancelsTouchesInView = false
            addGestureRecognizer(hold)
            addGestureRecognizer(UIPinchGestureRecognizer(target: self, action: #selector(klypt(_:))))
            let dra = UIPanGestureRecognizer(target: self, action: #selector(dratt(_:)))
            dra.maximumNumberOfTouches = 2
            addGestureRecognizer(dra)
            isAccessibilityElement = true
            accessibilityIdentifier = "etasje-flate"
        } else {
            isUserInteractionEnabled = false
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) brukes ikke") }

    /// På skjermen akkurat nå? Ligger flata i en skjult fane eller bak et ark, går ikke klokka.
    var synlig: Bool {
        guard let vindu = window, !vindu.isHidden, bounds.width > 1 else { return false }
        var v: UIView? = self
        while let denne = v {
            if denne.isHidden || denne.alpha < 0.01 { return false }
            v = denne.superview
        }
        return true
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { styring?.meld(self) }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.size != vistFlate { oppdater() }
    }

    /// Rommet fyller flata så godt det går: skala og hvor øvre venstre hjørne havner
    private func maal(_ vb: CGSize) -> (s: CGFloat, dx: CGFloat, dy: CGFloat) {
        // Kjernen legger 40 tomme punkter på hver side av gulvet og 30 under: det meste av det skjæres bort her
        let kx: CGFloat = min(30, vb.width * 0.06)
        let kb: CGFloat = min(16, vb.height * 0.04)
        let w: CGFloat = max(1, vb.width - 2 * kx)
        let h: CGFloat = max(1, vb.height - kb)
        let s: CGFloat = max(0.01, min(bounds.width / w, bounds.height / h))
        // Zoomet rundt midten av flata, så dratt
        let cx: CGFloat = bounds.midX, cy: CGFloat = bounds.midY
        let dx: CGFloat = (bounds.width - w * s) / 2 - kx * s, dy: CGFloat = (bounds.height - h * s) / 2
        return (s * zoom, cx + (dx - cx) * zoom + forskyv.x, cy + (dy - cy) * zoom + forskyv.y)
    }

    /// Hvor langt bildet kan dras ved denne zoomen: kantene på rommet blir aldri dratt inn forbi kanten av flata
    private func innenfor(_ f: CGPoint) -> CGPoint {
        let mx: CGFloat = (zoom - 1) * bounds.width / 2, my: CGFloat = (zoom - 1) * bounds.height / 2
        return CGPoint(x: min(mx, max(-mx, f.x)), y: min(my, max(-my, f.y)))
    }

    /// Zoomet inn: dra bildet mykt mot figuren din (et skritt per bilde), så den holder seg nær midten
    private func folgFiguren(_ b: EtasjeBilde) {
        guard folg, zoom > 1.01, !b.innred, let me = b.meg else { return }
        let gml = forskyv
        forskyv = .zero
        let m = maal(b.vb)
        let mal: CGPoint = innenfor(CGPoint(x: bounds.midX - (me.x * m.s + m.dx), y: bounds.midY - ((me.y - 40) * m.s + m.dy)))
        let ny = CGPoint(x: gml.x + (mal.x - gml.x) * 0.25, y: gml.y + (mal.y - gml.y) * 0.25)
        forskyv = abs(ny.x - mal.x) < 0.5 && abs(ny.y - mal.y) < 0.5 ? mal : ny
    }

    @objc private func klypt(_ g: UIPinchGestureRecognizer) {
        guard let b = bilde else { return }
        if g.state == .began || g.state == .changed {
            // Punktet under fingrene blir liggende under fingrene
            let l: CGPoint = g.location(in: self)
            let m0 = maal(b.vb)
            let p = CGPoint(x: (l.x - m0.dx) / m0.s, y: (l.y - m0.dy) / m0.s)
            zoom = min(Self.maksZoom, max(1, zoom * g.scale))
            g.scale = 1
            let m1 = maal(b.vb)
            forskyv = innenfor(CGPoint(x: forskyv.x + l.x - (p.x * m1.s + m1.dx), y: forskyv.y + l.y - (p.y * m1.s + m1.dy)))
            if zoom <= 1.01 { zoom = 1; forskyv = .zero; folg = true }
            oppdater()
        }
    }

    /// Å dra gjør bare noe når rommet er zoomet inn – ellers får siden rundt (rulling, ark) fingeren
    override func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        if g is UIPanGestureRecognizer { return zoom > 1.01 }
        return super.gestureRecognizerShouldBegin(g)
    }

    @objc private func dratt(_ g: UIPanGestureRecognizer) {
        guard zoom > 1.01 else { return }
        let t: CGPoint = g.translation(in: self)
        g.setTranslation(.zero, in: self)
        folg = false
        forskyv = innenfor(CGPoint(x: forskyv.x + t.x, y: forskyv.y + t.y))
        oppdater()
    }

    private func sett(_ l: CALayer, _ bilde: UIImage?, _ rute: CGRect) {
        let nytt: CGImage? = bilde?.cgImage
        let gammelt: AnyObject? = l.contents.map { $0 as AnyObject }
        if gammelt !== nytt { l.contents = nytt }
        if l.frame != rute { l.frame = rute }
    }

    private func oppdater() {
        guard let b = bilde, bounds.width > 1 else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        folgFiguren(b)
        if b.vb != vistVb || bounds.size != vistFlate || zoom != vistZoom || forskyv != vistForskyv {
            vistVb = b.vb
            vistFlate = bounds.size
            vistZoom = zoom
            vistForskyv = forskyv
            let m = maal(b.vb)
            rot.setAffineTransform(.identity)
            rot.bounds = CGRect(origin: .zero, size: b.vb)
            rot.position = CGPoint(x: m.dx, y: m.dy)
            rot.setAffineTransform(CGAffineTransform(scaleX: m.s, y: m.s))
        }
        let helt = CGRect(origin: .zero, size: b.vb)
        sett(veggLag, b.statisk, helt)
        sett(gulvLag, b.flatt, helt)
        sett(merkeLag, b.merke?.bilde, b.merke?.rute ?? .zero)
        sett(skiltLag, b.skilt?.bilde, b.skilt?.rute ?? .zero)
        while lag.count < b.deler.count {
            let l = CALayer()
            l.anchorPoint = .zero
            tingLag.addSublayer(l)
            lag.append(l)
            vist.append(-1)
        }
        // Samme bilde kan ha flyttet seg (figurer og dyr tegnes uten plassen): da flyttes bare laget
        for (i, d) in b.deler.enumerated() where vist[i] != d.id || lag[i].frame != d.rute {
            if vist[i] == -1 { lag[i].isHidden = false }
            vist[i] = d.id
            sett(lag[i], d.bilde, d.rute)
        }
        if b.deler.count < lag.count {
            for i in b.deler.count..<lag.count where vist[i] != -1 {
                vist[i] = -1
                lag[i].isHidden = true
                lag[i].contents = nil
            }
        }
        CATransaction.commit()
    }

    @objc private func trykket(_ g: UITapGestureRecognizer) {
        guard let b = bilde else { return }
        _ = b
        let (p, merke) = merkeVed(g.location(in: self))
        // Du trykker for å gå (eller innreder): bildet følger figuren din igjen
        folg = true
        trykk?(p, merke)
    }

    /// Det som ligger under fingeren: «i:3», «f:p:ida», «meg» … (tomt = gulvet)
    private func merkeVed(_ q: CGPoint) -> (CGPoint, String) {
        guard let b = bilde else { return (.zero, "") }
        let m = maal(b.vb)
        let p = CGPoint(x: (q.x - m.dx) / m.s, y: (q.y - m.dy) / m.s)
        for d in b.deler.reversed() where !d.merke.isEmpty {
            if d.rute.contains(p) && d.liste.treffer(CGPoint(x: p.x - d.flytt.x, y: p.y - d.flytt.y)) { return (p, d.merke) }
        }
        return (p, "")
    }

    @objc private func holdt(_ g: UILongPressGestureRecognizer) {
        // Holder du på en annen spiller, kommer menyen deres. Ellers vises alle navnene.
        if g.state == .began {
            let q: CGPoint = g.location(in: self)
            let (p, merke) = merkeVed(q)
            if merke.hasPrefix("f:p:") {
                styring?.holdtFigur(String(merke.dropFirst(4)), fra: self, punkt: q) { [weak self] in self?.trykk?(p, merke) }
                return
            }
        }
        switch g.state {
        case .began: styring?.alleNavn(true)
        case .ended, .cancelled, .failed: styring?.alleNavn(false)
        default: break
        }
    }
}

/// Rommet som en SwiftUI-visning. `trykkbar` er av på Deg-fanen, der hele kortet er én knapp.
struct EtasjeFlateVisning: UIViewRepresentable {
    let s: EtasjeStyring
    var trykkbar: Bool = true

    func makeUIView(context: Context) -> EtasjeFlate {
        let v = EtasjeFlate(trykkbar: trykkbar)
        v.styring = s
        v.trykk = { [weak s] p, merke in s?.trykk(p, merke) }
        s.meld(v)
        return v
    }

    func updateUIView(_ v: EtasjeFlate, context: Context) {}
}

// MARK: - Skjermen

/// Arkene som hører til leiligheten (besøkslista, profilkort, bytte, profilen din, garderoben). Festes på skjermen som viser den.
/// To skjermer viser samme leilighet (forsiden og den store skjermen fra Deg). Bare den som eier arkene akkurat nå, viser dem.
struct EtasjeArkFeste: ViewModifier {
    let eier: String

    func body(content: Content) -> some View {
        let s: EtasjeStyring = EtasjeStyring.felles
        let mitt: Bool = s.arkEier == eier
        let naa: EtasjeArk? = mitt ? s.ark : nil
        let valgt = Binding<EtasjeArk?>(get: { naa }, set: { ny in if EtasjeStyring.felles.arkEier == eier { EtasjeStyring.felles.ark = ny } })
        return content.sheet(item: valgt, onDismiss: { if EtasjeStyring.felles.arkEier == eier { EtasjeStyring.felles.arkLukket() } }) { a in
            EtasjeSkjerm(lukk: {}).arkInnhold(a).presentationDetents(a == .besok || a == .kort ? [.medium, .large] : [.large])
        }
    }
}

struct EtasjeSkjerm: View {
    private let styring = EtasjeStyring.felles
    let lukk: () -> Void
    /// Innfelt på forsiden (innredning rett på hjem): ingen lukkeknapp og ingen egne ark – forsiden eier dem
    var innfelt: Bool = false

    var body: some View {
        if innfelt {
            flate
        } else {
            flate.modifier(EtasjeArkFeste(eier: "etasje"))
                .onAppear { styring.arkEier = "etasje" }
                .onDisappear { if styring.arkEier == "etasje" { styring.arkEier = "hjem" } }
        }
    }

    private var flate: some View {
        VStack(spacing: 0) {
            topp
            EtasjeFlateVisning(s: styring).frame(maxWidth: .infinity, maxHeight: styring.innred ? 300 : .infinity)
            if styring.innred { innredPanel }
            else if styring.skriver { SkriveLinje(paa: Binding(get: { styring.skriver }, set: { styring.skriver = $0 })) { styring.hjemSi($0) } }
            else { bunn }
        }
        .background(Tema.papir.ignoresSafeArea())
        .foregroundColor(Tema.blekk)
        .onAppear { styring.start() }
    }

    @ViewBuilder
    func arkInnhold(_ a: EtasjeArk) -> some View {
        switch a {
        case .besok:
            besoksark
        case .kort:
            if let k = styring.kort { EtasjeKortArk(k: k, styring: styring) }
        case .bytte:
            if let b = styring.bytte { byttevindu(b) }
        case .profil:
            if let p = styring.profil { EtasjeProfilArk(p: p, styring: styring) }
        case .garderobe:
            EtasjeGarderobeArk(styring: styring, lukk: { styring.ark = nil })
        }
    }

    private func toppknapp(_ tekst: String, farge: Color, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(tekst).font(.archivo(15, vekt: 800)).lineLimit(1)
                .foregroundColor(farge == Tema.kort ? Tema.blekk : Tema.morkBlekk)
                .padding(.horizontal, 12).frame(height: 36)
                .background(Capsule().fill(farge))
                .overlay(Capsule().stroke(Tema.blekk, lineWidth: 2))
        }
        .buttonStyle(.plain).accessibilityIdentifier(id)
    }

    private var topp: some View {
        HStack(spacing: 8) {
            Text(innfelt ? "Innred" : styring.tittel).font(.archivo(innfelt ? 26 : 18, vekt: 900)).lineLimit(1).minimumScaleFactor(0.55)
            Spacer(minLength: 6)
            if styring.innred {
                saldoMerke
                toppknapp("Ferdig", farge: Tema.mint, id: "etasje-innred") { styring.settInnred(false) }
            } else {
                if styring.mitt {
                    toppknapp("Besøk", farge: Tema.kort, id: "etasje-besok") { Haptikk.valg(); styring.aapneBesok() }
                } else {
                    toppknapp("Hjem", farge: Tema.mint, id: "etasje-hjem") { Haptikk.valg(); styring.hjem() }
                    toppknapp("♥ \(styring.liker)", farge: styring.likt ? Tema.rosa : Tema.kort, id: "etasje-lik", action: styring.lik)
                }
                toppknapp("Innred", farge: Tema.gul, id: "etasje-innred") { styring.settInnred(true) }
            }
            if !innfelt {
                Button(action: { styring.forlat(); lukk() }) {
                    Image(systemName: "xmark").font(.system(size: 15, weight: .black))
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Tema.kort))
                        .overlay(Circle().stroke(Tema.blekk, lineWidth: 2))
                }
                .buttonStyle(.plain).accessibilityIdentifier("etasje-lukk")
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }

    private var bunn: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !styring.gave.isEmpty { gaverad }
            if !styring.varsel.isEmpty {
                Text(styring.varsel).font(.archivo(13, vekt: 800)).foregroundColor(Tema.morkBlekk)
                    .padding(.horizontal, 12).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Tema.rosa))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Tema.blekk, lineWidth: 2))
                    .padding(.horizontal, 16)
            }
            Text(styring.status).font(.archivo(13, vekt: 700)).opacity(0.75)
                .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    brikke("Profil", fylt: true, action: styring.aapneProfil)
                    brikke("Garderobe", fylt: true, action: styring.aapneGarderobe)
                    if styring.hjemAndre > 0 { brikke("Si noe", fylt: true) { Haptikk.valg(); styring.skriver = true } }
                    if !styring.mitt { brikke("Besøk flere", fylt: false) { Haptikk.valg(); styring.aapneBesok() } }
                    ForEach(Array(styring.fraser.enumerated()), id: \.offset) { par in
                        brikke(par.element, fylt: false) { styring.si(par.offset) }
                    }
                    ForEach(styring.gester) { g in
                        brikke(g.navn, fylt: true) { styring.gjor(g.id) }
                    }
                }
                .padding(.horizontal, 16)
            }
        }
        .padding(.top, 8).padding(.bottom, 10)
    }

    // MARK: Innredning

    private var saldoMerke: some View {
        HStack(spacing: 5) {
            Text("V").font(.archivo(12, vekt: 900)).foregroundColor(Tema.morkBlekk)
                .frame(width: 20, height: 20).background(Circle().fill(Tema.gul)).overlay(Circle().stroke(Tema.blekk, lineWidth: 1.5))
            Text("\(styring.saldo)").font(.archivo(15, vekt: 800))
        }
        .accessibilityLabel("\(styring.saldo) vorskroner")
    }

    private var innredPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !styring.status.isEmpty {
                Text(styring.status).font(.archivo(13, vekt: 700)).opacity(0.75)
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 16)
            }
            if let v = styring.valgt { valgtRad(v) }
            if styring.prover > 0 { proveRad }
            brikkerad(styring.katalog.faner, valgt: styring.katalog.fane) { id in styring.sok = ""; styring.hentKatalog(fane: id) }
            sokefelt
            if !styring.katalog.stiler.isEmpty {
                brikkerad(styring.katalog.stiler, valgt: styring.katalog.stil) { id in styring.hentKatalog(stil: id) }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let r = styring.katalog.rom { romvalg(r) } else { vareliste }
                }
                .padding(.horizontal, 16).padding(.bottom, 12)
            }
            .frame(maxHeight: .infinity)
        }
        .padding(.top, 8)
    }

    private var sokefelt: some View {
        @Bindable var s = styring
        return TextField("Søk i katalogen", text: $s.sok)
            .font(.archivo(15, vekt: 700))
            .autocorrectionDisabled().submitLabel(.search)
            .padding(.horizontal, 12).frame(height: 38)
            .background(RoundedRectangle(cornerRadius: 12).fill(Tema.kort))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Tema.blekk.opacity(0.35), lineWidth: 1.5))
            .padding(.horizontal, 16)
            .onChange(of: styring.sok) { _, _ in styring.hentKatalog() }
    }

    private func brikkerad(_ valg: [EtasjeValg], valgt: String, velg: @escaping (String) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(valg) { v in
                    brikke(v.navn, fylt: v.id == valgt) { Haptikk.valg(); velg(v.id) }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func valgtRad(_ v: EtasjeValgt) -> some View {
        let tittel: String = v.navn + (v.prove ? " · på prøve" : "")
        let hvor: String = "valgt"
        return VStack(alignment: .leading, spacing: 6) {
            Text(tittel).font(.archivo(15, vekt: 900))
            if v.type == "vare" {
                Text(v.hint).font(.archivo(13, vekt: 700)).opacity(0.75)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        if v.prove { brikke("Kjøp for \(v.pris)", fylt: true) { styring.innredValg(hvor, ["h": v.type == "vegg" ? "vkjop" : "kjopen"]) } }
                        if v.type == "ting" { brikke("Snu", fylt: false) { styring.innredValg(hvor, ["h": "snu"]) } }
                        brikke(v.prove ? "Fjern" : "Legg i Sekken", fylt: false) { styring.innredValg(hvor, ["h": v.type == "vegg" ? "vfjern" : "fjern"]) }
                        brikke("Ferdig", fylt: false) { styring.innredValg(hvor, ["h": "ferdig"]) }
                    }
                }
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Tema.mint.opacity(0.35)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.blekk, lineWidth: 2))
        .padding(.horizontal, 16)
    }

    private var proveRad: some View {
        HStack(spacing: 8) {
            Text("\(styring.prover) på prøve · \(styring.proveSum) vorskroner").font(.archivo(13, vekt: 800)).lineLimit(2)
            Spacer(minLength: 4)
            brikke("Kjøp alt", fylt: true) { styring.innredValg("prove", ["p": "alt"]) }
            brikke("Rydd", fylt: false) { styring.innredValg("prove", ["p": "rydd"]) }
        }
        .padding(.horizontal, 16)
    }

    private var vareliste: some View {
        let k: EtasjeKatalog = styring.katalog
        let kolonner: [GridItem] = [GridItem(.adaptive(minimum: 104), spacing: 10)]
        return VStack(alignment: .leading, spacing: 10) {
            if !k.info.isEmpty { Text(k.info).font(.archivo(13, vekt: 700)).opacity(0.7) }
            if !k.visNavn.isEmpty { visRad(k) }
            LazyVGrid(columns: kolonner, spacing: 10) {
                ForEach(k.varer) { v in varekort(v) }
            }
        }
    }

    private func visRad(_ k: EtasjeKatalog) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(k.visNavn).font(.archivo(17, vekt: 900))
            Text(k.visTekst).font(.archivo(13, vekt: 600)).opacity(0.75).fixedSize(horizontal: false, vertical: true)
            if k.visPris > 0 { brikke("Kjøp til Sekken for \(k.visPris) vorskroner", fylt: true) { styring.innredValg("butikk", ["h": "kjop"]) } }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Tema.kort))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.blekk, lineWidth: 2))
    }

    private func varekort(_ v: EtasjeVare) -> some View {
        let bakgrunn: Color = v.valgt ? Tema.gul : v.sjelden == 2 ? Tema.gul.opacity(0.35) : Tema.kort
        let tekstfarge: Color = v.valgt ? Tema.morkBlekk : Tema.blekk
        return Button(action: { styring.innredValg("butikk", ["vare": v.id]) }) {
            VStack(spacing: 4) {
                Group {
                    if let b = styring.minier[v.id] { Image(uiImage: b).resizable().scaledToFit() } else { Color.clear }
                }
                .frame(height: 62)
                Text((v.ny ? "Ny · " : "") + v.navn).font(.archivo(13, vekt: 800)).lineLimit(2).multilineTextAlignment(.center)
                Text(v.under).font(.archivo(11, vekt: 600)).opacity(0.7).lineLimit(2).multilineTextAlignment(.center)
            }
            .foregroundColor(tekstfarge)
            .padding(8).frame(maxWidth: .infinity, minHeight: 128)
            .background(RoundedRectangle(cornerRadius: 14).fill(bakgrunn))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.blekk, lineWidth: v.sjelden >= 1 ? 2.5 : 1.5))
        }
        .buttonStyle(.plain)
        .disabled(v.laast).opacity(v.laast ? 0.55 : 1)
        .onAppear { styring.trengerMini(v.id) }
    }

    private func romvalg(_ r: EtasjeRomvalg) -> some View {
        let monsterVegg: [EtasjeValg] = r.veggMV
        let monsterGulv: [EtasjeValg] = r.gulvMV
        let hvem: [EtasjeValg] = [EtasjeValg(id: "meg", navn: "Bare jeg"), EtasjeValg(id: "venner", navn: "Venner"), EtasjeValg(id: "alle", navn: "Alle")]
        let dorer: [EtasjeValg] = [EtasjeValg(id: "apen", navn: "Åpen"), EtasjeValg(id: "ringe", navn: "Ringeklokke"), EtasjeValg(id: "last", navn: "Låst")]
        return VStack(alignment: .leading, spacing: 10) {
            romtittel("Størrelse: \(r.nx) × \(r.ny) ruter")
            HStack(spacing: 8) {
                if r.nx < r.maks { brikke("Bredere · \(r.utvPris)", fylt: false) { styring.innredValg("butikk", ["utv": "nx"]) } }
                if r.ny < r.maks { brikke("Dypere · \(r.utvPris)", fylt: false) { styring.innredValg("butikk", ["utv": "ny"]) } }
            }
            // Innervegger deler leiligheten i rom: trykk i et rom for å gi det egen vegg og eget gulv
            if r.sone == "rom" {
                Text("Du endrer rommet du trykket på.").font(.archivo(14, vekt: 800)).fixedSize(horizontal: false, vertical: true)
                brikke("Hele leiligheten", fylt: false) { styring.innredValg("butikk", ["sone": "hele"]) }
            } else if r.sone == "kan" {
                Text("Trykk i et rom for å gi det egen vegg og eget gulv.").font(.archivo(14, vekt: 700)).opacity(0.75).fixedSize(horizontal: false, vertical: true)
            }
            romtittel("Veggfarge")
            fargerad(r.veggF, valgt: r.vegg, hva: "vegg")
            romtittel("Veggmønster")
            romrad(monsterVegg, valgt: r.veggM, hva: "veggM")
            romtittel("Gulvfarge")
            fargerad(r.gulvF, valgt: r.gulv, hva: "gulvF")
            romtittel("Gulvmønster")
            romrad(monsterGulv, valgt: r.gulvM, hva: "gulvM")
            if r.mitt {
                romtittel("Hvem får innrede her")
                romrad(hvem, valgt: r.innredere, hva: "innredere")
                romtittel("Døra")
                romrad(dorer, valgt: r.dor, hva: "dorL")
            }
        }
    }

    private func romtittel(_ t: String) -> some View {
        Text(t.uppercased()).font(.archivo(12, vekt: 900)).opacity(0.6)
    }

    private func romrad(_ valg: [EtasjeValg], valgt: String, hva: String) -> some View {
        HStack(spacing: 8) {
            ForEach(valg) { v in
                brikke(v.navn, fylt: v.id == valgt) { styring.innredValg("butikk", ["rm": hva, "x": v.id]) }
            }
        }
    }

    private func fargerad(_ farger: [String], valgt: String, hva: String) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(farger, id: \.self) { f in
                    Button(action: { styring.innredValg("butikk", ["rf": hva, "x": f]) }) {
                        Circle().fill(Color(UIColor(cgColor: SvgListe.farge(f) ?? SvgListe.svart)))
                            .frame(width: 34, height: 34)
                            .overlay(Circle().stroke(Tema.blekk, lineWidth: f == valgt ? 4 : 1.5))
                    }
                    .buttonStyle(.plain).accessibilityLabel(f)
                }
            }
            .padding(.vertical, 2)
        }
    }

    private var gaverad: some View {
        HStack(spacing: 10) {
            Text("🎁")
            Text("Du har fått en gave fra \(styring.gave).").font(.archivo(14, vekt: 700))
            Spacer(minLength: 6)
            brikke("Åpne", fylt: true, action: styring.aapneGave)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 14).fill(Tema.gul.opacity(0.45)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.blekk, lineWidth: 2))
        .padding(.horizontal, 16)
    }

    private func brikke(_ tekst: String, fylt: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(tekst).font(.archivo(14, vekt: 800))
                .foregroundColor(fylt ? Tema.morkBlekk : Tema.blekk)
                .padding(.horizontal, 13).frame(height: 36)
                .background(Capsule().fill(fylt ? Tema.gul : Tema.kort))
                .overlay(Capsule().stroke(Tema.blekk, lineWidth: 2))
        }
        .buttonStyle(.plain)
    }

    /// Døra: leilighetene til dem i lobbyen først, og så noen å utforske
    private var besoksark: some View {
        let grupper: [EtasjeGruppe] = styring.besok
        let valgt: EtasjeGruppe? = grupper.first(where: { $0.id == styring.besokGruppe }) ?? grupper.first
        let valg: [EtasjeValg] = grupper.map { EtasjeValg(id: $0.id, navn: $0.navn) }
        return ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("Besøk en leilighet").font(.archivo(26, vekt: 900)).padding(.horizontal, 18)
                Text("Du kan stikke innom når som helst – også når de som bor der, ikke er hjemme.")
                    .font(.archivo(14, vekt: 600)).opacity(0.65).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 18)
                if !styring.mitt {
                    brikke("Hjem til leiligheten din", fylt: true) { Haptikk.valg(); styring.hjem() }.padding(.horizontal, 18)
                }
                if styring.besokLaster {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 12)
                } else if !grupper.contains(where: { !$0.rom.isEmpty }) {
                    Text("Ingen andre har leilighet ennå. Når de du spiller med lager sin, dukker de opp her.")
                        .font(.archivo(15, vekt: 700)).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 18).padding(.top, 6)
                } else {
                    brikkerad(valg, valgt: valgt?.id ?? "") { id in styring.besokGruppe = id }
                }
                VStack(alignment: .leading, spacing: 10) {
                    if let g = valgt, grupper.contains(where: { !$0.rom.isEmpty }) {
                        if g.rom.isEmpty { Text(g.tom).font(.archivo(14, vekt: 700)).opacity(0.65) }
                        ForEach(g.rom) { e in etasjerad(e) }
                    }
                }
                .padding(.horizontal, 18)
            }
            .padding(.vertical, 18)
        }
        .background(Tema.papir.ignoresSafeArea())
        .foregroundColor(Tema.blekk)
    }

    private func etasjerad(_ e: EtasjeRad) -> some View {
        var smaa: [String] = []
        if e.her { smaa.append("du er her") }
        smaa.append("♥ \(e.liker)")
        smaa.append("\(e.besok) besøk")
        if e.dor == "last" { smaa.append("låst") } else if e.dor == "ringe" { smaa.append("ringeklokke") }
        let under: String = smaa.joined(separator: " · ")
        return Button(action: { styring.gaaInn(e.id) }) {
            HStack(spacing: 12) {
                Text(String(e.navn.prefix(1)).uppercased()).font(.archivo(16, vekt: 900)).foregroundColor(Tema.lys)
                    .frame(width: 34, height: 34).background(RoundedRectangle(cornerRadius: 9).fill(Tema.morkBlekk))
                VStack(alignment: .leading, spacing: 2) {
                    Text(e.navn).font(.archivo(17, vekt: 800)).lineLimit(1).minimumScaleFactor(0.7)
                    Text(under).font(.archivo(12, vekt: 700)).opacity(0.65).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 4)
            }
            .foregroundColor(e.her ? Tema.morkBlekk : Tema.blekk)
            .padding(.horizontal, 12).frame(minHeight: 58)
            .background(RoundedRectangle(cornerRadius: 14).fill(e.her ? Tema.gul : Tema.kort))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.blekk, lineWidth: 2))
        }
        .buttonStyle(.plain).disabled(e.her).accessibilityIdentifier("besok-" + e.id)
        // Hold på en leilighet: si fra om navnet, eller steng eieren ute
        .contextMenu {
            if !e.her {
                let hvem = TryggMaal(navn: e.eier.isEmpty ? e.navn : e.eier, pid: e.id)
                Button("Rapporter") { TryggVis.rapporter(hvem) { if styring.ark == .besok { styring.aapneBesok() } } }
                Button("Blokker", role: .destructive) { TryggVis.blokker(hvem) { if styring.ark == .besok { styring.aapneBesok() } } }
            }
        }
    }

    // MARK: Bytting

    private func byttevindu(_ b: EtasjeBytte) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Bytt med \(b.navn)").font(.archivo(26, vekt: 900))
                Text("Legg inn det du vil gi. Begge må godta, og endrer noen på tilbudet, må begge godta på nytt.")
                    .font(.archivo(13, vekt: 600)).opacity(0.7).fixedSize(horizontal: false, vertical: true)
                bytteside("Du gir", godtatt: b.okMeg, venter: "Ikke godtatt", ting: b.mitt, ut: true)
                HStack(spacing: 10) {
                    brikke("−", fylt: false) { styring.bytteValg(["kr": "-50"]) }
                    Text("\(b.kr) vorskroner").font(.archivo(15, vekt: 800))
                    brikke("+", fylt: false) { styring.bytteValg(["kr": "50"]) }
                    Spacer(minLength: 4)
                    Text("Du har \(b.saldo)").font(.archivo(12, vekt: 700)).opacity(0.6)
                }
                bytteside("\(b.navn) gir", godtatt: b.okDem, venter: "Tenker …", ting: b.deres, ut: false)
                Text("SEKKEN DIN").font(.archivo(12, vekt: 900)).opacity(0.6)
                if b.sekk.isEmpty { Text("Ikke mer i Sekken.").font(.archivo(13, vekt: 600)).opacity(0.6) }
                tingrutenett(b.sekk) { t in styring.bytteValg(["inn": t.id]) }
                HStack(spacing: 8) {
                    brikke("Avbryt", fylt: false) { styring.bytteValg(["b": "avbryt"]) }
                    brikke(b.okMeg ? "Venter på \(b.navn)" : "Godta byttet", fylt: true) { if !b.okMeg { styring.bytteValg(["b": "godta"]) } }
                }
            }
            .padding(18)
        }
        .background(Tema.papir.ignoresSafeArea())
        .foregroundColor(Tema.blekk)
    }

    private func bytteside(_ tittel: String, godtatt: Bool, venter: String, ting: [EtasjeTing], ut: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(tittel).font(.archivo(16, vekt: 900))
                Spacer(minLength: 4)
                Text(godtatt ? "Godtatt" : venter).font(.archivo(12, vekt: 800)).opacity(godtatt ? 1 : 0.6)
            }
            if ting.isEmpty { Text("Ingenting").font(.archivo(13, vekt: 600)).opacity(0.6) }
            tingrutenett(ting) { t in if ut { styring.bytteValg(["ut": t.id]) } }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(godtatt ? Tema.mint.opacity(0.4) : Tema.kort))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.blekk, lineWidth: 2))
    }

    /// Ting som små kort med bilde, navn og antall
    private func tingrutenett(_ ting: [EtasjeTing], trykk: @escaping (EtasjeTing) -> Void) -> some View {
        let kolonner: [GridItem] = [GridItem(.adaptive(minimum: 92), spacing: 8)]
        return LazyVGrid(columns: kolonner, spacing: 8) {
            ForEach(ting) { t in
                Button(action: { trykk(t) }) {
                    VStack(spacing: 3) {
                        Group {
                            if let bilde = styring.minier[t.bildeId] { Image(uiImage: bilde).resizable().scaledToFit() } else { Color.clear }
                        }
                        .frame(height: 48)
                        Text(t.n > 1 ? "\(t.navn) × \(t.n)" : t.navn).font(.archivo(12, vekt: 800)).lineLimit(2).multilineTextAlignment(.center)
                    }
                    .padding(6).frame(maxWidth: .infinity, minHeight: 92)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Tema.kort))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Tema.blekk, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .onAppear { styring.trengerMini(t.bildeId) }
            }
        }
    }
}

// MARK: - Din egen profil

/// Profilen din: ett kort øverst (figuren, navnet, tittelen og mottoet), tallene som er ekte, og en kort liste der hver
/// rad åpner valgene sine. Ingen lange rekker med knapper – du ser hva som er valgt, og trykker deg inn for å bytte.
struct EtasjeProfilArk: View {
    let p: EtasjeProfil
    let styring: EtasjeStyring
    @State private var aapen: String = ""
    @State private var alleMerker: Bool = false

    private var navn: String {
        let k: String = Konto.delt.brukernavn
        return k.isEmpty ? (RomStyring.navn.isEmpty ? "Deg" : RomStyring.navn) : k
    }
    private var tittel: String { p.titler.first(where: { $0.valgt })?.navn ?? "" }
    private var motto: String { p.motto < p.mottoer.count ? p.mottoer[p.motto] : "" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Profilen din").font(.archivo(17, vekt: 900)).frame(maxWidth: .infinity).padding(.top, 4)
                kort
                if p.niva > 0 { nivaa }
                tall
                liste
                DyrOnske()
                merker
                vennerKnapp
                AdminKnapp()
                Kundenummer()
            }
            .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 28)
        }
        .background(Tema.oransje.ignoresSafeArea())
        .foregroundColor(Tema.morkBlekk)
    }

    private func flate(_ fyll: Color, radius: CGFloat = 16, skygge: CGFloat = 4) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius).fill(Tema.morkBlekk).offset(x: skygge, y: skygge)
            RoundedRectangle(cornerRadius: radius).fill(fyll)
            RoundedRectangle(cornerRadius: radius).stroke(Tema.morkBlekk, lineWidth: 3)
        }
    }

    private var kort: some View {
        let farge: Color = Color(UIColor(cgColor: SvgListe.farge(p.farge) ?? SvgListe.svart))
        return HStack(alignment: .center, spacing: 14) {
            Group {
                if let b = p.bilde { Image(uiImage: b).resizable().scaledToFit() } else { Color.clear }
            }
            .frame(width: 84, height: 112)
            .background(RoundedRectangle(cornerRadius: 12).fill(Tema.lys))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Tema.morkBlekk, lineWidth: 2.5))
            VStack(alignment: .leading, spacing: 6) {
                Text(navn).font(.archivo(28, vekt: 900)).lineLimit(1).minimumScaleFactor(0.6)
                if !tittel.isEmpty {
                    Text(tittel.uppercased()).font(.archivo(12, vekt: 900)).tracking(1).foregroundColor(Tema.gul)
                        .padding(.horizontal, 9).padding(.vertical, 4)
                        .background(Capsule().fill(Tema.morkBlekk))
                }
                if !motto.isEmpty { Text("«\(motto)»").font(.archivo(15, vekt: 800)).lineLimit(2) }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(flate(farge))
    }

    /// Nivået ditt, og hvor langt det er til neste (poeng for leker, seire og kvelder – serveren teller)
    private var nivaa: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("NIVÅ \(p.niva)").font(.archivo(17, vekt: 900)).tracking(0.5)
                Spacer(minLength: 8)
                Text(p.poeng).font(.archivo(12, vekt: 700)).opacity(0.75).lineLimit(1).minimumScaleFactor(0.7)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white)
                    Capsule().fill(Tema.gul).frame(width: max(14, g.size.width * CGFloat(p.del)))
                }
                .overlay(Capsule().stroke(Tema.morkBlekk, lineWidth: 2.5))
            }
            .frame(height: 14)
        }
        .padding(14)
        .background(flate(Tema.lys, radius: 14, skygge: 3))
        .accessibilityElement(children: .combine)
    }

    private var tall: some View {
        let harMerker: Int = p.merker.filter { $0.har }.count
        return HStack(spacing: 10) {
            rute("\(p.saldo)", "vorskroner")
            rute("\(p.stat[2])", "sjeldne")
            rute("\(harMerker)", "merker")
        }
    }

    private func rute(_ verdi: String, _ hva: String) -> some View {
        VStack(spacing: 1) {
            Text(verdi).font(.archivo(22, vekt: 900)).lineLimit(1).minimumScaleFactor(0.6)
            Text(hva).font(.archivo(12, vekt: 700)).opacity(0.75)
        }
        .frame(maxWidth: .infinity).frame(height: 62)
        .background(flate(Tema.lys, radius: 14, skygge: 3))
    }

    // MARK: Lista

    private var liste: some View {
        let dans: [String] = p.dans.filter { $0.valgt }.map { $0.navn }
        let dyr: String = p.dyr.first(where: { $0.valgt })?.navn ?? "Ingen"
        let paaHylla: Int = p.hylle.filter { $0.n > 0 }.count
        return VStack(spacing: 0) {
            Group {
                rad("figur", "Figuren og klærne", "Garderoben")
                skille
                rad("pt", "Tittel", tittel)
                if aapen == "pt" { innhold { flyt(p.titler.filter { $0.har }, nokkel: "pt") } }
                skille
                rad("pm", "Motto", motto)
                if aapen == "pm" { innhold { flyt(mottovalg, nokkel: "pm") } }
                skille
            }
            Group {
                rad("pf", "Farge på kortet", "")
                if aapen == "pf" { innhold { farger } }
                skille
                rad("pdans", "Dansetrinn", dans.isEmpty ? "Ingen" : dans.joined(separator: ", "))
                if aapen == "pdans" { innhold { dansevalg } }
                skille
            }
            Group {
                rad("pd", "Kjæledyr", dyr)
                if aapen == "pd" { innhold { flyt([ingenDyr] + p.dyr, nokkel: "pd") } }
                skille
                rad("pv", "Hylla", paaHylla == 0 ? "Tom" : "\(paaHylla) av \(p.hylle.count)")
                if aapen == "pv" { innhold { hyllevalg } }
            }
        }
        .background(flate(Tema.lys))
    }

    private var dansevalg: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("De som er markert, bruker du på dansegulvet.").font(.archivo(13, vekt: 600)).opacity(0.7)
            flyt(p.dans, nokkel: "pdans")
        }
    }

    private var hyllevalg: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Trykk på en plass for å bytte ting.").font(.archivo(13, vekt: 600)).opacity(0.7)
            hylle
        }
    }

    private var skille: some View { Rectangle().fill(Tema.morkBlekk.opacity(0.14)).frame(height: 1.5) }

    private func rad(_ id: String, _ navn: String, _ verdi: String) -> some View {
        Button(action: { velg(id) }) {
            HStack(spacing: 8) {
                Text(navn).font(.archivo(17, vekt: 900))
                Spacer(minLength: 8)
                if id == "pf" {
                    Circle().fill(Color(UIColor(cgColor: SvgListe.farge(p.farge) ?? SvgListe.svart)))
                        .frame(width: 24, height: 24).overlay(Circle().stroke(Tema.morkBlekk, lineWidth: 2))
                } else {
                    Text(verdi).font(.archivo(15, vekt: 700)).opacity(0.7).lineLimit(1).minimumScaleFactor(0.7)
                }
                Image(systemName: id == "figur" ? "chevron.right" : aapen == id ? "chevron.up" : "chevron.down")
                    .font(.system(size: 13, weight: .black)).opacity(0.6)
            }
            .padding(.horizontal, 16).frame(minHeight: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier("profil-" + id)
    }

    private func velg(_ id: String) {
        Haptikk.valg()
        if id == "figur" { styring.aapneGarderobe(); return }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) { aapen = aapen == id ? "" : id }
    }

    private func innhold<V: View>(@ViewBuilder _ lag: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            lag()
            if !p.melding.isEmpty { Text(p.melding).font(.archivo(13, vekt: 800)).fixedSize(horizontal: false, vertical: true) }
        }
        .padding(.horizontal, 16).padding(.bottom, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var mottovalg: [EtasjeLaas] {
        var ut: [EtasjeLaas] = []
        for (i, tekst) in p.mottoer.enumerated() {
            ut.append(EtasjeLaas(id: String(i), navn: tekst, hvordan: "", farge: "", har: true, valgt: i == p.motto, pris: 0))
        }
        return ut
    }

    private var ingenDyr: EtasjeLaas {
        EtasjeLaas(id: "", navn: "Ingen", hvordan: "", farge: "", har: true, valgt: !p.dyr.contains(where: { $0.valgt }), pris: 0)
    }

    /// Valgene i en rad: det du har kan velges, det som kan kjøpes viser prisen, og låste viser hvordan de låses opp
    private func flyt(_ valg: [EtasjeLaas], nokkel: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(valg) { v in valgknapp(v, nokkel: nokkel) }
        }
    }

    private func valgknapp(_ v: EtasjeLaas, nokkel: String) -> some View {
        let under: String = v.har ? "" : v.pris > 0 ? "Kjøp for \(v.pris) vorskroner" : v.hvordan.isEmpty ? "Låst" : v.hvordan
        let kan: Bool = v.har || v.pris > 0
        return Button(action: { styring.profilValg([nokkel: v.id]) }) {
            HStack(spacing: 10) {
                Image(systemName: v.valgt ? "checkmark.circle.fill" : kan ? "circle" : "lock.fill")
                    .font(.system(size: 18, weight: .bold))
                VStack(alignment: .leading, spacing: 1) {
                    Text(v.navn).font(.archivo(15, vekt: 800)).multilineTextAlignment(.leading)
                    if !under.isEmpty { Text(under).font(.archivo(12, vekt: 600)).opacity(0.7).multilineTextAlignment(.leading) }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12).frame(minHeight: 46)
            .background(RoundedRectangle(cornerRadius: 12).fill(v.valgt ? Tema.gul : Color.white))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Tema.morkBlekk, lineWidth: v.valgt ? 2.5 : 1.5))
            .opacity(kan ? 1 : 0.6)
        }
        .buttonStyle(.plain).disabled(!kan && nokkel != "pdans")
    }

    private var farger: some View {
        HStack(spacing: 8) {
            ForEach(p.farger, id: \.self) { f in
                Button(action: { styring.profilValg(["pf": f]) }) {
                    Circle().fill(Color(UIColor(cgColor: SvgListe.farge(f) ?? SvgListe.svart)))
                        .frame(width: 34, height: 34)
                        .overlay(Circle().stroke(Tema.morkBlekk, lineWidth: f == p.farge ? 4 : 1.5))
                }
                .buttonStyle(.plain).accessibilityLabel(f)
            }
        }
    }

    private var hylle: some View {
        HStack(spacing: 8) {
            ForEach(p.hylle) { t in
                Button(action: { styring.profilValg(["pv": t.id]) }) {
                    VStack(spacing: 3) {
                        Group {
                            if let bilde = styring.minier[t.bildeId] { Image(uiImage: bilde).resizable().scaledToFit() } else { Color.clear }
                        }
                        .frame(height: 44)
                        Text(t.navn).font(.archivo(11, vekt: 800)).lineLimit(2).multilineTextAlignment(.center)
                    }
                    .padding(6).frame(maxWidth: .infinity, minHeight: 86)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Tema.morkBlekk, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .onAppear { styring.trengerMini(t.bildeId) }
            }
        }
    }

    // MARK: Merker og venner

    private var merker: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("MERKER").font(.archivo(13, vekt: 900)).tracking(1.5)
                Spacer()
                Button(action: { Haptikk.valg(); withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) { alleMerker.toggle() } }) {
                    Text(alleMerker ? "Skjul" : "Se alle").font(.archivo(14, vekt: 800)).underline().frame(minHeight: 36)
                }
                .buttonStyle(.plain)
            }
            if alleMerker {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(p.merker) { m in
                        HStack(spacing: 10) {
                            merke(m, 34)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(m.navn).font(.archivo(15, vekt: 800))
                                if !m.hvordan.isEmpty { Text(m.hvordan).font(.archivo(12, vekt: 600)).opacity(0.75).fixedSize(horizontal: false, vertical: true) }
                            }
                        }
                    }
                }
                .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                .background(flate(Tema.lys))
            } else {
                HStack(spacing: 10) {
                    ForEach(Array(p.merker.prefix(6))) { m in merke(m, 46) }
                }
            }
        }
    }

    private func merke(_ m: EtasjeLaas, _ s: CGFloat) -> some View {
        let farge: Color = Color(UIColor(cgColor: SvgListe.farge(m.farge) ?? SvgListe.svart))
        return ZStack {
            Circle().fill(m.har ? farge : Tema.lys.opacity(0.55))
            Circle().stroke(Tema.morkBlekk, style: StrokeStyle(lineWidth: 2.5, dash: m.har ? [] : [4, 4]))
            Image(systemName: m.har ? "star.fill" : "questionmark").font(.system(size: s * 0.4, weight: .black)).opacity(m.har ? 1 : 0.5)
        }
        .frame(width: s, height: s)
        .accessibilityLabel(m.navn + (m.har ? "" : ", låst"))
    }

    /// Vennene dine (ekte kontoer): lista, forespørsler, gaver og bytte ligger i sitt eget ark
    private var vennerKnapp: some View {
        VStack(spacing: 10) {
            profilRad("checklist", "Oppdrag", "Dagens og ukens", id: "oppdrag") { Venner.visArk(OppdragArk()) }
            profilRad("storefront.fill", "Markedet", "Kjøp og selg", id: "marked") { Venner.visArk(MarkedArk()) }
            vennerRad
        }
    }

    /// En rad som åpner et eget ark (Oppdrag, Markedet)
    private func profilRad(_ ikon: String, _ tekst: String, _ hoyre: String, id: String, _ handling: @escaping () -> Void) -> some View {
        Button(action: { Haptikk.valg(); handling() }) {
            HStack(spacing: 10) {
                Image(systemName: ikon).font(.system(size: 17, weight: .bold))
                Text(tekst).font(.archivo(17, vekt: 900))
                Spacer(minLength: 6)
                Text(hoyre).font(.archivo(14, vekt: 800)).opacity(0.7).lineLimit(1)
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).opacity(0.6)
            }
            .padding(.horizontal, 14).frame(height: 54)
            .background(RoundedRectangle(cornerRadius: 16).fill(Tema.lys))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Tema.morkBlekk, lineWidth: 2.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier(id)
    }

    private var vennerRad: some View {
        let nye: Int = Venner.delt.inn.count
        return Button(action: { Haptikk.valg(); Venner.visArk(VennerArk()) }) {
            HStack(spacing: 10) {
                Image(systemName: "person.2.fill").font(.system(size: 17, weight: .bold))
                Text("Venner").font(.archivo(17, vekt: 900))
                if nye > 0 {
                    Text("\(nye)").font(.archivo(12, vekt: 900)).foregroundColor(.white)
                        .padding(.horizontal, 6).frame(minWidth: 22, minHeight: 22)
                        .background(Capsule().fill(Tema.kortRod)).overlay(Capsule().stroke(Tema.morkBlekk, lineWidth: 2))
                }
                Spacer(minLength: 6)
                Text(Venner.delt.venner.isEmpty ? "Legg til" : "\(Venner.delt.venner.count)").font(.archivo(14, vekt: 800)).opacity(0.7)
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).opacity(0.6)
            }
            .padding(.horizontal, 14).frame(height: 54)
            .background(RoundedRectangle(cornerRadius: 16).fill(Tema.lys))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Tema.morkBlekk, lineWidth: 2.5))
        }
        .buttonStyle(.plain).accessibilityIdentifier("venner")
    }
}

// MARK: - Profilkortet til en annen figur

private struct EtasjeKortArk: View {
    let k: EtasjeKort
    let styring: EtasjeStyring
    @State private var girGave: Bool = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                topp
                if !k.merker.isEmpty { merker }
                if !k.hylle.isEmpty {
                    Text("HYLLA").font(.archivo(12, vekt: 900)).opacity(0.6)
                    Text(k.hylle.map { $0.navn }.joined(separator: " · ")).font(.archivo(14, vekt: 700))
                }
                knapper
                if girGave { gavevalg }
                if k.id.hasPrefix("p:") { trygg }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Tema.papir.ignoresSafeArea())
        .foregroundColor(Tema.blekk)
    }

    private var topp: some View {
        HStack(alignment: .top, spacing: 14) {
            Group {
                if let b = k.bilde { Image(uiImage: b).resizable().scaledToFit() } else { Color.clear }
            }
            .frame(width: 92, height: 150)
            .background(RoundedRectangle(cornerRadius: 14).fill(Tema.kort))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.blekk, lineWidth: 2))
            VStack(alignment: .leading, spacing: 6) {
                Text(k.navn).font(.archivo(26, vekt: 900))
                if k.niva > 0 { Text("Nivå \(k.niva)" + (k.tittel.isEmpty ? "" : " · " + k.tittel)).font(.archivo(14, vekt: 800)).opacity(0.7) }
                if !k.motto.isEmpty { Text("«\(k.motto)»").font(.archivo(15, vekt: 700)) }
                Text(k.venn ? "Dere er venner" : "Ikke venn ennå").font(.archivo(13, vekt: 600)).opacity(0.6)
            }
        }
    }

    private var merker: some View {
        HStack(spacing: 8) {
            ForEach(k.merker) { m in
                HStack(spacing: 5) {
                    Circle().fill(Color(UIColor(cgColor: SvgListe.farge(m.farge) ?? SvgListe.svart)))
                        .frame(width: 16, height: 16).overlay(Circle().stroke(Tema.blekk, lineWidth: 1.5))
                    Text(m.navn).font(.archivo(12, vekt: 800)).lineLimit(1)
                }
            }
        }
    }

    private var knapper: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                knapp("Bytt ting", fylt: true) { styring.kortValg("bytt") }
                knapp(girGave ? "Avbryt gave" : "Gi en gave", fylt: false) { girGave.toggle() }
                knapp(k.venn ? "Fjern venn" : "Legg til venn", fylt: false) { styring.kortValg("venn") }
                knapp("Lukk", fylt: false) { styring.kortValg("lukk") }
            }
        }
    }

    /// Si fra om en ekte spiller, eller steng dem ute
    private var trygg: some View {
        let hvem: String = String(k.id.dropFirst(2))
        return VStack(alignment: .leading, spacing: 8) {
            Rectangle().fill(Tema.blekk.opacity(0.15)).frame(height: 1.5).padding(.top, 4)
            Text("NOE SOM IKKE ER GREIT?").font(.archivo(12, vekt: 900)).opacity(0.6)
            HStack(spacing: 8) {
                knapp("Rapporter", fylt: false) {
                    if let m = Trygg.maal(figur: hvem, navn: k.navn) { TryggVis.rapporter(m) { styring.kortValg("lukk") } }
                }
                knapp("Blokker", fylt: false) {
                    if let m = Trygg.maal(figur: hvem, navn: k.navn) { TryggVis.blokker(m) { styring.kortValg("lukk") } }
                }
            }
            Text(k.navn + " får ikke vite hvem som rapporterer eller blokkerer.").font(.archivo(12, vekt: 600)).opacity(0.6).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var gavevalg: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("VELG EN TING FRA SEKKEN").font(.archivo(12, vekt: 900)).opacity(0.6)
            if k.gaver.isEmpty { Text("Sekken er tom.").font(.archivo(13, vekt: 600)).opacity(0.6) }
            ForEach(k.gaver) { t in
                knapp(t.n > 1 ? "\(t.navn) · \(t.n)" : t.navn, fylt: false) { styring.giGave(t.id) }
            }
        }
    }

    private func knapp(_ tekst: String, fylt: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(tekst).font(.archivo(14, vekt: 800))
                .foregroundColor(fylt ? Tema.morkBlekk : Tema.blekk)
                .padding(.horizontal, 13).frame(height: 36)
                .background(Capsule().fill(fylt ? Tema.gul : Tema.kort))
                .overlay(Capsule().stroke(Tema.blekk, lineWidth: 2))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Garderoben: figuren din, plaggene og det du prøver

/// Garderoben. Åpnes fra leiligheten og fra «Figuren din» på Deg-fanen. Alt kommer fra kjernen i appen – ingen nettside.
struct EtasjeGarderobeArk: View {
    let styring: EtasjeStyring
    var lukk: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 0) {
            if let g = styring.gard {
                if g.faner.isEmpty {
                    Text("Garderoben kunne ikke åpnes. Lukk og prøv igjen.").font(.archivo(15, vekt: 700)).padding(24)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    innhold(g)
                }
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Tema.papir.ignoresSafeArea())
        .foregroundColor(Tema.blekk)
        .onAppear { styring.hentGarderobe() }
        .onDisappear { styring.gardFerdig() }
    }

    private func velg(_ data: [String: Any]) {
        Haptikk.trykk()
        styring.hentGarderobe(valg: data)
    }

    private func innhold(_ g: EtasjeGarderobe) -> some View {
        VStack(spacing: 0) {
            topp(g)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(g.faner) { f in
                        knapp(f.navn, fylt: f.id == g.fane) { Haptikk.valg(); styring.hentGarderobe(fane: f.id) }
                            .accessibilityIdentifier("gard-fane-" + f.id)
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 2)
            }
            .padding(.bottom, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if !g.note.isEmpty {
                        Text(g.note).font(.archivo(13, vekt: 700)).opacity(0.7).fixedSize(horizontal: false, vertical: true)
                    }
                    if !g.farger.isEmpty { fargerad(g) }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 98), spacing: 10)], spacing: 10) {
                        ForEach(g.kort) { k in plaggkort(k, sett: g.fane == "sett") }
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 14)
            }
            if !g.kjop.isEmpty || !g.laast.isEmpty { kjopslinje(g) }
        }
    }

    private func topp(_ g: EtasjeGarderobe) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Button(action: { velg(["snu": "1"]) }) {
                Group {
                    if let b = g.figur { Image(uiImage: b).resizable().scaledToFit() } else { Color.clear }
                }
                .frame(width: 104, height: 190)
                .background(RoundedRectangle(cornerRadius: 16).fill(Tema.kort))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Tema.blekk, lineWidth: 2))
            }
            .buttonStyle(.plain).accessibilityLabel("Snu figuren")
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    Text("Garderoben").font(.archivo(26, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 4)
                    if let lukk = lukk {
                        Button(action: lukk) {
                            Image(systemName: "xmark").font(.system(size: 14, weight: .black))
                                .frame(width: 34, height: 34)
                                .background(Circle().fill(Tema.kort))
                                .overlay(Circle().stroke(Tema.blekk, lineWidth: 2))
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("gard-lukk")
                    }
                }
                Text("\(g.saldo) vorskroner").font(.archivo(13, vekt: 800)).opacity(0.7)
                HStack(spacing: 8) {
                    knapp("Snu", fylt: false) { velg(["snu": "1"]) }
                    knapp("Tilfeldig", fylt: false) { velg(["tilf": "1"]) }
                }
                Text(g.paa.joined(separator: " · ")).font(.archivo(12, vekt: 600)).opacity(0.65)
                    .lineLimit(4).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 16).padding(.top, 18).padding(.bottom, 12)
    }

    private func fargerad(_ g: EtasjeGarderobe) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(g.fargenavn.uppercased()).font(.archivo(12, vekt: 900)).opacity(0.6)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(g.farger, id: \.self) { f in
                        Button(action: { velg(["gc": f]) }) {
                            Circle().fill(Color(UIColor(cgColor: SvgListe.farge(f) ?? SvgListe.svart)))
                                .frame(width: 36, height: 36)
                                .overlay(Circle().stroke(Tema.blekk, lineWidth: f == g.farge ? 4 : 1.5))
                        }
                        .buttonStyle(.plain).accessibilityLabel("Farge " + f)
                    }
                }
                .padding(.vertical, 2).padding(.horizontal, 2)
            }
        }
    }

    private func plaggkort(_ k: EtasjePlagg, sett: Bool) -> some View {
        let bakgrunn: Color = k.paa ? Tema.gul : k.sjelden == 2 ? Tema.gul.opacity(0.35) : Tema.kort
        let tekstfarge: Color = k.paa ? Tema.morkBlekk : Tema.blekk
        return Button(action: { velg(sett ? ["sett": k.id] : ["gt": k.id]) }) {
            VStack(spacing: 3) {
                Group {
                    if let b = k.bilde { Image(uiImage: b).resizable().scaledToFit() } else { Color.clear }
                }
                .frame(height: 84)
                Text(k.navn).font(.archivo(13, vekt: 800)).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.8)
                Text(k.under).font(.archivo(11, vekt: 600)).opacity(0.7).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundColor(tekstfarge)
            .padding(8).frame(maxWidth: .infinity, minHeight: 146)
            .background(RoundedRectangle(cornerRadius: 14).fill(bakgrunn))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.blekk, lineWidth: k.paa || k.sjelden >= 1 ? 2.5 : 1.5))
        }
        .buttonStyle(.plain).accessibilityIdentifier("gard-" + k.id)
    }

    /// Det du prøver uten å eie: kjøp det, eller så tas det av igjen når du lukker
    private func kjopslinje(_ g: EtasjeGarderobe) -> some View {
        let raad: Bool = g.saldo >= g.sum
        return VStack(alignment: .leading, spacing: 8) {
            if !g.kjop.isEmpty {
                Text("Du prøver \(g.kjop.joined(separator: ", ")). Det tas av igjen hvis du lukker uten å kjøpe.")
                    .font(.archivo(13, vekt: 700)).fixedSize(horizontal: false, vertical: true)
                if raad {
                    knapp("Kjøp for \(g.sum) vorskroner", fylt: true) { Haptikk.melding(.success); styring.hentGarderobe(valg: ["id": "gkjopKn"]) }
                        .accessibilityIdentifier("gard-kjop")
                } else {
                    Text("Det koster \(g.sum) vorskroner, og du har \(g.saldo).").font(.archivo(13, vekt: 800))
                }
            }
            if !g.laast.isEmpty {
                Text("\(g.laast.joined(separator: ", ")) kan ikke kjøpes, bare vinnes eller byttes.")
                    .font(.archivo(13, vekt: 700)).opacity(0.75).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tema.mint.opacity(0.35))
        .overlay(Rectangle().fill(Tema.blekk).frame(height: 2), alignment: .top)
    }

    private func knapp(_ tekst: String, fylt: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(tekst).font(.archivo(14, vekt: 800)).lineLimit(1)
                .foregroundColor(fylt ? Tema.morkBlekk : Tema.blekk)
                .padding(.horizontal, 13).frame(height: 36)
                .background(Capsule().fill(fylt ? Tema.gul : Tema.kort))
                .overlay(Capsule().stroke(Tema.blekk, lineWidth: 2))
        }
        .buttonStyle(.plain)
    }
}

