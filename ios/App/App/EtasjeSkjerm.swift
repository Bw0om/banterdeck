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

struct EtasjeKort: Identifiable {
    let id: String, navn: String, tittel: String, motto: String
    let niva: Int
    var venn: Bool
    let bilde: UIImage?

    init?(_ json: String) {
        guard let data = json.data(using: .utf8), let d = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let id = d["id"] as? String else { return nil }
        self.id = id
        navn = d["navn"] as? String ?? id
        tittel = d["tittel"] as? String ?? ""
        motto = d["motto"] as? String ?? ""
        niva = (d["niva"] as? NSNumber)?.intValue ?? 1
        venn = (d["venn"] as? NSNumber)?.boolValue ?? false
        bilde = EtasjeMotor.figurbilde(d["figur"] as? String ?? "")
    }
}

struct EtasjeValg: Identifiable {
    let id: String, navn: String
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
    var visEtasjer: Bool = false
    var kort: EtasjeKort? = nil

    @ObservationIgnored let motor = EtasjeMotor()
    @ObservationIgnored weak var flate: EtasjeFlate?
    @ObservationIgnored private var klokke: Timer?
    @ObservationIgnored private var forrige: CFTimeInterval = 0
    @ObservationIgnored private var kortId: String = ""
    @ObservationIgnored private var henterEtasjer: Bool = false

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
        if b.oppgang && !henterEtasjer {
            henterEtasjer = true
            motor.kall("etasjer") { [weak self] tekst in
                self?.henterEtasjer = false
                self?.etasjer = EtasjeRad.les(tekst)
                self?.visEtasjer = true
            }
        }
        if b.kort != kortId {
            kortId = b.kort
            if b.kort.isEmpty { kort = nil } else { hentKort() }
        }
    }

    private func hentKort() {
        motor.kall("kort") { [weak self] tekst in self?.kort = EtasjeKort(tekst) }
    }

    func trykk(_ p: CGPoint, _ merke: String) {
        Haptikk.trykk()
        motor.kall("trykk", [Double(p.x), Double(p.y), merke])
    }
    func si(_ i: Int) { Haptikk.valg(); motor.kall("klikk", ["prat", ["si": String(i)]]) }
    func gjor(_ id: String) { Haptikk.valg(); motor.kall("klikk", ["prat", ["gjor": id]]) }
    func lik() { Haptikk.trykk(); motor.kall("klikk", ["likk", [String: String]()]) }
    func aapneGave() { Haptikk.melding(.success); motor.kall("klikk", ["gave", ["aapne": "1"]]) }
    func gaaInn(_ id: String) { visEtasjer = false; motor.kall("gaaInn", [id]) }
    func kortValg(_ h: String) {
        motor.kall("kortValg", [h])
        if h == "venn" { hentKort() }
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
            EtasjeFlateVisning(s: styring).frame(maxWidth: .infinity, maxHeight: .infinity)
            bunn
        }
        .background(Tema.papir.ignoresSafeArea())
        .foregroundColor(Tema.blekk)
        .onAppear { styring.start() }
        .onDisappear { styring.stopp() }
        .sheet(isPresented: $s.visEtasjer) { oppgang.presentationDetents([.medium, .large]) }
        .sheet(item: $s.kort, onDismiss: { styring.kortValg("lukk") }) { k in profilkort(k).presentationDetents([.medium]) }
    }

    private var topp: some View {
        HStack(spacing: 10) {
            Text(styring.tittel).font(.archivo(18, vekt: 900)).lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 8)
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

    private func profilkort(_ k: EtasjeKort) -> some View {
        VStack(alignment: .leading, spacing: 14) {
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
            HStack(spacing: 8) {
                brikke(k.venn ? "Fjern venn" : "Legg til venn", fylt: true) { styring.kortValg("venn") }
                brikke("Lukk", fylt: false) { styring.kortValg("lukk") }
            }
            Text("Bytting og gaver kommer i neste steg.").font(.archivo(12, vekt: 600)).opacity(0.55)
            Spacer(minLength: 0)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tema.papir.ignoresSafeArea())
        .foregroundColor(Tema.blekk)
    }
}
