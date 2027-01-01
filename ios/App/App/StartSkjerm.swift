import SwiftUI
import UIKit
import WebKit
import Network

/// Forsiden i appen (Spill-fanen): leiligheten din (bare deg), «Lag rom» og «Bli med i et rom». Ligger over nettvisningen
/// når siden står på sin startskjerm. Rommet er appens eget (EtasjeSkjerm.swift): du går rundt og innreder rett her.
/// Når rommet er klart, bytter RomStyring skjerm til festen (lobbyen i vertens leilighet).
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
    var igjen = ""             // rommet verten kastet deg ut av (kode): «Bli med igjen» er ett trykk
    var feil = ""
    var travel: String? = nil   // «lag» eller «bli» mens vi venter på serveren
    /// En lenke kom mens forsiden sto oppe og navnet mangler: «Bli med»-arket åpnes (telles opp for hver lenke)
    var aapneBliMed: Int = 0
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
                self?.igjen = ""   // du er inne i et rom: «Bli med igjen» er brukt opp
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

    /// Verten kastet deg ut: inn igjen i samme rom med ett trykk
    func bliMedIgjen() {
        guard !igjen.isEmpty else { return }
        kode = igjen
        bliMed()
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
    @State private var visBliMed: Bool = false
    enum Felt { case navn, kode }
    private let styring = EtasjeStyring.felles

    // Forsiden er oransje i begge moduser, som på nettet
    private let oransje = Color(red: 1, green: 0.357, blue: 0.122)   // #FF5B1F
    private let gul = Color(red: 1, green: 0.824, blue: 0.247)      // #FFD23F
    private let blekk = Color(red: 0.086, green: 0.071, blue: 0.059) // #16120F
    private let morkBlekk = Color(red: 0.086, green: 0.071, blue: 0.059)
    private let papir = Color(red: 1, green: 0.973, blue: 0.933)     // #FFF8EE

    /// Forsiden er leiligheten din: bare deg, så stor som skjermen gir plass til. Du går rundt ved å trykke i rommet,
    /// innreder rett her («Innred»), og lager eller blir med i et rom nederst. Romkoden skrives i arket bak «Bli med».
    var body: some View {
        Group {
            if styring.innred {
                EtasjeSkjerm(lukk: {}, innfelt: true)
            } else {
                hjem
            }
        }
        .modifier(EtasjeArkFeste(eier: "hjem"))
        .sheet(isPresented: $visBliMed) {
            bliMedArk.presentationDetents([.medium, .large])
        }
        .onAppear {
            // Tilbake på forsiden: festen er over for deg, og rommet er ditt eget igjen
            styring.festSlutt()
            styring.start()
            if !m.kode.isEmpty && !m.navnKjent { visBliMed = true }
        }
        .onChange(of: m.aapneBliMed) { _, _ in visBliMed = true }
        .animation(.easeOut(duration: 0.18), value: m.feil)
    }

    private var hjem: some View {
        GeometryReader { g in
            let H: CGFloat = g.size.height
            let kortSkjerm: Bool = H < 640
            // Tastaturet (navnefeltet): skyv alt opp så feltet står over det
            let skyv: CGFloat = m.tastaturH > 0 && !visBliMed ? max(0, m.tastaturH - g.safeAreaInsets.bottom - 40) : 0
            VStack(spacing: 0) {
                topplinje.padding(.horizontal, 16).padding(.top, 6)
                if !kortSkjerm { tittel.padding(.horizontal, 18).padding(.top, 10).frame(maxWidth: .infinity, alignment: .leading) }
                rom.padding(.top, 6)
                valg(kortSkjerm).padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 12)
            }
            .offset(y: -skyv)
            .frame(width: g.size.width, height: H, alignment: .top)
            .animation(.spring(response: 0.35, dampingFraction: 0.86), value: skyv)
            // Gjengene kommer litt etter siden (hentes fra kontoen): kortene fjærer inn én gang, ingenting annet flytter seg av seg selv
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: m.gjenger)
        }
        .background(oransje.ignoresSafeArea())
        .ignoresSafeArea(.keyboard)
        .foregroundColor(blekk)
    }

    // MARK: Øverst: profilen, vorskronene, innred og garderobe

    private var topplinje: some View {
        HStack(spacing: 8) {
            Button(action: { Haptikk.valg(); styring.aapneProfil() }) {
                HStack(spacing: 8) {
                    Group {
                        if let b = styring.figur { Image(uiImage: b).resizable().scaledToFill() } else { Color.clear }
                    }
                    .frame(width: 34, height: 34, alignment: .top).background(gul).clipShape(Circle())
                    Text(m.navn.isEmpty ? m.T("Profil", "Profile") : m.navn).font(.archivo(16, vekt: 800)).lineLimit(1).minimumScaleFactor(0.7)
                }
                .padding(.leading, 5).padding(.trailing, 14).frame(height: 46)
                .background(skygget(Capsule(), fyll: papir, skygge: 3))
            }
            .buttonStyle(TrykkStil()).accessibilityIdentifier("hjem-profil")
            .accessibilityLabel(m.T("Profilen din", "Your profile"))
            Spacer(minLength: 4)
            HStack(spacing: 5) {
                Circle().fill(gul).frame(width: 16, height: 16).overlay(Circle().stroke(blekk, lineWidth: 1.5).padding(3))
                Text("\(styring.saldo)").font(.archivo(15, vekt: 800)).foregroundColor(gul)
            }
            .padding(.horizontal, 12).frame(height: 38).background(Capsule().fill(blekk))
            .accessibilityElement(children: .ignore).accessibilityLabel("\(styring.saldo) " + m.T("vorskroner", "party coins"))
            rund("paintbrush.pointed.fill", m.T("Innred", "Decorate"), id: "hjem-innred") { styring.settInnred(true) }
            rund("tshirt.fill", m.T("Garderobe", "Wardrobe"), id: "hjem-garderobe") { styring.aapneGarderobe() }
        }
    }

    private func rund(_ symbol: String, _ navn: String, id: String, _ gjor: @escaping () -> Void) -> some View {
        Button(action: gjor) {
            Image(systemName: symbol).font(.system(size: 17, weight: .bold))
                .frame(width: 46, height: 46)
                .background(skygget(Circle(), fyll: papir, skygge: 3))
        }
        .buttonStyle(TrykkStil()).accessibilityLabel(navn).accessibilityIdentifier(id)
    }

    /// En flate med tykk strek og hard skygge, som knappene og kortene på nettsiden
    private func skygget<S: Shape>(_ form: S, fyll: Color, skygge: CGFloat) -> some View {
        ZStack {
            form.fill(blekk).offset(x: skygge, y: skygge)
            form.fill(fyll)
            form.stroke(blekk, lineWidth: 3)
        }
    }

    /// «KLAR FOR VORS?» på én linje, med «VORS?» i den svarte boksen
    private var tittel: some View {
        HStack(spacing: 10) {
            Text(m.T("Klar for", "Ready to").uppercased()).font(.archivo(32, vekt: 900)).tracking(-1)
            Text(m.T("vors?", "pre-game?").uppercased()).font(.archivo(32, vekt: 900)).tracking(-1)
                .foregroundColor(oransje).padding(.horizontal, 6)
                .background(Rectangle().fill(blekk).rotationEffect(.degrees(-1.5)))
        }
        .lineLimit(1).minimumScaleFactor(0.7)
    }

    // MARK: Rommet

    private var rom: some View {
        // Ingen ramme: rommet står rett på den oransje siden og får hele bredden
        EtasjeFlateVisning(s: styring)
            .frame(maxWidth: .infinity, minHeight: 160, maxHeight: .infinity)
            .overlay(alignment: .topLeading) {
                // På besøk hos noen (ut døra): veien hjem
                if !styring.mitt {
                    Button(action: { Haptikk.valg(); styring.hjem() }) {
                        Text("← " + m.T("Hjem", "Home")).font(.archivo(14, vekt: 900))
                            .padding(.horizontal, 12).frame(height: 38)
                            .background(skygget(Capsule(), fyll: gul, skygge: 2))
                    }
                    .buttonStyle(TrykkStil()).padding(10).accessibilityIdentifier("hjem-hjem")
                }
            }
            .overlay(alignment: .bottom) {
                if !styring.varsel.isEmpty {
                    Text(styring.varsel).font(.archivo(13, vekt: 800)).multilineTextAlignment(.center)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 12).fill(gul))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(blekk, lineWidth: 2))
                        .padding(10)
                }
            }
    }

    // MARK: Nederst: festen du er i, gjengene, lag rom og bli med

    private func valg(_ kortSkjerm: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if !m.fortsett.isEmpty { fortsettKort }
            if !m.igjen.isEmpty { igjenKort }
            // Gjengene dine: ett kort per gjeng – «Start kveld», eller «Bli med» når noen alt har startet. Ingen gjeng, ingen kort.
            ForEach(m.gjenger.prefix(kortSkjerm || !m.fortsett.isEmpty || !m.igjen.isEmpty ? 1 : 2)) { g in
                gjengKort(g).transition(.move(edge: .bottom).combined(with: .opacity))
            }
            // Navnet huskes (endres under Deg) – feltet vises bare til vi har et
            if !m.navnKjent { navnefelt { m.lagRom() } }
            knapp(m.T("Lag rom", "Create room") + "  →", travel: m.travel == "lag", action: m.lagRom)
            Button(action: { Haptikk.valg(); m.feil = ""; visBliMed = true }) {
                Text(m.T("Bli med i et rom", "Join a room").uppercased()).font(.archivo(17, vekt: 900)).tracking(0.5)
                    .frame(maxWidth: .infinity).frame(height: 52)
                    .background(skygget(RoundedRectangle(cornerRadius: 14), fyll: papir, skygge: 4))
            }
            .buttonStyle(TrykkStil()).disabled(m.travel != nil).accessibilityIdentifier("start-blimed")
            if !m.feil.isEmpty && !visBliMed { feilrad }
            if !kortSkjerm {
                Text(m.T("Over 18. Drikk med vett – og aldri kjør etterpå.", "Over 18. Drink responsibly – and never drive afterwards."))
                    .font(.archivo(12, vekt: 600)).opacity(0.85).frame(maxWidth: .infinity)
            }
        }
    }

    private var feilrad: some View {
        Text(m.feil).font(.archivo(15, vekt: 800)).foregroundColor(blekk)
            .padding(.horizontal, 12).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(papir))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(blekk, lineWidth: 2))
            .transition(.opacity)
    }

    /// Du er i en fest fra før: ett trykk tilbake
    private var fortsettKort: some View {
        Button(action: m.fortsettRom) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.T("Du er i festen ", "You’re in party ") + m.fortsett).font(.archivo(17, vekt: 800))
                    Text(m.T("Trykk for å gå tilbake", "Tap to go back")).font(.archivo(14, vekt: 500)).opacity(0.75)
                }
                Spacer()
                if m.travel == "fortsett" { ProgressView().progressViewStyle(.circular).tint(blekk) } else { Text("→").font(.archivo(22, vekt: 800)) }
            }
            .padding(14).frame(height: 64).foregroundColor(blekk)
            .background(skygget(RoundedRectangle(cornerRadius: 14), fyll: papir, skygge: 4))
        }
        .buttonStyle(TrykkStil()).disabled(m.travel != nil).accessibilityIdentifier("start-fortsett")
    }

    /// Verten kastet deg ut (ikke stengt ute): ett trykk inn igjen i samme rom
    private var igjenKort: some View {
        Button(action: m.bliMedIgjen) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.T("Bli med igjen i ", "Join ") + m.igjen + m.T("", " again")).font(.archivo(17, vekt: 800)).lineLimit(1).minimumScaleFactor(0.7)
                    Text(m.T("Verten kastet deg ut", "The host kicked you out")).font(.archivo(14, vekt: 500)).opacity(0.75).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer()
                if m.travel == "bli" { ProgressView().progressViewStyle(.circular).tint(blekk) } else { Text("→").font(.archivo(22, vekt: 800)) }
            }
            .padding(14).frame(height: 64).foregroundColor(blekk)
            .background(skygget(RoundedRectangle(cornerRadius: 14), fyll: papir, skygge: 4))
        }
        .buttonStyle(TrykkStil()).disabled(m.travel != nil).accessibilityIdentifier("start-igjen")
    }

    private func navnefelt(_ ferdig: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(m.T("Navnet ditt", "Your name")).font(.archivo(14, vekt: 800))
            TextField(m.T("F.eks. Maria", "E.g. Sam"), text: $m.navn)
                .accessibilityIdentifier("start-navn")
                .textContentType(.nickname).disableAutocorrection(true)
                .submitLabel(.go).focused($fokus, equals: .navn)
                .onSubmit(ferdig)
                .font(.archivo(20, vekt: 600)).foregroundColor(blekk)
                .padding(.horizontal, 14).frame(height: 54)
                .background(RoundedRectangle(cornerRadius: 14).fill(papir))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(blekk, lineWidth: 3))
        }
    }

    // MARK: «Bli med»: koden fra verten

    private var bliMedArk: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(m.T("Bli med i et rom", "Join a room").uppercased()).font(.archivo(26, vekt: 900)).tracking(-0.5).padding(.top, 26)
            Text(m.T("Skriv koden fra verten. Den står på TV-en, eller under «Inviter» på telefonen til verten.",
                     "Enter the code from the host. It’s on the TV, or under “Invite” on the host’s phone."))
                .font(.archivo(15, vekt: 600)).opacity(0.75).fixedSize(horizontal: false, vertical: true)
            if !m.navnKjent { navnefelt { fokus = .kode } }
            kodepanel
            if !m.feil.isEmpty { feilrad }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(papir.ignoresSafeArea())
        .foregroundColor(blekk)
        .onAppear { fokus = m.navnKjent || !m.navn.isEmpty ? .kode : .navn }
        // Rommet er klart: arket går ned, og skjermen bytter til festen
        .onChange(of: m.travel) { gammel, ny in
            if gammel == "bli" && ny == nil && m.feil.isEmpty { visBliMed = false }
        }
    }

    /// Det svarte panelet med feltet og «Bli med», som på nettet
    private var kodepanel: some View {
        HStack(spacing: 10) {
            TextField("", text: $m.kode, prompt: Text("ABCDE").foregroundColor(papir.opacity(0.35)))
                .accessibilityIdentifier("start-kode")
                .font(.archivo(28, vekt: 900))
                .foregroundColor(papir)
                .textInputAutocapitalization(.characters).disableAutocorrection(true)
                .submitLabel(.go).focused($fokus, equals: .kode)
                .onChange(of: m.kode) { _, v in
                    let r: String = String(v.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(6))
                    if r != v { m.kode = r }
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
                        RoundedRectangle(cornerRadius: 10).fill(Color.black).offset(x: 3, y: 3)
                        RoundedRectangle(cornerRadius: 10).fill(papir)
                        RoundedRectangle(cornerRadius: 10).stroke(blekk, lineWidth: 3)
                    }
                )
            }
            .buttonStyle(TrykkStil()).disabled(m.travel != nil).accessibilityIdentifier("start-blimed-send")
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(blekk))
        .background(RoundedRectangle(cornerRadius: 14).fill(blekk.opacity(0.35)).offset(x: 4, y: 4))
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

