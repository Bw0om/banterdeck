// Skrivedialogen i lekene (visSkjema) – se nederst i filen
import UIKit
import SwiftUI
import WebKit
import Capacitor

/// Skallet: iPhonens egen fanelinje nederst (Spill, Leker, Deg). Hver fane har sin egen skjerm (nettvisning)
/// som lever videre når du bytter fane – rommet fortsetter i Spill mens du kikker i Leker, og et fanetrykk er
/// øyeblikkelig, uten ny sidelasting. Skjermene lages først når fanen åpnes. Linja er iPhonens egen
/// (UITabBarController): på iOS 26 krymper den til en liten knapp når du blar nedover.
final class SkallViewController: UITabBarController, UITabBarControllerDelegate, UIAdaptivePresentationControllerDelegate {
    static weak var delt: SkallViewController?

    let faner = ["spill", "leker", "deg"]
    /// Startsiden for hver fane, per språk (stier i app-pakken, slik Astro bygger dem). Spill er forsiden: «Klar for vors?» med stua,
    /// og rommet når du er i et.
    private let ruter: [String: [String]] = [
        "no": ["no/rom", "no/drinking-games", "no/account"],
        "en": ["room", "drinking-games", "account"]
    ]
    private var visninger: [Int: MittvorsViewController] = [:]
    private var skjultPer: [Int: Bool] = [:]
    private var ventende: [Int: String] = [:]   // adresse en nyopprettet skjerm skal gå til så snart siden er klar
    private(set) var skjult = false
    private var startfaneBrukt = false

    /// Språket sidene bruker. Nettsiden sier fra (Skall.klar), og neste fane åpnes på samme språk.
    var spraak: String {
        get {
            // «Følg telefonen» (språklista på Deg-fanen): telefonens språk gjelder, også om den har byttet siden sist
            if UserDefaults.standard.string(forKey: "mv_spraak_valg") == "auto" { return DegModell.telefonSprak }
            if let l = UserDefaults.standard.string(forKey: "mv_spraak") { return l }
            return DegModell.telefonSprak
        }
        set { UserDefaults.standard.set(newValue, forKey: "mv_spraak") }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        SkallViewController.delt = self
        delegate = self
        Versjon.start()
        view.backgroundColor = UIColor(red: 1, green: 0.973, blue: 0.933, alpha: 1)   // #FFF8EE
        tabBar.tintColor = UIColor(red: 0.776, green: 0.235, blue: 0.067, alpha: 1)   // rust, som den aktive fanen på nettsiden

        // Tre sider i fanelinja. Skjermen til hver fane legges inn i sin side når fanen åpnes første gang.
        let symboler: [(String, String)] = [("die.face.5", "die.face.5.fill"), ("wineglass", "wineglass.fill"), ("person", "person.fill")]
        let navn = ["Spill", "Leker", "Deg"]
        viewControllers = zip(symboler, navn).enumerated().map { (i, p) in
            let vc = UIViewController()
            vc.view.backgroundColor = view.backgroundColor
            vc.tabBarItem = UITabBarItem(title: p.1, image: UIImage(systemName: p.0.0), selectedImage: UIImage(systemName: p.0.1))
            vc.tabBarItem.tag = i
            return vc
        }
        if #available(iOS 26.0, *) {
            tabBarMinimizeBehavior = .onScrollDown   // linja krymper når du blar nedover
        }
        selectedIndex = 0
        visning(0)
        // Appen eier rommet selv (RomStyring.swift): den sier hvilken skjerm Spill-fanen skal vise
        RomStyring.delt.vis = { [weak self] hva, d in self?.romSkjerm(hva, d) }
        // Forsiden er appens egen: den vises med en gang, uten å vente på nettsiden under (som fyller på gjengene når den er klar)
        if RomStyring.paa { romSkjerm("start", [:]) }
        // TV-en (AirPlay): appen ber om skjermen (iOS 27) og sier fra til rommet når den kommer og går
        TvSkjerm.delt.registrer(paa: self)
        TvSkjerm.delt.vedKobling = { _ in Task { @MainActor in RomStyring.delt.tvSjekk() } }
        // Eierens «Trykk og utbedre»-knapp: spør serveren om kontoen er admin med en gang appen starter
        Task { await Konto.delt.sjekkAdmin() }
    }

    override var childForStatusBarStyle: UIViewController? { visninger[selectedIndex] }

    /// Skjermen til en fane – lages første gang fanen åpnes, og starter rett på fanens side
    @discardableResult
    func visning(_ i: Int) -> MittvorsViewController {
        if let v = visninger[i] { return v }
        let sti = (ruter[spraak] ?? ruter["no"]!)[i]
        let v = MittvorsViewController(startSti: sti.isEmpty ? nil : sti)
        v.tilbakeSveip = faner[i] != "spill"
        visninger[i] = v
        if let side = viewControllers?[i] {
            side.addChild(v)
            v.view.translatesAutoresizingMaskIntoConstraints = false
            side.view.addSubview(v.view)
            NSLayoutConstraint.activate([
                v.view.topAnchor.constraint(equalTo: side.view.topAnchor),
                v.view.leadingAnchor.constraint(equalTo: side.view.leadingAnchor),
                v.view.trailingAnchor.constraint(equalTo: side.view.trailingAnchor),
                v.view.bottomAnchor.constraint(equalTo: side.view.bottomAnchor)
            ])
            v.didMove(toParent: side)
            // Deg-fanen: vis det skjermen viste sist med en gang; kontosiden retter det opp når den har lastet
            if faner[i] == "deg", Self.erKontosti(sti, del: nil), let d = DegModell.husket() {
                settDekket(i, true)
                visDeg(d, over: side, nett: v.webView)
            }
            // Leker-fanen: lista ligger i appen (LekeData) og vises med en gang, uten å vente på nettsiden
            if faner[i] == "leker", LekeData.finnes { visEgneLeker(over: side, nett: v.webView) }
        }
        return v
    }
    /// Kontosidens forside (profilen) – den native Deg-skjermen ligger over den
    static func erKontosti(_ sti: String, del: String?) -> Bool {
        let s = sti.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return (s == "no/account" || s == "account") && (del == nil || del == "" || del == "profil")
    }

    /// Hvilken fane en nettvisning hører til (pluginen spør med bridge.viewController)
    func fane(for vc: UIViewController?) -> Int? {
        guard let vc = vc else { return nil }
        return visninger.first { $0.value === vc }?.key
    }

    /// Fanen som er valgt, som id («hjem», «spill», «leker», «deg»)
    var valgtFane: String { faner[min(selectedIndex, faner.count - 1)] }

    func velg(fane: String) {
        guard let i = faner.firstIndex(of: fane) else { return }
        selectedIndex = i
        visning(i)
        oppdaterSkjul()
        setNeedsStatusBarAppearanceUpdate()
    }

    /// Åpne en adresse i fanen den hører til (f.eks. «Spill i rommet» fra en lekeside → Spill-fanen). Skjermen som ba om det, blir der den er.
    func aapne(fane: String, url: String) {
        guard let i = faner.firstIndex(of: fane) else { return }
        // Forsiden på nettet (/ og /no/) er Spill-fanens startskjerm i appen
        let url = fane == "spill" && url.range(of: #"^/(no|en)?/?(\?.*)?$"#, options: .regularExpression) != nil ? "/" + (ruter[spraak] ?? ruter["no"]!)[i] : url
        let fantes = visninger[i] != nil
        velg(fane: fane)
        if fantes { gaa(visninger[i], til: url) } else { ventende[i] = url }   // ny skjerm: siden sier fra når den er klar (Skall.klar) og får adressen da
    }

    /// Siden i en skjerm havnet i en annen fane enn sin egen (programmert navigering): flytt den dit, og send skjermen hjem igjen
    func flytt(fane: String, url: String, fra: UIViewController?) {
        let j = self.fane(for: fra)
        aapne(fane: fane, url: url)
        if let j = j, let hjem = (ruter[spraak] ?? ruter["no"]!)[safe: j] { gaa(visninger[j], til: "/" + hjem) }
    }

    func hentVentende(_ i: Int) -> String? { defer { ventende[i] = nil }; return ventende[i] }

    // MARK: «Figuren din» og «Rommet» – iOS-ark halvveis oppe, så stua bak endres med en gang
    private func visArkHalvt(_ h: UIViewController) {
        if let ark = h.sheetPresentationController {
            ark.detents = [.medium(), .large()]
            ark.prefersGrabberVisible = false
            ark.prefersScrollingExpandsWhenScrolledToEdge = true
            ark.largestUndimmedDetentIdentifier = .medium   // stua bak holdes lys og levende mens arket står halvveis
        }
        Haptikk.valg()
        present(h, animated: true)
    }

    @discardableResult
    func visArk(_ d: [String: Any], fra: UIViewController?) -> UIViewController? {
        guard let i = fane(for: fra), let v = visninger[i] else { return nil }
        let type = d["type"] as? String ?? ""
        if type == "figur" && Konto.delt.innlogget {
            // Den nye figuren bor på kontoen: samme garderobe som på Deg, tegnet av kjernen
            let ark = UIHostingController(rootView: EtasjeGarderobeArk(styring: EtasjeStyring.felles, lukk: { [weak self] in self?.dismiss(animated: true) }))
            ark.modalPresentationStyle = .pageSheet
            (presentedViewController ?? self).present(ark, animated: true)
            return ark
        }
        if type == "figur" {
            // Figuren bor på kontoen (leiligheten): uten konto er det innloggingen som åpnes
            visLoggInn([:], fra: nil)
            return nil
        } else if type == "rom" {
            let m = RomModell(d["data"] as? [String: Any] ?? [:])
            m.nett = v.webView
            let h = UIHostingController(rootView: RomArk(m: m))
            m.pluss = { [weak h, weak v] in h?.dismiss(animated: true) { v?.webView?.evaluateJavaScript("window.__mvRom && window.__mvRom.pluss()", completionHandler: nil) } }
            visArkHalvt(h)
            return h
        }
        return nil
    }

    // MARK: Kontoen – logg inn / ny konto / lenke som ark (LoggInnArk.swift)
    func visLoggInn(_ d: [String: Any], fra: UIViewController?) {
        // Nettsiden i Spill-fanen gjør selve innloggingen om vi ikke vet hvem som spør (arkene for figur/Pluss)
        let i = fane(for: fra) ?? faner.firstIndex(of: "spill") ?? 0
        let v = visning(i)
        let m = KontoModell()
        m.engelsk = spraak == "en"
        if let del = d["del"] as? String, let x = KontoModell.Del(rawValue: del) { m.del = x }
        let h = UIHostingController(rootView: LoggInnArk(m: m))
        m.ferdig = { [weak self, weak h] in
            h?.dismiss(animated: true) {
                // Innlogget: alle skjermene leser kontoen fra samme lager, men Deg-siden må tegnes på nytt for å vise det
                if let s = self, let j = s.faner.firstIndex(of: "deg"), let deg = s.visninger[j] { deg.webView?.reload() }
            }
        }
        if let ark = h.sheetPresentationController { ark.detents = [.large()]; ark.prefersGrabberVisible = false }
        Haptikk.valg()
        (presentedViewController ?? self).present(h, animated: true)
    }

    // MARK: Skrivefelt i lekene – iOS-dialog med feltene i skjemaet (skrøne, låt, ord, tre påstander …)
    private var skjemaMaks: [ObjectIdentifier: Int] = [:]
    func visSkjema(_ d: [String: Any], fra: UIViewController?) {
        guard let i = fane(for: fra), let v = visninger[i], let id = d["id"] as? String, !id.isEmpty else { return }
        let felter = d["felter"] as? [[String: Any]] ?? []
        guard !felter.isEmpty else { return }
        let a = UIAlertController(title: d["tittel"] as? String, message: nil, preferredStyle: .alert)
        for f in felter {
            a.addTextField { [weak self] t in
                t.placeholder = (f["etikett"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? f["plass"] as? String
                t.text = f["verdi"] as? String
                t.autocapitalizationType = .sentences
                t.returnKeyType = felter.count > 1 ? .next : .send
                let maks = f["maks"] as? Int ?? 120
                self?.skjemaMaks[ObjectIdentifier(t)] = maks
                t.addTarget(self, action: #selector(SkallViewController.skjemaKlipp(_:)), for: .editingChanged)
            }
        }
        a.addAction(UIAlertAction(title: d["avbryt"] as? String ?? "Avbryt", style: .cancel))
        a.addAction(UIAlertAction(title: d["knapp"] as? String ?? "Send", style: .default) { [weak self, weak a, weak v] _ in
            guard let self = self, let a = a else { return }
            var verdier: [String: String] = [:]
            for (n, f) in felter.enumerated() {
                let t = (a.textFields?[n].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let nokkel = (f["id"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? (f["navn"] as? String ?? "")
                if !nokkel.isEmpty { verdier[nokkel] = t }
            }
            // Radiovalg (f.eks. «hvilken er løgnen?») tas i et eget valg etterpå
            if let r = d["radio"] as? [String: Any], let navn = r["navn"] as? String, let valg = r["valg"] as? [[String: Any]], !valg.isEmpty {
                let sporsmal: String = (r["sporsmal"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? (self.spraak == "en" ? "Which one is the lie?" : "Hvilken er løgnen?")
                let ferdige: [String: String] = verdier
                MenyVis.vis(sporsmal, lukk: d["avbryt"] as? String ?? "Avbryt") { l in
                    for (i, x) in valg.enumerated() {
                        l.valg(x["tekst"] as? String ?? "", "\(min(i + 1, 50)).circle.fill") {
                            var alle: [String: String] = ferdige
                            alle[navn] = x["v"] as? String ?? ""
                            self.sendSkjema(v, id, alle)
                        }
                    }
                }
                return
            }
            self.sendSkjema(v, id, verdier)
        })
        Haptikk.valg()
        (presentedViewController ?? self).present(a, animated: true)
    }

    private func sendSkjema(_ v: MittvorsViewController?, _ id: String, _ verdier: [String: String]) {
        guard let data = try? JSONSerialization.data(withJSONObject: [id, verdier]), let json = String(data: data, encoding: .utf8) else { return }
        Haptikk.trykk()
        v?.webView?.evaluateJavaScript("window.__mvLek && window.__mvLek.skriv.apply(null, \(json))", completionHandler: nil)
    }

    @objc private func skjemaKlipp(_ f: UITextField) {
        let maks = skjemaMaks[ObjectIdentifier(f)] ?? 120
        if let t = f.text, t.count > maks { f.text = String(t.prefix(maks)) }
    }

    // MARK: «Si noe» – iOS-dialog med tekstfelt (tastaturet håndteres av iOS, feltet forsvinner aldri)
    func visSi(_ d: [String: Any], fra: UIViewController?) {
        guard let i = fane(for: fra), let v = visninger[i] else { return }
        let a = UIAlertController(title: d["tittel"] as? String ?? "Si noe", message: d["tekst"] as? String, preferredStyle: .alert)
        a.addTextField { f in
            f.placeholder = d["plass"] as? String ?? "Maks 40 tegn …"
            f.autocapitalizationType = .sentences
            f.returnKeyType = .send
            f.addTarget(self, action: #selector(self.siMaks(_:)), for: .editingChanged)
        }
        a.addAction(UIAlertAction(title: d["avbryt"] as? String ?? "Avbryt", style: .cancel))
        a.addAction(UIAlertAction(title: d["send"] as? String ?? "Send", style: .default) { [weak a, weak v] _ in
            let t = (a?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty, let data = try? JSONSerialization.data(withJSONObject: [t]), let json = String(data: data, encoding: .utf8) else { return }
            Haptikk.trykk()
            v?.webView?.evaluateJavaScript("window.__mvStua && window.__mvStua.si(\(json)[0])", completionHandler: nil)
        })
        (presentedViewController ?? self).present(a, animated: true)
    }

    @objc private func siMaks(_ f: UITextField) {
        if let t = f.text, t.count > 40 { f.text = String(t.prefix(40)) }
    }

    // MARK: Pluss – kjøp med App Store (PlussArk.swift)
    private var plussModell: PlussModell?
    func visPluss(_ d: [String: Any], fra: UIViewController?) {
        guard let i = fane(for: fra), let v = visninger[i] else { return }
        let m = PlussModell()
        m.engelsk = spraak == "en"
        plussModell = m
        let h = UIHostingController(rootView: PlussArk(m: m))
        m.loggInn = { [weak self, weak h] in h?.dismiss(animated: true) { self?.visLoggInn([:], fra: nil) } }
        let fraDeg = faner[i] == "deg"
        m.ferdig = { [weak h, weak v] in
            // Pluss er på plass: siden får beskjed (rommet skrur på Pluss), og arket går bort etter et øyeblikk. Deg-siden tegnes på nytt.
            v?.webView?.evaluateJavaScript("window.__mvPluss && window.__mvPluss.ferdig()", completionHandler: nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { h?.dismiss(animated: true) { if fraDeg { v?.webView?.reload() } } }
        }
        if let ark = h.sheetPresentationController { ark.detents = [.large()]; ark.prefersGrabberVisible = false }
        Haptikk.valg()
        (presentedViewController ?? self).present(h, animated: true)
    }

    /// Pluss-tilbudet fra appens eget rom (verten prøvde å starte en Pluss-lek)
    func visPlussFraRom() {
        guard let i = faner.firstIndex(of: "spill"), let v = visninger[i] else { return }
        visPluss([:], fra: v)
    }

    // MARK: Inviter – iPhonens eget delingsark (AirDrop, Meldinger, Snap …)
    func del(tekst: String, url: String, png: String = "") {
        var ting: [Any] = [tekst]
        if let u = URL(string: url) { ting.append(u) }
        // Kveldens oppsummering: story-bildet (PNG) deles med – Snap, Insta, AirDrop, Meldinger
        if !png.isEmpty, let data = Data(base64Encoded: png), let bilde = UIImage(data: data) { ting.insert(bilde, at: 0) }
        let ark = UIActivityViewController(activityItems: ting, applicationActivities: nil)
        ark.excludedActivityTypes = [.addToReadingList, .assignToContact, .print, .saveToCameraRoll]
        ark.popoverPresentationController?.sourceView = view
        ark.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.maxY - 80, width: 1, height: 1)
        Haptikk.valg()
        (presentedViewController ?? self).present(ark, animated: true)
    }

    /// En mittvors-lenke åpnet appen (AirDrop, Meldinger, QR): rommet åpnes i Spill-fanen, resten av appen står som før
    func aapneLenke(_ u: URL) -> Bool {
        guard let host = u.host, host == "mittvors.no" || host.hasSuffix(".mittvors.no") else { return false }
        var sti = u.path
        // mittvors.no/ABCD (QR-koden) er en omdirigering på serveren – i appen går vi rett til rommet
        if sti.range(of: #"^/(room|crew|plan|deck|plus|home|null)/?$"#, options: [.regularExpression, .caseInsensitive]) == nil,
           let m = sti.range(of: #"^/([A-Za-z0-9]{4,6})/?$"#, options: .regularExpression) {
            let kode = String(sti[m]).trimmingCharacters(in: CharacterSet(charactersIn: "/")).uppercased()
            if RomStyring.paa { aapneRomKode(kode, delt: Self.erDelt(u)); return true }
            sti = (spraak == "en" ? "/room?k=" : "/no/rom?k=") + kode
        } else if sti == "/" || sti.isEmpty {
            sti = spraak == "en" ? "/room" : "/no/rom"
        } else {
            // /no/rom?k=KODE (delt lenke): appen går inn i rommet selv
            if RomStyring.paa, sti.range(of: #"^/(no/rom|room)/?$"#, options: .regularExpression) != nil,
               let k = URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "k" })?.value, k.count >= 4 {
                aapneRomKode(RomKlient.rensKode(k), delt: Self.erDelt(u)); return true
            }
            // /no/rom?gjeng=ID («Start kvelden» og varselet «kvelden starter»): appen starter kvelden eller blir med selv
            if RomStyring.paa, sti.range(of: #"^/(no/rom|room)/?$"#, options: .regularExpression) != nil,
               let g = URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "gjeng" })?.value,
               g.range(of: #"^[0-9a-fA-F-]{36}$"#, options: .regularExpression) != nil {
                velg(fane: "spill")
                if !RomStyring.delt.aktiv {
                    startModell.engelsk = spraak == "en"
                    startModell.startGjeng(id: g)
                }
                return true
            }
            sti += (u.query.map { "?" + $0 } ?? "")
        }
        // Rommet (også «kvelden starter»-varselet, /no/rom?gjeng=…) → Spill; kontoen og gjengene → Deg; resten er lekesider
        let fane = sti.hasPrefix("/no/rom") || sti.hasPrefix("/room") ? "spill"
            : sti.hasPrefix("/no/account") || sti.hasPrefix("/account") || sti.hasPrefix("/no/gjeng") || sti.hasPrefix("/crew") ? "deg" : "leker"
        aapne(fane: fane, url: sti)
        return true
    }

    /// «?n=1» står på lenka verten deler (ikke på QR-koden): da kan du sitte et annet sted, og appen spør
    private static func erDelt(_ u: URL) -> Bool {
        URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems?.contains { $0.name == "n" && $0.value == "1" } ?? false
    }

    /// En romkode fra en lenke eller QR-kode: med kjent navn går du rett inn, ellers står koden klar på forsiden
    private func aapneRomKode(_ kode: String, delt: Bool = false) {
        velg(fane: "spill")
        if RomStyring.delt.aktiv && RomKlient.delt.kode == kode { return }
        RomStyring.delt.spoerKode = delt ? kode : ""
        startModell.engelsk = spraak == "en"
        startModell.kode = kode
        if !startModell.navn.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { startModell.bliMed() }
        else { startModell.feil = ""; startModell.aapneBliMed += 1 }   // forsiden står alt oppe: arket med koden kommer fram
    }

    // MARK: Lekvelgeren – et iOS-ark over Spill-fanen (VelgerArk.swift)
    func visVelger(_ d: [String: Any], fra: UIViewController?) {
        guard let i = fane(for: fra), let v = visninger[i] else { return }
        let m = VelgerModell(d)
        let h = UIHostingController(rootView: VelgerArk(m: m))
        m.velg = { [weak h, weak v] lek in
            h?.dismiss(animated: true) {
                guard let data = try? JSONSerialization.data(withJSONObject: [lek.g, lek.lek, lek.modus]), let json = String(data: data, encoding: .utf8) else { return }
                v?.webView?.evaluateJavaScript("window.__mvLobby && window.__mvLobby.trykk.apply(null, \(json))", completionHandler: nil)
            }
        }
        if let ark = h.sheetPresentationController {
            ark.detents = [.medium(), .large()]
            ark.prefersGrabberVisible = true
            ark.prefersScrollingExpandsWhenScrolledToEdge = true
        }
        Haptikk.valg()
        present(h, animated: true)
    }

    // MARK: Den native startskjermen (Spill-fanen)
    private let startModell = StartModell()
    private var startVert: UIHostingController<StartSkjerm>?
    private var startHull: HullVisning?

    /// En native skjerm dekker hele nettsiden i fanen: da skal ikke nettsidens egne knapper nås gjennom den (VoiceOver –
    /// og simulator-sjekken, som trykker på det den finner). Et nettark oppe (Mer, Stua …) gir nettsiden ordet igjen.
    private var dekket: [Int: Bool] = [:]
    private var arkOppe = false
    private func settDekket(_ i: Int, _ d: Bool) { dekket[i] = d; oppdaterDekket() }
    private func oppdaterDekket() { for (i, v) in visninger { v.webView?.accessibilityElementsHidden = (dekket[i] ?? false) && !arkOppe } }
    private static let heleSkjermer = ["lek", "kort", "rof", "vl", "yz", "py", "br", "pr", "gr", "bg", "ts", "sd", "ou", "op", "ftd", "nr", "qz", "pk2", "sk", "en", "gy", "ph", "tj", "sm", "slutt", "romlobby"]

    /// Siden i en skjerm sier hvilken skjerm den viser: «start» → vis den native startskjermen over Spill-fanen, ellers ta den bort
    func skjerm(_ d: [String: Any], fra: UIViewController?) {
        guard let i = fane(for: fra), let v = visninger[i], let side = viewControllers?[i] else { return }
        let hva = d["skjerm"] as? String ?? ""
        // Lydbryteren er nettsidens så lenge den eier rommet; i appens egne rom ligger den i Mer-menyen
        if let l = d["lyd"] as? Bool, !RomStyring.delt.aktiv { Lyd.paa = l }
        // Deg-fanen: den native skjermen ligger over kontosiden så lenge den står på forsiden sin (profil); dypere sider er nettsiden
        if faner[i] == "deg" {
            let vis = hva == "deg" && (d["visning"] as? String ?? "profil") == "profil"
            // Gjengsiden (/no/gjeng) er native (GjengSkjerm.swift); «nett» = siden fant ikke gjengen, da vises nettsiden
            let visG = hva == "gjeng" && (d["visning"] as? String ?? "") != "nett"
            settDekket(i, vis || visG)
            visDeg(vis ? d : nil, over: side, nett: v.webView)
            visGjeng(visG ? d : nil, over: side, nett: v.webView)
            return
        }
        // Leker-fanen: lista og lekesidene er native; kortbunken på en lekeside («verktoy») er nettsiden
        if faner[i] == "leker" {
            if LekeData.finnes { egenLekMelding(hva, d, i, over: side, nett: v.webView); return }
            settDekket(i, hva == "leker" || hva == "lekeside")
            visLeker(hva == "leker" ? d : nil, over: side, nett: v.webView)
            visLekeside(hva == "lekeside" ? d : nil, over: side, nett: v.webView)
            return
        }
        guard faner[i] == "spill" else { return }
        if hva == "start" { sisteStart = d }
        // Appen eier rommet: nettsiden står på forsiden sin under og bestemmer ikke skjermen – bare navnet og gjengene tas imot
        if RomStyring.delt.aktiv {
            if hva == "start" { taStart(d, v) }
            return
        }
        spillSkjerm(hva, d, i: i, side: side, v: v)
    }

    /// Nettvisningen i Spill-fanen – kontoen (innloggingen) bor fortsatt der
    var spillNett: WKWebView? { faner.firstIndex(of: "spill").flatMap { visninger[$0]?.webView } }

    /// Det nettsidens forside sendte sist (navnet, gjengene) – brukes når appen selv går tilbake til forsiden
    private var sisteStart: [String: Any] = [:]

    /// RomStyring sier hvilken skjerm rommet står på («romlobby», en lek, eller «start» når du er ute av rommet)
    func romSkjerm(_ hva: String, _ data: [String: Any]) {
        guard let i = faner.firstIndex(of: "spill"), let side = viewControllers?[i] else { return }
        let v = visning(i)
        // I rommet er skjermen lekens: fanelinja gjemmes, som nettsiden ba om før
        skjultPer[i] = hva != "start"
        oppdaterSkjul()
        var d: [String: Any] = data
        if hva == "start" {
            d = sisteStart.merging(data) { _, ny in ny }
            d["fortsett"] = ""
        }
        startFraApp = true
        spillSkjerm(hva, d, i: i, side: side, v: v)
        startFraApp = false
    }

    /// Navnet, koden, gjengene og veien tilbake til rommet på den native forsiden
    private func taStart(_ d: [String: Any], _ v: MittvorsViewController) {
        startModell.nett = v.webView
        startModell.engelsk = spraak == "en"
        if let n = d["navn"] as? String, !n.isEmpty { startModell.navn = n; startModell.navnKjent = true; RomStyring.navn = n }
        if let k = d["kode"] as? String, !k.isEmpty { startModell.kode = k }
        let gjenger = (d["gjenger"] as? [[String: Any]] ?? []).compactMap(StartGjeng.init)
        if gjenger != startModell.gjenger { startModell.gjenger = gjenger }
        // Veien tilbake: rommet appen selv var i sist, ellers det nettsiden husker
        let sist: String = RomStyring.sistRom
        let egen: Bool = RomStyring.paa && !sist.isEmpty && RomKlient.lagretPlass(sist) != nil
        startModell.fortsett = egen ? sist : (d["fortsett"] as? String ?? "")
        // Feilen fra et forsøk appen selv gjorde (lag / bli med) skal ikke viskes ut av nettsidens forside, som melder seg sent.
        // Appens egen vei tilbake til forsiden bestemmer beskjeden; nettsiden bare når den har en, og ingenting er på gang.
        let melding: String = d["melding"] as? String ?? ""
        // Verten kastet deg ut: koden til rommet, så forsiden kan vise «Bli med igjen» (bare når appen selv gikk til forsiden)
        if startFraApp { startModell.igjen = d["igjen"] as? String ?? "" }
        if startFraApp { startModell.feil = melding }
        else if !melding.isEmpty && !RomStyring.delt.aktiv && startModell.travel == nil { startModell.feil = melding }
        if !RomStyring.paa { startModell.travel = nil }
    }
    /// Forsiden vises fordi appen selv ba om det (RomStyring), ikke nettsiden
    private var startFraApp = false

    /// Bytter skjerm i Spill-fanen – fra nettsiden (mv-skjerm) eller fra RomStyring
    private func spillSkjerm(_ hva: String, _ d: [String: Any], i: Int, side: UIViewController, v: MittvorsViewController) {
        settDekket(i, SkallViewController.heleSkjermer.contains(hva))
        if ["rom", "lobby", "romlobby", "start", "laster"].contains(hva) { sisteRegler = "" }
        // Ut av rommet (start) eller inn i et nytt (laster): et ark som sto oppe – Pluss, regler, lekvelgeren – skal ikke ligge igjen
        if hva != sisteSpillSkjerm {
            if hva == "start" || hva == "laster", let p = presentedViewController, !(p is UIAlertController) { p.dismiss(animated: true) }
            sisteSpillSkjerm = hva
        }
        // Reglene spretter ikke lenger opp når en lek starter: leken vises med en gang, og reglene ligger under Mer («Slik spiller dere»)
        // Alt som ikke er denne skjermen, tas bort først – også lobbyen, så den ikke ligger igjen under en lek
        if hva != "lek" { visLek(nil, over: side, nett: nil) }
        if hva != "kort" { visKort(nil, over: side) }
        if hva != "rof" { visRof(nil, over: side) }
        if hva != "lobby" { visLobby(nil, over: side) }
        if hva != "vl" { visVl(nil, over: side) }
        if hva != "yz" { visYz(nil, over: side) }
        if hva != "py" { visPy(nil, over: side) }
        if hva != "br" { visBr(nil, over: side) }
        if hva != "pr" { visPr(nil, over: side) }
        if hva != "gr" { visGr(nil, over: side) }
        if hva != "bg" { visBg(nil, over: side) }
        if hva != "ts" { visTs(nil, over: side) }
        if hva != "sd" { visSd(nil, over: side) }
        if hva != "ou" { visOu(nil, over: side) }
        if hva != "op" { visOp(nil, over: side) }
        if hva != "ftd" { visFtd(nil, over: side) }
        if hva != "nr" { visNr(nil, over: side) }
        if hva != "qz" { visQz(nil, over: side) }
        if hva != "pk2" { visPk2(nil, over: side) }
        if hva != "sk" { visSk(nil, over: side) }
        if hva != "en" { visEn(nil, over: side) }
        if hva != "gy" { visGy(nil, over: side) }
        if hva != "ph" { visPh(nil, over: side) }
        if hva != "tj" { visTj(nil, over: side) }
        if hva != "sm" { visSm(nil, over: side) }
        if hva != "slutt" { visSlutt(nil, over: side) }
        if hva != "romlobby" { visRomLobby(false, over: side) }
        if hva == "romlobby" { visStart(i: side, false); visRomLobby(true, over: side); return }
        // Lekene som tegnes native (Pekeleken): skjermen ligger over nettsiden så lenge leken pågår
        if hva == "lek" { visStart(i: side, false); visKort(nil, over: side); visLek(d, over: side, nett: v.webView); return } else { visLek(nil, over: side, nett: nil) }
        if hva == "kort" { visStart(i: side, false); visRof(nil, over: side); kortRom.nett = v.webView; visKort(d, over: side); return } else { visKort(nil, over: side) }
        if hva == "rof" { visStart(i: side, false); rofModell.nett = v.webView; visRof(d, over: side); return } else { visRof(nil, over: side) }
        if hva == "lobby" { visStart(i: side, false); lobbyModell.nett = v.webView; visLobby(d, over: side); return } else { visLobby(nil, over: side) }
        if hva == "vl" { visStart(i: side, false); vlModell.nett = v.webView; visVl(d, over: side); return } else { visVl(nil, over: side) }
        if hva == "yz" { visStart(i: side, false); yzModell.nett = v.webView; visYz(d, over: side); return } else { visYz(nil, over: side) }
        if hva == "py" { visStart(i: side, false); pyModell.nett = v.webView; visPy(d, over: side); return } else { visPy(nil, over: side) }
        if hva == "br" { visStart(i: side, false); brModell.nett = v.webView; visBr(d, over: side); return } else { visBr(nil, over: side) }
        if hva == "pr" { visStart(i: side, false); prModell.nett = v.webView; visPr(d, over: side); return } else { visPr(nil, over: side) }
        if hva == "gr" { visStart(i: side, false); grModell.nett = v.webView; visGr(d, over: side); return } else { visGr(nil, over: side) }
        if hva == "bg" { visStart(i: side, false); bgModell.nett = v.webView; visBg(d, over: side); return } else { visBg(nil, over: side) }
        if hva == "ts" { visStart(i: side, false); tsModell.nett = v.webView; visTs(d, over: side); return } else { visTs(nil, over: side) }
        if hva == "sd" { visStart(i: side, false); sdModell.nett = v.webView; visSd(d, over: side); return } else { visSd(nil, over: side) }
        if hva == "ou" { visStart(i: side, false); ouModell.nett = v.webView; visOu(d, over: side); return } else { visOu(nil, over: side) }
        if hva == "op" { visStart(i: side, false); opModell.nett = v.webView; visOp(d, over: side); return } else { visOp(nil, over: side) }
        if hva == "ftd" { visStart(i: side, false); ftdModell.nett = v.webView; visFtd(d, over: side); return } else { visFtd(nil, over: side) }
        if hva == "nr" { visStart(i: side, false); nrModell.nett = v.webView; visNr(d, over: side); return } else { visNr(nil, over: side) }
        if hva == "qz" { visStart(i: side, false); qzModell.nett = v.webView; visQz(d, over: side); return } else { visQz(nil, over: side) }
        if hva == "pk2" { visStart(i: side, false); pk2Modell.nett = v.webView; visPk2(d, over: side); return } else { visPk2(nil, over: side) }
        if hva == "sk" { visStart(i: side, false); skModell.nett = v.webView; visSk(d, over: side); return } else { visSk(nil, over: side) }
        if hva == "en" { visStart(i: side, false); enModell.nett = v.webView; visEn(d, over: side); return } else { visEn(nil, over: side) }
        if hva == "gy" { visStart(i: side, false); gyModell.nett = v.webView; visGy(d, over: side); return } else { visGy(nil, over: side) }
        if hva == "ph" { visStart(i: side, false); phModell.nett = v.webView; visPh(d, over: side); return } else { visPh(nil, over: side) }
        if hva == "tj" { visStart(i: side, false); tjModell.nett = v.webView; visTj(d, over: side); return } else { visTj(nil, over: side) }
        if hva == "sm" { visStart(i: side, false); smModell.nett = v.webView; visSm(d, over: side); return } else { visSm(nil, over: side) }
        // Kvelden er over: oppsummeringen native (SluttSkjerm.swift)
        if hva == "slutt" { visStart(i: side, false); sluttModell.nett = v.webView; visSlutt(d, over: side); return } else { visSlutt(nil, over: side) }
        if hva == "start" {
            taStart(d, v)
            visStart(i: side, true)
        } else {
            startModell.travel = nil
            visStart(i: side, false)
        }
    }

    // MARK: «Slik spiller dere» – et ark når en lek starter, så verten rekker å forklare (ReglerArk.swift)
    private var sisteRegler = ""
    /// Skjermen Spill-fanen sto på sist (start, laster, lobby, lek …) – for å rydde når den bytter
    private var sisteSpillSkjerm = ""
    /// Reglene på nytt fra Mer-menyen i appens eget rom
    func visReglerFraRom(_ d: [String: Any]) {
        if let r = d["regler"] as? [String], !r.isEmpty { visRegler(d, r) }
    }
    private func visRegler(_ d: [String: Any], _ regler: [String]) {
        guard presentedViewController == nil else { return }
        var h: UIHostingController<ReglerArk>?
        let ark = ReglerArk(tittel: d["reglerTittel"] as? String ?? "Slik spiller dere", navn: d["lekNavn"] as? String ?? "", regler: regler,
                            knapp: d["reglerKnapp"] as? String ?? "Vi er klare", lukk: { h?.dismiss(animated: true) })
        h = UIHostingController(rootView: ark)
        if let sp = h!.sheetPresentationController { sp.detents = [.large()]; sp.prefersGrabberVisible = true }
        present(h!, animated: true)
    }

    // MARK: Native leker (PekelekenSkjerm.swift)
    private let pekModell = PekModell()
    private var lekVert: UIHostingController<PekelekenSkjerm>?
    private func visLek(_ d: [String: Any]?, over side: UIViewController, nett: WKWebView?) {
        guard let d = d else { if lekVert != nil { pekModell.slipp() }; fjernOverlegg(&lekVert); return }
        pekModell.nett = nett
        pekModell.sett(d)
        if lekVert == nil { lekVert = leggOverlegg(UIHostingController(rootView: PekelekenSkjerm(m: pekModell)), over: side, nett: pekModell.nett) }
        fram(lekVert?.view.superview)
    }

    // Lobbyen når appen eier rommet (RomStyring.swift): helt native, uten nettsidens stue
    private var romLobbyVert: UIHostingController<RomLobbySkjerm>?
    private func visRomLobby(_ vis: Bool, over side: UIViewController) {
        guard vis else { fjernOverlegg(&romLobbyVert); return }
        if romLobbyVert == nil { romLobbyVert = leggOverlegg(UIHostingController(rootView: RomLobbySkjerm(m: RomStyring.delt.lobby)), over: side, nett: nil) }
        fram(romLobbyVert?.view.superview)
    }

    // Lobbyen (LobbySkjerm.swift): native skjerm med et hull der nettsidens stue vises – fingeren går gjennom hullet
    private let lobbyModell = LobbyModell()
    private var lobbyVert: UIHostingController<LobbySkjerm>?
    private var lobbyHull: HullVisning?
    /// Hvor stua ligger, meldt av nettsiden (Skall.stua) – i nettvisningens punkter. Det er dette som åpner hullet for trykkene.
    private var stuaRekt: CGRect = .zero
    private func visLobby(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else {
            if let h = lobbyVert, let hull = lobbyHull {
                UIView.animate(withDuration: 0.22, animations: { hull.alpha = 0 }) { _ in h.willMove(toParent: nil); hull.removeFromSuperview(); h.removeFromParent(); if self.lobbyVert === h { self.lobbyVert = nil; self.lobbyHull = nil } }
            }
            stuaRekt = .zero
            return
        }
        lobbyModell.sett(d)
        if lobbyVert == nil {
            let h = UIHostingController(rootView: LobbySkjerm(m: lobbyModell))
            let hull = HullVisning()
            h.view.backgroundColor = .clear
            side.addChild(h)
            hull.translatesAutoresizingMaskIntoConstraints = false
            h.view.translatesAutoresizingMaskIntoConstraints = false
            side.view.addSubview(hull)
            hull.addSubview(h.view)
            NSLayoutConstraint.activate([
                hull.topAnchor.constraint(equalTo: side.view.topAnchor), hull.leadingAnchor.constraint(equalTo: side.view.leadingAnchor),
                hull.trailingAnchor.constraint(equalTo: side.view.trailingAnchor), hull.bottomAnchor.constraint(equalTo: side.view.bottomAnchor),
                h.view.topAnchor.constraint(equalTo: hull.topAnchor), h.view.leadingAnchor.constraint(equalTo: hull.leadingAnchor),
                h.view.trailingAnchor.constraint(equalTo: hull.trailingAnchor), h.view.bottomAnchor.constraint(equalTo: hull.bottomAnchor)
            ])
            h.didMove(toParent: side)
            hull.alpha = 0
            lobbyVert = h; lobbyHull = hull
            UIView.animate(withDuration: 0.2) { hull.alpha = 1 }
        }
        side.view.bringSubviewToFront(lobbyHull!)
        aapneHull()
    }

    /// Nettsiden sier hvor stua ligger ({top, left, w, h} i CSS-px = punkter i nettvisningen). Stua ligger fast under romkoden
    /// (global.css: safe-area + 108 px, like mye som romkoden og lufta tar i LobbySkjerm), så ingenting regnes fram og tilbake:
    /// hullet i det native laget legges akkurat der stua er, og lista under begynner under den.
    func settStua(_ d: [String: Any]) {
        let h = (d["h"] as? NSNumber)?.doubleValue ?? 0
        guard h > 40 else { return }
        stuaRekt = CGRect(x: (d["left"] as? NSNumber)?.doubleValue ?? 0, y: (d["top"] as? NSNumber)?.doubleValue ?? 0, width: (d["w"] as? NSNumber)?.doubleValue ?? 0, height: h)
        if abs(CGFloat(h) - lobbyModell.stuaH) > 1 { lobbyModell.stuaH = CGFloat(h) }
        if abs(CGFloat(h) - startModell.stuaH) > 1 { startModell.stuaH = CGFloat(h) }
        aapneHull()
        aapneStartHull()
    }

    /// Hullet for trykkene: stuas rute, fra nettvisningens koordinater til overleggets (UIKit, ingen SwiftUI-måling)
    private func aapneHull() {
        guard let hull = lobbyHull, let nett = lobbyModell.nett, stuaRekt.height > 0 else { return }
        hull.hull = nett.convert(stuaRekt, to: hull)
    }

    // MARK: Deg (DegSkjerm.swift) – native skjerm over kontosiden.
    private let degModell = DegModell()
    private var degVert: UIHostingController<DegSkjerm>?
    private weak var degFigurArk: UIViewController?
    private func visDeg(_ d: [String: Any]?, over side: UIViewController, nett: WKWebView?) {
        guard let d = d else { skjulDeg(); return }
        degModell.nett = nett
        degModell.engelsk = spraak == "en"
        degModell.sett(d)
        if degVert == nil {
            degModell.handling = { [weak self] h in self?.degHandling(h) }
            degVert = leggOverlegg(UIHostingController(rootView: DegSkjerm(m: degModell)), over: side, nett: nett)
        }
        fram(degVert?.view.superview)
    }
    /// Ny side i Deg-fanen. Er det kontosidens forside som lastes (på nytt), blir Deg-skjermen stående til siden sier noe annet
    func nySideIDeg(_ i: Int) {
        let u = visninger[i]?.webView?.url
        if !Self.erKontosti(u?.path ?? "", del: u?.fragment) { skjulDeg() }
        skjulGjeng()
    }
    /// Siden i Deg-fanen byttet (gjengene, statistikken …): nettsiden tar over til kontosiden sier «deg» igjen
    func skjulDeg() { fjernOverlegg(&degVert); if let j = faner.firstIndex(of: "deg") { settDekket(j, false) } }

    // MARK: Gjengsiden (GjengSkjerm.swift) – native over nettsiden /no/gjeng i Deg-fanen
    private let gjengModell = GjengModell()
    private var gjengVert: UIHostingController<GjengSkjerm>?
    private func visGjeng(_ d: [String: Any]?, over side: UIViewController, nett: WKWebView?) {
        guard let d = d else { skjulGjeng(); return }
        gjengModell.nett = nett
        gjengModell.sett(d)
        if gjengVert == nil {
            gjengModell.dialog = { [weak self] t, p, v, k, a, f in self?.spoerTekst(tittel: t, plass: p, verdi: v, knapp: k, avbryt: a, ferdig: f) }
            gjengVert = leggOverlegg(UIHostingController(rootView: GjengSkjerm(m: gjengModell)), over: side, nett: nett)
        }
        fram(gjengVert?.view.superview)
    }
    func skjulGjeng() { fjernOverlegg(&gjengVert) }

    // MARK: Kveldens oppsummering (SluttSkjerm.swift) – native når rommet er ferdig
    private let sluttModell = SluttModell()
    private var sluttVert: UIHostingController<SluttSkjerm>?
    private func visSlutt(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { fjernOverlegg(&sluttVert); return }
        sluttModell.sett(d)
        if sluttVert == nil {
            sluttModell.dialog = { [weak self] t, p, v, k, a, f in self?.spoerTekst(tittel: t, plass: p, verdi: v, knapp: k, avbryt: a, ferdig: f) }
            sluttVert = leggOverlegg(UIHostingController(rootView: SluttSkjerm(m: sluttModell)), over: side, nett: sluttModell.nett)
        }
        fram(sluttVert?.view.superview)
    }
    /// En dialog med ett tekstfelt (regelen til lovboka, navnet på gjengen, gjengkoden …): svaret går til nettsidens skjema
    private func spoerTekst(tittel: String, plass: String, verdi: String, knapp: String, avbryt: String, ferdig: @escaping (String) -> Void) {
        let a = UIAlertController(title: tittel, message: nil, preferredStyle: .alert)
        a.addTextField { t in t.placeholder = plass; t.text = verdi; t.autocapitalizationType = .sentences; t.returnKeyType = .done }
        a.addAction(UIAlertAction(title: avbryt, style: .cancel))
        a.addAction(UIAlertAction(title: knapp, style: .default) { [weak a] _ in
            let t = (a?.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !t.isEmpty { ferdig(t) }
        })
        (presentedViewController ?? self).present(a, animated: true)
    }

    // MARK: Leker (LekerSkjerm.swift) – native liste over lekesiden
    private let lekerModell = LekerModell()
    private var lekerVert: UIHostingController<LekerSkjerm>?
    private func visLeker(_ d: [String: Any]?, over side: UIViewController, nett: WKWebView?) {
        guard let d = d else { skjulLeker(); return }
        lekerModell.nett = nett
        lekerModell.engelsk = spraak == "en"
        lekerModell.sett(d)
        if lekerVert == nil {
            lekerModell.handling = { [weak self] h in self?.lekerHandling(h) }
            lekerVert = leggOverlegg(UIHostingController(rootView: LekerSkjerm(m: lekerModell)), over: side, nett: nett)
        }
        fram(lekerVert?.view.superview)
    }
    /// Ny side i Leker-fanens nettvisning (Skall.klar)
    func skjulLeker() {
        if LekeData.finnes, let j = faner.firstIndex(of: "leker") { nySideILeker(j); return }
        fjernOverlegg(&lekerVert); fjernOverlegg(&lekesideVert, glid: true); if let j = faner.firstIndex(of: "leker") { settDekket(j, false) }
    }

    // MARK: Leker-fanen eier dataene sine (LekeData.swift): lista og lekesidene vises uten å vente på nettsiden.
    // Nettvisningen i fanen ligger under og brukes bare til det som fortsatt er nettsiden: kortbunken («Bare én telefon») og sider appen ikke har.
    /// Leken som venter på kortbunken: nettsiden er på vei til lekesiden, og får beskjeden når den melder seg
    private var lekVerktoy = ""
    /// Kortbunken (nettsiden) er oppe: de native skjermene har trukket seg til side
    private var verktoyOppe = false
    /// Lekesiden nettsiden sist meldte. Den melder to ganger per side (innholdet, så bildene) – bare den første skal åpne noe
    private var sistNettLek = ""
    /// Adressen til lista i Leker-fanen («/no/drinking-games»)
    private var lekerStart: String {
        let j: Int = faner.firstIndex(of: "leker") ?? 1
        return "/" + ((ruter[spraak] ?? ruter["no"]!)[safe: j] ?? "")
    }

    /// Lista fra appen over Leker-fanen. false = fila mangler i app-pakken.
    @discardableResult
    private func visEgneLeker(over side: UIViewController, nett: WKWebView?) -> Bool {
        guard lekerModell.lastEgen(lang: spraak) else { return false }
        lekerModell.nett = nett
        if lekerVert == nil {
            lekerModell.handling = { [weak self] h in self?.lekerHandling(h) }
            lekerVert = leggOverlegg(UIHostingController(rootView: LekerSkjerm(m: lekerModell)), over: side, nett: nett)
            fram(lekesideVert?.view.superview)   // en lekeside som alt er oppe, skal fortsatt ligge øverst
        }
        if let j = faner.firstIndex(of: "leker") { settDekket(j, true) }
        return true
    }

    /// Lekesiden fra appen, over lista. false = leken har ikke en side i app-pakken.
    @discardableResult
    private func visEgenLekeside(_ slug: String, over side: UIViewController, nett: WKWebView?) -> Bool {
        guard lekesideModell.lastEgen(slug, lang: spraak) else { return false }
        lekesideModell.nett = nett
        lekesideModell.handling = { [weak self] h in self?.lekesideHandling(h) }
        if lekesideVert == nil {
            lekesideVert = leggOverlegg(UIHostingController(rootView: LekesideSkjerm(m: lekesideModell)), over: side, nett: nett, glid: true)
        }
        fram(lekesideVert?.view.superview)
        if let j = faner.firstIndex(of: "leker") { settDekket(j, true) }
        return true
    }

    /// Leken finnes ikke i app-pakken, men nettsiden har den: vis det siden sender, som før
    private func visNettLekeside(_ d: [String: Any], _ i: Int, over side: UIViewController, nett: WKWebView?) {
        lekesideModell.egen = false
        settDekket(i, true)
        visLekeside(d, over: side, nett: nett)
    }

    private func lekerHandling(_ h: String) {
        if h == "tilbake" { velg(fane: "spill"); return }
        guard let j = faner.firstIndex(of: "leker"), let v = visninger[j], let side = viewControllers?[j] else { return }
        if h.hasPrefix("lek:") { lekVerktoy = ""; visEgenLekeside(String(h.dropFirst(4)), over: side, nett: v.webView) }
        else if h.hasPrefix("nett:") { gaa(v, til: String(h.dropFirst(5))) }   // siden finnes bare på nettet: de native skjermene går bort når den kommer (nySideILeker)
    }

    private func lekesideHandling(_ h: String) {
        guard let j = faner.firstIndex(of: "leker"), let v = visninger[j], let side = viewControllers?[j] else { return }
        switch h {
        case "tilbake":
            lekVerktoy = ""
            fjernOverlegg(&lekesideVert, glid: true)
            visEgneLeker(over: side, nett: v.webView)
            // Nettsiden under sto på en lekeside (lenke inn i appen, eller kortbunken): send den hjem til lista
            if let u = v.webView?.url, LekeData.rens(u.path) != lekerStart { gaa(v, til: lekerStart) }
        case "rom":
            lekRom()
        case "verktoy":
            aapneVerktoy(v)
        case "alkfri":
            lekerModell.alkfri = LekeData.alkfri
            v.webView?.evaluateJavaScript("window.BDTorr && window.BDTorr.sett(\(LekeData.alkfri ? "true" : "false"))", completionHandler: nil)
        case "kopier":
            UIPasteboard.general.string = lekesideModell.kopierTekst
            visToast(lekesideModell.t("kopiert"))
        case "lenke":
            if let l = lekesideModell.lenke, let u = URL(string: l.href) { UIApplication.shared.open(u) }
        default:
            if h.hasPrefix("lek:") { lekVerktoy = ""; visEgenLekeside(String(h.dropFirst(4)), over: side, nett: v.webView) }
            else if h.hasPrefix("nett:") { gaa(v, til: String(h.dropFirst(5))) }
        }
    }

    /// «Spill i rommet» fra en lekeside: appen lager rommet selv når navnet er kjent (ellers står startskjermen klar). Leken står øverst i rommet.
    private func lekRom() {
        guard RomStyring.paa else {
            // Uten appens egne rom (simulator-sjekken): nettsiden lager rommet med leken valgt, som før
            let h: String = lekesideModell.romHref.isEmpty ? (spraak == "en" ? "/room" : "/no/rom") : lekesideModell.romHref
            aapne(fane: "spill", url: h)
            return
        }
        velg(fane: "spill")
        // Leken du kom fra står øverst i rommet
        let valgt: String = URLComponents(string: lekesideModell.romHref)?.queryItems?.first(where: { $0.name == "lek" })?.value ?? ""
        RomStyring.delt.lobby.onsket = valgt
        if RomStyring.delt.aktiv { return }   // du er alt i et rom: der er du nå
        startModell.engelsk = spraak == "en"
        if !startModell.navn.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { startModell.lagRom() }
    }

    /// Kortbunken er nettsiden: siden under går til lekesiden og åpner bunken, og de native skjermene trekker seg til side når den sier «verktoy»
    private func aapneVerktoy(_ v: MittvorsViewController) {
        let href: String = lekesideModell.href
        guard !href.isEmpty, let w = v.webView else { return }
        if LekeData.rens(w.url?.path ?? "") == LekeData.rens(href) {
            w.evaluateJavaScript("window.__mvLekeside && window.__mvLekeside.verktoy()", completionHandler: nil)
        } else {
            lekVerktoy = lekesideModell.slug
            gaa(v, til: href)
        }
    }

    /// Nettsiden i Leker-fanen sier hva den viser. Lista og lekesidene er appens egne; nettsiden får ordet for kortbunken og sider appen ikke har.
    private func egenLekMelding(_ hva: String, _ d: [String: Any], _ i: Int, over side: UIViewController, nett: WKWebView?) {
        switch hva {
        case "leker":
            verktoyOppe = false; sistNettLek = ""
            visEgneLeker(over: side, nett: nett)
            lekerModell.speil(d)
        case "lekeside":
            let slug: String = d["slug"] as? String ?? ""
            if !lekVerktoy.isEmpty && lekVerktoy == slug {
                // Siden vi ba om for kortbunken, er framme: åpne bunken
                lekVerktoy = ""; sistNettLek = slug
                nett?.evaluateJavaScript("window.__mvLekeside && window.__mvLekeside.verktoy()", completionHandler: nil)
                return
            }
            if verktoyOppe && LekeData.side(slug, lang: spraak) != nil {
                // «Reglene» i kortbunken sender «lekeside» igjen – men det gjør også bildene som blir ferdige mens bunken er oppe: spør siden
                nett?.evaluateJavaScript("document.documentElement.classList.contains('lek-verktoy')") { [weak self] svar, _ in
                    guard let s = self, s.verktoyOppe, (svar as? Bool) != true, let v = s.visninger[i], let side = s.viewControllers?[i] else { return }
                    s.verktoyOppe = false; s.sistNettLek = slug
                    s.visEgneLeker(over: side, nett: v.webView)
                    s.visEgenLekeside(slug, over: side, nett: v.webView)
                }
                return
            }
            if slug == sistNettLek && !verktoyOppe {
                if !lekesideModell.egen && lekesideVert != nil { lekesideModell.sett(d) }   // nettsidens egen lekeside: bildene kom
                return
            }
            verktoyOppe = false; sistNettLek = slug
            visEgneLeker(over: side, nett: nett)
            if !visEgenLekeside(slug, over: side, nett: nett) { visNettLekeside(d, i, over: side, nett: nett) }
        default:
            // Kortbunken («verktoy») eller en annen side i fanen: nettsiden vises
            verktoyOppe = hva == "verktoy"
            fjernOverlegg(&lekerVert); fjernOverlegg(&lekesideVert, glid: true)
            settDekket(i, false)
        }
    }

    /// Ny side i nettvisningen under: er den lista eller en lekeside appen har, blir de native skjermene stående – ellers er det nettsidens tur
    private func nySideILeker(_ j: Int) {
        guard let v = visninger[j], let side = viewControllers?[j] else { return }
        sistNettLek = ""; verktoyOppe = false
        let sti: String = LekeData.rens(v.webView?.url?.path ?? "")
        if sti.isEmpty || sti == lekerStart {
            lekVerktoy = ""
            visEgneLeker(over: side, nett: v.webView)
        } else if let slug = LekeData.slug(forSti: sti, lang: spraak) {
            if lekVerktoy != slug { lekVerktoy = "" }   // lekesiden melder seg straks («lekeside»): da åpnes den native siden, eller kortbunken
        } else {
            lekVerktoy = ""
            fjernOverlegg(&lekerVert); fjernOverlegg(&lekesideVert, glid: true)
            settDekket(j, false)
        }
    }

    // MARK: Lekesiden (LekesideSkjerm.swift) – native side over nettsidens lekeside; glir inn fra høyre som en skjerm i en stabel
    private let lekesideModell = LekesideModell()
    private var lekesideVert: UIHostingController<LekesideSkjerm>?
    private func visLekeside(_ d: [String: Any]?, over side: UIViewController, nett: WKWebView?) {
        guard let d = d else { fjernOverlegg(&lekesideVert, glid: true); return }
        lekesideModell.nett = nett
        lekesideModell.engelsk = spraak == "en"
        lekesideModell.sett(d)
        if lekesideVert == nil {
            lekesideVert = leggOverlegg(UIHostingController(rootView: LekesideSkjerm(m: lekesideModell)), over: side, nett: nett, glid: true)
        }
        fram(lekesideVert?.view.superview)
    }
    private func degHandling(_ h: String) {
        switch h {
        case "inn", "ny":
            visLoggInn(["del": h], fra: nil)
        case "figur":
            guard let i = faner.firstIndex(of: "spill"), let v = visninger[i] else { return }
            if let ark = visArk(["type": "figur"], fra: v) { degFigurArk = ark; ark.presentationController?.delegate = self }
        case "pluss":
            guard let j = faner.firstIndex(of: "deg"), let v = visninger[j] else { return }
            visPluss([:], fra: v)
        case "gjenopprett":
            // Pluss-arket viser hva som ble hentet (eller at det ikke fantes noe)
            guard let j = faner.firstIndex(of: "deg"), let v = visninger[j] else { return }
            visPluss([:], fra: v)
            plussModell?.gjenopprettFraDeg()
        case "personvern", "vilkar":
            // Egne sider på nettet: åpnes i Safari, ikke inne i appen
            let sti: String = h == "personvern" ? (spraak == "en" ? "privacy" : "no/privacy") : (spraak == "en" ? "terms" : "no/vilkar")
            if let url = URL(string: "https://www.mittvors.no/" + sti) { UIApplication.shared.open(url) }
        case "garderobe":
            // Garderoben tegnes i appen av kjernen – ingen nettside, så den står aldri og laster
            let styring = EtasjeStyring.felles
            let ark = UIHostingController(rootView: EtasjeGarderobeArk(styring: styring, lukk: { [weak self] in self?.dismiss(animated: true) }))
            ark.modalPresentationStyle = .pageSheet
            (presentedViewController ?? self).present(ark, animated: true)
        case "etasje":
            // Leiligheten (figurer og møbler) tegnes helt i appen, over hele skjermen
            let etasje = UIHostingController(rootView: EtasjeSkjerm(lukk: { [weak self] in self?.dismiss(animated: true) }))
            etasje.modalPresentationStyle = .fullScreen
            (presentedViewController ?? self).present(etasje, animated: true)
        default: break
        }
    }

    // MARK: Nettark oppe (Mer, Stua, uke, regler …): de native skjermene trekker seg til side
    // MARK: Toast – en kort beskjed nederst, over alt
    private var toastVisning: UIView?
    private var toastArbeid: DispatchWorkItem?
    func visToast(_ tekst: String) {
        toastVisning?.removeFromSuperview(); toastArbeid?.cancel()
        let boks = UIView()
        boks.backgroundColor = UIColor(red: 0.086, green: 0.071, blue: 0.059, alpha: 1)
        boks.layer.cornerRadius = 14
        boks.translatesAutoresizingMaskIntoConstraints = false
        boks.isUserInteractionEnabled = false
        let l = UILabel()
        l.text = tekst; l.numberOfLines = 3; l.textAlignment = .center
        l.textColor = UIColor(red: 1, green: 0.973, blue: 0.933, alpha: 1)
        l.font = UIFont(name: "Archivo-SemiBold", size: 15) ?? UIFont.systemFont(ofSize: 15, weight: .semibold)
        l.translatesAutoresizingMaskIntoConstraints = false
        boks.addSubview(l)
        view.addSubview(boks)
        NSLayoutConstraint.activate([
            l.topAnchor.constraint(equalTo: boks.topAnchor, constant: 10), l.bottomAnchor.constraint(equalTo: boks.bottomAnchor, constant: -10),
            l.leadingAnchor.constraint(equalTo: boks.leadingAnchor, constant: 14), l.trailingAnchor.constraint(equalTo: boks.trailingAnchor, constant: -14),
            boks.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            boks.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 16),
            boks.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -(tabBar.isHidden ? 16 : tabBar.bounds.height + 10))
        ])
        boks.alpha = 0; boks.transform = CGAffineTransform(translationX: 0, y: 12)
        UIView.animate(withDuration: 0.22) { boks.alpha = 1; boks.transform = .identity }
        toastVisning = boks
        let ms = min(7000, max(3000, tekst.count * 75))
        let arbeid = DispatchWorkItem { [weak self, weak boks] in
            UIView.animate(withDuration: 0.25, animations: { boks?.alpha = 0 }) { _ in boks?.removeFromSuperview(); if self?.toastVisning === boks { self?.toastVisning = nil } }
        }
        toastArbeid = arbeid
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(ms), execute: arbeid)
    }

    func settOverleggSkjult(_ skjult: Bool) {
        arkOppe = skjult; oppdaterDekket()
        let hoster: [UIView?] = [lekVert?.view, kortVert?.view, rofVert?.view, vlVert?.view, yzVert?.view, pyVert?.view, brVert?.view, prVert?.view, grVert?.view, bgVert?.view, tsVert?.view, sdVert?.view, ouVert?.view, opVert?.view, ftdVert?.view, nrVert?.view, pk2Vert?.view, skVert?.view, enVert?.view, gyVert?.view, phVert?.view, tjVert?.view, smVert?.view, sluttVert?.view, romLobbyVert?.view, degVert?.view, gjengVert?.view, lekerVert?.view]
        for v in hoster { ((v?.superview as? HullVisning) ?? v)?.isHidden = skjult }
        lobbyHull?.isHidden = skjult; startHull?.isHidden = skjult
    }

    // Gris (GrisSkjerm.swift) og Bingo (BingoSkjerm.swift)
    private let grModell = GrModell()
    private var grVert: UIHostingController<GrisSkjerm>?
    private func visGr(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if grVert != nil { grModell.slipp() }; fjernOverlegg(&grVert); return }
        grModell.sett(d)
        if grVert == nil { grVert = leggOverlegg(UIHostingController(rootView: GrisSkjerm(m: grModell)), over: side, nett: grModell.nett) }
        fram(grVert?.view.superview)
    }
    private let bgModell = BgModell()
    private var bgVert: UIHostingController<BingoSkjerm>?
    private func visBg(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if bgVert != nil { bgModell.slipp() }; fjernOverlegg(&bgVert); return }
        bgModell.sett(d)
        if bgVert == nil { bgVert = leggOverlegg(UIHostingController(rootView: BingoSkjerm(m: bgModell)), over: side, nett: bgModell.nett) }
        fram(bgVert?.view.superview)
    }

    // To sannheter og en løgn (TosannheterSkjerm.swift) og Skriv og drikk (SkrivDrikkSkjerm.swift)
    private let tsModell = TsModell()
    private var tsVert: UIHostingController<TosannheterSkjerm>?
    private func visTs(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if tsVert != nil { tsModell.slipp() }; fjernOverlegg(&tsVert); return }
        tsModell.sett(d)
        if tsVert == nil { tsVert = leggOverlegg(UIHostingController(rootView: TosannheterSkjerm(m: tsModell)), over: side, nett: tsModell.nett) }
        fram(tsVert?.view.superview)
    }
    private let sdModell = SdModell()
    private var sdVert: UIHostingController<SkrivDrikkSkjerm>?
    private func visSd(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if sdVert != nil { sdModell.slipp() }; fjernOverlegg(&sdVert); return }
        sdModell.sett(d)
        if sdVert == nil { sdVert = leggOverlegg(UIHostingController(rootView: SkrivDrikkSkjerm(m: sdModell)), over: side, nett: sdModell.nett) }
        fram(sdVert?.view.superview)
    }

    // Over eller under (OverUnderSkjerm.swift) og Opus (OpusSkjerm.swift)
    private let ouModell = OuModell()
    private var ouVert: UIHostingController<OverUnderSkjerm>?
    private func visOu(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if ouVert != nil { ouModell.slipp() }; fjernOverlegg(&ouVert); return }
        ouModell.sett(d)
        if ouVert == nil { ouVert = leggOverlegg(UIHostingController(rootView: OverUnderSkjerm(m: ouModell)), over: side, nett: ouModell.nett) }
        fram(ouVert?.view.superview)
    }
    private let opModell = OpModell()
    private var opVert: UIHostingController<OpusSkjerm>?
    private func visOp(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if opVert != nil { opModell.slipp() }; fjernOverlegg(&opVert); return }
        opModell.sett(d)
        if opVert == nil { opVert = leggOverlegg(UIHostingController(rootView: OpusSkjerm(m: opModell)), over: side, nett: opModell.nett) }
        fram(opVert?.view.superview)
    }

    // Fuck the Dealer (DealerSkjerm.swift) og Nyhetsrunden (NyhetsrundenSkjerm.swift)
    private let ftdModell = FtdModell()
    private var ftdVert: UIHostingController<DealerSkjerm>?
    private func visFtd(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if ftdVert != nil { ftdModell.slipp() }; fjernOverlegg(&ftdVert); return }
        ftdModell.sett(d)
        if ftdVert == nil { ftdVert = leggOverlegg(UIHostingController(rootView: DealerSkjerm(m: ftdModell)), over: side, nett: ftdModell.nett) }
        fram(ftdVert?.view.superview)
    }
    private let nrModell = NrModell()
    private var nrVert: UIHostingController<NyhetsrundenSkjerm>?
    private func visNr(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if nrVert != nil { nrModell.slipp() }; fjernOverlegg(&nrVert); return }
        nrModell.sett(d)
        if nrVert == nil { nrVert = leggOverlegg(UIHostingController(rootView: NyhetsrundenSkjerm(m: nrModell)), over: side, nett: nrModell.nett) }
        fram(nrVert?.view.superview)
    }
    // Kategorikongen (QuizSkjerm.swift)
    private let qzModell = QzModell()
    private var qzVert: UIHostingController<QuizSkjerm>?
    private func visQz(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if qzVert != nil { qzModell.slipp() }; fjernOverlegg(&qzVert); return }
        qzModell.sett(d)
        if qzVert == nil { qzVert = leggOverlegg(UIHostingController(rootView: QuizSkjerm(m: qzModell)), over: side, nett: qzModell.nett) }
        fram(qzVert?.view.superview)
    }

    // Seks minutter (nederst i BingoSkjerm.swift)
    private let smModell = SmModell()
    private var smVert: UIHostingController<SeksMinSkjerm>?
    private func visSm(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if smVert != nil { smModell.slipp() }; fjernOverlegg(&smVert); return }
        smModell.sett(d)
        if smVert == nil { smVert = leggOverlegg(UIHostingController(rootView: SeksMinSkjerm(m: smModell)), over: side, nett: smModell.nett) }
        fram(smVert?.view.superview)
    }

    // 21 med terninger (TjueenSkjerm.swift)
    private let tjModell = TjModell()
    private var tjVert: UIHostingController<TjueenSkjerm>?
    private func visTj(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if tjVert != nil { tjModell.slipp() }; fjernOverlegg(&tjVert); return }
        tjModell.sett(d)
        if tjVert == nil { tjVert = leggOverlegg(UIHostingController(rootView: TjueenSkjerm(m: tjModell)), over: side, nett: tjModell.nett) }
        fram(tjVert?.view.superview)
    }

    // Power hour (PowerHourSkjerm.swift)
    private let phModell = PhModell()
    private var phVert: UIHostingController<PowerHourSkjerm>?
    private func visPh(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if phVert != nil { phModell.slipp() }; fjernOverlegg(&phVert); return }
        phModell.sett(d)
        if phVert == nil { phVert = leggOverlegg(UIHostingController(rootView: PowerHourSkjerm(m: phModell)), over: side, nett: phModell.nett) }
        fram(phVert?.view.superview)
    }

    // Gjett året (GjettAaretSkjerm.swift)
    private let gyModell = GyModell()
    private var gyVert: UIHostingController<GjettAaretSkjerm>?
    private func visGy(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if gyVert != nil { gyModell.slipp() }; fjernOverlegg(&gyVert); return }
        gyModell.sett(d)
        if gyVert == nil { gyVert = leggOverlegg(UIHostingController(rootView: GjettAaretSkjerm(m: gyModell)), over: side, nett: gyModell.nett) }
        fram(gyVert?.view.superview)
    }

    // Hvem er jeg? (PannekortSkjerm.swift) og Skålsprinten (SkalSkjerm.swift)
    private let pk2Modell = PkModell()
    private var pk2Vert: UIHostingController<PannekortSkjerm>?
    private func visPk2(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if pk2Vert != nil { pk2Modell.slipp() }; fjernOverlegg(&pk2Vert); return }
        pk2Modell.sett(d)
        if pk2Vert == nil { pk2Vert = leggOverlegg(UIHostingController(rootView: PannekortSkjerm(m: pk2Modell)), over: side, nett: pk2Modell.nett) }
        fram(pk2Vert?.view.superview)
    }
    private let skModell = SkModell()
    private var skVert: UIHostingController<SkalSkjerm>?
    private func visSk(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if skVert != nil { skModell.slipp() }; fjernOverlegg(&skVert); return }
        skModell.sett(d)
        if skVert == nil { skVert = leggOverlegg(UIHostingController(rootView: SkalSkjerm(m: skModell)), over: side, nett: skModell.nett) }
        fram(skVert?.view.superview)
    }

    // Sofa-lekene på én telefon (SofaSkjerm.swift)
    private let enModell = EnModell()
    private var enVert: UIHostingController<SofaSkjerm>?
    private func visEn(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if enVert != nil { enModell.slipp() }; fjernOverlegg(&enVert); return }
        enModell.sett(d)
        if enVert == nil { enVert = leggOverlegg(UIHostingController(rootView: SofaSkjerm(m: enModell)), over: side, nett: enModell.nett) }
        fram(enVert?.view.superview)
    }

    // Bussruta (BussrutaSkjerm.swift) og President (PresidentSkjerm.swift)
    private let brModell = BrModell()
    private var brVert: UIHostingController<BussrutaSkjerm>?
    private func visBr(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if brVert != nil { brModell.slipp() }; fjernOverlegg(&brVert); return }
        brModell.sett(d)
        if brVert == nil { brVert = leggOverlegg(UIHostingController(rootView: BussrutaSkjerm(m: brModell)), over: side, nett: brModell.nett) }
        fram(brVert?.view.superview)
    }
    private let prModell = PrModell()
    private var prVert: UIHostingController<PresidentSkjerm>?
    private func visPr(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if prVert != nil { prModell.slipp() }; fjernOverlegg(&prVert); return }
        prModell.sett(d)
        if prVert == nil { prVert = leggOverlegg(UIHostingController(rootView: PresidentSkjerm(m: prModell)), over: side, nett: prModell.nett) }
        fram(prVert?.view.superview)
    }

    // Yatzy (YatzySkjerm.swift) og Pyramiden (PyramidenSkjerm.swift): samme overlegg som de andre
    private let yzModell = YzModell()
    private var yzVert: UIHostingController<YatzySkjerm>?
    private func visYz(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if yzVert != nil { yzModell.slipp() }; fjernOverlegg(&yzVert); return }
        yzModell.sett(d)
        if yzVert == nil { yzVert = leggOverlegg(UIHostingController(rootView: YatzySkjerm(m: yzModell)), over: side, nett: yzModell.nett) }
        fram(yzVert?.view.superview)
    }
    private let pyModell = PyModell()
    private var pyVert: UIHostingController<PyramidenSkjerm>?
    private func visPy(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if pyVert != nil { pyModell.slipp() }; fjernOverlegg(&pyVert); return }
        pyModell.sett(d)
        if pyVert == nil { pyVert = leggOverlegg(UIHostingController(rootView: PyramidenSkjerm(m: pyModell)), over: side, nett: pyModell.nett) }
        fram(pyVert?.view.superview)
    }
    /// Et native overlegg over nettsiden i fanen: leken er hele skjermen. Stua hentes med «Stua»-knappen (nettark).
    /// `glid`: skjermen glir inn fra høyre (og ut igjen) som en side i en stabel – lekesiden over lista – i stedet for å tone inn
    private func leggOverlegg<V: View>(_ h: UIHostingController<V>, over side: UIViewController, nett: WKWebView?, glid: Bool = false) -> UIHostingController<V> {
        let boks = HullVisning()
        side.addChild(h)
        boks.translatesAutoresizingMaskIntoConstraints = false
        h.view.translatesAutoresizingMaskIntoConstraints = false
        side.view.addSubview(boks)
        boks.addSubview(h.view)
        NSLayoutConstraint.activate([
            boks.topAnchor.constraint(equalTo: side.view.topAnchor), boks.leadingAnchor.constraint(equalTo: side.view.leadingAnchor),
            boks.trailingAnchor.constraint(equalTo: side.view.trailingAnchor), boks.bottomAnchor.constraint(equalTo: side.view.bottomAnchor),
            h.view.topAnchor.constraint(equalTo: boks.topAnchor), h.view.leadingAnchor.constraint(equalTo: boks.leadingAnchor),
            h.view.trailingAnchor.constraint(equalTo: boks.trailingAnchor), h.view.bottomAnchor.constraint(equalTo: boks.bottomAnchor)
        ])
        h.didMove(toParent: side)
        if glid {
            boks.transform = CGAffineTransform(translationX: side.view.bounds.width, y: 0)
            UIView.animate(withDuration: 0.42, delay: 0, usingSpringWithDamping: 0.88, initialSpringVelocity: 0.4, options: [.allowUserInteraction]) { boks.transform = .identity }
        } else {
            boks.alpha = 0
            UIView.animate(withDuration: 0.2) { boks.alpha = 1 }
        }
        return h
    }
    private func fjernOverlegg<V: View>(_ vert: inout UIHostingController<V>?, glid: Bool = false) {
        guard let h = vert else { return }
        vert = nil
        let boks = h.view.superview
        let v: UIView = boks ?? h.view
        let ferdig: (Bool) -> Void = { _ in h.willMove(toParent: nil); h.view.removeFromSuperview(); boks?.removeFromSuperview(); h.removeFromParent() }
        if glid {
            UIView.animate(withDuration: 0.3, delay: 0, options: [.curveEaseOut], animations: { v.transform = CGAffineTransform(translationX: v.bounds.width, y: 0); v.alpha = 0.6 }, completion: ferdig)
        } else {
            UIView.animate(withDuration: 0.22, animations: { v.alpha = 0 }, completion: ferdig)
        }
    }
    private func fram(_ v: UIView?) { if let v = v { v.superview?.bringSubviewToFront(v) } }

    // Veddeløpet (VeddelopSkjerm.swift)
    private let vlModell = VlModell()
    private var vlVert: UIHostingController<VeddelopSkjerm>?
    private func visVl(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if vlVert != nil { vlModell.slipp() }; fjernOverlegg(&vlVert); return }
        vlModell.sett(d)
        if vlVert == nil { vlVert = leggOverlegg(UIHostingController(rootView: VeddelopSkjerm(m: vlModell)), over: side, nett: vlModell.nett) }
        fram(vlVert?.view.superview)
    }

    // Ring of Fire (RingSkjerm.swift)
    private let rofModell = RofModell()
    private var rofVert: UIHostingController<RingSkjerm>?
    private func visRof(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if rofVert != nil { rofModell.slippRom() }; fjernOverlegg(&rofVert); return }
        rofModell.sett(d)
        if rofVert == nil { rofVert = leggOverlegg(UIHostingController(rootView: RingSkjerm(m: rofModell)), over: side, nett: rofModell.nett) }
        fram(rofVert?.view.superview)
    }

    // Kortlekene (KortSkjerm.swift): samme overlegg, en annen tegner
    private let kortRom = KortRom()
    private var kortVert: UIHostingController<KortSkjerm>?
    private func visKort(_ d: [String: Any]?, over side: UIViewController) {
        guard let d = d else { if kortVert != nil { kortRom.slipp() }; fjernOverlegg(&kortVert); return }
        kortRom.sett(d)
        if kortVert == nil { kortVert = leggOverlegg(UIHostingController(rootView: KortSkjerm(m: kortRom.kort)), over: side, nett: kortRom.nett) }
        fram(kortVert?.view.superview)
    }

    /// Forsiden: «Klar for vors?» med nettsidens demo-stue i et hull (gjestene går inn døra for hver bokstav i koden), Lag rom og Bli med
    private func visStart(i side: UIViewController, _ vis: Bool) {
        startModell.aktiv = vis   // på vei ut (rommet er klart) skal skjermen ikke lenger flytte stua
        if vis {
            if startVert == nil {
                let h = UIHostingController(rootView: StartSkjerm(m: startModell))
                h.view.backgroundColor = .clear
                startVert = leggOverlegg(h, over: side, nett: startModell.nett)
                startHull = h.view.superview as? HullVisning
                startModell.tastaturEndret = { [weak self] in self?.aapneStartHull() }
            }
            fram(startVert?.view.superview)
            aapneStartHull()
        } else if let h = startVert {
            // Rommet er klart: skjermen glir bort og nettvisningen er der under
            startVert = nil; startHull = nil
            let boks = h.view.superview
            UIView.animate(withDuration: 0.22, animations: { (boks ?? h.view).alpha = 0; h.view.transform = CGAffineTransform(translationX: 0, y: 24) }) { _ in
                h.willMove(toParent: nil); h.view.removeFromSuperview(); boks?.removeFromSuperview(); h.removeFromParent()
            }
        }
    }

    private func aapneStartHull() {
        // Forsiden viser appens egen leilighet: ingen hull ned til nettsidens stue
        startHull?.hull = .zero
    }

    private func gaa(_ v: MittvorsViewController?, til url: String) {
        guard let data = try? JSONSerialization.data(withJSONObject: [url]), let json = String(data: data, encoding: .utf8) else { return }
        v?.webView?.evaluateJavaScript("location.href = \(json)[0]", completionHandler: nil)
    }

    func sett(titler: [String: String]) {
        for vc in viewControllers ?? [] { if let t = titler[faner[vc.tabBarItem.tag]], !t.isEmpty { vc.tabBarItem.title = t } }
    }

    /// Gjem linja under en lek (skjermen er lekens), vis den igjen etterpå. Husker ønsket per fane.
    func skjul(_ skal: Bool, fra: UIViewController?) {
        let i = fane(for: fra) ?? selectedIndex
        if faner[i] == "spill" && RomStyring.delt.aktiv { return }   // appens eget rom: RomStyring holder linja gjemt
        skjultPer[i] = skal
        oppdaterSkjul()
    }

    private func oppdaterSkjul() { settSkjult(skjultPer[selectedIndex] ?? false) }

    private func settSkjult(_ skal: Bool) {
        guard skal != skjult else { return }
        skjult = skal
        if #available(iOS 18.0, *) {
            setTabBarHidden(skal, animated: true)
        } else {
            UIView.animate(withDuration: 0.22) {
                self.tabBar.transform = skal ? CGAffineTransform(translationX: 0, y: self.tabBar.bounds.height + 40) : .identity
                self.tabBar.alpha = skal ? 0 : 1
            }
        }
    }

    /// Mørk modus er et valg i appen (Deg → Mørk modus), ikke telefonens. Fanelinja følger appen.
    func sett(moerk: Bool) {
        overrideUserInterfaceStyle = moerk ? .dark : .light
        // Den valgte fanen: rust på lys bakgrunn, gul på mørk – ellers drukner den i den mørke linja
        tabBar.tintColor = moerk ? UIColor(red: 1, green: 0.824, blue: 0.247, alpha: 1) : UIColor(red: 0.776, green: 0.235, blue: 0.067, alpha: 1)
    }

    /// Simulator-sjekken på GitHub starter appen med MV_FANE=leker osv. for å ta bilde av hver fane
    func brukStartfane() {
        guard !startfaneBrukt, let f = ProcessInfo.processInfo.environment["MV_FANE"], faner.contains(f) else { return }
        startfaneBrukt = true
        velg(fane: f)
    }

    /// Trykk på fanen du allerede står i: tilbake til fanens startside, eller til toppen om du er der (som i iPhonens egne apper).
    /// Ikke i Spill-fanen – der er du i et rom, og et feiltrykk skal ikke ta deg ut av det.
    private func tilStart(_ i: Int) {
        guard faner[i] != "spill", let v = visninger[i], let w = v.webView, let start = (ruter[spraak] ?? ruter["no"]!)[safe: i] else { return }
        if faner[i] == "leker", LekeData.finnes, lekesideVert != nil { lekesideHandling("tilbake"); return }   // native lekeside: tilbake til lista
        var sti = w.url?.path ?? ""
        if sti.hasSuffix("index.html") { sti.removeLast("index.html".count) }
        while sti.hasSuffix("/") { sti.removeLast() }
        if sti == "/" + start || (start.isEmpty && sti.isEmpty) {
            w.evaluateJavaScript("window.scrollTo({ top: 0, behavior: 'smooth' })", completionHandler: nil)
        } else {
            gaa(v, til: "/" + start)
        }
    }

    // MARK: UIAdaptivePresentationControllerDelegate – figurarket åpnet fra Deg er lukket: kontosiden viser den nye figuren
    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        guard presentationController.presentedViewController === degFigurArk, let j = faner.firstIndex(of: "deg") else { return }
        // Bare figuren hentes på nytt – ikke hele siden, da ville Deg-skjermen blinke bort og lastes inn igjen
        visninger[j]?.webView?.evaluateJavaScript("window.__mvDeg && window.__mvDeg.figur ? window.__mvDeg.figur() : location.reload()", completionHandler: nil)
    }

    // MARK: UITabBarControllerDelegate
    func tabBarController(_ tabBarController: UITabBarController, shouldSelect viewController: UIViewController) -> Bool {
        Haptikk.valg()
        if viewController === selectedViewController { tilStart(viewController.tabBarItem.tag) }
        visning(viewController.tabBarItem.tag)
        return true
    }

    func tabBarController(_ tabBarController: UITabBarController, didSelect viewController: UIViewController) {
        oppdaterSkjul()
        setNeedsStatusBarAppearanceUpdate()
    }
}

private extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

/// En visning med et hull: trykk innenfor hullet går rett gjennom til det som ligger under (nettsidens stue)
class HullVisning: UIView {
    var hull: CGRect = .zero
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let v = super.hitTest(point, with: event)
        if hull.contains(point) {
            // Et ekte tekstfelt (navnet, koden) som ligger innenfor hullet beholder trykket – ellers går det gjennom til nettsiden
            if let v = v, v is UITextField || v is UITextView || v.superview is UITextField { return v }
            return nil
        }
        return v
    }
}

/// Capacitor-plugin: nettsiden snakker med skallet. Hver skjerm har sin egen bridge, så pluginen vet hvilken fane som ringer.
/// Skall.klar({titler, lang}) → {ok, fane, gaaTil?, rull, sjekk, moerk}; Skall.aapne({navn, url}); Skall.fane({navn, url}); Skall.skjul({skjult}).
@objc(SkallPlugin)
public class SkallPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "SkallPlugin"
    public let jsName = "Skall"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "klar", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "fane", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "aapne", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "skjul", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "skjerm", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "velger", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "del", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "ark", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "pluss", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "arkAapen", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "gi", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "toast", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "stua", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "si", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "logginn", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "skjema", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "logg", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "tema", returnType: CAPPluginReturnPromise)
    ]

    @objc func tema(_ call: CAPPluginCall) {
        let moerk = call.getBool("moerk") ?? false
        DispatchQueue.main.async {
            SkallViewController.delt?.sett(moerk: moerk)
            call.resolve()
        }
    }

    /// Simulator-sjekken: nettsiden sender feil og en kort tilstand hit, og det havner i Documents/sjekk.log
    @objc func logg(_ call: CAPPluginCall) {
        SjekkLogg.skriv(call.getString("tekst") ?? "", stempel: false)
        call.resolve()
    }

    @objc func klar(_ call: CAPPluginCall) {
        let vc = bridge?.viewController
        DispatchQueue.main.async {
            guard let s = SkallViewController.delt else { call.reject("ikke noe skall"); return }
            if let t = call.getObject("titler") {
                var titler: [String: String] = [:]
                for (k, v) in t { if let s = v as? String { titler[k] = s } }
                s.sett(titler: titler)
            }
            if let l = call.getString("lang"), l == "no" || l == "en" { s.spraak = l }
            let i = s.fane(for: vc)
            if let i = i, s.faner[i] == "deg" { s.nySideIDeg(i) }   // ny side i Deg-fanen: kontosiden sier «deg» igjen når den er tilbake
            if let i = i, s.faner[i] == "leker" { s.skjulLeker() }   // en lekeside: lista sier «leker» igjen når du er tilbake
            // rull: simulator-sjekken ber nettsiden bla nedover, så bildet viser linja i krympet stand
            let env = ProcessInfo.processInfo.environment
            var svar: [String: Any] = ["ok": true, "fane": i.map { s.faner[$0] } ?? s.valgtFane, "flere": true,
                                       "rull": env["MV_RULL"] == "1", "sjekk": env["MV_SJEKK"] == "1", "moerk": env["MV_MORK"] == "1",
                                       // Simulator-sjekken: testnøkkelen, så rommene den lager ser lekene som ikke er sluppet ennå
                                       "tester": env["MV_SJEKK"] == "1" ? (env["MV_TESTER"] ?? "") : ""]
            if let i = i, let u = s.hentVentende(i) { svar["gaaTil"] = u }
            call.resolve(svar)
            s.brukStartfane()
        }
    }

    /// Siden står i feil fane (den navigerte selv dit): skallet flytter adressen til riktig fane og sender denne skjermen hjem
    @objc func fane(_ call: CAPPluginCall) {
        let navn = call.getString("navn") ?? "", url = call.getString("url") ?? ""
        let vc = bridge?.viewController
        DispatchQueue.main.async {
            if url.isEmpty { SkallViewController.delt?.velg(fane: navn) } else { SkallViewController.delt?.flytt(fane: navn, url: url, fra: vc) }
            call.resolve()
        }
    }

    /// En lenke til en annen fane: åpne den der
    @objc func aapne(_ call: CAPPluginCall) {
        let navn = call.getString("navn") ?? "", url = call.getString("url") ?? ""
        DispatchQueue.main.async {
            SkallViewController.delt?.aapne(fane: navn, url: url)
            call.resolve()
        }
    }

    /// Siden sier hvilken skjerm den viser ({skjerm: start|laster|rom, navn, kode, fortsett, melding}) – Spill-fanen får den native startskjermen på «start»
    @objc func skjerm(_ call: CAPPluginCall) {
        let d = call.options as? [String: Any] ?? [:]
        let vc = bridge?.viewController
        DispatchQueue.main.async {
            SkallViewController.delt?.skjerm(d, fra: vc)
            call.resolve()
        }
    }

    /// Skrivefelt i en lek: dialog med feltene ({id, tittel, felter, radio?, knapp, avbryt})
    @objc func skjema(_ call: CAPPluginCall) {
        let d = call.options as? [String: Any] ?? [:]
        let vc = bridge?.viewController
        DispatchQueue.main.async {
            SkallViewController.delt?.visSkjema(d, fra: vc)
            call.resolve()
        }
    }

    /// Kontoen: logg inn / ny konto som ark ({del: inn|ny|lenke})
    @objc func logginn(_ call: CAPPluginCall) {
        let d = call.options as? [String: Any] ?? [:]
        let vc = bridge?.viewController
        DispatchQueue.main.async {
            SkallViewController.delt?.visLoggInn(d, fra: vc)
            call.resolve()
        }
    }

    /// «Si noe»: dialog med tekstfelt
    @objc func si(_ call: CAPPluginCall) {
        let d = call.options as? [String: Any] ?? [:]
        let vc = bridge?.viewController
        DispatchQueue.main.async {
            SkallViewController.delt?.visSi(d, fra: vc)
            call.resolve()
        }
    }

    /// Stua i lobbyen ligger her (nettsiden måler den): {top, left, w, h} – hullet legges der, og lista under begynner under stua
    @objc func stua(_ call: CAPPluginCall) {
        let d: [String: Any] = ["top": call.getDouble("top") ?? 0, "left": call.getDouble("left") ?? 0, "w": call.getDouble("w") ?? 0, "h": call.getDouble("h") ?? 0]
        DispatchQueue.main.async {
            SkallViewController.delt?.settStua(d)
            call.resolve()
        }
    }

    /// Et nettark er oppe/lukket: {aapen}
    /// En kort beskjed nederst (nettsidens toast), siden en native skjerm ofte dekker nettsidens egen
    @objc func toast(_ call: CAPPluginCall) {
        let tekst = call.getString("tekst") ?? ""
        DispatchQueue.main.async {
            if !tekst.isEmpty { SkallViewController.delt?.visToast(tekst) }
            call.resolve()
        }
    }

    @objc func arkAapen(_ call: CAPPluginCall) {
        let aapen = call.getBool("aapen") ?? false
        DispatchQueue.main.async {
            SkallViewController.delt?.settOverleggSkjult(aapen)
            call.resolve()
        }
    }

    /// Slurkene du kan dele ut under en lek: {n, tekst}. Toppen i de native lekene viser «Del ut N» (DelUtKnapp).
    @objc func gi(_ call: CAPPluginCall) {
        let n = max(0, call.getInt("n") ?? 0), tekst = call.getString("tekst") ?? "Del ut"
        DispatchQueue.main.async {
            Utdeling.delt.tekst = tekst
            Utdeling.delt.n = n
            call.resolve()
        }
    }

    /// Pluss-tilbudet: kjøp med App Store
    @objc func pluss(_ call: CAPPluginCall) {
        let d = call.options as? [String: Any] ?? [:]
        let vc = bridge?.viewController
        DispatchQueue.main.async {
            SkallViewController.delt?.visPluss(d, fra: vc)
            call.resolve()
        }
    }

    /// «Figuren din» / «Rommet»: {type: figur|rom, data?}
    @objc func ark(_ call: CAPPluginCall) {
        let d = call.options as? [String: Any] ?? [:]
        let vc = bridge?.viewController
        DispatchQueue.main.async {
            SkallViewController.delt?.visArk(d, fra: vc)
            call.resolve()
        }
    }

    /// Inviter: delingsarket med tekst og lenke
    @objc func del(_ call: CAPPluginCall) {
        let tekst = call.getString("tekst") ?? "", url = call.getString("url") ?? "", png = call.getString("png") ?? ""
        DispatchQueue.main.async {
            SkallViewController.delt?.del(tekst: tekst, url: url, png: png)
            call.resolve()
        }
    }

    /// Lobbyen: «Alle lekene» – lista fra nettsiden vises som et native ark
    @objc func velger(_ call: CAPPluginCall) {
        let d = call.options as? [String: Any] ?? [:]
        let vc = bridge?.viewController
        DispatchQueue.main.async {
            SkallViewController.delt?.visVelger(d, fra: vc)
            call.resolve()
        }
    }

    @objc func skjul(_ call: CAPPluginCall) {
        let skal = call.getBool("skjult") ?? false
        let vc = bridge?.viewController
        DispatchQueue.main.async {
            SkallViewController.delt?.skjul(skal, fra: vc)
            call.resolve()
        }
    }
}

/// Simulator-sjekken (MV_SJEKK=1): linjer fra nettsiden og fra Swift havner i Documents/sjekk.log, som jobben henter ut
enum SjekkLogg {
    static let paa = ProcessInfo.processInfo.environment["MV_SJEKK"] == "1"
    static func skriv(_ t: String, stempel: Bool = true) {
        guard paa, let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let f = DateFormatter(); f.dateFormat = "HH:mm:ss"
        let tekst = (stempel ? f.string(from: Date()) + " swift " : "") + t + "\n"
        let fil = dir.appendingPathComponent("sjekk.log")
        if let h = try? FileHandle(forWritingTo: fil) { h.seekToEndOfFile(); h.write(tekst.data(using: .utf8)!); try? h.close() }
        else { try? tekst.write(to: fil, atomically: true, encoding: .utf8) }
    }
}
