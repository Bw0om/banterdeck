import SwiftUI
import UIKit
import WebKit
import Network

/// Forsiden i appen (Spill-fanen): «Klar for vors?», stua, «Lag rom» og koden med «Bli med». Ligger over nettvisningen
/// når siden står på sin startskjerm, og bruker nettkoden (window.__mvStart) til selve jobben – så innlogging,
/// lekevalg fra lenker og alt annet virker som før. Stua er nettsidens demo-stue, vist gjennom et hull i skjermen
/// (gjestene går inn døra for hver bokstav du skriver, og folka kan dras). Når rommet er klart, sier siden fra og skjermen glir bort.
/// En av gjengene dine, slik forsiden viser den: navnet, hvor mange som er med – og kvelden som pågår, om noen har startet
struct StartGjeng: Identifiable, Equatable {
    let id: String, navn: String, antall: Int
    let kveldVert: String, kveldAntall: Int, kveldErMed: Bool
    var kveld: Bool { kveldAntall > 0 }
    init?(_ d: [String: Any]) {
        guard let id = d["id"] as? String, let navn = d["navn"] as? String, !id.isEmpty, !navn.isEmpty else { return nil }
        self.id = id; self.navn = navn; antall = d["antall"] as? Int ?? 0
        let k = d["kveld"] as? [String: Any]
        kveldVert = k?["vert"] as? String ?? ""; kveldAntall = k?["antall"] as? Int ?? 0; kveldErMed = k?["erMed"] as? Bool ?? false
    }
}

@Observable
final class StartModell {
    var navn = ""
    /// Gjengene dine (tom til siden har hentet dem, og alltid tom uten konto): ett kort per gjeng under stua
    var gjenger: [StartGjeng] = []
    /// Navnet er kjent fra før (huskes på telefonen, endres under Deg) – da vises ikke feltet. Ikke «navnet er tomt»: da forsvant
    /// feltet idet du skrev den første bokstaven
    var navnKjent = false
    var kode = ""
    var fortsett = ""          // rommet du var i sist (kode), om noe
    var feil = ""
    var travel: String? = nil   // «lag» eller «bli» mens vi venter på serveren
    var engelsk = false
    /// Høyden stua har i nettsiden (meldt derfra), så hullet er like stort som stua
    var stuaH: CGFloat = 0
    var harNett = true
    /// Tastaturets høyde (0 når det er nede) – skjermen skyver seg opp så kodefeltet ikke havner under det. Skallet lukker
    /// hullet til stua så lenge tastaturet er oppe: skjermen er skjøvet, og feltene kan ligge der hullet var
    var tastaturH: CGFloat = 0 { didSet { tastaturEndret?() } }
    @ObservationIgnored var tastaturEndret: (() -> Void)?
    @ObservationIgnored weak var nett: WKWebView?
    private let nettVakt = NWPathMonitor()
    @ObservationIgnored private var sistPlass = ""

    init() {
        // Navnet huskes på telefonen (før: bare i nettsidens lager)
        let husket: String = RomStyring.navn
        if !husket.isEmpty { navn = husket; navnKjent = true }
        // Rommet bor på serveren: uten nett får du en kort beskjed i stedet for en nettfeil
        nettVakt.pathUpdateHandler = { [weak self] sti in DispatchQueue.main.async { self?.harNett = sti.status == .satisfied } }
        nettVakt.start(queue: DispatchQueue(label: "no.mittvors.nett"))
        NotificationCenter.default.addObserver(forName: UIResponder.keyboardWillChangeFrameNotification, object: nil, queue: .main) { [weak self] n in
            guard let r = (n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue else { return }
            let h = max(0, UIScreen.main.bounds.height - r.minY)
            if abs(h - (self?.tastaturH ?? 0)) > 1 { self?.tastaturH = h }
        }
    }

    /// Hvor stua skal stå i nettsiden (toppen i nettvisningens punkter, og bredden): nettsiden flytter den dit og melder ruta tilbake (hullet)
    @ObservationIgnored private var onsket: (topp: Int, bredde: Int)? = nil
    func plass(topp: CGFloat, bredde: CGFloat) {
        let n = (Int(topp.rounded()), Int(bredde.rounded()))
        guard n != (onsket?.topp ?? -1, onsket?.bredde ?? -1) else { return }
        onsket = n
        sendPlass(forsok: 0)
    }
    /// Siden svarer true når stua er flyttet. Er ikke nettkoden klar ennå (window.__mvStart mangler), prøves det igjen litt senere –
    /// alltid med den siste ønskede plasseringen, så et gammelt forsøk aldri overskriver en nyere (det la stua oppå tittelen)
    /// Forsiden vises (ikke på vei ut): bare da plasseres stua
    @ObservationIgnored var aktiv = true
    private func sendPlass(forsok: Int) {
        guard aktiv, let w = nett, let o = onsket else { return }
        if forsok == 0 { SjekkLogg.skriv("plass: topp=\(o.topp) bredde=\(o.bredde)") }
        w.evaluateJavaScript("!!(window.__mvStart && window.__mvStart.plass && (window.__mvStart.plass(\(o.topp), \(o.bredde)), true))") { [weak self] v, _ in
            guard (v as? Bool) != true, forsok < 20 else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self?.sendPlass(forsok: forsok + 1) }
        }
    }

    func T(_ no: String, _ en: String) -> String { engelsk ? en : no }

    private var utenNett: Bool {
        guard !harNett else { return false }
        feil = T("Ingen nett. Telefonene snakker sammen via nettet, så rommet trenger dekning.", "No internet. The phones talk through the server, so the room needs a connection.")
        Haptikk.melding(.warning)
        return true
    }

    func lagRom() {
        guard travel == nil, !utenNett else { return }
        let n = navn.trimmingCharacters(in: .whitespacesAndNewlines)
        if n.isEmpty { feil = T("Skriv inn navnet ditt.", "Enter your name."); Haptikk.melding(.warning); return }
        guard RomStyring.paa else { kjor("lag", "return await window.__mvStart.lag(navn)", ["navn": n]); return }
        iRom("lag") { lang in try await RomStyring.delt.lag(navn: n, lang: lang) }
    }

    /// Appen lager rommet / går inn i det selv (RomStyring). Går det bra, bytter RomStyring skjerm; ellers vises feilen her.
    private func iRom(_ hva: String, _ gjor: @escaping @MainActor (String) async throws -> Void) {
        let n = navn.trimmingCharacters(in: .whitespacesAndNewlines)
        if !n.isEmpty { RomStyring.navn = n }
        Haptikk.trykk(.medium)
        feil = ""; travel = hva
        let lang: String = engelsk ? "en" : "no"
        Task { @MainActor [weak self] in
            do {
                try await gjor(lang)
                Haptikk.melding(.success)
            } catch {
                let f: RomFeil? = error as? RomFeil
                self?.feil = f?.melding ?? self?.T("Fikk ikke kontakt. Prøv igjen.", "Couldn’t connect. Try again.") ?? ""
                if f?.kode == "navn" { self?.navnKjent = false }   // navnet mangler: feltet kommer fram
                Haptikk.melding(.error)
            }
            self?.travel = nil
        }
    }

    func bliMed() {
        guard travel == nil, !utenNett else { return }
        let k = kode.uppercased().filter { $0.isLetter || $0.isNumber }, n = navn.trimmingCharacters(in: .whitespacesAndNewlines)
        if k.count < 4 { feil = T("Skriv inn koden fra verten.", "Enter the code from the host."); Haptikk.melding(.warning); return }
        if n.isEmpty { feil = T("Skriv inn navnet ditt.", "Enter your name."); Haptikk.melding(.warning); return }
        guard RomStyring.paa else { kjor("bli", "return await window.__mvStart.bliMed(kode, navn)", ["kode": k, "navn": n]); return }
        iRom("bli") { lang in try await RomStyring.delt.bliMed(kode: k, navn: n, lang: lang) }
    }

    /// Gjengkortet: kvelden starter med ett trykk (eller du blir med i den som pågår). Navnet må være kjent – ellers kommer feltet fram.
    func startGjeng(_ g: StartGjeng) { startGjeng(id: g.id) }

    /// Samme, fra en lenke (?gjeng=ID) eller gjengkortet
    func startGjeng(id gjengId: String) {
        guard travel == nil, !utenNett else { return }
        let n = navn.trimmingCharacters(in: .whitespacesAndNewlines)
        if n.isEmpty { navnKjent = false; feil = T("Skriv inn navnet ditt først.", "Enter your name first."); Haptikk.melding(.warning); return }
        guard RomStyring.paa else { kjor("gjeng:" + gjengId, "return await window.__mvStart.gjeng(id, navn)", ["id": gjengId, "navn": n]); return }
        // Appen eier kvelden: kontoen (i nettvisningen) ber serveren om rommet, og appen går inn selv
        let id: String = gjengId
        iRom("gjeng:" + id) { lang in try await RomStyring.delt.startGjeng(id: id, navn: n, lang: lang) }
    }

    func fortsettRom() {
        guard travel == nil else { return }
        Haptikk.trykk(.medium)
        travel = "fortsett"
        let k: String = fortsett
        let lang: String = engelsk ? "en" : "no"
        Task { @MainActor [weak self] in
            // Rommet appen selv var i: plassen ligger på telefonen. Ellers er det nettsidens rom (gjengkveld), og den tar deg tilbake.
            if RomStyring.paa, RomKlient.lagretPlass(RomKlient.rensKode(k)) != nil {
                let ok: Bool = await RomStyring.delt.fortsett(kode: k, lang: lang)
                if !ok {
                    self?.fortsett = ""
                    self?.feil = self?.T("Rommet finnes ikke lenger.", "That room is gone.") ?? ""
                }
                self?.travel = nil
            } else {
                self?.nett?.evaluateJavaScript("window.__mvStart && window.__mvStart.fortsett()", completionHandler: nil)
            }
        }
    }

    /// Koden speiles til stua: TV-en viser den, og en ny gjest går inn døra for hver bokstav
    func stuaKode(_ k: String, nyGjest: Bool) {
        guard let w = nett, let data = try? JSONSerialization.data(withJSONObject: [k, nyGjest]), let json = String(data: data, encoding: .utf8) else { return }
        w.evaluateJavaScript("window.__mvStart && window.__mvStart.kode && window.__mvStart.kode.apply(null, \(json))", completionHandler: nil)
    }

    private func kjor(_ hva: String, _ js: String, _ arg: [String: Any]) {
        guard let w = nett else { feil = T("Siden er ikke klar ennå.", "The page isn’t ready yet."); return }
        Haptikk.trykk(.medium)
        feil = ""; travel = hva
        w.callAsyncJavaScript(js, arguments: arg, in: nil, in: .page) { [weak self] res in
            guard let self = self else { return }
            DispatchQueue.main.async {
                switch res {
                case .success(let v):
                    let d = v as? [String: Any] ?? [:]
                    if let f = d["feil"] as? String, !f.isEmpty {
                        self.feil = f; self.travel = nil; Haptikk.melding(.error)
                        if d["kode"] as? String == "navn" { self.navnKjent = false }   // navnet mangler: feltet kommer fram
                    }
                    else { Haptikk.melding(.success) }   // siden melder «rom», og skjermen går bort
                case .failure:
                    self.feil = self.T("Fikk ikke kontakt. Prøv igjen.", "Couldn’t connect. Try again."); self.travel = nil
                }
            }
        }
    }
}

struct StartSkjerm: View {
    @Bindable var m: StartModell
    @FocusState private var fokus: Felt?
    enum Felt { case navn, kode }

    // Forsiden er oransje i begge moduser, som på nettet
    private let oransje = Color(red: 1, green: 0.357, blue: 0.122)   // #FF5B1F
    private let gul = Color(red: 1, green: 0.824, blue: 0.247)      // #FFD23F
    private let blekk = Color(red: 0.086, green: 0.071, blue: 0.059) // #16120F
    private let papir = Color(red: 1, green: 0.973, blue: 0.933)     // #FFF8EE

    /// Alt står fast – ingen blaing. Tittelen er to linjer (112 pt) på vanlige iPhoner og én linje (60 pt) på korte skjermer,
    /// og stua får den plassen som er igjen når knappene nederst har fått sin. Nettsiden flytter stua dit (plass) og melder ruta (hullet).
    var body: some View {
        GeometryReader { g in
            let W = g.size.width, H = g.size.height
            let kortSkjerm = H < 720
            let toppH: CGFloat = kortSkjerm ? 60 : 112
            let alderH: CGFloat = kortSkjerm ? 0 : 44
            // Tastaturet: skyv alt opp så kodepanelet (nederst, over aldersteksten) står over det
            let skyv = m.tastaturH > 0 ? max(0, m.tastaturH - g.safeAreaInsets.bottom - alderH - 8) : 0
            VStack(spacing: 0) {
                tittel(kortSkjerm).frame(height: toppH).padding(.horizontal, 20).frame(maxWidth: .infinity, alignment: .leading)
                // Hullet: her ligger nettsidens stue, og fingeren går rett gjennom til den (Skall.settStua). Hullet tar plassen som er
                // igjen mellom tittelen og knappene; hvor det faktisk havnet måles etter utlegget og sendes til siden, som legger stua
                // der (12 pt luft øverst, så bred som hullet tillater – stua er 0,823 ganger så høy som bred). Ett nøkkelord for både
                // plass og størrelse, så et gammelt tall aldri sendes sammen med et nytt
                Color.clear.frame(maxWidth: .infinity, minHeight: 120, maxHeight: .infinity)
                    .background(GeometryReader { hg in
                        let r = hg.frame(in: .global)
                        let n = "\(Int(r.minY))|\(Int(r.height))|\(Int(r.width))"
                        Color.clear
                            .onAppear { hullPlass(r) }
                            .onChange(of: n) { _ in hullPlass(r) }
                            // Første utlegg gir gjerne 0 i størrelse, og endringen like etter kommer ikke alltid som onChange:
                            // be om en ny runde til hullet har fått mål (maks ti ganger)
                            .onChange(of: tikk) { _ in hullPlass(r) }
                            .onAppear { if r.width == 0 { nyRunde() } }
                    })
                VStack(alignment: .leading, spacing: 14) {
                    if !m.fortsett.isEmpty {
                        Button(action: m.fortsettRom) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(m.T("Du er i rom ", "You’re in room ") + m.fortsett).font(.archivo(17, vekt: 800))
                                    Text(m.T("Trykk for å gå tilbake til rommet", "Tap to go back to the room")).font(.archivo(14, vekt: 500)).opacity(0.75)
                                }
                                Spacer()
                                Text("→").font(.archivo(22, vekt: 800))
                            }
                            .padding(14).frame(height: 72).foregroundColor(blekk)
                            .background(RoundedRectangle(cornerRadius: 14).fill(papir))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(blekk, lineWidth: 3))
                        }
                        .buttonStyle(TrykkStil())
                    }

                    // Gjengene dine: ett kort per gjeng – «Start kveld», eller «Bli med» når noen alt har startet. Ingen gjeng, ingen kort.
                    // Plassen er fast (ingen blaing), så korte skjermer får ett kort og vanlige to.
                    ForEach(m.gjenger.prefix(kortSkjerm ? 1 : 2)) { g in
                        gjengKort(g)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }

                    // Navnet huskes (endres under Deg) – feltet vises bare til vi har et
                    if !m.navnKjent {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(m.T("Navnet ditt", "Your name")).font(.archivo(14, vekt: 800))
                            TextField(m.T("F.eks. Maria", "E.g. Sam"), text: $m.navn)
                                .accessibilityIdentifier("start-navn")
                                .textContentType(.nickname).disableAutocorrection(true)
                                .submitLabel(.go).focused($fokus, equals: .navn)
                                .onSubmit { if m.kode.isEmpty { m.lagRom() } else { m.bliMed() } }
                                .font(.archivo(20, vekt: 600))
                                .padding(.horizontal, 14).frame(height: 56)
                                .background(RoundedRectangle(cornerRadius: 14).fill(papir))
                                .overlay(RoundedRectangle(cornerRadius: 14).stroke(blekk, lineWidth: 3))
                            Text(m.T("Figuren din", "Your figure")).font(.archivo(14, vekt: 800)).padding(.top, 4)
                            KroppValg(navn: m.navn, engelsk: m.engelsk)
                        }
                    }

                    knapp(m.T("Lag rom", "Create room") + "  →", travel: m.travel == "lag", action: m.lagRom)

                    // Koden fra verten: mørkt panel med feltet og «Bli med», som på nettet
                    HStack(spacing: 10) {
                        TextField("", text: $m.kode, prompt: Text("ABCD").foregroundColor(papir.opacity(0.35)))
                            .accessibilityIdentifier("start-kode")
                            .font(.archivo(28, vekt: 900))
                            .foregroundColor(papir)
                            .textInputAutocapitalization(.characters).disableAutocorrection(true)
                            .submitLabel(.go).focused($fokus, equals: .kode)
                            .onChange(of: m.kode) { v in
                                let r = String(v.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(6))
                                if r != v { m.kode = r; return }
                                m.stuaKode(r, nyGjest: r.count > forrigeKode.count)
                                forrigeKode = r
                                if r.count == 4 && !m.navnKjent && m.navn.isEmpty { fokus = .navn }
                            }
                            .onSubmit { m.bliMed() }
                            .padding(.horizontal, 12).frame(height: 56)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.08)))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(papir.opacity(0.25), lineWidth: 2))
                        Button(action: m.bliMed) {
                            ZStack {
                                Text(m.T("Bli med", "Join").uppercased()).font(.archivo(18, vekt: 900)).opacity(m.travel == "bli" ? 0 : 1)
                                if m.travel == "bli" { ProgressView().progressViewStyle(.circular).tint(blekk) }
                            }
                            .padding(.horizontal, 18).frame(height: 56).foregroundColor(blekk)
                            .background(
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10).fill(blekk).offset(x: 3, y: 3)
                                    RoundedRectangle(cornerRadius: 10).fill(papir)
                                    RoundedRectangle(cornerRadius: 10).stroke(blekk, lineWidth: 3)
                                }
                            )
                        }
                        .buttonStyle(TrykkStil()).disabled(m.travel != nil)
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 14).fill(blekk))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(blekk, lineWidth: 3))
                    .background(RoundedRectangle(cornerRadius: 14).fill(blekk).offset(x: 4, y: 4))

                    if !m.feil.isEmpty {
                        Text(m.feil).font(.archivo(15, vekt: 800)).foregroundColor(blekk)
                            .padding(.horizontal, 12).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 10).fill(papir))
                            .transition(.opacity)
                    }

                    if !kortSkjerm {
                        Text(m.T("Ved å lage eller bli med i et rom bekrefter du at du er over 18. Drikk med vett – og aldri kjør etterpå.",
                                 "By creating or joining a room you confirm you’re over 18. Drink responsibly – and never drive afterwards."))
                            .font(.archivo(13, vekt: 600)).opacity(0.8).padding(.top, 2)
                    }
                }
                .padding(.horizontal, 20).padding(.top, 4)
            }
            .offset(y: -skyv)
            .frame(width: W, height: H, alignment: .top)
            // Ingen bakgrunn her: nettsiden under er oransje (global.css, start-nativ) og viser stua i hullet – en oransje flate
            // her ville dekket stua helt
            .animation(.spring(response: 0.35, dampingFraction: 0.86), value: skyv)
            // Gjengene kommer litt etter siden (hentes fra kontoen): kortene fjærer inn én gang, ingenting annet flytter seg av seg selv
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: m.gjenger)
            .onAppear { SjekkLogg.skriv("startskjerm: W=\(Int(W)) H=\(Int(H)) safe=\(Int(g.safeAreaInsets.top))/\(Int(g.safeAreaInsets.bottom)) global=\(Int(g.frame(in: .global).minY)) kort=\(kortSkjerm)") }
        }
        .ignoresSafeArea(.keyboard)
        .foregroundColor(blekk)
        .animation(.easeOut(duration: 0.18), value: m.feil)
    }

    @State private var forrigeKode = ""

    @State private var tikk = 0
    private func nyRunde() { if tikk < 10 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { tikk += 1 } } }

    /// Hullets rute (vinduets koordinater = nettvisningens): stua får 12 pt luft over og under, og bredden hullet gir plass til
    private func hullPlass(_ r: CGRect) {
        guard r.width > 0, r.height > 0 else { nyRunde(); return }
        let bredde = min(r.width - 24, max(140, (r.height - 24) / 0.823))
        m.plass(topp: r.minY + 12, bredde: bredde)
    }

    /// «KLAR FOR» og «VORS?» i en svart boks, som på nettsiden – på korte skjermer på én linje
    private func tittel(_ kort: Bool) -> some View {
        Group {
            if kort {
                HStack(spacing: 10) {
                    Text(m.T("Klar for", "Ready to").uppercased()).font(.archivo(32, vekt: 900)).tracking(-1)
                    Text(m.T("vors?", "pre-game?").uppercased()).font(.archivo(32, vekt: 900)).tracking(-1)
                        .foregroundColor(oransje).padding(.horizontal, 6)
                        .background(Rectangle().fill(blekk).rotationEffect(.degrees(-1.5)))
                }
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.T("Klar for", "Ready to").uppercased()).font(.archivo(44, vekt: 900)).tracking(-1.5)
                    Text(m.T("vors?", "pre-game?").uppercased()).font(.archivo(44, vekt: 900)).tracking(-1.5)
                        .foregroundColor(oransje).padding(.horizontal, 8)
                        .background(Rectangle().fill(blekk).rotationEffect(.degrees(-1.5)))
                }
            }
        }
        .lineLimit(1).minimumScaleFactor(0.7)
        .padding(.vertical, 8)
    }

    /// Gjengkortet: navnet og hvem som er med til venstre, det ene valget som gul lapp til høyre
    private func gjengKort(_ g: StartGjeng) -> some View {
        let venter: Bool = m.travel == "gjeng:" + g.id
        // Korte, typede biter – lange uttrykk i en Button-label får kompilatoren til å gi opp
        var under: String
        var valg: String
        if g.kveld {
            let inne: String = String(g.kveldAntall)
            under = g.kveldVert + m.T(" har startet · ", " has started · ") + inne + m.T(" inne", " in")
            valg = g.kveldErMed ? m.T("Tilbake", "Back") : m.T("Bli med", "Join")
        } else {
            let tall: String = String(g.antall)
            under = g.antall > 0 ? tall + m.T(" i gjengen", " in the crew") : m.T("Gjengen din", "Your crew")
            valg = m.T("Start kveld", "Start night")
        }
        let lapp: String = valg.uppercased()
        return Button(action: { m.startGjeng(g) }) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(g.navn).font(.archivo(18, vekt: 900)).lineLimit(1)
                    Text(under).font(.archivo(14, vekt: 500)).opacity(0.75).lineLimit(1)
                }
                Spacer(minLength: 8)
                // Mørk skrift på den gule lappen i begge moduser
                ZStack {
                    Text(lapp).font(.archivo(14, vekt: 900)).opacity(venter ? 0 : 1)
                    if venter { ProgressView().progressViewStyle(.circular).tint(morkBlekk) }
                }
                .foregroundColor(morkBlekk)
                .padding(.horizontal, 12).frame(height: 36)
                .background(RoundedRectangle(cornerRadius: 8).fill(gul))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(morkBlekk, lineWidth: 2.5))
            }
            .padding(.horizontal, 14).frame(height: 72).foregroundColor(blekk)
            // Rekkefølgen teller: flaten først, så skyggen bak den – omvendt lå skyggen foran og gjorde kortet svart
            .background(RoundedRectangle(cornerRadius: 14).fill(papir))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(blekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 14).fill(blekk).offset(x: 4, y: 4))
        }
        .buttonStyle(TrykkStil())
        .disabled(m.travel != nil)
        .accessibilityIdentifier("start-gjeng")
    }

    /// Den gule knappen med hard skygge – som på nettsiden
    private func knapp(_ tekst: String, travel: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                Text(tekst.uppercased()).font(.archivo(20, vekt: 900)).tracking(0.5).opacity(travel ? 0 : 1)
                if travel { ProgressView().progressViewStyle(.circular).tint(blekk) }
            }
            .frame(maxWidth: .infinity).frame(height: 60).foregroundColor(blekk)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 14).fill(blekk).offset(x: 4, y: 4)
                    RoundedRectangle(cornerRadius: 14).fill(gul)
                    RoundedRectangle(cornerRadius: 14).stroke(blekk, lineWidth: 3)
                }
            )
        }
        .buttonStyle(TrykkStil())
        .disabled(m.travel != nil)
    }
}

/// Knappen går ned i skyggen sin når du trykker
private struct TrykkStil: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(x: configuration.isPressed ? 3 : 0, y: configuration.isPressed ? 3 : 0)
            .animation(.spring(response: 0.18, dampingFraction: 0.9), value: configuration.isPressed)
    }
}


/// Jente, gutt eller nøytral: tre ruter med hodet ditt i hver utgave. Valget huskes på telefonen (RomKlient.kropp) og
/// følger med inn i rommet. Brukes under navnefeltet på startskjermen og under Deg for den som ikke er logget inn.
struct KroppValg: View {
    let navn: String
    let engelsk: Bool
    @State private var valgt: String = RomKlient.kropp

    var body: some View {
        HStack(spacing: 8) {
            rute("jente", engelsk ? "Girl" : "Jente")
            rute("gutt", engelsk ? "Boy" : "Gutt")
            rute("", engelsk ? "Neutral" : "Nøytral")
        }
    }

    private func rute(_ k: String, _ tekst: String) -> some View {
        let paa: Bool = valgt == k
        let n: String = navn.trimmingCharacters(in: .whitespaces)
        let pynt: JSONVerdi? = k.isEmpty ? nil : .objekt(["kropp": .tekst(k)])
        let bilde: UIImage? = FigurData.bilde(FigurTegner.png(n.isEmpty ? "deg" : n, pynt: pynt, bredde: 48))
        return Button(action: { Haptikk.valg(); valgt = k; RomKlient.kropp = k }) {
            VStack(spacing: 2) {
                if let b = bilde { Image(uiImage: b).resizable().scaledToFit().frame(height: 62) }
                Text(tekst).font(.archivo(13, vekt: 800))
            }
            .frame(maxWidth: .infinity).padding(.vertical, 8)
            .foregroundColor(paa ? morkBlekk : blekk)
            .background(RoundedRectangle(cornerRadius: 12).fill(paa ? gul : Tema.kort))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(blekk, lineWidth: paa ? 3 : 2))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("figur-" + (k.isEmpty ? "noytral" : k))
        .accessibilityAddTraits(paa ? .isSelected : [])
    }
}
