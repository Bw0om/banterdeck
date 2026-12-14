import Foundation
import Observation
import SwiftUI
import WebKit

/// Kontoen i appen: innloggingen (Logg inn med Apple hos romverten på Cloudflare) og kallene som trenger den.
/// Før gikk alt dette gjennom nettsiden (window.BDKonto / __mvKonto / __mvPluss); nå snakker appen med serveren selv.
/// Innloggingen ligger der nettsiden også speiler den (Capacitor Preferences → UserDefaults), så de sidene som
/// fortsatt er nettside ser samme konto – og den som alt er logget inn, er det fortsatt etter oppdateringen.
@MainActor
@Observable
final class Konto {
    static let delt = Konto()

    /// Innloggingen hos romverten. Tom = ikke logget inn.
    private(set) var token = ""
    private(set) var brukernavn = ""
    var innlogget: Bool { !token.isEmpty }
    /// Eierens konto (id i ADMIN_BRUKERE på serveren). Serveren avgjør; appen spør én gang per innlogging.
    private(set) var erAdmin = false
    /// Kundenummeret: adressen til leiligheten din. Det kundestøtte finner deg med (Apple skjuler ofte e-posten).
    private(set) var kundenr = ""
    func settKundenr(_ pid: String) { if kundenr != pid { kundenr = pid } }
    @ObservationIgnored private var adminSpurtFor = ""

    private static let oktNokkel = "CapacitorStorage.bd_session"
    private static let brukerNokkel = "CapacitorStorage.bd_bruker"
    @ObservationIgnored private let okt: URLSession

    private init() {
        let k = URLSessionConfiguration.default
        k.requestCachePolicy = .reloadIgnoringLocalCacheData
        k.timeoutIntervalForRequest = 15
        okt = URLSession(configuration: k)
        les()
    }

    /// Leser innloggingen fra telefonens lager. Nettsiden kan ha endret den (logget ut fra en nettside), så den som
    /// trenger et ferskt svar kaller denne først.
    func les() {
        let s = Self.lagret(Self.oktNokkel)
        // Bare kontoene hos romverten finnes i appen (sky: true); en gammel e-postinnlogging er over
        token = s?["sky"] as? Bool == true ? (s?["access_token"] as? String ?? "") : ""
        brukernavn = token.isEmpty ? "" : (Self.lagret(Self.brukerNokkel)?["brukernavn"] as? String ?? "")
    }

    private static func lagret(_ nokkel: String) -> [String: Any]? {
        guard let t = UserDefaults.standard.string(forKey: nokkel), let d = t.data(using: .utf8) else { return nil }
        return (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
    }
    private static func lagre(_ nokkel: String, _ v: [String: Any]?) {
        guard let v, let d = try? JSONSerialization.data(withJSONObject: v), let t = String(data: d, encoding: .utf8) else {
            UserDefaults.standard.removeObject(forKey: nokkel); return
        }
        UserDefaults.standard.set(t, forKey: nokkel)
    }

    // MARK: Kall til serveren

    /// Et kall til romverten med innloggingen. Svaret er alltid en ordbok: «feil» (og «melding») når det ikke gikk,
    /// «status» er HTTP-koden (0 = ingen kontakt). `base` er for det som bare finnes på nettsidens server (RomKlient.base).
    func api(_ sti: String, post body: [String: Any]? = nil, erPost: Bool = false, lang: String = "no", sporring: [String: String] = [:], base: URL? = nil) async -> [String: Any] {
        let en = lang == "en"
        var adresse: URL = (base ?? RomKlient.sky).appendingPathComponent(sti)
        if !sporring.isEmpty, var deler = URLComponents(url: adresse, resolvingAgainstBaseURL: false) {
            deler.queryItems = sporring.map { URLQueryItem(name: $0.key, value: $0.value) }
            adresse = deler.url ?? adresse
        }
        var r = URLRequest(url: adresse)
        r.httpMethod = (body != nil || erPost) ? "POST" : "GET"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.setValue(en ? "en" : "no", forHTTPHeaderField: "x-lang")
        if !token.isEmpty { r.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        if let body { r.httpBody = try? JSONSerialization.data(withJSONObject: body) }
        guard let (data, svar) = try? await okt.data(for: r) else {
            return ["feil": "nett", "status": 0, "melding": en ? "No connection. Try again." : "Ingen kontakt. Prøv igjen."]
        }
        let status = (svar as? HTTPURLResponse)?.statusCode ?? 0
        var d = ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any]) ?? [:]
        d["status"] = status
        if !(200..<300).contains(status) {
            if (d["feil"] as? String ?? "").isEmpty { d["feil"] = "server" }
            if (d["melding"] as? String ?? "").isEmpty { d["melding"] = en ? "Something went wrong. Try again." : "Noe gikk galt. Prøv igjen." }
        }
        return d
    }

    // MARK: Admin

    /// Skal Admin-knappen vises? Spør serveren første gang, og på nytt når en annen konto logger inn.
    func sjekkAdmin() async {
        guard !token.isEmpty else { erAdmin = false; adminSpurtFor = ""; Utbedre.delt.oppdater(); return }
        guard adminSpurtFor != token else { return }
        // En annen konto enn den vi sist spurte for: ingen knapp før serveren har svart ja for akkurat denne
        if erAdmin { erAdmin = false }
        let t = token
        let d = await api("api/statistikk", sporring: ["sjekk": "1"])
        guard t == token, (d["status"] as? Int ?? 0) != 0 else { return }
        adminSpurtFor = t
        erAdmin = d["ok"] as? Bool ?? false
        Utbedre.delt.oppdater()
    }

    // MARK: Inn og ut

    /// Logg inn med Apple: romverten sjekker Apples id-token og gir en innlogging. «brukernavn» er tomt for en ny konto.
    func apple(idToken: String, nonce: String, lang: String) async -> [String: Any] {
        var d = await api("api/konto/apple", post: ["id_token": idToken, "nonce": nonce], lang: lang)
        guard let t = d["access_token"] as? String, !t.isEmpty else {
            if (d["feil"] as? String ?? "").isEmpty { d["feil"] = "apple" }
            return d
        }
        token = t
        brukernavn = d["brukernavn"] as? String ?? ""
        Self.lagre(Self.oktNokkel, ["access_token": t, "sky": true])
        let id = (d["user"] as? [String: Any])?["id"] as? String ?? ""
        Self.lagre(Self.brukerNokkel, id.isEmpty ? nil : ["id": id, "email": "", "brukernavn": brukernavn])
        siTilNett()
        return ["ok": true, "brukernavn": brukernavn]
    }

    /// Velg eller endre brukernavn – serveren sjekker at det er ledig
    func settBrukernavn(_ navn: String, lang: String) async -> [String: Any] {
        let d = await api("api/konto/brukernavn", post: ["brukernavn": navn], lang: lang)
        guard d["ok"] as? Bool == true else { return d }
        brukernavn = d["brukernavn"] as? String ?? navn
        if var u = Self.lagret(Self.brukerNokkel) { u["brukernavn"] = brukernavn; Self.lagre(Self.brukerNokkel, u) }
        siTilNett()
        return d
    }

    func loggUt() {
        guard innlogget else { return }
        kundenr = ""
        let gammel = token
        Task { [okt] in
            var r = URLRequest(url: RomKlient.sky.appendingPathComponent("api/konto/ut"))
            r.httpMethod = "POST"
            r.setValue("Bearer " + gammel, forHTTPHeaderField: "Authorization")
            _ = try? await okt.data(for: r)
        }
        token = ""; brukernavn = ""
        Self.lagre(Self.oktNokkel, nil); Self.lagre(Self.brukerNokkel, nil)
        siTilNett()
    }

    /// Sidene som fortsatt er nettside leser kontoen fra nettleserlageret: de får samme innlogging som appen har.
    /// (Faller bort sammen med nettsiden.)
    private func siTilNett() {
        guard let w = SkallViewController.delt?.spillNett else { return }
        let js = "var K = window.BDKonto; if (K && K.lagre) { K.lagre(t ? { access_token: t, sky: true } : null); if (t && K.bruker) K.bruker(true); document.dispatchEvent(new CustomEvent('bd:bruker-endret')); }"
        w.callAsyncJavaScript(js, arguments: ["t": token], in: nil, in: .page, completionHandler: nil)
    }
}

/// «Admin» under profilen: bare eierens konto ser den (serveren svarer på api/statistikk?sjekk=1, og svaret lagres ikke).
/// Åpner adminsidene i appen: statistikk, Pluss og gavekoder, og forslagene (AdminSkjerm i DegSkjerm.swift).
struct AdminKnapp: View {
    var engelsk = false
    @State private var vis = false

    var body: some View {
        let konto = Konto.delt
        Group {
            if konto.erAdmin {
                Button {
                    Haptikk.valg()
                    vis = true
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "wrench.and.screwdriver.fill").font(.system(size: 15, weight: .bold))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Admin").font(.archivo(17, vekt: 800))
                            Text(engelsk ? "Statistics, Pluss, gift codes and suggestions" : "Statistikk, Pluss, gavekoder og forslag")
                                .font(.archivo(13, vekt: 600)).opacity(0.65).lineLimit(2).multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).opacity(0.5)
                    }
                    .padding(.horizontal, 16).frame(minHeight: 58)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Tema.lys))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 3))
                    .foregroundColor(Tema.morkBlekk)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("admin")
                .fullScreenCover(isPresented: $vis) {
                    AdminSkjerm(engelsk: engelsk, lukk: { vis = false })
                }
            }
        }
        .task(id: konto.token) { await konto.sjekkAdmin() }
    }
}

/// Unikt kjæledyr: de som har Pluss før fristen, skriver ett ønske. Eieren tegner dyret og legger det på kontoen.
struct DyrOnske: View {
    @State private var kan = false
    @State private var gitt = false
    @State private var lagret = ""
    @State private var tekst = ""
    @State private var melding = ""
    @State private var sender = false

    var body: some View {
        let konto = Konto.delt
        Group {
            if kan || !lagret.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Unikt kjæledyr").font(.archivo(17, vekt: 900))
                    if gitt {
                        Text("Dyret ditt er klart. Du finner det under Kjæledyr.").font(.archivo(13, vekt: 600)).opacity(0.7)
                    } else if !kan {
                        Text("Ønsket ditt: " + lagret).font(.archivo(13, vekt: 600)).opacity(0.7).fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text("Du har Pluss fra starten, så du får et dyr ingen kan kjøpe. Skriv hvilket dyr du ønsker deg innen 12. februar.")
                            .font(.archivo(13, vekt: 600)).opacity(0.7).fixedSize(horizontal: false, vertical: true)
                        TextField("For eksempel en rød panda", text: $tekst)
                            .font(.archivo(16, vekt: 700)).submitLabel(.send).onSubmit(send)
                            .padding(.horizontal, 12).frame(minHeight: 46)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Tema.papir))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Tema.morkBlekk, lineWidth: 2))
                            .accessibilityIdentifier("dyronske-tekst")
                        Button(action: send) {
                            Text(sender ? "Sender …" : lagret.isEmpty ? "Send ønsket" : "Endre ønsket").font(.archivo(15, vekt: 900))
                                .frame(maxWidth: .infinity).frame(minHeight: 46)
                                .background(RoundedRectangle(cornerRadius: 10).fill(Tema.gul))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Tema.morkBlekk, lineWidth: 2))
                        }
                        .buttonStyle(.plain).disabled(sender).accessibilityIdentifier("dyronske-send")
                        if !melding.isEmpty { Text(melding).font(.archivo(13, vekt: 800)).fixedSize(horizontal: false, vertical: true) }
                    }
                }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 14).fill(Tema.lys))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 3))
                .foregroundColor(Tema.morkBlekk)
            }
        }
        .task(id: konto.token) { await hent() }
    }

    private func hent() async {
        guard Konto.delt.innlogget else { kan = false; lagret = ""; return }
        let d = await Konto.delt.api("api/konto/dyronske")
        guard (d["feil"] as? String ?? "").isEmpty else { return }
        kan = d["kan"] as? Bool ?? false
        gitt = d["gitt"] as? Bool ?? false
        lagret = d["tekst"] as? String ?? ""
        if tekst.isEmpty { tekst = lagret }
    }

    private func send() {
        let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sender, !t.isEmpty else { return }
        sender = true; melding = ""
        Task {
            let d = await Konto.delt.api("api/konto/dyronske", post: ["tekst": t])
            sender = false
            if (d["feil"] as? String ?? "").isEmpty {
                lagret = d["tekst"] as? String ?? t
                melding = "Ønsket er sendt. Du kan endre det fram til fristen."
                Haptikk.melding(.success)
            } else {
                melding = d["melding"] as? String ?? "Det gikk ikke. Prøv igjen."
            }
        }
    }
}

/// Kundenummeret ditt, til å kopiere når du skriver til oss. Vises i grupper på fire: ABCD-EFGH-JKLM
struct Kundenummer: View {
    @State private var kopiert = false

    var body: some View {
        let konto = Konto.delt
        Group {
            if konto.innlogget && !konto.kundenr.isEmpty {
                let vist: String = Kundenummer.vis(konto.kundenr)
                Button {
                    UIPasteboard.general.string = vist
                    kopiert = true
                    Haptikk.melding(.success)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { kopiert = false }
                } label: {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Kundenummer").font(.archivo(13, vekt: 700)).opacity(0.65)
                            Text(vist).font(.archivo(17, vekt: 800)).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        Spacer(minLength: 8)
                        Text(kopiert ? "Kopiert ✓" : "Kopier").font(.archivo(13, vekt: 800)).opacity(0.65)
                    }
                    .padding(.horizontal, 16).frame(minHeight: 58)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Tema.lys))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk.opacity(0.25), lineWidth: 1.5))
                    .foregroundColor(Tema.morkBlekk)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("kundenummer")
            }
        }
    }

    static func vis(_ pid: String) -> String {
        let tegn: [Character] = Array(pid.uppercased())
        var deler: [String] = []
        var i: Int = 0
        while i < tegn.count { deler.append(String(tegn[i..<min(i + 4, tegn.count)])); i += 4 }
        return deler.joined(separator: "-")
    }
}

// MARK: - Trykk og utbedre (bare eierens konto)

/// Eierens verktøy-knapp: ligger i et eget, gjennomsiktig vindu over hele appen (også over ark og dialoger).
/// Trykk på den, så på det du vil ha bedre: appen tar et lite skjermbilde med en ring rundt stedet, finner hva som
/// ligger der (tilgjengelighetsnavnet), og du skriver hva som skal bli bedre. Lappen havner i Admin → Innboks
/// (api/admin/utbedre). Bare kontoen serveren sier er admin, ser knappen.
@MainActor
final class Utbedre {
    static let delt = Utbedre()
    private var vindu: UtbedreVindu?
    private weak var kontroller: UtbedreKontroller?

    /// Viser eller fjerner knappen etter hva serveren har sagt om kontoen
    func oppdater() {
        if Konto.delt.erAdmin { vis() }
        else if let v = vindu { v.isHidden = true; vindu = nil }
    }

    private func alleVinduer() -> [UIWindow] {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
    }
    private func hovedVindu() -> UIWindow? {
        let v = alleVinduer().filter { !($0 is UtbedreVindu) }
        return v.first { $0.isKeyWindow } ?? v.first
    }

    private func vis() {
        guard vindu == nil, let hoved = hovedVindu(), let scene = hoved.windowScene else { return }
        let v = UtbedreVindu(windowScene: scene)
        v.windowLevel = .alert + 1
        v.backgroundColor = .clear
        let k = UtbedreKontroller()
        k.trykket = { [weak self] p in self?.trykket(p) }
        v.rootViewController = k
        v.isHidden = false
        vindu = v
        kontroller = k
    }

    /// Hvor i appen du er: fanen, og arket eller skjermen som ligger øverst
    private func skjerm(_ hoved: UIWindow) -> String {
        var deler: [String] = []
        if let s = SkallViewController.delt { deler.append(s.valgtFane) }
        var topp: UIViewController? = hoved.rootViewController
        while let p = topp?.presentedViewController { topp = p }
        if let t = topp, t !== hoved.rootViewController {
            var navn = String(describing: type(of: t))
            if let a = navn.firstIndex(of: "<") { navn = String(navn[navn.index(after: a)...]).components(separatedBy: CharacterSet(charactersIn: "<>,")).first ?? navn }
            deler.append(navn)
        }
        return deler.joined(separator: " · ")
    }

    /// Det minste tilgjengelighetselementet med navn eller id som dekker punktet (SwiftUI-knapper og -tekster har sine egne)
    private func element(ved p: CGPoint, i rot: UIView) -> (String, String) {
        var beste: (id: String, navn: String, areal: CGFloat) = ("", "", .greatestFiniteMagnitude)
        func gaa(_ o: NSObject, _ dybde: Int) {
            guard dybde < 40 else { return }
            if let v = o as? UIView, v.isHidden || v.alpha < 0.01 { return }
            let r: CGRect = o.accessibilityFrame
            if r.contains(p) {
                let navn: String = o.accessibilityLabel ?? ""
                let id: String = (o as? UIAccessibilityIdentification)?.accessibilityIdentifier ?? ""
                let areal: CGFloat = r.width * r.height
                if (!navn.isEmpty || !id.isEmpty) && areal < beste.areal { beste = (id, navn, areal) }
            }
            if let el = o.accessibilityElements as? [NSObject] {
                for e in el { gaa(e, dybde + 1) }
            } else {
                let n: Int = o.accessibilityElementCount()
                if n != NSNotFound && n > 0 {
                    for i in 0..<min(n, 300) { if let e = o.accessibilityElement(at: i) as? NSObject { gaa(e, dybde + 1) } }
                }
            }
            if let v = o as? UIView { for u in v.subviews { gaa(u, dybde + 1) } }
        }
        gaa(rot, 0)
        return (beste.id, beste.navn)
    }

    private func trykket(_ p: CGPoint) {
        guard let hoved = hovedVindu() else { return }
        // Hva som ligger der du trykket: tilgjengelighetsnavnet og -id-en, hvis det har noen
        let (id, navn) = element(ved: p, i: hoved)
        // Skjermbildet, med en ring rundt stedet, i én skala (lite nok til å sendes)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let bilde = UIGraphicsImageRenderer(bounds: hoved.bounds, format: format).image { c in
            hoved.drawHierarchy(in: hoved.bounds, afterScreenUpdates: false)
            let ring = UIBezierPath(ovalIn: CGRect(x: p.x - 26, y: p.y - 26, width: 52, height: 52))
            ring.lineWidth = 5
            UIColor(red: 1, green: 0.357, blue: 0.122, alpha: 1).setStroke()   // oransje
            ring.stroke()
        }
        let data = bilde.jpegData(compressionQuality: 0.5) ?? Data()
        let bildeUrl = data.count < 280_000 ? "data:image/jpeg;base64," + data.base64EncodedString() : ""
        let hvor = skjerm(hoved)
        let en = (SkallViewController.delt?.spraak == "en")
        let tittel = navn.isEmpty ? (en ? "What should be better?" : "Hva skal bli bedre?") : (en ? "Improve: " : "Utbedre: ") + navn
        let felt = SkriveDialog.Felt(navn: "tekst", plass: en ? "Write what should be better" : "Skriv hva som skal bli bedre", maks: 1000, verdi: "")
        SkriveDialog.vis(tittel: tittel, felter: [felt], knapp: en ? "Send to the inbox" : "Send til innboksen", avbryt: en ? "Cancel" : "Avbryt") { [weak self] svar in
            let tekst: String = svar["tekst"] ?? ""
            guard !tekst.isEmpty else { return }
            let i = Bundle.main.infoDictionary ?? [:]
            let versjon = "\(i["CFBundleShortVersionString"] as? String ?? "") (\(i["CFBundleVersion"] as? String ?? ""))"
            let kropp: [String: Any] = ["tekst": tekst, "skjerm": hvor, "versjon": versjon, "bilde": bildeUrl,
                                        "ting": ["id": id, "navn": navn, "type": "", "x": Int(p.x), "y": Int(p.y)]]
            Task { @MainActor in
                let d = await Konto.delt.api("api/admin/utbedre", post: kropp, lang: en ? "en" : "no", base: RomKlient.base)
                let ok = d["ok"] as? Bool == true
                Haptikk.melding(ok ? .success : .error)
                self?.kontroller?.beskjed(ok ? (en ? "In the inbox" : "Lagt i innboksen") : (d["melding"] as? String ?? (en ? "That didn't work" : "Det gikk ikke")))
            }
        }
    }
}

/// Vinduet slipper gjennom alle trykk som ikke treffer knappen eller trykkelaget
private final class UtbedreVindu: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let h = super.hitTest(point, with: event)
        return h === rootViewController?.view ? nil : h
    }
}

/// Knappen (kan dras dit den er i veien minst), laget som fanger trykket, og en kort beskjed etterpå
private final class UtbedreKontroller: UIViewController {
    var trykket: ((CGPoint) -> Void)?
    private let knapp = UIButton(type: .system)
    private let lag = UIView()
    private let banner = UILabel()
    private let beskjedTekst = UILabel()
    private var flyttet = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        let blekk = UIColor(red: 0.086, green: 0.071, blue: 0.059, alpha: 1)

        lag.backgroundColor = blekk.withAlphaComponent(0.18)
        lag.isHidden = true
        lag.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(fanget(_:))))
        view.addSubview(lag)

        banner.text = (SkallViewController.delt?.spraak == "en") ? "Tap what you want improved" : "Trykk på det du vil utbedre"
        banner.font = .systemFont(ofSize: 15, weight: .heavy)
        banner.textAlignment = .center
        banner.backgroundColor = UIColor(red: 1, green: 0.824, blue: 0.247, alpha: 1)   // gul
        banner.textColor = blekk
        banner.layer.cornerRadius = 12
        banner.layer.borderWidth = 2.5
        banner.layer.borderColor = blekk.cgColor
        banner.clipsToBounds = true
        lag.addSubview(banner)

        beskjedTekst.font = .systemFont(ofSize: 15, weight: .heavy)
        beskjedTekst.textAlignment = .center
        beskjedTekst.backgroundColor = UIColor(red: 0.388, green: 0.886, blue: 0.659, alpha: 1)   // mint
        beskjedTekst.textColor = blekk
        beskjedTekst.layer.cornerRadius = 12
        beskjedTekst.layer.borderWidth = 2.5
        beskjedTekst.layer.borderColor = blekk.cgColor
        beskjedTekst.clipsToBounds = true
        beskjedTekst.alpha = 0
        view.addSubview(beskjedTekst)

        knapp.setImage(UIImage(systemName: "wrench.and.screwdriver.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .bold)), for: .normal)
        knapp.tintColor = blekk
        knapp.backgroundColor = .white
        knapp.layer.cornerRadius = 23
        knapp.layer.borderWidth = 2.5
        knapp.layer.borderColor = blekk.cgColor
        knapp.accessibilityLabel = (SkallViewController.delt?.spraak == "en") ? "Improve something" : "Utbedre noe"
        knapp.addTarget(self, action: #selector(byttModus), for: .touchUpInside)
        knapp.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(dra(_:))))
        view.addSubview(knapp)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        lag.frame = view.bounds
        let s = view.safeAreaInsets
        banner.frame = CGRect(x: 20, y: s.top + 8, width: view.bounds.width - 40, height: 48)
        beskjedTekst.frame = CGRect(x: 40, y: s.top + 8, width: view.bounds.width - 80, height: 44)
        if !flyttet { knapp.frame = CGRect(x: 12, y: view.bounds.height - s.bottom - 150, width: 46, height: 46) }
    }

    @objc private func byttModus() {
        Haptikk.valg()
        lag.isHidden.toggle()
        view.bringSubviewToFront(knapp)
        knapp.backgroundColor = lag.isHidden ? .white : UIColor(red: 1, green: 0.824, blue: 0.247, alpha: 1)
    }

    @objc private func fanget(_ g: UITapGestureRecognizer) {
        let p = g.location(in: view)
        lag.isHidden = true
        knapp.backgroundColor = .white
        // Laget er borte før skjermbildet tas (det ligger uansett i et annet vindu)
        DispatchQueue.main.async { [weak self] in self?.trykket?(p) }
    }

    @objc private func dra(_ g: UIPanGestureRecognizer) {
        let d = g.translation(in: view)
        g.setTranslation(.zero, in: view)
        flyttet = true
        var c = knapp.center
        c.x = min(max(c.x + d.x, 30), view.bounds.width - 30)
        c.y = min(max(c.y + d.y, view.safeAreaInsets.top + 30), view.bounds.height - 30)
        knapp.center = c
    }

    func beskjed(_ t: String) {
        beskjedTekst.text = t
        view.bringSubviewToFront(beskjedTekst)
        UIView.animate(withDuration: 0.2) { self.beskjedTekst.alpha = 1 }
        UIView.animate(withDuration: 0.3, delay: 2.2, options: []) { self.beskjedTekst.alpha = 0 }
    }
}
