import SwiftUI
import UIKit

/// Etasjen: rommet med figurer og møbler, tegnet i appen. Første utgave viser prøverommene fra prototypen –
/// du går rundt, setter deg, bruker møbler, sier noe, gjør bevegelser, ser profilkort og bytter etasje i oppgangen.
/// Innredning, katalog, Sekken, bytting og gaver kommer i neste steg, og rommene lagres ennå ikke på serveren.

struct EtasjeRad: Identifiable {
    let id: String, navn: String, dor: String
    let etg: Int, liker: Int, besok: Int
    let her: Bool, mitt: Bool, vert: Bool, topp: Bool

    static func les(_ json: String) -> [EtasjeRad] {
        guard let data = json.data(using: .utf8), let liste = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else { return [] }
        return liste.compactMap { (d: [String: Any]) -> EtasjeRad? in
            guard let id = d["id"] as? String else { return nil }
            func tall(_ k: String) -> Int { (d[k] as? NSNumber)?.intValue ?? 0 }
            func ja(_ k: String) -> Bool { (d[k] as? NSNumber)?.boolValue ?? false }
            return EtasjeRad(id: id, navn: d["navn"] as? String ?? id, dor: d["dor"] as? String ?? "apen", etg: tall("etg"), liker: tall("liker"), besok: tall("besok"),
                             her: ja("her"), mitt: ja("mitt"), vert: ja("vert"), topp: ja("topp"))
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

    static func les(_ raa: Any?) -> [EtasjeTing] {
        let rader: [[String: Any]] = raa as? [[String: Any]] ?? []
        return rader.compactMap { (d: [String: Any]) -> EtasjeTing? in
            guard let id = d["id"] as? String else { return nil }
            return EtasjeTing(id: id, navn: d["navn"] as? String ?? id, n: (d["n"] as? NSNumber)?.intValue ?? 1)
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
    case etasjer, kort, bytte, profil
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
        niva = (d["niva"] as? NSNumber)?.intValue ?? 1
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
}

/// Valgene under «Rommet»: størrelse, farger, mønster og hvem som slipper til
struct EtasjeRomvalg {
    var nx: Int = 0, ny: Int = 0, utvPris: Int = 0
    var vegg: String = "", veggM: String = "", gulv: String = "", gulvM: String = "", innredere: String = "", dor: String = ""
    var veggF: [String] = [], gulvF: [String] = []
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
                              ny: (v["ny"] as? NSNumber)?.intValue == 1, valgt: (v["valgt"] as? NSNumber)?.intValue == 1)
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
            valg.nx = tall("nx"); valg.ny = tall("ny"); valg.utvPris = tall("utv")
            valg.vegg = tekst("vegg"); valg.veggM = tekst("veggM"); valg.gulv = tekst("gulv"); valg.gulvM = tekst("gulvM")
            valg.innredere = tekst("innredere"); valg.dor = tekst("dorL")
            valg.veggF = r["veggF"] as? [String] ?? []
            valg.gulvF = r["gulvF"] as? [String] ?? []
            valg.mitt = tall("mitt") == 1
            rom = valg
        }
    }
}

@Observable
final class EtasjeStyring {
    var status: String = ""
    var tittel: String = ""
    var liker: Int = 0
    var likt: Bool = false
    var gave: String = ""
    var fraser: [String] = []
    var gester: [EtasjeValg] = []
    var etasjer: [EtasjeRad] = []
    var kort: EtasjeKort? = nil
    var bytte: EtasjeBytte? = nil
    var profil: EtasjeProfil? = nil
    /// Arket som står oppe: oppgangen, et profilkort, byttevinduet eller din egen profil
    var ark: EtasjeArk? = nil
    var innred: Bool = false
    var saldo: Int = 0
    var valgt: EtasjeValgt? = nil
    var prover: Int = 0
    var proveSum: Int = 0
    var katalog = EtasjeKatalog()
    var minier: [String: UIImage] = [:]
    var sok: String = ""

    @ObservationIgnored private var bestilt: Set<String> = []
    @ObservationIgnored let motor = EtasjeMotor()
    @ObservationIgnored weak var flate: EtasjeFlate?
    @ObservationIgnored private var klokke: Timer?
    @ObservationIgnored private var forrige: CFTimeInterval = 0
    @ObservationIgnored private var kortId: String = ""
    @ObservationIgnored private var henterEtasjer: Bool = false
    @ObservationIgnored private var bytteNokkel: String = ""

    func start() {
        if klokke != nil { return }
        motor.kall("valg") { [weak self] tekst in
            guard let data = tekst.data(using: .utf8), let d = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }
            self?.fraser = d["fraser"] as? [String] ?? []
            let par: [[String]] = d["gester"] as? [[String]] ?? []
            self?.gester = par.compactMap { $0.count == 2 ? EtasjeValg(id: $0[0], navn: $0[1]) : nil }
        }
        let t = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in self?.tikk() }
        RunLoop.main.add(t, forMode: .common)
        klokke = t
    }

    func stopp() {
        klokke?.invalidate()
        klokke = nil
        forrige = 0
    }

    private func tikk() {
        let naa: CFTimeInterval = CACurrentMediaTime()
        let ms: Double = forrige == 0 ? 33 : min(100, (naa - forrige) * 1000)
        let tatt: Bool = motor.steg(ms) { [weak self] b in self?.ta(b) }
        if tatt { forrige = naa }
    }

    private func ta(_ b: EtasjeBilde) {
        flate?.bilde = b
        if status != b.status { status = b.status }
        if tittel != b.tittel { tittel = b.tittel }
        if liker != b.liker { liker = b.liker }
        if likt != b.likt { likt = b.likt }
        if gave != b.gave { gave = b.gave }
        if innred != b.innred { innred = b.innred }
        if saldo != b.saldo { saldo = b.saldo }
        if valgt != b.valgt { valgt = b.valgt }
        if prover != b.prover { prover = b.prover }
        if proveSum != b.proveSum { proveSum = b.proveSum }
        if b.oppgang && !henterEtasjer {
            henterEtasjer = true
            motor.kall("etasjer") { [weak self] tekst in
                self?.henterEtasjer = false
                self?.etasjer = EtasjeRad.les(tekst)
                self?.ark = .etasjer
            }
        }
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

    private func hentKort(vis: Bool) {
        motor.kall("kort") { [weak self] tekst in
            guard let ny = EtasjeKort(tekst) else { return }
            self?.kort = ny
            if vis { self?.ark = .kort }
        }
    }

    /// Arket ble dratt ned av spilleren: da skal kjernen også lukke det som sto oppe
    func arkLukket() {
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
    }

    func profilValg(_ data: [String: String]) {
        Haptikk.valg()
        motor.kall("klikk", ["profil", data])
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
        if innred { hentKatalog() }
    }

    // MARK: Innredning

    func settInnred(_ paa: Bool) {
        Haptikk.valg()
        motor.kall("innred", [paa])
        if paa { hentKatalog() }
    }

    /// Henter katalogen på nytt. Kjernen svarer i rekkefølge, så dette kan trygt kalles rett etter et trykk.
    func hentKatalog(fane: String? = nil, stil: String? = nil) {
        motor.kall("katalog", [fane ?? katalog.fane, stil ?? katalog.stil, sok]) { [weak self] tekst in self?.katalog = EtasjeKatalog(tekst) }
    }

    /// Et trykk i katalogen («butikk»), på det valgte møbelet («valgt») eller på prøvelinja («prove»)
    func innredValg(_ hvor: String, _ data: [String: String]) {
        Haptikk.trykk()
        motor.kall("klikk", [hvor, data])
        hentKatalog()
    }

    func trengerMini(_ id: String) {
        if minier[id] != nil || bestilt.contains(id) { return }
        bestilt.insert(id)
        motor.mini(id) { [weak self] bilde in
            if let bilde = bilde { self?.minier[id] = bilde }
        }
    }
    func si(_ i: Int) { Haptikk.valg(); motor.kall("klikk", ["prat", ["si": String(i)]]) }
    func gjor(_ id: String) { Haptikk.valg(); motor.kall("klikk", ["prat", ["gjor": id]]) }
    func lik() { Haptikk.trykk(); motor.kall("klikk", ["likk", [String: String]()]) }
    func aapneGave() { Haptikk.melding(.success); motor.kall("klikk", ["gave", ["aapne": "1"]]) }
    func gaaInn(_ id: String) { ark = nil; motor.kall("gaaInn", [id]) }
    func kortValg(_ h: String) {
        motor.kall("kortValg", [h])
        if h == "venn" { hentKort(vis: false) }
    }
}

// MARK: - Flata rommet tegnes på

final class EtasjeFlate: UIView {
    var bilde: EtasjeBilde? { didSet { setNeedsDisplay() } }
    var trykk: ((CGPoint, String) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        contentMode = .redraw
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(trykket(_:))))
        isAccessibilityElement = true
        accessibilityIdentifier = "etasje-flate"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) brukes ikke") }

    /// Rommet fyller flata så godt det går: skala og hvor øvre venstre hjørne havner
    private func maal(_ vb: CGSize) -> (s: CGFloat, dx: CGFloat, dy: CGFloat) {
        let s: CGFloat = max(0.01, min(bounds.width / max(1, vb.width), bounds.height / max(1, vb.height)))
        return (s, (bounds.width - vb.width * s) / 2, (bounds.height - vb.height * s) / 2)
    }

    override func draw(_ rect: CGRect) {
        guard let b = bilde, let c = UIGraphicsGetCurrentContext() else { return }
        let m = maal(b.vb)
        let helt = CGRect(origin: .zero, size: b.vb)
        c.saveGState()
        c.translateBy(x: m.dx, y: m.dy)
        c.scaleBy(x: m.s, y: m.s)
        b.statisk?.draw(in: helt)
        b.flatt?.draw(in: helt)
        b.merke?.tegn(i: c)
        for d in b.deler {
            if let ferdig = d.bilde { ferdig.draw(in: d.rute) } else { d.liste.tegn(i: c) }
        }
        b.skilt?.tegn(i: c)
        c.restoreGState()
    }

    @objc private func trykket(_ g: UITapGestureRecognizer) {
        guard let b = bilde else { return }
        let m = maal(b.vb)
        let q: CGPoint = g.location(in: self)
        let p = CGPoint(x: (q.x - m.dx) / m.s, y: (q.y - m.dy) / m.s)
        var merke: String = ""
        for d in b.deler.reversed() where !d.merke.isEmpty {
            if d.rute.contains(p) && d.liste.treffer(p) {
                merke = d.merke
                break
            }
        }
        trykk?(p, merke)
    }
}

private struct EtasjeFlateVisning: UIViewRepresentable {
    let s: EtasjeStyring

    func makeUIView(context: Context) -> EtasjeFlate {
        let v = EtasjeFlate(frame: .zero)
        v.trykk = { [weak s] p, merke in s?.trykk(p, merke) }
        s.flate = v
        return v
    }

    func updateUIView(_ v: EtasjeFlate, context: Context) {}
}

// MARK: - Skjermen

struct EtasjeSkjerm: View {
    @State private var styring = EtasjeStyring()
    let lukk: () -> Void

    var body: some View {
        @Bindable var s = styring
        VStack(spacing: 0) {
            topp
            EtasjeFlateVisning(s: styring).frame(maxWidth: .infinity, maxHeight: styring.innred ? 300 : .infinity)
            if styring.innred { innredPanel } else { bunn }
        }
        .background(Tema.papir.ignoresSafeArea())
        .foregroundColor(Tema.blekk)
        .onAppear { styring.start() }
        .onDisappear { styring.stopp() }
        .sheet(item: $s.ark, onDismiss: styring.arkLukket) { a in
            arkInnhold(a).presentationDetents(a == .etasjer || a == .kort ? [.medium, .large] : [.large])
        }
    }

    @ViewBuilder
    private func arkInnhold(_ a: EtasjeArk) -> some View {
        switch a {
        case .etasjer:
            oppgang
        case .kort:
            if let k = styring.kort { EtasjeKortArk(k: k, styring: styring) }
        case .bytte:
            if let b = styring.bytte { byttevindu(b) }
        case .profil:
            if let p = styring.profil { minProfil(p) }
        }
    }

    private var topp: some View {
        HStack(spacing: 10) {
            Text(styring.tittel).font(.archivo(18, vekt: 900)).lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 8)
            if styring.innred { saldoMerke }
            Button(action: { styring.settInnred(!styring.innred) }) {
                Text(styring.innred ? "Ferdig" : "Innred").font(.archivo(15, vekt: 800))
                    .foregroundColor(Tema.morkBlekk)
                    .padding(.horizontal, 12).frame(height: 36)
                    .background(Capsule().fill(styring.innred ? Tema.mint : Tema.gul))
                    .overlay(Capsule().stroke(Tema.blekk, lineWidth: 2))
            }
            .buttonStyle(.plain).accessibilityIdentifier("etasje-innred")
            Button(action: styring.lik) {
                Text("♥ \(styring.liker)").font(.archivo(15, vekt: 800))
                    .padding(.horizontal, 12).frame(height: 36)
                    .background(Capsule().fill(styring.likt ? Tema.rosa : Tema.kort))
                    .overlay(Capsule().stroke(Tema.blekk, lineWidth: 2))
            }
            .buttonStyle(.plain).accessibilityIdentifier("etasje-lik")
            Button(action: lukk) {
                Image(systemName: "xmark").font(.system(size: 15, weight: .black))
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Tema.kort))
                    .overlay(Circle().stroke(Tema.blekk, lineWidth: 2))
            }
            .buttonStyle(.plain).accessibilityIdentifier("etasje-lukk")
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }

    private var bunn: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !styring.gave.isEmpty { gaverad }
            Text(styring.status).font(.archivo(13, vekt: 700)).opacity(0.75)
                .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    brikke("Profil", fylt: true, action: styring.aapneProfil)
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
        .onAppear { styring.trengerMini(v.id) }
    }

    private func romvalg(_ r: EtasjeRomvalg) -> some View {
        let monsterVegg: [EtasjeValg] = [EtasjeValg(id: "ens", navn: "Ensfarget"), EtasjeValg(id: "stripe", navn: "Striper"), EtasjeValg(id: "panel", navn: "Brystpanel")]
        let monsterGulv: [EtasjeValg] = [EtasjeValg(id: "rute", navn: "Ruter"), EtasjeValg(id: "planke", navn: "Planker"), EtasjeValg(id: "ens", navn: "Ensfarget")]
        let hvem: [EtasjeValg] = [EtasjeValg(id: "meg", navn: "Bare jeg"), EtasjeValg(id: "venner", navn: "Venner"), EtasjeValg(id: "alle", navn: "Alle")]
        let dorer: [EtasjeValg] = [EtasjeValg(id: "apen", navn: "Åpen"), EtasjeValg(id: "ringe", navn: "Ringeklokke"), EtasjeValg(id: "last", navn: "Låst")]
        return VStack(alignment: .leading, spacing: 10) {
            romtittel("Størrelse: \(r.nx) × \(r.ny) ruter")
            HStack(spacing: 8) {
                if r.nx < 10 { brikke("Bredere · \(r.utvPris)", fylt: false) { styring.innredValg("butikk", ["utv": "nx"]) } }
                if r.ny < 10 { brikke("Dypere · \(r.utvPris)", fylt: false) { styring.innredValg("butikk", ["utv": "ny"]) } }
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

    private var oppgang: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("Oppgangen").font(.archivo(26, vekt: 900))
                Text("Hver spiller har sin egen etasje.").font(.archivo(14, vekt: 600)).opacity(0.65)
                ForEach(styring.etasjer) { e in etasjerad(e) }
            }
            .padding(18)
        }
        .background(Tema.papir.ignoresSafeArea())
        .foregroundColor(Tema.blekk)
    }

    private func etasjerad(_ e: EtasjeRad) -> some View {
        var smaa: [String] = []
        if e.her { smaa.append("du er her") } else if e.mitt { smaa.append("ditt rom") } else if e.vert { smaa.append("verten") }
        smaa.append("♥ \(e.liker)")
        smaa.append("\(e.besok) besøk")
        if e.topp { smaa.append("★ mest likt") }
        if e.dor == "last" { smaa.append("låst") } else if e.dor == "ringe" { smaa.append("ringeklokke") }
        let under: String = smaa.joined(separator: " · ")
        return Button(action: { styring.gaaInn(e.id) }) {
            HStack(spacing: 12) {
                Text("\(e.etg)").font(.archivo(16, vekt: 900)).foregroundColor(Tema.lys)
                    .frame(width: 34, height: 34).background(RoundedRectangle(cornerRadius: 9).fill(Tema.morkBlekk))
                VStack(alignment: .leading, spacing: 2) {
                    Text(e.navn).font(.archivo(17, vekt: 800))
                    Text(under).font(.archivo(12, vekt: 700)).opacity(0.65)
                }
                Spacer(minLength: 4)
            }
            .foregroundColor(e.her ? Tema.morkBlekk : Tema.blekk)
            .padding(.horizontal, 12).frame(minHeight: 58)
            .background(RoundedRectangle(cornerRadius: 14).fill(e.her ? Tema.gul : Tema.kort))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.blekk, lineWidth: 2))
        }
        .buttonStyle(.plain)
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

    // MARK: Din egen profil

    private func minProfil(_ p: EtasjeProfil) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                profiltopp(p)
                romtittel("Merker")
                laasliste(p.merker.filter { $0.har }, medFarge: true)
                romtittel("Venner")
                Text(p.venner.isEmpty ? "Ingen ennå" : p.venner.joined(separator: ", ")).font(.archivo(14, vekt: 700))
                romtittel("Hylla mi – trykk for å bytte ting")
                tingrutenett(p.hylle) { t in styring.profilValg(["pv": t.id]) }
                romtittel("Tittel")
                laasbrikker(p.titler, nokkel: "pt")
                romtittel("Motto")
                flyt(mottovalg(p), nokkel: "pm")
                romtittel("Farge på kortet")
                profilfarger(p)
                romtittel("Dansetrinn")
                Text("De som er markert, bruker du på dansegulvet. Låste trinn låses opp ved å spille.").font(.archivo(13, vekt: 600)).opacity(0.7).fixedSize(horizontal: false, vertical: true)
                laasbrikker(p.dans, nokkel: "pdans")
                if !p.melding.isEmpty { Text(p.melding).font(.archivo(13, vekt: 800)) }
                romtittel("Kjæledyr")
                dyrevalg(p)
                romtittel("Slik får du resten")
                laasliste(laaste(p), medFarge: false)
            }
            .padding(18)
        }
        .background(Tema.papir.ignoresSafeArea())
        .foregroundColor(Tema.blekk)
    }

    private func mottovalg(_ p: EtasjeProfil) -> [EtasjeLaas] {
        var ut: [EtasjeLaas] = []
        for (i, tekst) in p.mottoer.enumerated() {
            ut.append(EtasjeLaas(id: String(i), navn: tekst, hvordan: "", farge: "", har: true, valgt: i == p.motto, pris: 0))
        }
        return ut
    }

    /// Alt som er låst, med hvordan det låses opp. Hver rad får egen id, for merker, titler og dansetrinn teller hver for seg.
    private func laaste(_ p: EtasjeProfil) -> [EtasjeLaas] {
        var ut: [EtasjeLaas] = []
        for m in p.merker where !m.har { ut.append(m) }
        for t in p.titler where !t.har { ut.append(t) }
        for d in p.dans where !d.har { ut.append(d) }
        return ut
    }

    private func profiltopp(_ p: EtasjeProfil) -> some View {
        let tittel: String = p.titler.first(where: { $0.valgt })?.navn ?? ""
        let motto: String = p.motto < p.mottoer.count ? p.mottoer[p.motto] : ""
        let kortfarge: Color = Color(UIColor(cgColor: SvgListe.farge(p.farge) ?? SvgListe.svart))
        return HStack(alignment: .top, spacing: 14) {
            Group {
                if let b = p.bilde { Image(uiImage: b).resizable().scaledToFit() } else { Color.clear }
            }
            .frame(width: 92, height: 150)
            .background(RoundedRectangle(cornerRadius: 14).fill(Tema.lys))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 2))
            VStack(alignment: .leading, spacing: 5) {
                Text("Deg").font(.archivo(26, vekt: 900))
                Text("Nivå \(p.niva) · \(tittel)").font(.archivo(14, vekt: 800))
                Text("«\(motto)»").font(.archivo(15, vekt: 700))
                Text(p.poeng).font(.archivo(12, vekt: 600)).opacity(0.7)
                Text("\(p.stat[0]) kvelder · \(p.stat[1]) seire · \(p.stat[2]) sjeldne").font(.archivo(12, vekt: 800))
                Text("\(p.saldo) vorskroner").font(.archivo(12, vekt: 800))
            }
            .foregroundColor(Tema.morkBlekk)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16).fill(kortfarge))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Tema.blekk, lineWidth: 2))
    }

    /// Valg som brikker som brytes over flere linjer
    private func flyt(_ valg: [EtasjeLaas], nokkel: String) -> some View {
        let kolonner: [GridItem] = [GridItem(.adaptive(minimum: 130), spacing: 8)]
        return LazyVGrid(columns: kolonner, alignment: .leading, spacing: 8) {
            ForEach(valg) { v in
                let tekst: String = v.har ? v.navn : v.pris > 0 ? "\(v.navn) · kjøp for \(v.pris)" : "\(v.navn) · låst"
                brikke(tekst, fylt: v.valgt) { styring.profilValg([nokkel: v.id]) }
                    .opacity(v.har || v.pris > 0 ? 1 : 0.55)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func laasbrikker(_ valg: [EtasjeLaas], nokkel: String) -> some View {
        // Låste titler kan ikke velges; låste dansetrinn kan trykkes på for å se hvordan de låses opp
        flyt(nokkel == "pt" ? valg.filter { $0.har } : valg, nokkel: nokkel)
    }

    private func laasliste(_ rader: [EtasjeLaas], medFarge: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(rader.enumerated()), id: \.offset) { par in
                HStack(spacing: 8) {
                    if medFarge {
                        Circle().fill(Color(UIColor(cgColor: SvgListe.farge(par.element.farge) ?? SvgListe.svart)))
                            .frame(width: 18, height: 18).overlay(Circle().stroke(Tema.blekk, lineWidth: 1.5))
                    }
                    Text(par.element.navn).font(.archivo(14, vekt: 800))
                    if !par.element.hvordan.isEmpty { Text(par.element.hvordan).font(.archivo(12, vekt: 600)).opacity(0.65).lineLimit(2) }
                }
            }
        }
    }

    private func profilfarger(_ p: EtasjeProfil) -> some View {
        HStack(spacing: 8) {
            ForEach(p.farger, id: \.self) { f in
                Button(action: { styring.profilValg(["pf": f]) }) {
                    Circle().fill(Color(UIColor(cgColor: SvgListe.farge(f) ?? SvgListe.svart)))
                        .frame(width: 34, height: 34)
                        .overlay(Circle().stroke(Tema.blekk, lineWidth: f == p.farge ? 4 : 1.5))
                }
                .buttonStyle(.plain).accessibilityLabel(f)
            }
        }
    }

    private func dyrevalg(_ p: EtasjeProfil) -> some View {
        let ingen = EtasjeLaas(id: "", navn: "Ingen", hvordan: "", farge: "", har: true, valgt: !p.dyr.contains(where: { $0.valgt }), pris: 0)
        return flyt([ingen] + p.dyr, nokkel: "pd")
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
                Text("Nivå \(k.niva) · \(k.tittel)").font(.archivo(14, vekt: 800)).opacity(0.7)
                Text("«\(k.motto)»").font(.archivo(15, vekt: 700))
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
