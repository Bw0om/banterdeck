import SwiftUI
import UIKit
import WebKit

/// Deg-fanen native: kontoen og innstillingene – Pluss, navnet i rommet, språk, mørk modus, festene dine og hjelp.
/// Figuren og leiligheten ligger ikke her: de endres fra leiligheten på Spill-fanen.
/// Ligger over kontosiden (nettsiden), som sier fra hva den vet (window.__mvDeg / mv-skjerm «deg») og gjør jobben.
/// Dypere sider (gjengene, kortstokkene, innstillingene) er fortsatt nettsiden: da går denne skjermen bort, og
/// pila tilbake på nettsiden (eller et drag fra venstre kant) henter den igjen.
@Observable
final class DegModell {
    var innlogget = false
    var navn = ""          // navnet i rommet (huskes på telefonen)
    var brukernavn = ""
    var epost = ""
    var gjeng = ""         // «2 gjenger: Hytta, Kollektivet» – tom til siden har hentet
    var stokker = ""
    var stat = false
    var moerk = false
    var plussAktiv = false
    var plussTil = ""
    var plussGratisBrukt = false
    var plussGave = false
    var plussKjent = false
    var bilde: UIImage? = nil
    var engelsk = false
    /// Navnefeltet har fokus: siden får ikke skrive over det du holder på å skrive
    @ObservationIgnored var navnRedigeres = false
    @ObservationIgnored weak var nett: WKWebView?
    /// Ting skallet gjør selv: «inn», «ny» (innloggingsarket), «figur» (figurarket), «pluss» (Pluss-arket)
    @ObservationIgnored var handling: ((String) -> Void)?
    @ObservationIgnored private var sistPng = ""

    func T(_ no: String, _ en: String) -> String { engelsk ? en : no }

    /// Det skjermen viste sist ligger på telefonen, så Deg-fanen står klar før kontosiden har lastet
    private static let huskNokkel = "mv_deg_sist"
    @ObservationIgnored private var sistHusket: Data?
    static func husket() -> [String: Any]? {
        guard let data = UserDefaults.standard.data(forKey: huskNokkel) else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }
    private func husk(_ d: [String: Any]) {
        guard JSONSerialization.isValidJSONObject(d), let data = try? JSONSerialization.data(withJSONObject: d, options: [.sortedKeys]), data != sistHusket else { return }
        sistHusket = data
        UserDefaults.standard.set(data, forKey: Self.huskNokkel)
    }

    func sett(_ d: [String: Any]) {
        husk(d)
        innlogget = d["innlogget"] as? Bool ?? false
        if !navnRedigeres { navn = d["navn"] as? String ?? "" }
        brukernavn = d["brukernavn"] as? String ?? ""
        epost = d["epost"] as? String ?? ""
        gjeng = d["gjeng"] as? String ?? ""
        stokker = d["stokker"] as? String ?? ""
        stat = d["stat"] as? Bool ?? false
        moerk = d["moerk"] as? Bool ?? false
        if let p = d["pluss"] as? [String: Any] {
            plussKjent = true
            plussAktiv = p["aktiv"] as? Bool ?? false
            plussTil = p["til"] as? String ?? ""
            plussGratisBrukt = p["gratisBrukt"] as? Bool ?? false
            plussGave = p["gave"] as? Bool ?? false
        }
        if let p = d["png"] as? String, p != sistPng { sistPng = p; bilde = FigurData.bilde(p) }
    }

    /// Datoen Pluss varer til, slik iPhonen skriver den
    var plussTilTekst: String {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let g = ISO8601DateFormatter()
        guard let d = f.date(from: plussTil) ?? g.date(from: plussTil) else { return plussTil }
        let df = DateFormatter(); df.locale = Locale(identifier: engelsk ? "en_GB" : "nb_NO"); df.dateStyle = .long; df.timeStyle = .none
        return df.string(from: d)
    }

    // Nettsiden gjør jobben (window.__mvDeg i Account.astro)
    private func js(_ kall: String, _ arg: Any? = nil) {
        var json = ""
        if let a = arg, let data = try? JSONSerialization.data(withJSONObject: [a]), let s = String(data: data, encoding: .utf8) { json = s + "[0]" }
        nett?.evaluateJavaScript("window.__mvDeg && window.__mvDeg.\(kall)(\(json))", completionHandler: nil)
    }
    func lagreNavn() { js("navn", navn.trimmingCharacters(in: .whitespacesAndNewlines)) }
    func settMoerk(_ b: Bool) { Haptikk.valg(); js("tema", b) }
    func visning(_ n: String) { Haptikk.valg(); js("visning", n) }
    func gaa(_ url: String) { Haptikk.valg(); js("gaa", url) }
    func siFra() { js("feil") }
    func byttSprak() { js("sprak") }
    func slettKonto() { Haptikk.valg(); js("slett") }

    // Språket: «auto» følger telefonen, ellers en språkkode. Lista (SPRAK) er laget for flere språk enn de to appen har i dag.
    static let SPRAK: [(kode: String, navn: String)] = [("no", "Norsk"), ("en", "English")]
    private static let valgNokkel = "mv_spraak_valg"
    static var telefonSprak: String {
        Locale.preferredLanguages.contains { $0.hasPrefix("nb") || $0.hasPrefix("nn") || $0.hasPrefix("no") } ? "no" : "en"
    }
    /// «auto» eller språkkoden du har valgt selv. Før du har valgt: auto så lenge appen står på telefonens språk.
    var sprakValg: String {
        if let v = UserDefaults.standard.string(forKey: Self.valgNokkel) { return v }
        return (engelsk ? "en" : "no") == Self.telefonSprak ? "auto" : (engelsk ? "en" : "no")
    }
    var sprakNavn: String { Self.SPRAK.first { $0.kode == (engelsk ? "en" : "no") }?.navn ?? "Norsk" }
    func velgSprak(_ valg: String) {
        Haptikk.valg()
        UserDefaults.standard.set(valg, forKey: Self.valgNokkel)
        let vil: String = valg == "auto" ? Self.telefonSprak : valg
        if vil != (engelsk ? "en" : "no") { byttSprak() }
    }
    func loggUt() { Haptikk.melding(.success); js("loggUt") }
}

struct DegSkjerm: View {
    @Bindable var m: DegModell
    @Environment(\.colorScheme) private var modus
    @FocusState private var navnFokus: Bool
    @State private var spoerLoggUt = false
    @State private var visSprak = false
    @State private var visBlokkerte = false

    private var kort: Color { Tema.kort }

    private var versjon: String {
        let i = Bundle.main.infoDictionary ?? [:]
        return "mittvors \(i["CFBundleShortVersionString"] as? String ?? "") (\(i["CFBundleVersion"] as? String ?? ""))"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(m.T("Deg", "You").uppercased()).font(.archivo(40, vekt: 900)).padding(.top, 8)

                if m.innlogget { hode; plussRad } else { loggInnKort }

                gruppe(m.T("Appen", "The app")) {
                    // Navnet i rommet: skrives rett i rada, lagres når du går ut av feltet
                    HStack {
                        Text(m.T("Navnet ditt i rommet", "Your name in the room")).font(.archivo(17, vekt: 700))
                        Spacer(minLength: 12)
                        TextField(m.T("F.eks. Jonas", "E.g. Alex"), text: $m.navn)
                            .font(.archivo(17, vekt: 700)).multilineTextAlignment(.trailing)
                            .textContentType(.nickname).disableAutocorrection(true).submitLabel(.done)
                            .focused($navnFokus)
                            .onSubmit { m.lagreNavn() }
                            .onChange(of: navnFokus) { har in m.navnRedigeres = har; if !har { m.lagreNavn() } }
                            .frame(maxWidth: 160)
                    }
                    .padding(.horizontal, 16).frame(minHeight: 54)
                    strek
                    rad(m.T("Språk", "Language"), verdi: m.sprakNavn, action: { Haptikk.valg(); visSprak = true })
                    strek
                    Toggle(isOn: Binding(get: { m.moerk }, set: { m.moerk = $0; m.settMoerk($0) })) {
                        Text(m.T("Mørk modus", "Dark mode")).font(.archivo(17, vekt: 700))
                    }
                    .tint(rust).padding(.horizontal, 16).frame(minHeight: 54)
                }

                if m.innlogget {
                    gruppe(m.T("Festene dine", "Your parties")) {
                        rad(m.T("Gjengene", "Crews"), under: m.gjeng, action: { m.gaa(m.engelsk ? "/crew" : "/no/gjeng") })
                        strek
                        rad(m.T("Kortstokkene", "Decks"), verdi: m.stokker, action: { m.visning("stokker") })
                        strek
                        rad(m.T("Verv en venn", "Refer a friend"), action: { m.visning("verv") })
                    }
                    gruppe(m.T("Kontoen", "Account")) {
                        rad(m.T("Brukernavn, passord og e-post", "Username, password and email"), action: { m.visning("innstillinger") })
                        strek
                        rad(m.T("Gjenopprett kjøp", "Restore purchases"), action: { m.handling?("gjenopprett") })
                        strek
                        rad(m.T("Blokkerte", "Blocked"), verdi: Trygg.delt.blokkerte.isEmpty ? "" : "\(Trygg.delt.blokkerte.count)", action: { Haptikk.valg(); visBlokkerte = true })
                        strek
                        rad(m.T("Slett kontoen", "Delete account"), action: m.slettKonto)
                    }
                }

                gruppe(m.T("Hjelp", "Help")) {
                    rad(m.T("Noe galt? Si fra", "Something wrong? Tell us"), action: m.siFra)
                    strek
                    rad(m.T("Personvern", "Privacy"), action: { m.handling?("personvern") })
                    strek
                    rad(m.T("Vilkår", "Terms"), action: { m.handling?("vilkar") })
                }

                if m.innlogget {
                    AdminKnapp(engelsk: m.engelsk)
                    Kundenummer()

                    Button(action: { spoerLoggUt = true }) {
                        Text(m.T("Logg ut", "Sign out")).font(.archivo(17, vekt: 800)).foregroundColor(rust)
                            .frame(maxWidth: .infinity).frame(height: 54)
                            .background(RoundedRectangle(cornerRadius: 14).fill(kort))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(blekk.opacity(0.2), lineWidth: 1.5))
                    }
                    .confirmationDialog(m.T("Logge ut?", "Sign out?"), isPresented: $spoerLoggUt, titleVisibility: .visible) {
                        Button(m.T("Logg ut", "Sign out"), role: .destructive, action: m.loggUt)
                        Button(m.T("Avbryt", "Cancel"), role: .cancel) {}
                    }
                }

                Text(versjon).font(.archivo(12, vekt: 600)).opacity(0.5).frame(maxWidth: .infinity).padding(.top, 6)
            }
            .padding(.horizontal, 16).padding(.bottom, 110)   // plass til fanelinja
        }
        .background(papir.ignoresSafeArea())
        .foregroundColor(blekk)
        .scrollDismissesKeyboard(.interactively)
        .sheet(isPresented: $visSprak) { sprakArk.presentationDetents([.medium]) }
        .sheet(isPresented: $visBlokkerte) { BlokkerteArk(engelsk: m.engelsk) }
    }

    /// Språklista: «Følg telefonen» og språkene med sitt eget navn. Haken står ved det som gjelder nå.
    private var sprakArk: some View {
        let valg: String = m.sprakValg
        return VStack(alignment: .leading, spacing: 14) {
            Text(m.T("Språk", "Language").uppercased()).font(.archivo(28, vekt: 900)).padding(.top, 22)
            VStack(spacing: 0) {
                sprakRad(m.T("Følg telefonen", "Follow the phone"), under: m.T("Telefonen din står på ", "Your phone is set to ") + (DegModell.SPRAK.first { $0.kode == DegModell.telefonSprak }?.navn ?? ""), valgt: valg == "auto") { m.velgSprak("auto"); visSprak = false }
                ForEach(DegModell.SPRAK.map { $0.kode }, id: \.self) { kode in
                    strek
                    sprakRad(DegModell.SPRAK.first { $0.kode == kode }?.navn ?? kode, under: "", valgt: valg == kode) { m.velgSprak(kode); visSprak = false }
                }
            }
            .background(RoundedRectangle(cornerRadius: 16).fill(kort))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(blekk.opacity(0.2), lineWidth: 1.5))
            Text(m.T("Språket gjelder knapper, regler og kort på din telefon. De andre i rommet beholder sitt.", "The language applies to buttons, rules and cards on your phone. The others in the room keep theirs."))
                .font(.archivo(14, vekt: 600)).opacity(0.7).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(papir.ignoresSafeArea())
        .foregroundColor(blekk)
    }
    private func sprakRad(_ navn: String, under: String, valgt: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(navn).font(.archivo(18, vekt: 800))
                    if !under.isEmpty { Text(under).font(.archivo(13, vekt: 600)).opacity(0.6) }
                }
                Spacer(minLength: 8)
                if valgt { Image(systemName: "checkmark").font(.system(size: 17, weight: .heavy)) }
            }
            .padding(.horizontal, 16).frame(minHeight: 58).contentShape(Rectangle())
        }
        .buttonStyle(.plain).foregroundColor(blekk).accessibilityAddTraits(valgt ? .isSelected : [])
    }

    /// Øverst når du er logget inn: brukernavnet og e-posten
    private var hode: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(m.brukernavn.isEmpty ? m.T("Du", "You") : m.brukernavn).font(.archivo(26, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
            if !m.epost.isEmpty { Text(m.epost).font(.archivo(14, vekt: 600)).opacity(0.7).lineLimit(1) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Pluss som egen gul rad: navnet og hvor det står (aktiv til …, prøv gratis, gavekode)
    private var plussRad: some View {
        Button(action: { m.handling?("pluss") }) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("MITTVORS PLUSS").font(.archivo(17, vekt: 900))
                    Text(plussTekst).font(.archivo(13, vekt: 650)).lineLimit(2).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).opacity(0.5)
            }
            .foregroundColor(morkBlekk).padding(.horizontal, 16).padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 16).fill(gul))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(morkBlekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 16).fill(morkBlekk).offset(x: 4, y: 4))
        }
        .buttonStyle(TrykkStil2()).accessibilityIdentifier("deg-pluss")
    }

    /// Ikke logget inn: ett kort med Logg inn og Ny konto
    private var loggInnKort: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(m.T("Logg inn", "Sign in")).font(.archivo(22, vekt: 900))
            Text(m.T("Da blir figuren og leiligheten din lagret, og alt du låser opp følger med.", "Then your figure and apartment are saved, and everything you unlock comes along."))
                .font(.archivo(14, vekt: 600)).opacity(0.75).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button(action: { m.handling?("inn") }) { knappTekst(m.T("Logg inn", "Sign in"), gul: true) }.buttonStyle(TrykkStil2())
                Button(action: { m.handling?("ny") }) { knappTekst(m.T("Ny konto", "New account"), gul: false) }.buttonStyle(TrykkStil2())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 18).fill(kort))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(blekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 18).fill(blekk).offset(x: 5, y: 5))
    }

    private var plussTekst: String {
        if !m.plussKjent { return m.T("Henter Pluss …", "Checking Pluss…") }
        if m.plussGave { return m.T("Du har en gavekode som venter", "You have a gift code waiting") }
        if m.plussAktiv { return m.T("Aktiv til ", "Active until ") + m.plussTilTekst }
        return m.plussGratisBrukt ? m.T("Se hva du får", "See what you get") : m.T("Prøv mittvors pluss gratis i kveld", "Try mittvors pluss free tonight")
    }

    private func knappTekst(_ t: String, gul erGul: Bool) -> some View {
        Text(t.uppercased()).font(.archivo(14, vekt: 900))
            .padding(.horizontal, 14).frame(height: 40).foregroundColor(erGul ? morkBlekk : blekk)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 10).fill(blekk).offset(x: 3, y: 3)
                    RoundedRectangle(cornerRadius: 10).fill(erGul ? gul : kort)
                    RoundedRectangle(cornerRadius: 10).stroke(blekk, lineWidth: 2.5)
                }
            )
    }

    private var strek: some View { Rectangle().fill(blekk.opacity(0.12)).frame(height: 1).padding(.leading, 16) }

    private func gruppe<V: View>(_ tittel: String, @ViewBuilder _ inn: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(tittel.uppercased()).font(.archivo(12, vekt: 900)).opacity(0.55).padding(.leading, 4)
            VStack(spacing: 0) { inn() }
                .background(RoundedRectangle(cornerRadius: 16).fill(kort))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(blekk.opacity(0.2), lineWidth: 1.5))
        }
    }

    /// En rad med pil: tittel, en verdi til høyre (tall) eller en linje under (gjengene, e-posten)
    private func rad(_ tittel: String, verdi: String = "", under: String = "", action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(tittel).font(.archivo(17, vekt: 700))
                    if !under.isEmpty { Text(under).font(.archivo(13, vekt: 600)).opacity(0.6).lineLimit(1) }
                }
                Spacer(minLength: 8)
                if !verdi.isEmpty { Text(verdi).font(.archivo(16, vekt: 700)).opacity(0.6) }
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).opacity(0.4)
            }
            .padding(.horizontal, 16).frame(minHeight: 54).contentShape(Rectangle())
        }
        .buttonStyle(.plain).foregroundColor(blekk)
    }
}

private struct TrykkStil2: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(x: configuration.isPressed ? 2 : 0, y: configuration.isPressed ? 2 : 0)
            .animation(.spring(response: 0.18, dampingFraction: 0.9), value: configuration.isPressed)
    }
}

// MARK: - Admin (bare eierens konto)

/// Eierens sider inne i appen: Statistikk, Forslag, Salg, Feillogg og Aksjer. Åpnes fra AdminKnapp (Konto.swift), som bare vises når serveren
/// sier at kontoen er admin – og serveren svarer uansett 403 til alle andre. Innholdet, tekstene og regnereglene er de
/// samme som på nettsidene (src/pages/no/statistikk.astro og forslag-inn.astro, utseendet i src/styles/eier.css):
/// krem, blekk og harde skygger, likt i lys og mørk modus.
struct AdminSkjerm: View {
    let engelsk: Bool
    let lukk: () -> Void
    @State private var fane = 0
    /// Fanene utenom Statistikk hentes først når de åpnes, og blir stående når du bytter fram og tilbake
    @State private var apnet: Set<Int> = []

    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            topp
            ZStack {
                side(0) { AdminStatistikk(engelsk: engelsk) }
                if apnet.contains(1) { side(1) { AdminForslag(engelsk: engelsk) } }
                if apnet.contains(2) { side(2) { AdminSalg(engelsk: engelsk) } }
                if apnet.contains(3) { side(3) { AdminFeillogg(engelsk: engelsk) } }
                if apnet.contains(4) { side(4) { AdminAksjer(engelsk: engelsk) } }
                if apnet.contains(5) { side(5) { AdminOnsker(engelsk: engelsk) } }
                if apnet.contains(6) { side(6) { AdminRapporter(engelsk: engelsk) } }
            }
        }
        .background(Tema.lys.ignoresSafeArea())
        .foregroundColor(Tema.morkBlekk)
        .tint(Tema.morkBlekk)
        .environment(\.colorScheme, .light)
    }

    private var topp: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Text("ADMIN").font(.archivo(34, vekt: 900)).lineLimit(1)
                Spacer(minLength: 8)
                Button(action: lukk) {
                    Image(systemName: "xmark").font(.system(size: 15, weight: .heavy))
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Color.white))
                        .overlay(Circle().stroke(Tema.morkBlekk, lineWidth: 2.5))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(T("Lukk", "Close"))
                .accessibilityIdentifier("admin-lukk")
            }
            // Fem faner får ikke plass på én linje på en smal telefon: de brytes over på neste
            FlytLayout(spacing: 8) {
                faneKnapp(T("Statistikk", "Statistics"), 0)
                faneKnapp(T("Innboks", "Inbox"), 1)
                faneKnapp(T("Rapporter", "Reports"), 6)
                faneKnapp(T("Ønsker", "Wishes"), 5)
                faneKnapp(T("Salg", "Sales"), 2)
                faneKnapp(T("Feillogg", "Error log"), 3)
                faneKnapp(T("Aksjer", "Shares"), 4)
            }
        }
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 12)
    }

    /// Én fane: den ligger der hele tiden, men bare den valgte synes og kan trykkes på
    private func side<V: View>(_ nr: Int, @ViewBuilder _ innhold: () -> V) -> some View {
        innhold().opacity(fane == nr ? 1 : 0).allowsHitTesting(fane == nr).accessibilityHidden(fane != nr)
    }

    private func faneKnapp(_ tekst: String, _ nr: Int) -> some View {
        Button {
            Haptikk.valg()
            apnet.insert(nr)
            fane = nr
        } label: {
            AdminPille(tekst: tekst, valgt: fane == nr)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("admin-fane-\(nr)")
    }
}

// MARK: Admin – regnereglene (de samme som i statistikk.astro)

/// Én dag i perioden. `uke` er 0 = søndag … 6 = lørdag, som getDay() i nettleseren.
private struct AdminDag {
    let dato: String
    let uke: Int
    let n: Int
    var helg: Bool { uke == 5 || uke == 6 }
}

private struct AdminTopprad: Identifiable {
    let id: Int
    let navn: String
    let antall: Int
}

private struct AdminSteg: Identifiable {
    let id: Int
    let navn: String
    let n: Int
    /// Søylens bredde, 0–1
    let andel: Double
    /// «−40 %» – tom for første steg og når steget over er null
    let fall: String
    let stort: Bool
}

private struct AdminLekRad: Identifiable {
    let id: String
    let navn: String
    let n: Int
    let snitt: Int
    let tidlig: Int
    let ut: Int
}

private struct AdminHoppRad: Identifiable {
    let id: Int
    let lek: String
    let tekst: String
    let prosent: Int
    let hoppet: Int
    let vist: Int
}

/// Sporet bak liggende søyler (#F1E7D6), skillelinjer (#E5D9C5) og feiltekst (#A3220A) – som i eier.css
private enum AdminFarge {
    static let spor = Color(hex: "#F1E7D6")
    static let linje = Color(hex: "#E5D9C5")
    static let feil = Color(hex: "#A3220A")
}

private enum AdminRegn {
    static let uke: [String] = ["søndag", "mandag", "tirsdag", "onsdag", "torsdag", "fredag", "lørdag"]
    static let ukeEn: [String] = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    static let mnd: [String] = ["jan", "feb", "mar", "apr", "mai", "jun", "jul", "aug", "sep", "okt", "nov", "des"]
    static let mndEn: [String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    /// Tall fra serveren: tall, eller tall som tekst. Alt annet er 0.
    static func tall(_ v: Any?) -> Int {
        if let n = v as? NSNumber { return n.intValue }
        if let s = v as? String, let x = Double(s), x.isFinite { return Int(x) }
        return 0
    }

    /// Som `tall`, men nil når feltet mangler (da skriver nettsiden noe annet enn 0)
    static func valgfritt(_ v: Any?) -> Int? {
        guard let x = v, !(x is NSNull) else { return nil }
        return tall(x)
    }

    static func liste(_ v: Any?) -> [[String: Any]] { (v as? [[String: Any]]) ?? [] }

    static func tekst(_ v: Any?) -> String {
        if let s = v as? String { return s }
        if let n = v as? NSNumber { return n.stringValue }
        return ""
    }

    /// Summen av «antall» i en liste
    static func sum(_ v: Any?) -> Int {
        var s: Int = 0
        for x in liste(v) { s += tall(x["antall"]) }
        return s
    }

    /// Math.round: halve rundes opp
    static func rund(_ x: Double) -> Int {
        guard x.isFinite else { return 0 }
        return Int((x + 0.5).rounded(.down))
    }

    /// Det største tallet, men aldri under 1 (det søylene deles på)
    static func storst(_ l: [Int]) -> Int {
        var m: Int = 1
        for x in l where x > m { m = x }
        return m
    }

    private static let tallFormat: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "nb_NO")
        f.maximumFractionDigits = 0
        return f
    }()
    /// 12 345 – som toLocaleString('nb-NO')
    static func vis(_ n: Int) -> String { tallFormat.string(from: NSNumber(value: n)) ?? "\(n)" }

    /// Lekens navn fra id-en – id-en selv når appen ikke kjenner navnet
    static func navn(_ ref: String, _ engelsk: Bool) -> String { LekeData.romNavn(ref, lang: engelsk ? "en" : "no") }

    /// Én rad per dag i perioden, også dager uten aktivitet
    static func dagListe(_ v: Any?, dager: Int, engelsk: Bool) -> [AdminDag] {
        var kart: [String: Int] = [:]
        for x in liste(v) { kart[String(tekst(x["dag"]).prefix(10))] = tall(x["antall"]) }
        let kal: Calendar = Calendar(identifier: .gregorian)
        let iDag: Date = kal.startOfDay(for: Date())
        let maaneder: [String] = engelsk ? mndEn : mnd
        var ut: [AdminDag] = []
        var i: Int = dager - 1
        while i >= 0 {
            if let d = kal.date(byAdding: .day, value: -i, to: iDag) {
                let k: DateComponents = kal.dateComponents([.year, .month, .day, .weekday], from: d)
                let aar: Int = k.year ?? 0
                let m: Int = Swift.min(12, Swift.max(1, k.month ?? 1))
                let dag: Int = k.day ?? 1
                let nokkel: String = String(format: "%04d-%02d-%02d", aar, m, dag)
                let datoTekst: String = engelsk ? "\(dag) \(maaneder[m - 1])" : "\(dag). \(maaneder[m - 1])"
                let ukedag: Int = Swift.min(6, Swift.max(0, (k.weekday ?? 1) - 1))
                ut.append(AdminDag(dato: datoTekst, uke: ukedag, n: kart[nokkel] ?? 0))
            }
            i -= 1
        }
        return ut
    }

    /// «▲ 18 % mot forrige 30 dager». Uten tall å sammenligne med står det bare hva perioden er.
    static func mot(_ naa: Int, _ forrige: Int?, dager: Int, engelsk: Bool) -> String {
        guard let f = forrige else { return engelsk ? "last \(dager) days" : "siste \(dager) dager" }
        if f == 0 {
            if naa != 0 { return engelsk ? "none in the period before" : "ingen i perioden før" }
            return engelsk ? "none yet" : "ingen ennå"
        }
        let p: Int = rund(Double(naa - f) / Double(f) * 100)
        let pil: String = p > 0 ? "▲ \(p)" : (p < 0 ? "▼ \(-p)" : "● 0")
        return pil + (engelsk ? " % vs the previous \(dager) days" : " % mot forrige \(dager) dager")
    }

    /// Dagen med flest rom (den første ved likt)
    static func beste(_ l: [AdminDag]) -> AdminDag? {
        guard var b = l.first else { return nil }
        for x in l where x.n > b.n { b = x }
        return b
    }

    /// Rom per ukedag lagt sammen over perioden – plass 0 er søndag
    static func ukesum(_ l: [AdminDag]) -> [Int] {
        var s: [Int] = [0, 0, 0, 0, 0, 0, 0]
        for x in l { s[x.uke] += x.n }
        return s
    }

    /// Rader der navnet lages av tallet eller ordet i ref (spillere per rom, app eller nettside)
    static func toppMed(_ rader: [[String: Any]], _ navnFor: (String) -> String) -> [AdminTopprad] {
        var ut: [AdminTopprad] = []
        for x in rader.prefix(12) { ut.append(AdminTopprad(id: ut.count, navn: navnFor(tekst(x["ref"])), antall: tall(x["antall"]))) }
        return ut
    }

    /// De ti mest brukte, med navn
    static func topp(_ rader: [[String: Any]], engelsk: Bool) -> [AdminTopprad] {
        var ut: [AdminTopprad] = []
        for x in rader.prefix(10) {
            let ref: String = tekst(x["ref"])
            ut.append(AdminTopprad(id: ut.count, navn: navn(ref, engelsk), antall: tall(x["antall"])))
        }
        return ut
    }

    /// Hvor rommene stopper opp: hvert steg med hvor mange som kom dit, og hvor mange som falt av siden forrige steg
    static func trakt(_ d: [String: Any], engelsk: Bool) -> [AdminSteg] {
        var k: [String: Int] = [:]
        for x in liste(d["trakt"]) { k[tekst(x["ref"])] = tall(x["antall"]) }
        let navnene: [String] = engelsk
            ? ["Rooms created", "Got at least one more in", "Started a game", "Started game number two", "Started game number three"]
            : ["Rom laget", "Fikk med minst én til", "Startet en lek", "Startet lek nummer to", "Startet lek nummer tre"]
        let antall: [Int] = [sum(d["romPerDag"]), k["med2"] ?? 0, k["lek1"] ?? 0, k["lek2"] ?? 0, k["lek3"] ?? 0]
        let hoyest: Int = Swift.max(antall[0], 1)
        var ut: [AdminSteg] = []
        for i in 0..<antall.count {
            let n: Int = antall[i]
            let forrige: Int = i > 0 ? antall[i - 1] : 0
            let harFall: Bool = i > 0 && forrige != 0
            let falt: Int = harFall ? Swift.max(0, rund(Double(forrige - n) / Double(forrige) * 100)) : 0
            let bredde: Int = Swift.max(1, Swift.min(100, rund(Double(n) / Double(hoyest) * 100)))
            let fallTekst: String = harFall ? "−\(falt) %" : ""
            ut.append(AdminSteg(id: i, navn: navnene[i], n: n, andel: Double(bredde) / 100, fall: fallTekst, stort: falt >= 40))
        }
        return ut
    }

    /// Hvordan det går med hver lek etter at den er startet
    static func lekGang(_ d: [String: Any], engelsk: Bool) -> [AdminLekRad] {
        var k: [String: [String: Int]] = [:]
        var rekke: [String] = []
        for x in liste(d["lekSlutt"]) {
            let ref: String = tekst(x["ref"])
            var forRef: [String: Int] = k[ref] ?? [:]
            if k[ref] == nil { rekke.append(ref) }
            forRef[tekst(x["hva"])] = tall(x["antall"])
            k[ref] = forRef
        }
        var ut: [AdminLekRad] = []
        for ref in rekke {
            let x: [String: Int] = k[ref] ?? [:]
            let ferdig: Int = x["ferdig"] ?? 0
            let n: Int = ferdig + (x["stoppet"] ?? 0)
            if n <= 0 { continue }
            let snitt: Int = rund(Double(x["min"] ?? 0) / Double(n))
            let tidlig: Int = rund(Double(x["tidlig"] ?? 0) / Double(n) * 100)
            let heltUt: Int = rund(Double(ferdig) / Double(n) * 100)
            ut.append(AdminLekRad(id: ref, navn: navn(ref, engelsk), n: n, snitt: snitt, tidlig: tidlig, ut: heltUt))
        }
        return ut.sorted { $0.n > $1.n }
    }

    /// Kortene verten oftest går forbi
    static func kortHoppet(_ d: [String: Any], engelsk: Bool) -> [AdminHoppRad] {
        var ut: [AdminHoppRad] = []
        for x in liste(d["kortHoppet"]) {
            let vist: Int = tall(x["vist"])
            let hoppet: Int = tall(x["hoppet"])
            let prosent: Int = vist > 0 ? rund(Double(hoppet) / Double(vist) * 100) : 0
            let lek: String = navn(tekst(x["lek"]), engelsk)
            ut.append(AdminHoppRad(id: ut.count, lek: lek, tekst: tekst(x["tekst"]), prosent: prosent, hoppet: hoppet, vist: vist))
        }
        return ut
    }

    /// Tidspunkt fra serveren (ISO, med eller uten brøkdeler av sekunder, eller databasens «2027-01-01 12:00:00»)
    static func dato(_ s: String) -> Date? {
        if s.isEmpty { return nil }
        let medBrok = ISO8601DateFormatter()
        medBrok.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = medBrok.date(from: s) { return d }
        let uten = ISO8601DateFormatter()
        if let d = uten.date(from: s) { return d }
        let renset: String = s.replacingOccurrences(of: "\\.\\d+", with: "", options: .regularExpression).replacingOccurrences(of: " ", with: "T")
        if let d = uten.date(from: renset) { return d }
        if let d = uten.date(from: renset + "Z") { return d }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: String(s.prefix(10)))
    }

    static func kortDato(_ d: Date, engelsk: Bool) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: engelsk ? "en_GB" : "nb_NO")
        f.dateStyle = .short
        f.timeStyle = .none
        return f.string(from: d)
    }

    /// «til 12.03.2027», eller «for alltid» når Pluss aldri går ut. Tom når datoen ikke lar seg lese.
    static func plussTil(_ s: String, engelsk: Bool) -> String {
        guard let d = dato(s) else { return "" }
        let aar: Int = Calendar(identifier: .gregorian).component(.year, from: d)
        if aar > 2090 { return engelsk ? "forever" : "for alltid" }
        return (engelsk ? "until " : "til ") + kortDato(d, engelsk: engelsk)
    }

    /// «i dag», «i går», «for 5 dager siden» – og datoen når det er to uker eller mer
    static func siden(_ s: String, engelsk: Bool) -> String {
        guard let d = dato(s) else { return "" }
        let dogn: Int = Int((Date().timeIntervalSince(d) / 86400).rounded(.down))
        if dogn < 1 { return engelsk ? "today" : "i dag" }
        if dogn == 1 { return engelsk ? "yesterday" : "i går" }
        if dogn < 14 { return engelsk ? "\(dogn) days ago" : "for \(dogn) dager siden" }
        return kortDato(d, engelsk: engelsk)
    }

    /// Meldingen når et kall ikke gikk (Konto.api legger «feil» og «melding» på alt som ikke er 2xx) – nil når det gikk bra
    static func feil(_ d: [String: Any], engelsk: Bool) -> String? {
        if (d["feil"] as? String ?? "").isEmpty { return nil }
        let m: String = d["melding"] as? String ?? ""
        return m.isEmpty ? (engelsk ? "That didn't work. Try again." : "Det gikk ikke. Prøv igjen.") : m
    }
}

// MARK: Admin – felles deler

private struct AdminKort: ViewModifier {
    var farge: Color = .white
    var polstring: CGFloat = 18
    func body(content: Content) -> some View {
        content
            .padding(polstring)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16).fill(farge))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Tema.morkBlekk, lineWidth: 2.5))
            .background(RoundedRectangle(cornerRadius: 16).fill(Tema.morkBlekk).offset(x: 5, y: 5))
    }
}

private extension View {
    /// Kortet fra eiersidene: hvitt (eller en farge), tykk blekkant og hard skygge
    func adminKort(_ farge: Color = .white, polstring: CGFloat = 18) -> some View {
        modifier(AdminKort(farge: farge, polstring: polstring))
    }
    /// En rad inne i et kort (en konto, en gavekode, et kjøp): krem bunn og tynn blekkant
    func adminLinje() -> some View {
        self.padding(.horizontal, 12).padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(Tema.lys))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Tema.morkBlekk, lineWidth: 2))
    }
    /// Skrivefeltene på eiersidene
    func adminFelt() -> some View {
        self.font(.archivo(16, vekt: 700))
            .foregroundColor(Tema.morkBlekk)
            .padding(.horizontal, 12).frame(minHeight: 44)
            .background(RoundedRectangle(cornerRadius: 10).fill(Tema.lys))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Tema.morkBlekk, lineWidth: 2.5))
    }
}

/// Overskriften i et kort
private struct AdminTittel: View {
    let tekst: String
    let storrelse: CGFloat
    init(_ tekst: String, storrelse: CGFloat = 22) { self.tekst = tekst; self.storrelse = storrelse }
    var body: some View {
        Text(tekst.uppercased()).font(.archivo(storrelse, vekt: 900)).fixedSize(horizontal: false, vertical: true)
    }
}

/// Den lille merkelappen i versaler over tall og skjemaer
private struct AdminEtikett: View {
    let tekst: String
    init(_ tekst: String) { self.tekst = tekst }
    var body: some View {
        Text(tekst.uppercased()).font(.archivo(12, vekt: 800)).kerning(0.8).fixedSize(horizontal: false, vertical: true)
    }
}

/// Liten forklarende tekst
private struct AdminSmaa: View {
    let tekst: String
    init(_ tekst: String) { self.tekst = tekst }
    var body: some View {
        Text(tekst).font(.archivo(13, vekt: 600)).fixedSize(horizontal: false, vertical: true)
    }
}

/// Pilleknappene (fanene og filtrene): blekk når den er valgt
private struct AdminPille: View {
    let tekst: String
    let valgt: Bool
    var body: some View {
        Text(tekst).font(.archivo(14, vekt: 800)).lineLimit(1)
            .padding(.horizontal, 14).frame(minHeight: 44)
            .foregroundColor(valgt ? Tema.lys : Tema.morkBlekk)
            .background(Capsule().fill(valgt ? Tema.morkBlekk : Color.white))
            .overlay(Capsule().stroke(Tema.morkBlekk, lineWidth: 2))
            .contentShape(Capsule())
    }
}

/// Merkelappene på forslagene og kortene («Kort til lek», lekens navn). Lange lapper kuttes heller enn å gå ut av kortet.
private struct AdminMerke: View {
    let tekst: String
    var farge: Color = Tema.lys
    var body: some View {
        Text(tekst.uppercased()).font(.archivo(11, vekt: 800)).kerning(0.6).lineLimit(1)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(farge))
            .overlay(Capsule().stroke(Tema.morkBlekk, lineWidth: 2))
            .frame(maxWidth: 232, alignment: .leading)
    }
}

/// Knappene på eiersidene: versaler med blekkant, gule og mintgrønne har hard skygge. `liten` er de små i listene.
private struct AdminKnappTekst: View {
    let tekst: String
    var farge: Color = .white
    var skygge = false
    var liten = false
    var body: some View {
        let r: CGFloat = liten ? 8 : 10
        Text(liten ? tekst : tekst.uppercased())
            .font(.archivo(liten ? 13 : 14, vekt: liten ? 800 : 900)).lineLimit(1)
            .padding(.horizontal, liten ? 10 : 14).frame(minHeight: liten ? 36 : 44)
            .foregroundColor(Tema.morkBlekk)
            .background(RoundedRectangle(cornerRadius: r).fill(farge))
            .overlay(RoundedRectangle(cornerRadius: r).stroke(Tema.morkBlekk, lineWidth: liten ? 2 : 2.5))
            .background(RoundedRectangle(cornerRadius: r).fill(Tema.morkBlekk).offset(x: 3, y: 3).opacity(skygge ? 1 : 0))
            .contentShape(Rectangle())
    }
}

/// Valget mellom noen få ting i én ramme (7/30/90 dager): det valgte er gult
private struct AdminValg: View {
    let valg: [(tekst: String, verdi: Int)]
    @Binding var valgt: Int
    var body: some View {
        HStack(spacing: 0) {
            ForEach(valg.indices, id: \.self) { i in
                Button {
                    Haptikk.valg()
                    if valgt != valg[i].verdi { valgt = valg[i].verdi }
                } label: {
                    Text(valg[i].tekst).font(.archivo(14, vekt: 800)).lineLimit(1).minimumScaleFactor(0.7)
                        .padding(.horizontal, 4)
                        .frame(maxWidth: .infinity).frame(minHeight: 44)
                        .foregroundColor(Tema.morkBlekk)
                        .background(valgt == valg[i].verdi ? Tema.gul : Color.white)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .overlay(alignment: .leading) { Rectangle().fill(Tema.morkBlekk).frame(width: i > 0 ? 2.5 : 0) }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Tema.morkBlekk, lineWidth: 2.5))
    }
}

/// En liggende søyle på et lyst spor
private struct AdminBar: View {
    let andel: Double
    let farge: Color
    var hoyde: CGFloat = 16
    var body: some View {
        GeometryReader { g in
            let bredde: CGFloat = g.size.width * CGFloat(Swift.min(1, Swift.max(0, andel)))
            ZStack(alignment: .leading) {
                AdminFarge.spor
                Rectangle().fill(farge).frame(width: bredde)
                    .overlay(alignment: .trailing) { Rectangle().fill(Tema.morkBlekk).frame(width: 2.5) }
            }
        }
        .frame(height: hoyde)
        .clipShape(RoundedRectangle(cornerRadius: hoyde > 20 ? 8 : 6))
    }
}

private struct AdminHenter: View {
    let tekst: String
    var body: some View {
        HStack(spacing: 10) {
            ProgressView().tint(Tema.morkBlekk)
            Text(tekst).font(.archivo(15, vekt: 700))
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
    }
}

/// Feilen fra serveren, med «Prøv igjen»
private struct AdminFeilBoks: View {
    let melding: String
    let knapp: String
    let igjen: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(melding).font(.archivo(16, vekt: 800)).foregroundColor(AdminFarge.feil).fixedSize(horizontal: false, vertical: true)
            Button(action: igjen) { AdminKnappTekst(tekst: knapp, farge: Tema.gul, skygge: true) }
                .buttonStyle(.plain)
                .accessibilityIdentifier("admin-igjen")
        }
        .adminKort()
    }
}

// MARK: Admin – Statistikk

private struct AdminStatistikk: View {
    let engelsk: Bool
    @State private var dager = 30
    @State private var data: [String: Any]? = nil
    @State private var feil = ""
    /// Pluss-delen kommer fram første gang statistikken er hentet (da vet vi at kontoen slipper inn), og blir stående
    @State private var plussKlar = false

    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                AdminValg(valg: [(tekst: T("7 dager", "7 days"), verdi: 7), (tekst: T("30 dager", "30 days"), verdi: 30), (tekst: T("90 dager", "90 days"), verdi: 90)], valgt: $dager)
                    .accessibilityIdentifier("admin-periode")
                if let d = data {
                    oversikt(d)
                    resten(d)
                } else if !feil.isEmpty {
                    AdminFeilBoks(melding: feil, knapp: T("Prøv igjen", "Try again")) { Task { await hent() } }
                } else {
                    AdminHenter(tekst: T("Henter …", "Loading…"))
                }
                if plussKlar { AdminPluss(engelsk: engelsk) }
            }
            // Litt mer luft til høyre: kortenes harde skygge stikker fem punkter ut
            .padding(.leading, 16).padding(.trailing, 21).padding(.top, 4).padding(.bottom, 40)
        }
        .scrollDismissesKeyboard(.interactively)
        .task(id: dager) { await hent() }
    }

    private func hent() async {
        data = nil
        feil = ""
        let d: [String: Any] = await Konto.delt.api("api/statistikk", lang: engelsk ? "en" : "no", sporring: ["dager": "\(dager)"])
        // Byttet periode mens vi ventet: det nye kallet tegner
        if Task.isCancelled { return }
        if let f = AdminRegn.feil(d, engelsk: engelsk) {
            feil = f
        } else {
            data = d
            plussKlar = true
        }
    }

    // I dag, flisene, rom per dag, mest spilt, ukedagene og «Ellers»
    @ViewBuilder private func oversikt(_ d: [String: Any]) -> some View {
        let rom: [AdminDag] = AdminRegn.dagListe(d["romPerDag"], dager: dager, engelsk: engelsk)
        let romLeker: [AdminTopprad] = AdminRegn.topp(AdminRegn.liste(d["romLeker"]), engelsk: engelsk)
        iDag(rom.last?.n ?? 0)
        fliser(d)
        AdminSoyler(dager: rom, engelsk: engelsk)
        AdminToppliste(tittel: T("Mest spilt i rom", "Most played in rooms"), rader: romLeker, tomt: T("Ingen data ennå.", "No data yet."))
        AdminUkedager(dager: rom, engelsk: engelsk)
        ellers(d)
    }

    // Trakten, lekene, kortene som hoppes over og lekene som åpnes på nettsiden
    @ViewBuilder private func resten(_ d: [String: Any]) -> some View {
        let apnet: [[String: Any]] = AdminRegn.liste(d["spilt"]).filter { AdminRegn.tekst($0["type"]) == "lek" }
        let nettLeker: [AdminTopprad] = AdminRegn.topp(apnet, engelsk: engelsk)
        AdminTrakt(steg: AdminRegn.trakt(d, engelsk: engelsk), engelsk: engelsk)
        AdminLekGang(rader: AdminRegn.lekGang(d, engelsk: engelsk), engelsk: engelsk)
        AdminToppliste(tittel: T("Siste lek før rommet stopper", "Last game before the room stops"), rader: AdminRegn.topp(AdminRegn.liste(d["sisteLek"]), engelsk: engelsk), tomt: T("Ingen data ennå.", "No data yet."))
        AdminToppliste(tittel: T("Spillere når første lek starter", "Players when the first game starts"),
                       rader: AdminRegn.toppMed(AdminRegn.liste(d["spillere"])) { r in (r == "12" ? "12+" : r) + T(" spillere", " players") },
                       tomt: T("Ingen data ennå.", "No data yet."))
        AdminToppliste(tittel: T("Spillere fra appen og nettsiden", "Players from the app and the website"),
                       rader: AdminRegn.toppMed(AdminRegn.liste(d["klient"])) { r in r == "app" ? T("Appen", "The app") : T("Nettsiden", "The website") },
                       tomt: T("Ingen data ennå.", "No data yet."))
        AdminHoppet(rader: AdminRegn.kortHoppet(d, engelsk: engelsk), engelsk: engelsk)
        AdminOkonomi(d: d["okonomi"] as? [String: Any] ?? [:], engelsk: engelsk)
        AdminToppliste(tittel: T("Mest åpnede leker på nettsiden", "Most opened games on the website"), rader: nettLeker, tomt: T("Ingen data ennå.", "No data yet."))
        AdminSmaa(T("Tallene er anonyme: bare hva som ble brukt, aldri hvem.", "The numbers are anonymous: only what was used, never who."))
    }

    private func iDag(_ n: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(T("I dag", "Today").uppercased()).font(.archivo(12, vekt: 800)).kerning(0.8).foregroundColor(Tema.mint)
            Text(AdminRegn.vis(n)).font(.archivo(76, vekt: 900)).monospacedDigit().foregroundColor(Tema.gul).lineLimit(1).minimumScaleFactor(0.4)
            Text(T("rom laget i dag", "rooms created today")).font(.archivo(17, vekt: 700)).foregroundColor(Tema.lys)
        }
        .adminKort(Tema.morkBlekk)
    }

    private func fliser(_ d: [String: Any]) -> some View {
        let f: [String: Any]? = d["forrige"] as? [String: Any]
        let romSum: Int = AdminRegn.sum(d["romPerDag"])
        let apnet: Int = AdminRegn.sum(d["perDag"])
        let forrigeRom: Int? = AdminRegn.valgfritt(f?["rom"])
        let forrigeApnet: Int? = AdminRegn.valgfritt(f?["apnet"])
        let romUnder: String = AdminRegn.mot(romSum, forrigeRom, dager: dager, engelsk: engelsk)
        let apnetUnder: String = AdminRegn.mot(apnet, forrigeApnet, dager: dager, engelsk: engelsk)
        var kontoUnder: String = T("til sammen", "in total")
        if let nye = AdminRegn.valgfritt(d["nyeKontoer"]) { kontoUnder = AdminRegn.vis(nye) + T(" nye i perioden", " new in the period") }
        let salg: String = AdminRegn.vis(AdminRegn.tall(d["salg"]))
        let kroner: String = AdminRegn.vis(AdminRegn.tall(d["salgKr"]))
        let plussUnder: String = engelsk ? "\(salg) purchases · \(kroner) NOK in the period" : "\(salg) kjøp · \(kroner) kr i perioden"
        let kontoer: String = AdminRegn.vis(AdminRegn.tall(d["kontoer"]))
        let pluss: String = AdminRegn.vis(AdminRegn.tall(d["plussAktive"]))
        return VStack(spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                AdminFlis(farge: Tema.gul, merke: T("Rom laget", "Rooms created"), verdi: AdminRegn.vis(romSum), under: romUnder)
                AdminFlis(farge: Color.white, merke: T("Åpnet lek", "Opened a game"), verdi: AdminRegn.vis(apnet), under: apnetUnder)
            }
            .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top, spacing: 14) {
                AdminFlis(farge: Tema.blaa, merke: T("Kontoer", "Accounts"), verdi: kontoer, under: kontoUnder)
                AdminFlis(farge: Tema.rosa, merke: T("Har Pluss nå", "Have Pluss now"), verdi: pluss, under: plussUnder)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private func ellers(_ d: [String: Any]) -> some View {
        let alle: [(navn: String, verdi: Int?)] = [
            (navn: T("Prøvd gratiskvelden", "Tried the free night"), verdi: AdminRegn.valgfritt(d["plussGratis"])),
            (navn: T("Lagrede kortstokker", "Saved decks"), verdi: AdminRegn.valgfritt(d["kortstokker"])),
            (navn: T("Delte kortstokker", "Shared decks"), verdi: AdminRegn.valgfritt(d["delteStokker"]))
        ]
        let vist: [(navn: String, verdi: Int?)] = alle.filter { $0.verdi != nil }
        if !vist.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                AdminTittel(T("Ellers", "Other")).padding(.bottom, 8)
                ForEach(vist.indices, id: \.self) { i in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(vist[i].navn).font(.archivo(15, vekt: 600))
                        Spacer(minLength: 8)
                        Text(AdminRegn.vis(vist[i].verdi ?? 0)).font(.archivo(15, vekt: 900)).monospacedDigit()
                    }
                    .padding(.vertical, 9)
                    .overlay(alignment: .top) { Rectangle().fill(AdminFarge.linje).frame(height: i > 0 ? 1.5 : 0) }
                }
            }
            .adminKort()
        }
    }
}

/// Én av de fire flisene øverst: merkelapp, stort tall og en linje under
private struct AdminFlis: View {
    let farge: Color
    let merke: String
    let verdi: String
    let under: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            AdminEtikett(merke)
            Text(verdi).font(.archivo(40, vekt: 900)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.4)
            Text(under).font(.archivo(13, vekt: 700)).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .adminKort(farge, polstring: 14)
    }
}

/// Rom per dag: én søyle per dag, fredag og lørdag i oransje
private struct AdminSoyler: View {
    let dager: [AdminDag]
    let engelsk: Bool
    /// Salg bruker de samme søylene med kroner per dag: egen overskrift, eget ord for det som telles og egen tekst når alt er null
    var tittel: String? = nil
    var enhet: String? = nil
    var tomt: String? = nil
    private let hoyde: CGFloat = 170

    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }

    private var besteTekst: String {
        guard let b = AdminRegn.beste(dager), b.n > 0 else { return tomt ?? T("Ingen rom i perioden", "No rooms in the period") }
        let ukedag: String = (engelsk ? AdminRegn.ukeEn : AdminRegn.uke)[b.uke]
        let antall: String = AdminRegn.vis(b.n)
        let hva: String = enhet ?? T("rom", "rooms")
        return engelsk ? "Best day: \(ukedag) \(b.dato) · \(antall) \(hva)" : "Beste dag: \(ukedag) \(b.dato) · \(antall) \(hva)"
    }

    var body: some View {
        let topp: Int = AdminRegn.storst(dager.map { $0.n })
        let mellom: CGFloat = dager.count > 45 ? 1 : (dager.count > 10 ? 2 : 5)
        let hjorne: CGFloat = dager.count > 45 ? 1 : 3
        let overskrift: String = tittel ?? T("Rom per dag", "Rooms per day")
        let lest: String = engelsk ? "\(overskrift) for the last \(dager.count) days. \(besteTekst)" : "\(overskrift) de siste \(dager.count) dagene. \(besteTekst)"
        VStack(alignment: .leading, spacing: 12) {
            AdminTittel(overskrift)
            FlytLayout(spacing: 14) {
                forklaring(Tema.oransje, T("Fredag og lørdag", "Friday and Saturday"))
                forklaring(Tema.morkBlekk, T("Resten av uka", "Rest of the week"))
            }
            HStack(alignment: .bottom, spacing: mellom) {
                ForEach(dager.indices, id: \.self) { i in
                    UnevenRoundedRectangle(topLeadingRadius: hjorne, topTrailingRadius: hjorne)
                        .fill(dager[i].helg ? Tema.oransje : Tema.morkBlekk)
                        .frame(maxWidth: .infinity)
                        .frame(height: Swift.max(2, hoyde * CGFloat(dager[i].n) / CGFloat(topp)))
                }
            }
            .frame(height: hoyde, alignment: .bottom)
            .padding(.bottom, 2.5)
            .overlay(alignment: .bottom) { Rectangle().fill(Tema.morkBlekk).frame(height: 2.5) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(lest)
            HStack(alignment: .top, spacing: 8) {
                Text(dager.first?.dato ?? "").lineLimit(1).fixedSize()
                Text(besteTekst).multilineTextAlignment(.center).frame(maxWidth: .infinity).fixedSize(horizontal: false, vertical: true)
                Text(dager.last?.dato ?? "").lineLimit(1).fixedSize()
            }
            .font(.archivo(12, vekt: 700))
        }
        .adminKort()
    }

    private func forklaring(_ farge: Color, _ tekst: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 4).fill(farge).frame(width: 14, height: 14)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Tema.morkBlekk, lineWidth: 2))
            Text(tekst).font(.archivo(13, vekt: 700)).lineLimit(1)
        }
    }
}

/// Liggende søyler for de mest brukte: nummer én oransje, to til fire gule, resten blå
private struct AdminToppliste: View {
    let tittel: String
    let rader: [AdminTopprad]
    let tomt: String
    var body: some View {
        let topp: Int = Swift.max(rader.first?.antall ?? 0, 1)
        VStack(alignment: .leading, spacing: 12) {
            AdminTittel(tittel)
            if rader.isEmpty { AdminSmaa(tomt) }
            ForEach(rader) { r in
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(r.id + 1)").font(.archivo(18, vekt: 900)).frame(width: 24, alignment: .leading)
                        Text(r.navn).font(.archivo(15, vekt: 700)).lineLimit(1)
                        Spacer(minLength: 8)
                        Text(AdminRegn.vis(r.antall)).font(.archivo(15, vekt: 900)).monospacedDigit().lineLimit(1).fixedSize()
                    }
                    AdminBar(andel: Swift.max(0.03, Double(r.antall) / Double(topp)), farge: r.id == 0 ? Tema.oransje : (r.id < 4 ? Tema.gul : Tema.blaa))
                }
            }
        }
        .adminKort()
    }
}

/// Når spiller folk: rommene lagt sammen per ukedag, mandag først
private struct AdminUkedager: View {
    let dager: [AdminDag]
    let engelsk: Bool
    /// Mandag til søndag (0 = søndag, som i AdminDag)
    private let rekke: [Int] = [1, 2, 3, 4, 5, 6, 0]

    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }

    private func travlest(_ s: [Int]) -> String {
        var a: Int = 1
        for u in rekke where s[u] > s[a] { a = u }
        if s[a] <= 0 { return T("Ingen rom i perioden", "No rooms in the period") }
        let dag: String = (engelsk ? AdminRegn.ukeEn : AdminRegn.uke)[a]
        let antall: String = AdminRegn.vis(s[a])
        return engelsk ? "Busiest: \(dag) · \(antall) rooms in the period" : "Travlest: \(dag) · \(antall) rom i perioden"
    }

    var body: some View {
        let s: [Int] = AdminRegn.ukesum(dager)
        let topp: Int = AdminRegn.storst(s)
        let navn: [String] = engelsk ? AdminRegn.ukeEn : AdminRegn.uke
        VStack(alignment: .leading, spacing: 12) {
            AdminTittel(T("Når spiller folk?", "When do people play?"))
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(rekke, id: \.self) { u in
                    VStack(spacing: 4) {
                        Spacer(minLength: 0)
                        RoundedRectangle(cornerRadius: 4).fill(Tema.morkBlekk)
                            .frame(height: Swift.max(2, 78 * CGFloat(s[u]) / CGFloat(topp)))
                        Text(String(navn[u].prefix(1)).uppercased()).font(.archivo(12, vekt: 800))
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(navn[u]): \(s[u])")
                }
            }
            .frame(height: 104)
            Text(travlest(s)).font(.archivo(14, vekt: 700)).fixedSize(horizontal: false, vertical: true)
        }
        .adminKort(Tema.mint)
    }
}

/// Hvor mister vi folk: hvert steg med antall, og hvor mange prosent som falt av siden steget over
private struct AdminTrakt: View {
    let steg: [AdminSteg]
    let engelsk: Bool

    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            AdminTittel(T("Hvor mister vi folk?", "Where do we lose people?"))
            AdminEtikett(T("Telles fra 13. des 2026", "Counted from 13 Dec 2026"))
            ForEach(steg) { s in
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(s.navn).font(.archivo(15, vekt: 700)).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Text(AdminRegn.vis(s.n)).font(.archivo(15, vekt: 900)).monospacedDigit().lineLimit(1).fixedSize()
                        Text(s.fall).font(.archivo(14, vekt: s.stort ? 900 : 700)).monospacedDigit().lineLimit(1)
                            .foregroundColor(s.stort ? AdminFarge.feil : Tema.morkBlekk)
                            .frame(width: 58, alignment: .trailing)
                    }
                    AdminBar(andel: s.andel, farge: s.id == 0 ? Tema.morkBlekk : Tema.gul, hoyde: 24)
                }
            }
            AdminSmaa(T("Prosenten viser hvor mange som falt av siden steget over. Rødt betyr at 40 % eller flere forsvant der.",
                        "The percentage shows how many dropped off since the step above. Red means 40 % or more disappeared there."))
        }
        .adminKort()
    }
}

/// Hvordan går lekene: runder, snitt, gitt opp innen to minutter og spilt helt ut – per lek
private struct AdminLekGang: View {
    let rader: [AdminLekRad]
    let engelsk: Bool

    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }

    var body: some View {
        let forste: String = rader.first?.id ?? ""
        VStack(alignment: .leading, spacing: 0) {
            AdminTittel(T("Hvordan går lekene?", "How are the games going?")).padding(.bottom, 10)
            if rader.isEmpty {
                AdminSmaa(T("Ingen runder er talt ennå. Tallene kommer etter hvert som det spilles.", "No rounds have been counted yet. The numbers arrive as people play."))
            } else {
                ForEach(rader) { r in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(r.navn).font(.archivo(16, vekt: 800)).fixedSize(horizontal: false, vertical: true)
                        HStack(alignment: .top, spacing: 10) {
                            rute(T("Runder", "Rounds"), AdminRegn.vis(r.n))
                            rute(T("Snitt", "Average"), "\(r.snitt) min")
                        }
                        HStack(alignment: .top, spacing: 10) {
                            rute(T("Gitt opp innen 2 min", "Gave up within 2 min"), "\(r.tidlig) %", stort: r.tidlig >= 30)
                            rute(T("Spilt helt ut", "Played to the end"), "\(r.ut) %")
                        }
                    }
                    .padding(.vertical, 12)
                    .overlay(alignment: .top) {
                        Rectangle().fill(r.id == forste ? Tema.morkBlekk : AdminFarge.linje).frame(height: r.id == forste ? 2.5 : 1.5)
                    }
                }
                AdminSmaa(T("Leker uten en fast slutt blir aldri «spilt helt ut». Se på snittet og «gitt opp» for dem.",
                            "Games without a fixed ending are never “played to the end”. Look at the average and “gave up” for those."))
                    .padding(.top, 4)
            }
        }
        .adminKort()
    }

    private func rute(_ merke: String, _ verdi: String, stort: Bool = false) -> some View {
        AdminRute(merke: merke, verdi: verdi, stort: stort)
    }
}

/// Et lite tall med merkelappen over: rutene i «Hvordan går lekene?», per kategori og på hver aksje
private struct AdminRute: View {
    let merke: String
    let verdi: String
    var stort = false
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(merke.uppercased()).font(.archivo(10, vekt: 800)).kerning(0.5).opacity(0.7).fixedSize(horizontal: false, vertical: true)
            Text(verdi).font(.archivo(16, vekt: stort ? 900 : 700)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                .foregroundColor(stort ? AdminFarge.feil : Tema.morkBlekk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Kort som hoppes over: kortene verten oftest går forbi
private struct AdminHoppet: View {
    let rader: [AdminHoppRad]
    let engelsk: Bool

    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }

    private func antall(_ r: AdminHoppRad) -> String {
        let hoppet: String = AdminRegn.vis(r.hoppet)
        let vist: String = AdminRegn.vis(r.vist)
        return engelsk ? "skipped \(hoppet) of \(vist)" : "hoppet over \(hoppet) av \(vist)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AdminTittel(T("Kort som hoppes over", "Cards that get skipped")).padding(.bottom, 6)
            if rader.isEmpty {
                AdminSmaa(T("Ingen kort er hoppet over nok ganger ennå. Et kort kommer hit når det er vist minst fem ganger.",
                            "No card has been skipped enough times yet. A card shows up here once it has been shown at least five times."))
                    .padding(.top, 4)
            } else {
                ForEach(rader) { r in
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            AdminMerke(tekst: r.lek)
                            Text(r.tekst).font(.archivo(16, vekt: 700)).fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        VStack(alignment: .trailing, spacing: 4) {
                            Text("\(r.prosent) %").font(.archivo(24, vekt: 900)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                            Text(antall(r)).font(.archivo(11, vekt: 600)).multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(width: 76, alignment: .trailing)
                    }
                    .padding(.vertical, 12)
                    .overlay(alignment: .top) { Rectangle().fill(AdminFarge.linje).frame(height: r.id > 0 ? 1.5 : 0) }
                }
                AdminSmaa(T("Hoppet over betyr at verten gikk videre før alle hadde svart, eller innen fire sekunder.",
                            "Skipped means the host moved on before everyone had answered, or within four seconds."))
                    .padding(.top, 4)
            }
        }
        .adminKort()
    }
}

/// Økonomien (eier, 16. des 2026): vorskroner laget og brent per uke, saldoene, prisene på Markedet og tingene fra
/// kolleksjonene som er gått ut av butikken. Alt er summer – aldri hvem.
private struct AdminOkonomi: View {
    let d: [String: Any]
    let engelsk: Bool

    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }
    private static let inn: [String] = ["lek", "vert", "oppdrag", "verv", "niva", "mellomlegg", "selg"]
    private static let ut: [String] = ["butikk", "avgift"]

    private struct Uke: Identifiable { let id: String; let inn: Int; let ut: Int; let deler: String }
    private var uker: [Uke] {
        var per: [String: [String: Int]] = [:]
        for x in AdminRegn.liste(d["uker"]) { per[AdminRegn.tekst(x["uke"]), default: [:]][AdminRegn.tekst(x["hva"])] = AdminRegn.tall(x["kr"]) }
        let navn: [String: String] = ["lek": T("leker", "games"), "vert": T("vert", "host"), "oppdrag": T("oppdrag", "quests"), "verv": T("invitasjoner", "invites"),
                                      "niva": T("nivå", "levels"), "mellomlegg": T("mellomlegg", "refunds"), "selg": T("solgt tilbake", "sold back"),
                                      "butikk": T("butikken", "shop"), "avgift": T("avgifter", "fees")]
        return per.keys.sorted(by: >).prefix(8).map { (u: String) -> Uke in
            let h: [String: Int] = per[u] ?? [:]
            let deler: String = (Self.inn + Self.ut).compactMap { (k: String) -> String? in (h[k] ?? 0) > 0 ? (navn[k] ?? k) + " " + AdminRegn.vis(h[k] ?? 0) : nil }.joined(separator: " · ")
            return Uke(id: u, inn: Self.inn.reduce(0) { $0 + (h[$1] ?? 0) }, ut: Self.ut.reduce(0) { $0 + (h[$1] ?? 0) }, deler: deler)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            AdminTittel(T("Vorskroner", "Vorskroner"))
            HStack(alignment: .top, spacing: 10) {
                AdminRute(merke: T("Median saldo", "Median balance"), verdi: AdminRegn.vis(AdminRegn.tall(d["saldoMedian"])), stort: false)
                AdminRute(merke: T("Snitt", "Average"), verdi: AdminRegn.vis(AdminRegn.tall(d["saldoSnitt"])))
                AdminRute(merke: T("I alt på kontoene", "Total in accounts"), verdi: AdminRegn.vis(AdminRegn.tall(d["saldoSum"])))
            }
            AdminEtikett(T("Laget og brent per uke", "Created and burned per week")).padding(.top, 6)
            if uker.isEmpty { AdminSmaa(T("Ingen tall ennå.", "No numbers yet.")) }
            ForEach(uker) { u in
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(T("Uke fra ", "Week of ") + u.id).font(.archivo(14, vekt: 800))
                        Spacer(minLength: 6)
                        Text("+\(AdminRegn.vis(u.inn))  −\(AdminRegn.vis(u.ut))").font(.archivo(14, vekt: 900)).monospacedDigit()
                    }
                    if !u.deler.isEmpty { Text(u.deler).font(.archivo(12, vekt: 600)).opacity(0.75).fixedSize(horizontal: false, vertical: true) }
                }
                .adminLinje()
            }
            let marked: [[String: Any]] = AdminRegn.liste(d["marked"])
            if !marked.isEmpty {
                AdminEtikett(T("Snittpris på Markedet", "Average price on the market")).padding(.top, 6)
                ForEach(marked.indices, id: \.self) { i in
                    HStack {
                        Text(AdminRegn.tekst(marked[i]["navn"])).font(.archivo(14, vekt: 700))
                        Spacer(minLength: 6)
                        Text(AdminRegn.vis(AdminRegn.tall(marked[i]["snitt"])) + T(" · \(AdminRegn.tall(marked[i]["antall"])) solgt", " · \(AdminRegn.tall(marked[i]["antall"])) sold"))
                            .font(.archivo(14, vekt: 800)).monospacedDigit()
                    }
                }
            }
            let utgatt: [[String: Any]] = AdminRegn.liste(d["utgatt"])
            if !utgatt.isEmpty {
                AdminEtikett(T("Gått ut av butikken", "Retired from the shop")).padding(.top, 6)
                ForEach(utgatt.indices, id: \.self) { i in
                    let laget: Int = AdminRegn.tall(utgatt[i]["laget"])
                    HStack {
                        Text(AdminRegn.tekst(utgatt[i]["navn"])).font(.archivo(14, vekt: 700))
                        Spacer(minLength: 6)
                        Text(T("laget \(laget) · finnes \(max(0, laget - AdminRegn.tall(utgatt[i]["brent"])))", "made \(laget) · exist \(max(0, laget - AdminRegn.tall(utgatt[i]["brent"])))"))
                            .font(.archivo(14, vekt: 800)).monospacedDigit()
                    }
                }
            }
            AdminSmaa(T("Inn: leker, vert, oppdrag, invitasjoner, nivå, mellomlegg og det som er solgt tilbake. Ut: butikken og avgiftene på Markedet og i bytter.",
                        "In: games, host, quests, invites, levels, refunds and items sold back. Out: the shop and the fees on the market and in trades."))
        }
        .adminKort()
    }
}

// MARK: Admin – Pluss (hvem har det, gi det, gavekoder)

private struct AdminPlussKonto: Identifiable {
    let id: String
    let hvem: String
    /// Tom når kontoen ikke har Pluss
    let til: String

    init(_ d: [String: Any]) {
        let brukerId: String = AdminRegn.tekst(d["user_id"])
        let brukernavn: String = AdminRegn.tekst(d["brukernavn"])
        let epost: String = AdminRegn.tekst(d["epost"])
        id = brukerId
        hvem = !brukernavn.isEmpty ? brukernavn : (!epost.isEmpty ? epost : String(brukerId.prefix(8)))
        til = AdminRegn.tekst(d["til"])
    }
}

private struct AdminGavekode: Identifiable {
    let kode: String
    let dager: Int
    let brukt: Int
    let maks: Int
    var id: String { kode }

    init(_ d: [String: Any]) {
        kode = AdminRegn.tekst(d["kode"])
        dager = AdminRegn.tall(d["dager"])
        brukt = AdminRegn.tall(d["brukt"])
        maks = AdminRegn.tall(d["maks"])
    }
}

private struct AdminPluss: View {
    let engelsk: Bool
    @State private var liste: [AdminPlussKonto]? = nil
    @State private var listeFeil = ""
    @State private var koder: [AdminGavekode]? = nil
    @State private var koderFeil = ""
    @State private var sok = ""
    @State private var treff: [AdminPlussKonto]? = nil
    @State private var kodeNavn = ""
    @State private var kodeDager = 30
    @State private var kodeMaks = "1"
    @State private var melding = ""
    /// Det som sendes akkurat nå («gi:<konto>:<dager>», «sok», «kode», «slett») – knappen er av så lenge
    @State private var sender = ""
    @State private var spoerSlett = false
    @State private var slettKode = ""

    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }
    private var lang: String { engelsk ? "en" : "no" }
    private var slettTittel: String { engelsk ? "Delete the code \(slettKode)? It will stop working." : "Slette koden \(slettKode)? Den slutter å virke." }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            AdminTittel("Pluss", storrelse: 26)
            harPluss
            giPluss
            gavekoder
            if !melding.isEmpty {
                Text(melding).font(.archivo(14, vekt: 800)).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
                    .accessibilityIdentifier("admin-pluss-melding")
            }
        }
        .adminKort()
        .task { await hentAlt() }
        .confirmationDialog(slettTittel, isPresented: $spoerSlett, titleVisibility: .visible) {
            Button(T("Slett", "Delete"), role: .destructive) { slett(slettKode) }
            Button(T("Avbryt", "Cancel"), role: .cancel) {}
        }
    }

    // Har Pluss nå
    @ViewBuilder private var harPluss: some View {
        AdminEtikett(T("Har Pluss nå", "Have Pluss now")).padding(.top, 6)
        if let l = liste {
            if l.isEmpty { AdminSmaa(T("Ingen har Pluss akkurat nå.", "Nobody has Pluss right now.")) }
            ForEach(l) { x in
                kontoLinje(x, etter: " · " + AdminRegn.plussTil(x.til, engelsk: engelsk))
            }
        } else if !listeFeil.isEmpty {
            feilLinje(listeFeil) { Task { await hentListe() } }
        } else {
            AdminHenter(tekst: T("Henter …", "Loading…"))
        }
    }

    // Finn en konto og gi den Pluss
    @ViewBuilder private var giPluss: some View {
        AdminEtikett(T("Gi Pluss", "Give Pluss")).padding(.top, 12)
        HStack(spacing: 8) {
            TextField(T("Brukernavn eller e-post", "Username or email"), text: $sok)
                .textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.search).onSubmit(finn)
                .adminFelt()
                .accessibilityIdentifier("admin-sok")
            Button(action: finn) { AdminKnappTekst(tekst: T("Finn", "Find"), farge: Tema.gul, skygge: true) }
                .buttonStyle(.plain).disabled(sender == "sok").opacity(sender == "sok" ? 0.5 : 1)
                .accessibilityIdentifier("admin-finn")
        }
        if let t = treff {
            if t.isEmpty { AdminSmaa(T("Fant ingen konto med akkurat det navnet.", "Found no account with exactly that name.")) }
            ForEach(t) { x in
                kontoLinje(x, etter: x.til.isEmpty ? T(" · uten Pluss", " · no Pluss") : " · Pluss " + AdminRegn.plussTil(x.til, engelsk: engelsk))
            }
        }
    }

    // Gavekoder: lag en ny, og slett de som finnes
    @ViewBuilder private var gavekoder: some View {
        AdminEtikett(T("Gavekoder", "Gift codes")).padding(.top, 12)
        TextField(T("Kode (tom = tilfeldig)", "Code (empty = random)"), text: $kodeNavn)
            .textInputAutocapitalization(.characters).autocorrectionDisabled().submitLabel(.done)
            .adminFelt()
            .accessibilityIdentifier("admin-kode")
        AdminValg(valg: [(tekst: T("1 dag", "1 day"), verdi: 1), (tekst: T("30 dager", "30 days"), verdi: 30), (tekst: T("1 år", "1 year"), verdi: 365)], valgt: $kodeDager)
        HStack(spacing: 8) {
            Text(T("Antall som kan bruke koden", "How many can use the code")).font(.archivo(13, vekt: 700)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            TextField("1", text: $kodeMaks)
                .keyboardType(.numberPad).multilineTextAlignment(.center)
                .adminFelt()
                .frame(width: 84)
                .accessibilityIdentifier("admin-kode-maks")
        }
        Button(action: lagKode) { AdminKnappTekst(tekst: T("Lag kode", "Create code")) }
            .buttonStyle(.plain).disabled(sender == "kode").opacity(sender == "kode" ? 0.5 : 1)
            .accessibilityIdentifier("admin-kode-lag")
        if let k = koder {
            if k.isEmpty { AdminSmaa(T("Ingen koder ennå.", "No codes yet.")) }
            ForEach(k) { x in kodeLinje(x) }
        } else if !koderFeil.isEmpty {
            feilLinje(koderFeil) { Task { await hentKoder() } }
        } else {
            AdminHenter(tekst: T("Henter …", "Loading…"))
        }
    }

    /// En konto med knappene +1 dag, +30 dager og +1 år
    private func kontoLinje(_ x: AdminPlussKonto, etter: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            (Text(x.hvem).font(.archivo(15, vekt: 900)) + Text(etter).font(.archivo(15, vekt: 600)))
                .fixedSize(horizontal: false, vertical: true)
            FlytLayout(spacing: 6) {
                giKnapp(x, 1, T("+1 dag", "+1 day"))
                giKnapp(x, 30, T("+30 dager", "+30 days"))
                giKnapp(x, 365, T("+1 år", "+1 year"))
            }
        }
        .adminLinje()
    }

    private func giKnapp(_ x: AdminPlussKonto, _ antall: Int, _ tekst: String) -> some View {
        let nokkel: String = "gi:\(x.id):\(antall)"
        return Button { gi(x.id, antall, nokkel) } label: { AdminKnappTekst(tekst: tekst, liten: true) }
            .buttonStyle(.plain).disabled(sender == nokkel).opacity(sender == nokkel ? 0.5 : 1)
    }

    private func kodeLinje(_ x: AdminGavekode) -> some View {
        let etter: String = engelsk ? " · \(x.dager) days · used \(x.brukt) of \(x.maks)" : " · \(x.dager) dager · brukt \(x.brukt) av \(x.maks)"
        return HStack(alignment: .center, spacing: 8) {
            (Text(x.kode).font(.archivo(15, vekt: 900)) + Text(etter).font(.archivo(15, vekt: 600)))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button { slettKode = x.kode; spoerSlett = true } label: { AdminKnappTekst(tekst: T("Slett", "Delete"), liten: true) }
                .buttonStyle(.plain)
        }
        .adminLinje()
    }

    private func feilLinje(_ tekst: String, igjen: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tekst).font(.archivo(14, vekt: 800)).foregroundColor(AdminFarge.feil).fixedSize(horizontal: false, vertical: true)
            Button(action: igjen) { AdminKnappTekst(tekst: T("Prøv igjen", "Try again"), liten: true) }.buttonStyle(.plain)
        }
    }

    private func hentAlt() async {
        await hentListe()
        await hentKoder()
    }

    private func hentListe() async {
        listeFeil = ""
        let d: [String: Any] = await Konto.delt.api("api/admin/pluss", lang: lang, sporring: ["liste": "1"])
        if let f = AdminRegn.feil(d, engelsk: engelsk) { liste = nil; listeFeil = f; return }
        liste = AdminRegn.liste(d["liste"]).map { AdminPlussKonto($0) }
    }

    private func hentKoder() async {
        koderFeil = ""
        let d: [String: Any] = await Konto.delt.api("api/admin/pluss", lang: lang, sporring: ["koder": "1"])
        if let f = AdminRegn.feil(d, engelsk: engelsk) { koder = nil; koderFeil = f; return }
        koder = AdminRegn.liste(d["koder"]).map { AdminGavekode($0) }
    }

    private func finn() {
        let q: String = sok.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.count < 3 { melding = T("Skriv minst tre tegn.", "Type at least three characters."); return }
        guard sender.isEmpty else { return }
        sender = "sok"; melding = ""
        Task {
            let d: [String: Any] = await Konto.delt.api("api/admin/pluss", lang: lang, sporring: ["sok": q])
            sender = ""
            if let f = AdminRegn.feil(d, engelsk: engelsk) { melding = f; return }
            treff = AdminRegn.liste(d["treff"]).map { AdminPlussKonto($0) }
        }
    }

    private func gi(_ konto: String, _ antall: Int, _ nokkel: String) {
        guard sender.isEmpty else { return }
        sender = nokkel; melding = ""
        let kropp: [String: Any] = ["handling": "gi", "user_id": konto, "dager": antall]
        Task {
            let d: [String: Any] = await Konto.delt.api("api/admin/pluss", post: kropp, lang: lang)
            sender = ""
            if let f = AdminRegn.feil(d, engelsk: engelsk) { melding = f; return }
            melding = T("Pluss er lagt til.", "Pluss has been added.")
            treff = nil
            Haptikk.melding(.success)
            await hentListe()
        }
    }

    private func lagKode() {
        guard sender.isEmpty else { return }
        sender = "kode"; melding = ""
        let antall: Int = Swift.max(1, Int(kodeMaks.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 1)
        let kropp: [String: Any] = ["handling": "kode-lag", "kode": kodeNavn.trimmingCharacters(in: .whitespacesAndNewlines), "dager": kodeDager, "maks": antall]
        Task {
            let d: [String: Any] = await Konto.delt.api("api/admin/pluss", post: kropp, lang: lang)
            sender = ""
            if let f = AdminRegn.feil(d, engelsk: engelsk) { melding = f; return }
            let laget: String = AdminRegn.tekst((d["kode"] as? [String: Any])?["kode"])
            kodeNavn = ""
            if laget.isEmpty {
                melding = T("Koden er laget.", "The code has been created.")
            } else {
                melding = engelsk ? "The code \(laget) has been created." : "Koden \(laget) er laget."
            }
            Haptikk.melding(.success)
            await hentKoder()
        }
    }

    private func slett(_ kode: String) {
        guard sender.isEmpty, !kode.isEmpty else { return }
        sender = "slett"; melding = ""
        let kropp: [String: Any] = ["handling": "kode-slett", "kode": kode]
        Task {
            let d: [String: Any] = await Konto.delt.api("api/admin/pluss", post: kropp, lang: lang)
            sender = ""
            if let f = AdminRegn.feil(d, engelsk: engelsk) { melding = f; return }
            melding = T("Koden er slettet.", "The code has been deleted.")
            await hentKoder()
        }
    }
}

// MARK: Admin – Forslag

/// Et forslag fra gjestene: et kort til en lek, eller en helt ny lek
private struct AdminForslagRad: Identifiable {
    let nr: Int
    let nar: String
    let fra: String
    let status: String
    let type: String
    let lek: String
    let tekst: String
    let navn: String
    let pl: String
    let utstyr: String
    let regler: String
    /// «Noe galt?»-meldinger: hvor i appen det ble meldt (lek, fase, nettleser, versjon).
    /// «Trykk og utbedre»-lapper: skjermen og det som ble trykket på.
    let hvor: [String]
    /// Lappen har et skjermbilde (hentes først når kortet vises)
    let harBilde: Bool
    var id: Int { nr }

    init?(_ d: [String: Any]) {
        let n: Int = AdminRegn.tall(d["nr"])
        if n < 1 { return nil }
        nr = n
        nar = AdminRegn.tekst(d["nar"])
        fra = AdminRegn.tekst(d["fra"])
        status = AdminRegn.tekst(d["status"])
        type = AdminRegn.tekst(d["type"])
        lek = AdminRegn.tekst(d["lek"])
        tekst = AdminRegn.tekst(d["tekst"])
        navn = AdminRegn.tekst(d["navn"])
        pl = AdminRegn.tekst(d["pl"])
        utstyr = AdminRegn.tekst(d["utstyr"])
        regler = AdminRegn.tekst(d["regler"])
        harBilde = d["bilde"] as? Bool ?? false
        var biter: [String] = []
        if type == "utbedre" {
            let t: [String: Any] = d["ting"] as? [String: Any] ?? [:]
            for v in [AdminRegn.tekst(d["skjerm"]), AdminRegn.tekst(t["navn"]), AdminRegn.tekst(d["versjon"])] where !v.isEmpty { biter.append(v) }
        } else {
            let k: [String: Any] = d["kontekst"] as? [String: Any] ?? [:]
            for n in ["lek", "fase", "nettleser", "versjon"] {
                let v: String = AdminRegn.tekst(k[n])
                if !v.isEmpty { biter.append(v) }
            }
        }
        hvor = biter
    }

    /// Filtrene i innboksen: alt nytt, mine lapper, «Noe galt?», kort, leker, ferdig (tatt med, ordnet, på ønskelista) og avvist
    func passer(_ filter: String) -> Bool {
        switch filter {
        case "ny": return status == "ny"
        case "utbedre", "feil", "kort", "lek": return status == "ny" && type == filter
        case "ferdig": return ["tatt", "ordnet", "onske"].contains(status)
        default: return status == "avvist"
        }
    }
}

private struct AdminForslag: View {
    let engelsk: Bool
    @State private var alle: [AdminForslagRad]? = nil
    @State private var feil = ""
    @State private var filter = "ny"
    /// Forslaget som sendes akkurat nå (0 = ingen) – knappene på det er av så lenge
    @State private var sender = 0
    /// Feilen fra siste forsøk, vist på forslaget det gjaldt
    @State private var melding = ""
    @State private var meldingNr = 0

    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }

    private var filtre: [(id: String, navn: String)] {
        [(id: "ny", navn: T("Nye", "New")), (id: "utbedre", navn: T("Mine lapper", "My notes")), (id: "feil", navn: T("Noe galt?", "Something wrong?")),
         (id: "kort", navn: T("Kort til leker", "Cards for games")), (id: "lek", navn: T("Nye leker", "New games")),
         (id: "ferdig", navn: T("Ferdig", "Done")), (id: "avvist", navn: T("Avvist", "Rejected"))]
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                if let l = alle {
                    tellere(l)
                    filterRad(l)
                    listen(l.filter { $0.passer(filter) })
                    AdminSmaa(T("«Ta med» flytter forslaget til lista over det som skal inn i lekene. «Til ønskelista» lager et ønske av det, under Ønsker. Lappene dine lager du med verktøy-knappen: trykk på den, så på det du vil ha bedre.",
                                "“Accept” moves the suggestion to the list of what goes into the games. “To the wish list” makes a wish of it, under Wishes. You make your own notes with the tool button: tap it, then tap what you want improved."))
                } else if !feil.isEmpty {
                    AdminFeilBoks(melding: feil, knapp: T("Prøv igjen", "Try again")) { Task { await hent() } }
                } else {
                    AdminHenter(tekst: T("Henter …", "Loading…"))
                }
            }
            .padding(.leading, 16).padding(.trailing, 21).padding(.top, 4).padding(.bottom, 40)
        }
        .task { if alle == nil { await hent() } }
    }

    private func hent() async {
        feil = ""
        // Forslagene ligger foreløpig bare på nettsidens server (ikke hos romverten)
        let d: [String: Any] = await Konto.delt.api("api/admin/forslag", lang: engelsk ? "en" : "no", base: RomKlient.base)
        if let f = AdminRegn.feil(d, engelsk: engelsk) { alle = nil; feil = f; return }
        alle = (AdminRegn.liste(d["utbedre"]) + AdminRegn.liste(d["forslag"]) + AdminRegn.liste(d["meldt"])).compactMap { AdminForslagRad($0) }
            .sorted { $0.nr > $1.nr }
    }

    private func antall(_ l: [AdminForslagRad], _ id: String) -> Int {
        var n: Int = 0
        for f in l where f.passer(id) { n += 1 }
        return n
    }

    private func tellere(_ l: [AdminForslagRad]) -> some View {
        HStack(alignment: .top, spacing: 10) {
            teller(antall(l, "ny"), T("nye", "new"), Tema.gul)
            teller(antall(l, "ferdig"), T("ferdig", "done"), Tema.mint)
            teller(antall(l, "avvist"), T("avvist", "rejected"), Color.white)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func teller(_ n: Int, _ tekst: String, _ farge: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(AdminRegn.vis(n)).font(.archivo(30, vekt: 900)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
            Text(tekst).font(.archivo(13, vekt: 800)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 14).fill(farge))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 2.5))
        .background(RoundedRectangle(cornerRadius: 14).fill(Tema.morkBlekk).offset(x: 3, y: 3))
    }

    private func filterRad(_ l: [AdminForslagRad]) -> some View {
        let valg: [(id: String, navn: String)] = filtre
        return FlytLayout(spacing: 8) {
            ForEach(valg.indices, id: \.self) { i in
                Button {
                    Haptikk.valg()
                    filter = valg[i].id
                } label: {
                    AdminPille(tekst: "\(valg[i].navn) · \(antall(l, valg[i].id))", valgt: filter == valg[i].id)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("admin-filter-\(valg[i].id)")
            }
        }
    }

    @ViewBuilder private func listen(_ vis: [AdminForslagRad]) -> some View {
        if vis.isEmpty {
            AdminSmaa(filter == "ny" ? T("Innboksen er tom akkurat nå.", "The inbox is empty right now.") : filter == "feil" ? T("Ingen har meldt om noe galt.", "Nobody has reported anything wrong.") : T("Ingenting her ennå.", "Nothing here yet."))
        } else {
            ForEach(vis) { f in kort(f) }
        }
    }

    /// Ett forslag: merkelappene, selve kortet (eller navnet og reglene til en ny lek), hvem det er fra, og knappene
    private func kort(_ f: AdminForslagRad) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            merker(f)
            if f.type == "lek" {
                AdminTittel(f.navn)
                Text(f.regler).font(.archivo(15, vekt: 600)).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            } else if f.type == "feil" || f.type == "utbedre" {
                Text(f.tekst).font(.archivo(16, vekt: 700)).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                if f.harBilde { AdminBilde(nr: f.nr, engelsk: engelsk) }
            } else {
                Text(f.tekst).font(.archivo(19, vekt: 800)).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Tema.gul))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Tema.morkBlekk, lineWidth: 2.5))
                    .rotationEffect(.degrees(-0.6))
            }
            fraLinje(f)
            knapper(f)
            if meldingNr == f.nr && !melding.isEmpty {
                Text(melding).font(.archivo(14, vekt: 800)).foregroundColor(AdminFarge.feil).fixedSize(horizontal: false, vertical: true)
            }
        }
        .adminKort()
    }

    private func merker(_ f: AdminForslagRad) -> some View {
        FlytLayout(spacing: 6) {
            if f.type == "lek" {
                AdminMerke(tekst: T("Ny lek", "New game"), farge: Tema.rosa)
                if !f.pl.isEmpty { AdminMerke(tekst: f.pl + T(" spillere", " players")) }
                if !f.utstyr.isEmpty { AdminMerke(tekst: T("Trenger: ", "Needs: ") + f.utstyr) }
            } else if f.type == "feil" || f.type == "utbedre" {
                AdminMerke(tekst: f.type == "feil" ? T("Noe galt?", "Something wrong?") : T("Min lapp", "My note"), farge: f.type == "feil" ? Tema.gul : Tema.rosa)
                if f.status == "onske" { AdminMerke(tekst: T("På ønskelista", "On the wish list"), farge: Tema.mint) }
                if f.status == "ordnet" { AdminMerke(tekst: T("Ordnet", "Sorted"), farge: Tema.mint) }
                ForEach(f.hvor, id: \.self) { h in AdminMerke(tekst: h) }
            } else {
                AdminMerke(tekst: T("Kort til lek", "Card for a game"), farge: Tema.blaa)
                if !f.lek.isEmpty { AdminMerke(tekst: f.lek) }
            }
        }
    }

    private func fraLinje(_ f: AdminForslagRad) -> some View {
        let hvem: Text = f.fra.isEmpty
            ? Text(T("Uten navn", "No name")).font(.archivo(14, vekt: 600))
            : Text(T("Fra ", "From ")).font(.archivo(14, vekt: 600)) + Text(f.fra).font(.archivo(14, vekt: 900))
        let siden: String = AdminRegn.siden(f.nar, engelsk: engelsk)
        let naar: Text = Text(siden.isEmpty ? "" : " · " + siden).font(.archivo(14, vekt: 600))
        return (hvem + naar).fixedSize(horizontal: false, vertical: true)
    }

    private func knapper(_ f: AdminForslagRad) -> some View {
        FlytLayout(spacing: 8) {
            if f.status != "ny" {
                Button { send("angre", f.nr) } label: { AdminKnappTekst(tekst: T("Flytt tilbake til nye", "Move back to new")) }
                    .buttonStyle(.plain).accessibilityIdentifier("admin-angre-\(f.nr)")
            } else if f.type == "feil" || f.type == "utbedre" {
                Button { send("onske", f.nr) } label: { AdminKnappTekst(tekst: T("Til ønskelista", "To the wish list"), farge: Tema.gul) }
                    .buttonStyle(.plain).accessibilityIdentifier("admin-onske-\(f.nr)")
                Button { send("ordnet", f.nr) } label: { AdminKnappTekst(tekst: T("Ordnet", "Sorted"), farge: Tema.mint, skygge: true) }
                    .buttonStyle(.plain).accessibilityIdentifier("admin-ordnet-\(f.nr)")
            } else {
                Button { send("avvis", f.nr) } label: { AdminKnappTekst(tekst: T("Avvis", "Reject")) }
                    .buttonStyle(.plain).accessibilityIdentifier("admin-avvis-\(f.nr)")
                Button { send("onske", f.nr) } label: { AdminKnappTekst(tekst: T("Til ønskelista", "To the wish list"), farge: Tema.gul) }
                    .buttonStyle(.plain).accessibilityIdentifier("admin-onske-\(f.nr)")
                if f.type == "kort" {
                    Button { rett(f) } label: { AdminKnappTekst(tekst: T("Rett på teksten", "Edit the text")) }
                        .buttonStyle(.plain).accessibilityIdentifier("admin-rett-\(f.nr)")
                }
                Button { send("ta-med", f.nr) } label: { AdminKnappTekst(tekst: T("Ta med", "Accept"), farge: Tema.mint, skygge: true) }
                    .buttonStyle(.plain).accessibilityIdentifier("admin-ta-med-\(f.nr)")
            }
        }
        .disabled(sender == f.nr)
        .opacity(sender == f.nr ? 0.5 : 1)
    }

    /// Rett på teksten: iPhonens egen skrivedialog (den lekene bruker), med kortets tekst ferdig utfylt
    private func rett(_ f: AdminForslagRad) {
        let felt = SkriveDialog.Felt(navn: "tekst", plass: T("Teksten på kortet", "The text on the card"), maks: 300, verdi: f.tekst)
        let nr: Int = f.nr
        let gammel: String = f.tekst
        SkriveDialog.vis(tittel: T("Rett på teksten", "Edit the text"), felter: [felt], knapp: T("Lagre teksten", "Save the text"), avbryt: T("Avbryt", "Cancel")) { svar in
            let ny: String = svar["tekst"] ?? ""
            if ny.isEmpty || ny == gammel { return }
            send("rett", nr, tekst: ny)
        }
    }

    private func send(_ handling: String, _ nr: Int, tekst: String? = nil) {
        guard sender == 0 else { return }
        sender = nr
        melding = ""
        var kropp: [String: Any] = ["handling": handling, "nr": nr]
        if let tekst { kropp["tekst"] = tekst }
        let sendes: [String: Any] = kropp
        Task {
            let d: [String: Any] = await Konto.delt.api("api/admin/forslag", post: sendes, lang: engelsk ? "en" : "no", base: RomKlient.base)
            sender = 0
            var oppdatert: AdminForslagRad? = nil
            if let raa = d["forslag"] as? [String: Any] { oppdatert = AdminForslagRad(raa) }
            guard AdminRegn.feil(d, engelsk: engelsk) == nil, let ny = oppdatert else {
                let m: String = d["melding"] as? String ?? ""
                melding = m.isEmpty ? T("Det gikk ikke. Prøv igjen.", "That didn't work. Try again.") : m
                meldingNr = nr
                Haptikk.melding(.error)
                return
            }
            alle = (alle ?? []).map { $0.nr == ny.nr ? ny : $0 }
            Haptikk.melding(.success)
        }
    }
}

// MARK: Admin – felles for Salg, Feillogg og Aksjer

private extension AdminRegn {
    /// Øre som hele kroner: «1 234 kr»
    static func kr(_ ore: Int, engelsk: Bool) -> String {
        let kroner: Int = rund(Double(ore) / 100)
        return vis(kroner) + (engelsk ? " NOK" : " kr")
    }

    /// Ja eller nei fra serveren (true/false, eller 1/0)
    static func sann(_ v: Any?) -> Bool {
        if let b = v as? Bool { return b }
        return tall(v) != 0
    }

    /// «12. des., 14:30» i norsk tid – «–» når tidspunktet mangler
    static func tidspunkt(_ s: String, engelsk: Bool) -> String {
        guard let d = dato(s) else { return "–" }
        let f = DateFormatter()
        f.locale = Locale(identifier: engelsk ? "en_GB" : "nb_NO")
        f.timeZone = TimeZone(identifier: "Europe/Oslo")
        f.dateFormat = engelsk ? "d MMM, HH:mm" : "d. MMM, HH:mm"
        return f.string(from: d)
    }

    /// «nå nettopp», «12 min siden», «3 t siden» – og tidspunktet når det er et døgn eller mer
    static func naar(_ s: String, engelsk: Bool) -> String {
        guard let d = dato(s) else { return "" }
        let sek: Double = Date().timeIntervalSince(d)
        if sek < 90 { return engelsk ? "just now" : "nå nettopp" }
        if sek < 3600 {
            let m: Int = rund(sek / 60)
            return engelsk ? "\(m) min ago" : "\(m) min siden"
        }
        if sek < 86400 {
            let t: Int = rund(sek / 3600)
            return engelsk ? "\(t) h ago" : "\(t) t siden"
        }
        return tidspunkt(s, engelsk: engelsk)
    }

    /// «40 %» – «–» når det ikke er noe å dele på
    static func prosent(_ a: Int, _ b: Int) -> String {
        if b <= 0 { return "–" }
        return "\(rund(Double(a) / Double(b) * 100)) %"
    }
}

/// Feilen fra et trykk på en rad, vist under raden
private struct AdminFeilTekst: View {
    let tekst: String
    init(_ tekst: String) { self.tekst = tekst }
    var body: some View {
        Text(tekst).font(.archivo(14, vekt: 800)).foregroundColor(AdminFarge.feil).fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: Admin – Salg (omsetning, kjøp, refusjon og Vipps-oppsett – som src/pages/no/salg.astro var)

private struct AdminKjop: Identifiable {
    let ref: String
    let status: String
    let produkt: String
    let ore: Int
    let epost: String
    /// Når kjøpet ble fullført – eller startet, for dem som ikke er fullført
    let nar: String
    var id: String { ref }

    init?(_ d: [String: Any]) {
        let r: String = AdminRegn.tekst(d["ref"])
        if r.isEmpty { return nil }
        ref = r
        status = AdminRegn.tekst(d["status"])
        produkt = AdminRegn.tekst(d["produkt"])
        ore = AdminRegn.tall(d["belop_ore"])
        epost = AdminRegn.tekst(d["epost"])
        let ferdig: String = AdminRegn.tekst(d["fullfort"])
        nar = ferdig.isEmpty ? AdminRegn.tekst(d["laget"]) : ferdig
    }
}

private struct AdminSalg: View {
    let engelsk: Bool
    @State private var dager = 30
    @State private var data: [String: Any]? = nil
    @State private var feil = ""
    @State private var sok = ""
    /// Treffene fra søket – nil viser de siste kjøpene
    @State private var treff: [AdminKjop]? = nil
    @State private var sokFeil = ""
    /// Det som sendes akkurat nå («sok», «vipps:<handling>», «kjop:<ordre>») – knappene er av så lenge
    @State private var sender = ""
    @State private var vippsMelding = ""
    @State private var vippsGikk = true
    /// Feilen fra siste refusjon, vist på kjøpet det gjaldt
    @State private var kjopMelding = ""
    @State private var kjopRef = ""
    @State private var spoerRefunder = false
    @State private var refunderes: AdminKjop? = nil
    @State private var spoerFjern = false

    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }
    private var lang: String { engelsk ? "en" : "no" }

    private var refunderTittel: String {
        guard let k = refunderes else { return "" }
        let belop: String = AdminRegn.kr(k.ore, engelsk: engelsk)
        return engelsk ? "Refund \(belop) for \(k.ref)?" : "Refundere \(belop) for \(k.ref)?"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                AdminValg(valg: [(tekst: T("7 dager", "7 days"), verdi: 7), (tekst: T("30 dager", "30 days"), verdi: 30), (tekst: T("1 år", "1 year"), verdi: 365)], valgt: $dager)
                    .accessibilityIdentifier("admin-salg-periode")
                if let d = data {
                    fliser(d)
                    if let v = d["vipps"] as? [String: Any] { vipps(v) }
                    AdminSoyler(dager: perDag(d), engelsk: engelsk,
                                tittel: dager > 60 ? T("Omsetning per dag (siste 60)", "Revenue per day (last 60)") : T("Omsetning per dag", "Revenue per day"),
                                enhet: engelsk ? "NOK" : "kr",
                                tomt: T("Ingen salg i perioden", "No sales in the period"))
                    kjopKort(d)
                } else if !feil.isEmpty {
                    AdminFeilBoks(melding: feil, knapp: T("Prøv igjen", "Try again")) { Task { await hent() } }
                } else {
                    AdminHenter(tekst: T("Henter …", "Loading…"))
                }
            }
            .padding(.leading, 16).padding(.trailing, 21).padding(.top, 4).padding(.bottom, 40)
        }
        .scrollDismissesKeyboard(.interactively)
        .task(id: dager) { await hent() }
        .confirmationDialog(refunderTittel, isPresented: $spoerRefunder, titleVisibility: .visible) {
            Button(T("Refunder", "Refund"), role: .destructive) {
                if let k = refunderes { kjopHandling("refunder", k) }
            }
            Button(T("Avbryt", "Cancel"), role: .cancel) {}
        } message: {
            Text(T("Pengene sendes tilbake i Vipps, og Pluss-tiden fra kjøpet tas bort. Dette kan ikke angres.",
                   "The money is sent back in Vipps, and the Pluss time from the purchase is removed. This cannot be undone."))
        }
    }

    /// `stille` henter på nytt uten å tømme siden først (etter en handling)
    private func hent(stille: Bool = false) async {
        if !stille { data = nil }
        feil = ""
        // Salget ligger bare på nettsidens server (ikke hos romverten)
        let d: [String: Any] = await Konto.delt.api("api/admin/salg", lang: lang, sporring: ["dager": "\(dager)"], base: RomKlient.base)
        // Byttet periode mens vi ventet: det nye kallet tegner
        if Task.isCancelled { return }
        if let f = AdminRegn.feil(d, engelsk: engelsk) {
            data = nil
            feil = f
        } else {
            data = d
        }
    }

    // MARK: Tallene

    private func kjopTekst(_ v: Any?) -> String {
        let n: Int = AdminRegn.tall(v)
        return AdminRegn.vis(n) + (engelsk ? (n == 1 ? " purchase" : " purchases") : " kjøp")
    }

    private func flisListe(_ d: [String: Any]) -> [(farge: Color, merke: String, verdi: String, under: String)] {
        let iDag: [String: Any] = d["idag"] as? [String: Any] ?? [:]
        let p: [String: Any] = d["periode"] as? [String: Any] ?? [:]
        let totalt: [String: Any] = d["totalt"] as? [String: Any] ?? [:]
        let refundert: [String: Any] = d["refundert"] as? [String: Any] ?? [:]
        let kjopere: Int = AdminRegn.tall(d["kjopere"])
        let gratis: Int = AdminRegn.tall(d["gratis"])
        let andel: Int = gratis > 0 ? AdminRegn.rund(Double(kjopere) / Double(gratis) * 100) : 0
        let pass: String = AdminRegn.vis(AdminRegn.tall(p["kveld"])) + " / " + AdminRegn.vis(AdminRegn.tall(p["aar"]))
        let avGratis: String = engelsk ? "of \(AdminRegn.vis(gratis)) who tried for free have bought" : "av \(AdminRegn.vis(gratis)) som prøvde gratis, har kjøpt"
        var ut: [(farge: Color, merke: String, verdi: String, under: String)] = []
        ut.append((farge: Tema.gul, merke: T("I dag", "Today"), verdi: AdminRegn.kr(AdminRegn.tall(iDag["ore"]), engelsk: engelsk), under: kjopTekst(iDag["antall"])))
        ut.append((farge: Color.white, merke: T("I perioden", "In the period"), verdi: AdminRegn.kr(AdminRegn.tall(p["ore"]), engelsk: engelsk), under: kjopTekst(p["antall"])))
        ut.append((farge: Tema.blaa, merke: T("Kveldspass / årspass", "Night pass / year pass"), verdi: pass, under: T("solgt i perioden", "sold in the period")))
        ut.append((farge: Tema.rosa, merke: T("Totalt", "Total"), verdi: AdminRegn.kr(AdminRegn.tall(totalt["ore"]), engelsk: engelsk), under: kjopTekst(totalt["antall"])))
        ut.append((farge: Tema.mint, merke: T("Betalende kunder", "Paying customers"), verdi: AdminRegn.vis(kjopere), under: T("til sammen", "in total")))
        ut.append((farge: Color.white, merke: T("Har kjøpt", "Have bought"), verdi: "\(andel) %", under: avGratis))
        if AdminRegn.tall(refundert["antall"]) > 0 {
            ut.append((farge: Color.white, merke: T("Refundert", "Refunded"), verdi: AdminRegn.kr(AdminRegn.tall(refundert["ore"]), engelsk: engelsk), under: T("i perioden", "in the period")))
        }
        ut.append((farge: Color.white, merke: T("Avbrutt i Vipps", "Cancelled in Vipps"), verdi: AdminRegn.vis(AdminRegn.tall(d["avbrutt"])), under: T("i perioden", "in the period")))
        return ut
    }

    /// Flisene to og to – står den siste alene, får den hele bredden
    private func fliser(_ d: [String: Any]) -> some View {
        let alle: [(farge: Color, merke: String, verdi: String, under: String)] = flisListe(d)
        let rader: Int = (alle.count + 1) / 2
        return VStack(spacing: 16) {
            ForEach(0..<rader, id: \.self) { r in
                HStack(alignment: .top, spacing: 14) {
                    AdminFlis(farge: alle[r * 2].farge, merke: alle[r * 2].merke, verdi: alle[r * 2].verdi, under: alle[r * 2].under)
                    if r * 2 + 1 < alle.count {
                        AdminFlis(farge: alle[r * 2 + 1].farge, merke: alle[r * 2 + 1].merke, verdi: alle[r * 2 + 1].verdi, under: alle[r * 2 + 1].under)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Omsetning per dag i hele kroner, også dager uten salg – høyst de siste 60 dagene
    private func perDag(_ d: [String: Any]) -> [AdminDag] {
        var rader: [[String: Any]] = []
        for x in AdminRegn.liste(d["perDag"]) {
            let kroner: Int = AdminRegn.rund(Double(AdminRegn.tall(x["ore"])) / 100)
            let rad: [String: Any] = ["dag": AdminRegn.tekst(x["dag"]), "antall": NSNumber(value: kroner)]
            rader.append(rad)
        }
        return AdminRegn.dagListe(rader, dager: Swift.min(dager, 60), engelsk: engelsk)
    }

    // MARK: Vipps

    private func vipps(_ v: [String: Any]) -> some View {
        let w: [String: Any] = v["webhook"] as? [String: Any] ?? [:]
        let klar: Bool = AdminRegn.sann(v["klar"])
        let registrert: Bool = AdminRegn.sann(w["registrert"])
        let hosVipps: Bool = AdminRegn.sann(w["hosVipps"])
        let test: Bool = AdminRegn.tekst(v["miljo"]) == "test"
        return VStack(alignment: .leading, spacing: 14) {
            AdminTittel("Vipps")
            vippsRad(T("Nøkler", "Keys"), klar ? T("Lagt inn", "In place") : T("Mangler på serveren", "Missing on the server"), klar ? Tema.mint : Tema.oransje, "")
            vippsRad(T("Miljø", "Environment"), test ? T("Testmiljø", "Test environment") : T("Produksjon", "Production"), test ? Tema.gul : Tema.mint,
                     test ? T("VIPPS_TEST er på – ingen ekte penger.", "VIPPS_TEST is on – no real money.") : "")
            varselRad(klar: klar, registrert: registrert, hosVipps: hosVipps, url: AdminRegn.tekst(w["url"]))
            if klar { vippsKnapper(registrert) }
            if !vippsMelding.isEmpty {
                Text(vippsMelding).font(.archivo(14, vekt: 800)).foregroundColor(vippsGikk ? Tema.morkBlekk : AdminFarge.feil)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("admin-vipps-melding")
            }
        }
        .adminKort()
    }

    /// Varsel ved betaling: på, av, eller lagret hos oss uten at Vipps kjenner det
    private func varselRad(klar: Bool, registrert: Bool, hosVipps: Bool, url: String) -> some View {
        let navn: String = T("Varsel ved betaling", "Notification on payment")
        var merke: String = ""
        var farge: Color = Tema.oransje
        var smaa: String = "–"
        if klar && registrert && hosVipps {
            merke = T("På", "On")
            farge = Tema.mint
            smaa = url
        } else if klar && registrert {
            merke = T("Ikke hos Vipps", "Not at Vipps")
            smaa = T("Lagret hos oss, men ikke funnet hos Vipps.", "Saved with us, but not found at Vipps.")
        } else if klar {
            merke = T("Av", "Off")
            smaa = T("Uten varsel kan kjøpere som lukker Vipps før de kommer tilbake, måtte vente på den daglige oppryddingen.",
                     "Without the notification, buyers who close Vipps before they return may have to wait for the daily clean-up.")
        }
        return vippsRad(navn, merke, farge, smaa)
    }

    private func vippsRad(_ navn: String, _ merke: String, _ farge: Color, _ smaa: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            AdminEtikett(navn)
            if !merke.isEmpty { AdminMerke(tekst: merke, farge: farge) }
            if !smaa.isEmpty { AdminSmaa(smaa) }
        }
    }

    private func vippsKnapper(_ registrert: Bool) -> some View {
        FlytLayout(spacing: 8) {
            Button { vippsHandling("webhook-registrer") } label: {
                AdminKnappTekst(tekst: registrert ? T("Koble til på nytt", "Reconnect") : T("Skru på varsel", "Turn on notification"), farge: Tema.gul, skygge: true)
            }
            .buttonStyle(.plain).accessibilityIdentifier("admin-vipps-registrer")
            if registrert {
                Button { spoerFjern = true } label: { AdminKnappTekst(tekst: T("Skru av", "Turn off")) }
                    .buttonStyle(.plain).accessibilityIdentifier("admin-vipps-fjern")
            }
            Button { vippsHandling("rydd") } label: { AdminKnappTekst(tekst: T("Sjekk ventende nå", "Check pending now")) }
                .buttonStyle(.plain).accessibilityIdentifier("admin-vipps-rydd")
        }
        .disabled(!sender.isEmpty)
        .opacity(sender.hasPrefix("vipps:") ? 0.5 : 1)
        .confirmationDialog(T("Skru av varsel fra Vipps?", "Turn off the notification from Vipps?"), isPresented: $spoerFjern, titleVisibility: .visible) {
            Button(T("Skru av", "Turn off"), role: .destructive) { vippsHandling("webhook-fjern") }
            Button(T("Avbryt", "Cancel"), role: .cancel) {}
        }
    }

    private func vippsHandling(_ handling: String) {
        guard sender.isEmpty else { return }
        sender = "vipps:" + handling
        vippsMelding = T("Jobber …", "Working…")
        vippsGikk = true
        let kropp: [String: Any] = ["handling": handling]
        Task {
            let d: [String: Any] = await Konto.delt.api("api/admin/salg", post: kropp, lang: lang, base: RomKlient.base)
            sender = ""
            if let f = AdminRegn.feil(d, engelsk: engelsk) {
                vippsMelding = f
                vippsGikk = false
                Haptikk.melding(.error)
                return
            }
            if handling == "rydd" {
                let n: Int = AdminRegn.tall(d["fullfort"])
                if n > 0 {
                    vippsMelding = engelsk ? "\(n) payment(s) were completed." : "\(n) betaling(er) ble fullført."
                } else {
                    vippsMelding = T("Ingen ventende betalinger var godkjent i Vipps.", "No pending payments had been approved in Vipps.")
                }
            } else {
                vippsMelding = ""
            }
            Haptikk.melding(.success)
            await hent(stille: true)
        }
    }

    // MARK: Kjøpene

    private func kjopKort(_ d: [String: Any]) -> some View {
        let siste: [AdminKjop] = AdminRegn.liste(d["siste"]).compactMap { AdminKjop($0) }
        let vist: [AdminKjop] = treff ?? siste
        let tomt: String = treff == nil ? T("Ingen kjøp ennå.", "No purchases yet.") : T("Ingen treff.", "No matches.")
        return VStack(alignment: .leading, spacing: 12) {
            AdminTittel(T("Kjøp", "Purchases"))
            sokeRad
            if !sokFeil.isEmpty { AdminFeilTekst(sokFeil) }
            if vist.isEmpty { AdminSmaa(tomt) }
            ForEach(vist) { k in kjopLinje(k) }
            AdminSmaa(T("Refusjon sender pengene tilbake i Vipps og tar bort Pluss-tiden kjøpet ga. Kunden får pengene på kontoen etter noen dager.",
                        "A refund sends the money back in Vipps and removes the Pluss time the purchase gave. The customer gets the money in their account after a few days."))
        }
        .adminKort()
    }

    private var sokeRad: some View {
        HStack(spacing: 8) {
            TextField(T("E-post eller ordrenummer", "Email or order number"), text: $sok)
                .textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.search).onSubmit(finn)
                .adminFelt()
                .accessibilityIdentifier("admin-salg-sok")
            Button(action: finn) { AdminKnappTekst(tekst: T("Søk", "Search"), farge: Tema.gul, skygge: true) }
                .buttonStyle(.plain).disabled(sender == "sok").opacity(sender == "sok" ? 0.5 : 1)
                .accessibilityIdentifier("admin-salg-finn")
        }
    }

    private func statusMerke(_ s: String) -> (tekst: String, farge: Color) {
        switch s {
        case "fullfort": return (tekst: T("Betalt", "Paid"), farge: Tema.mint)
        case "startet": return (tekst: T("Venter", "Pending"), farge: Tema.gul)
        case "avbrutt": return (tekst: T("Avbrutt", "Cancelled"), farge: Color.white)
        case "refundert": return (tekst: T("Refundert", "Refunded"), farge: Tema.rosa)
        default: return (tekst: s, farge: Color.white)
        }
    }

    private func produktNavn(_ p: String) -> String {
        if p == "kveld" { return T("Kveldspass", "Night pass") }
        if p == "aar" { return T("Årspass", "Year pass") }
        return p
    }

    /// Ett kjøp: hva og beløp, status og når, kunden og ordrenummeret – og Refunder eller Sjekk
    private func kjopLinje(_ k: AdminKjop) -> some View {
        let st: (tekst: String, farge: Color) = statusMerke(k.status)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(produktNavn(k.produkt)).font(.archivo(15, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 8)
                Text(AdminRegn.kr(k.ore, engelsk: engelsk)).font(.archivo(15, vekt: 900)).monospacedDigit().lineLimit(1).fixedSize()
            }
            HStack(alignment: .center, spacing: 8) {
                AdminMerke(tekst: st.tekst, farge: st.farge).fixedSize()
                Text(AdminRegn.tidspunkt(k.nar, engelsk: engelsk)).font(.archivo(13, vekt: 700)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
            }
            Text(k.epost.isEmpty ? "–" : k.epost).font(.archivo(14, vekt: 700)).lineLimit(1).truncationMode(.middle)
                .textSelection(.enabled)
            Text(k.ref).font(.archivo(12, vekt: 600)).opacity(0.7).lineLimit(1).minimumScaleFactor(0.7)
                .textSelection(.enabled)
            kjopKnapp(k)
            if kjopRef == k.ref && !kjopMelding.isEmpty { AdminFeilTekst(kjopMelding) }
        }
        .adminLinje()
    }

    @ViewBuilder private func kjopKnapp(_ k: AdminKjop) -> some View {
        let nokkel: String = "kjop:" + k.ref
        if k.status == "fullfort" {
            Button { refunderes = k; spoerRefunder = true } label: {
                AdminKnappTekst(tekst: sender == nokkel ? T("Refunderer …", "Refunding…") : T("Refunder", "Refund"), farge: Color.white, liten: true)
            }
            .buttonStyle(.plain).disabled(!sender.isEmpty).opacity(sender == nokkel ? 0.5 : 1)
        } else if k.status == "startet" {
            Button { kjopHandling("sjekk", k) } label: {
                AdminKnappTekst(tekst: sender == nokkel ? T("Sjekker …", "Checking…") : T("Sjekk", "Check"), farge: Color.white, liten: true)
            }
            .buttonStyle(.plain).disabled(!sender.isEmpty).opacity(sender == nokkel ? 0.5 : 1)
        }
    }

    private func finn() {
        let q: String = sok.trimmingCharacters(in: .whitespacesAndNewlines)
        sokFeil = ""
        // Tomt søk viser de siste kjøpene igjen
        if q.isEmpty { treff = nil; return }
        guard sender.isEmpty else { return }
        sender = "sok"
        Task {
            let d: [String: Any] = await Konto.delt.api("api/admin/salg", lang: lang, sporring: ["sok": q], base: RomKlient.base)
            sender = ""
            if let f = AdminRegn.feil(d, engelsk: engelsk) { sokFeil = f; return }
            treff = AdminRegn.liste(d["treff"]).compactMap { AdminKjop($0) }
        }
    }

    /// «refunder» sender pengene tilbake, «sjekk» spør Vipps om en ventende betaling er godkjent
    private func kjopHandling(_ handling: String, _ k: AdminKjop) {
        guard sender.isEmpty else { return }
        sender = "kjop:" + k.ref
        kjopMelding = ""
        let ordre: String = k.ref
        let kropp: [String: Any] = ["handling": handling, "ref": ordre]
        Task {
            let d: [String: Any] = await Konto.delt.api("api/admin/salg", post: kropp, lang: lang, base: RomKlient.base)
            sender = ""
            if let f = AdminRegn.feil(d, engelsk: engelsk) {
                kjopMelding = f
                kjopRef = ordre
                Haptikk.melding(.error)
                return
            }
            Haptikk.melding(.success)
            // Som på nettsiden: lista hentes på nytt og viser de siste kjøpene
            treff = nil
            sok = ""
            await hent(stille: true)
        }
    }
}

// MARK: Admin – Feillogg (tekniske feil fra nettleserne, helt anonymt – som src/pages/no/feillogg.astro var)

private struct AdminFeilRad: Identifiable {
    let nokkel: String
    let melding: String
    let antall: Int
    let sist: String
    let forst: String
    let side: String
    let kontekst: String
    let nettleser: String
    let versjon: String
    let kilde: String
    let stakk: String
    var id: String { nokkel }

    init?(_ d: [String: Any]) {
        let n: String = AdminRegn.tekst(d["nokkel"])
        if n.isEmpty { return nil }
        nokkel = n
        melding = AdminRegn.tekst(d["melding"])
        antall = AdminRegn.tall(d["antall"])
        sist = AdminRegn.tekst(d["sist"])
        forst = AdminRegn.tekst(d["forst"])
        side = AdminRegn.tekst(d["side"])
        kontekst = AdminRegn.tekst(d["kontekst"])
        nettleser = AdminRegn.tekst(d["nettleser"])
        versjon = AdminRegn.tekst(d["versjon"])
        kilde = AdminRegn.tekst(d["kilde"])
        stakk = AdminRegn.tekst(d["stakk"])
    }
}

private struct AdminFeillogg: View {
    let engelsk: Bool
    @State private var dager = 30
    /// 0 = nyeste først, 1 = flest ganger først
    @State private var sorter = 0
    @State private var liste: [AdminFeilRad]? = nil
    @State private var feil = ""
    /// Feilen som fjernes akkurat nå – knappen på den er av så lenge
    @State private var sender = ""
    @State private var melding = ""
    @State private var meldingNokkel = ""
    /// Feilene der «Hele feilen» er slått ut
    @State private var apneStakk: Set<String> = []

    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }
    private var lang: String { engelsk ? "en" : "no" }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                AdminSmaa(T("Feil som har skjedd hos folk, sendt automatisk og anonymt: feilmeldingen, hvor i koden, hvilken side og grov nettlesertype. Ingen navn, romkoder eller innhold. Trykk «Fikset» når en feil er rettet – skjer den igjen, dukker den opp på nytt.",
                            "Errors that have happened for people, sent automatically and anonymously: the error message, where in the code, which page and rough browser type. No names, room codes or content. Tap “Fixed” when an error has been corrected – if it happens again, it shows up again."))
                AdminValg(valg: [(tekst: T("I dag", "Today"), verdi: 1), (tekst: T("7 dager", "7 days"), verdi: 7), (tekst: T("30 dager", "30 days"), verdi: 30), (tekst: T("90 dager", "90 days"), verdi: 90)], valgt: $dager)
                    .accessibilityIdentifier("admin-feil-periode")
                AdminValg(valg: [(tekst: T("Nyeste", "Newest"), verdi: 0), (tekst: T("Flest", "Most"), verdi: 1)], valgt: $sorter)
                    .accessibilityIdentifier("admin-feil-sorter")
                if let l = liste {
                    innhold(l)
                } else if !feil.isEmpty {
                    AdminFeilBoks(melding: feil, knapp: T("Prøv igjen", "Try again")) { Task { await hent() } }
                } else {
                    AdminHenter(tekst: T("Henter …", "Loading…"))
                }
            }
            .padding(.leading, 16).padding(.trailing, 21).padding(.top, 4).padding(.bottom, 40)
        }
        .task(id: dager) { await hent() }
    }

    private func hent() async {
        liste = nil
        feil = ""
        // Feilloggen ligger bare på nettsidens server (ikke hos romverten)
        let d: [String: Any] = await Konto.delt.api("api/admin/feillogg", lang: lang, sporring: ["dager": "\(dager)"], base: RomKlient.base)
        // Byttet periode mens vi ventet: det nye kallet tegner
        if Task.isCancelled { return }
        if let f = AdminRegn.feil(d, engelsk: engelsk) { feil = f; return }
        liste = AdminRegn.liste(d["liste"]).compactMap { AdminFeilRad($0) }
    }

    private func sortert(_ l: [AdminFeilRad]) -> [AdminFeilRad] {
        if sorter == 1 { return l.sorted { $0.antall > $1.antall } }
        return l.sorted { $0.sist > $1.sist }
    }

    private func oppsummert(_ l: [AdminFeilRad]) -> String {
        var sum: Int = 0
        for f in l { sum += f.antall }
        let ulike: String = engelsk ? (l.count == 1 ? "1 error" : "\(l.count) different errors") : (l.count == 1 ? "1 feil" : "\(l.count) ulike feil")
        let ganger: String = engelsk ? (sum == 1 ? "1 time in total" : "\(AdminRegn.vis(sum)) times in total") : (sum == 1 ? "1 gang totalt" : "\(AdminRegn.vis(sum)) ganger totalt")
        return ulike + " · " + ganger
    }

    @ViewBuilder private func innhold(_ l: [AdminFeilRad]) -> some View {
        if l.isEmpty {
            let tomt: String = dager == 1 ? T("Ingen feil i dag.", "No errors today.") : (engelsk ? "No errors in the last \(dager) days." : "Ingen feil de siste \(dager) dagene.")
            Text(tomt).font(.archivo(16, vekt: 800)).fixedSize(horizontal: false, vertical: true).adminKort(Tema.mint)
        } else {
            AdminSmaa(oppsummert(l))
            ForEach(sortert(l)) { f in kort(f) }
        }
    }

    /// Én feil: hvor mange ganger, meldingen, når, hvor den skjedde, hele feilen – og «Fikset»
    private func kort(_ f: AdminFeilRad) -> some View {
        let apen: Bool = apneStakk.contains(f.nokkel)
        return VStack(alignment: .leading, spacing: 12) {
            AdminMerke(tekst: AdminRegn.vis(f.antall) + " ×", farge: Tema.gul)
                .accessibilityLabel(engelsk ? "\(f.antall) times" : "\(f.antall) ganger")
            Text(f.melding).font(.archivo(17, vekt: 800)).fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            AdminSmaa(naarTekst(f))
            opplysninger(f)
            if !f.stakk.isEmpty {
                Button {
                    if apen { apneStakk.remove(f.nokkel) } else { apneStakk.insert(f.nokkel) }
                } label: {
                    AdminKnappTekst(tekst: apen ? T("Skjul hele feilen", "Hide the full error") : T("Hele feilen", "The full error"), liten: true)
                }
                .buttonStyle(.plain)
                if apen { stakk(f.stakk) }
            }
            Button { fjern(f) } label: { AdminKnappTekst(tekst: T("Fikset", "Fixed"), farge: Tema.mint, skygge: true) }
                .buttonStyle(.plain).disabled(sender == f.nokkel).opacity(sender == f.nokkel ? 0.5 : 1)
                .accessibilityIdentifier("admin-feil-fikset")
            if meldingNokkel == f.nokkel && !melding.isEmpty { AdminFeilTekst(melding) }
        }
        .adminKort()
    }

    private func naarTekst(_ f: AdminFeilRad) -> String {
        var ut: String = T("Sist ", "Last ") + AdminRegn.naar(f.sist, engelsk: engelsk)
        if f.antall > 1 { ut += T(" · først ", " · first ") + AdminRegn.naar(f.forst, engelsk: engelsk) }
        return ut
    }

    /// Side, lek, nettleser, versjon og hvor i koden – bare det som er fylt ut
    private func opplysninger(_ f: AdminFeilRad) -> some View {
        let alle: [(navn: String, verdi: String)] = [
            (navn: T("Side", "Page"), verdi: f.side),
            (navn: T("Lek", "Game"), verdi: f.kontekst),
            (navn: T("Nettleser", "Browser"), verdi: f.nettleser),
            (navn: T("Versjon", "Version"), verdi: f.versjon),
            (navn: T("Kode", "Code"), verdi: f.kilde)
        ]
        let vist: [(navn: String, verdi: String)] = alle.filter { !$0.verdi.isEmpty }
        return VStack(alignment: .leading, spacing: 8) {
            ForEach(vist.indices, id: \.self) { i in
                VStack(alignment: .leading, spacing: 2) {
                    Text(vist[i].navn.uppercased()).font(.archivo(10, vekt: 800)).kerning(0.5).opacity(0.7)
                    Text(vist[i].verdi).font(.archivo(14, vekt: 700)).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func stakk(_ tekst: String) -> some View {
        Text(tekst).font(.archivo(12, vekt: 600)).lineSpacing(2).lineLimit(60).fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(Tema.lys))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Tema.morkBlekk, lineWidth: 2))
    }

    private func fjern(_ f: AdminFeilRad) {
        guard sender.isEmpty else { return }
        let nokkel: String = f.nokkel
        sender = nokkel
        melding = ""
        let kropp: [String: Any] = ["fjern": nokkel]
        Task {
            let d: [String: Any] = await Konto.delt.api("api/admin/feillogg", post: kropp, lang: lang, base: RomKlient.base)
            sender = ""
            if let m = AdminRegn.feil(d, engelsk: engelsk) {
                melding = m
                meldingNokkel = nokkel
                Haptikk.melding(.error)
                return
            }
            liste = (liste ?? []).filter { $0.nokkel != nokkel }
            Haptikk.melding(.success)
        }
    }
}

// MARK: Admin – Aksjer (hvilke aksjer i Vorsbørsen blir kjøpt, og hvilke skjer – som src/pages/no/aksjer.astro var)

private struct AdminAksje: Identifiable {
    let id: String
    let q: String
    /// «Hvem»-aksje – ellers ja/nei
    let hvem: Bool
    let kat: String
    let vist: Int
    let kjop: Int
    let kjopere: Int
    let meldt: Int
    let avgjort: Int
    let skjedde: Int
    let vinnere: Int

    init(_ d: [String: Any]) {
        id = AdminRegn.tekst(d["nokkel"])
        q = AdminRegn.tekst(d["q"])
        hvem = AdminRegn.tekst(d["type"]) == "hvem"
        kat = AdminRegn.tekst(d["kat"])
        vist = AdminRegn.tall(d["vist"])
        kjop = AdminRegn.tall(d["kjop"])
        kjopere = AdminRegn.tall(d["kjopere"])
        meldt = AdminRegn.tall(d["meldt"])
        avgjort = AdminRegn.tall(d["avgjort"])
        skjedde = AdminRegn.tall(d["skjedde"])
        vinnere = AdminRegn.tall(d["vinnere"])
    }

    /// Hvor fristende aksjen er: kjøp per gang den er vist
    var kjopPerVisning: Double { Double(kjop) / Double(Swift.max(vist, 1)) }
    /// Andelen av de avgjorte som skjedde
    var treffAndel: Double { Double(skjedde) / Double(Swift.max(avgjort, 1)) }
    /// Vist minst fem ganger uten at noen har kjøpt
    var dod: Bool { vist >= 5 && kjop == 0 }
}

private struct AdminAksjeSum {
    var n: Int = 0
    var vist: Int = 0
    var kjop: Int = 0
    var avgjort: Int = 0
    var skjedde: Int = 0
}

/// En aksje folk har laget selv: bare teksten og hvor mange ganger den er brukt
private struct AdminEgenAksje: Identifiable {
    let id: Int
    let tekst: String
    let janei: Bool
    let antall: Int
    let sist: String
}

private struct AdminAksjer: View {
    let engelsk: Bool
    @State private var aksjer: [AdminAksje]? = nil
    @State private var kategorier: [(id: String, navn: String)] = []
    @State private var egne: [AdminEgenAksje] = []
    @State private var feil = ""
    /// «vist», «kjop», «treff» eller «dod»
    @State private var sorter = "vist"
    /// Kategorien som vises – tom er alle
    @State private var kat = ""

    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                AdminSmaa(T("Anonymt: bare hvor ofte hver aksje er vist, kjøpt, meldt og faktisk skjedde. Treff = andel av avgjorte aksjer som skjedde. Kjøp per visning viser hvor fristende aksjen er.",
                            "Anonymous: only how often each share has been shown, bought, reported and actually happened. Hit rate = the part of settled shares that happened. Purchases per showing tells how tempting the share is."))
                if let a = aksjer {
                    perKategori(a)
                    egneKort
                    valgKort
                    ForEach(utvalg(a)) { x in aksjeKort(x) }
                } else if !feil.isEmpty {
                    AdminFeilBoks(melding: feil, knapp: T("Prøv igjen", "Try again")) { Task { await hent() } }
                } else {
                    AdminHenter(tekst: T("Henter …", "Loading…"))
                }
            }
            .padding(.leading, 16).padding(.trailing, 21).padding(.top, 4).padding(.bottom, 40)
        }
        .task { if aksjer == nil { await hent() } }
    }

    private func hent() async {
        feil = ""
        // Aksjestatistikken ligger bare på nettsidens server (ikke hos romverten)
        let d: [String: Any] = await Konto.delt.api("api/admin/aksjer", lang: engelsk ? "en" : "no", base: RomKlient.base)
        if let f = AdminRegn.feil(d, engelsk: engelsk) { aksjer = nil; feil = f; return }
        var funnet: [(id: String, navn: String)] = []
        for k in AdminRegn.liste(d["kategorier"]) { funnet.append((id: AdminRegn.tekst(k["id"]), navn: AdminRegn.tekst(k["navn"]))) }
        var laget: [AdminEgenAksje] = []
        for e in AdminRegn.liste(d["egne"]) {
            laget.append(AdminEgenAksje(id: laget.count, tekst: AdminRegn.tekst(e["tekst"]), janei: AdminRegn.tekst(e["type"]) == "janei",
                                        antall: AdminRegn.tall(e["antall"]), sist: AdminRegn.tekst(e["sist"])))
        }
        kategorier = funnet
        egne = laget
        aksjer = AdminRegn.liste(d["aksjer"]).map { AdminAksje($0) }
    }

    private func katNavn(_ id: String) -> String {
        for k in kategorier where k.id == id { return k.navn }
        return id
    }

    /// «1,4» – kjøp per visning med én desimal
    private func desimal(_ x: Double) -> String {
        let s: String = String(format: "%.1f", x)
        return engelsk ? s : s.replacingOccurrences(of: ".", with: ",")
    }

    private func summer(_ a: [AdminAksje]) -> [String: AdminAksjeSum] {
        var ut: [String: AdminAksjeSum] = [:]
        for x in a {
            var s: AdminAksjeSum = ut[x.kat] ?? AdminAksjeSum()
            s.n += 1
            s.vist += x.vist
            s.kjop += x.kjop
            s.avgjort += x.avgjort
            s.skjedde += x.skjedde
            ut[x.kat] = s
        }
        return ut
    }

    /// Aksjene i den valgte kategorien, sortert slik det er valgt
    private func utvalg(_ a: [AdminAksje]) -> [AdminAksje] {
        let l: [AdminAksje] = kat.isEmpty ? a : a.filter { $0.kat == kat }
        switch sorter {
        case "kjop":
            return l.sorted { $0.kjopPerVisning > $1.kjopPerVisning }
        case "treff":
            return l.sorted { $0.treffAndel != $1.treffAndel ? $0.treffAndel > $1.treffAndel : $0.avgjort > $1.avgjort }
        case "dod":
            return l.sorted { $0.kjopPerVisning != $1.kjopPerVisning ? $0.kjopPerVisning < $1.kjopPerVisning : $0.vist > $1.vist }
        default:
            return l.sorted { $0.vist > $1.vist }
        }
    }

    // MARK: Per kategori

    private func perKategori(_ a: [AdminAksje]) -> some View {
        let sum: [String: AdminAksjeSum] = summer(a)
        return VStack(alignment: .leading, spacing: 0) {
            AdminTittel(T("Per kategori", "By category")).padding(.bottom, 4)
            ForEach(kategorier.indices, id: \.self) { i in
                kategoriRad(kategorier[i].navn, sum[kategorier[i].id] ?? AdminAksjeSum(), forste: i == 0)
            }
        }
        .adminKort()
    }

    private func kategoriRad(_ navn: String, _ s: AdminAksjeSum, forste: Bool) -> some View {
        let perVisning: String = s.vist > 0 ? desimal(Double(s.kjop) / Double(s.vist)) : "–"
        return VStack(alignment: .leading, spacing: 8) {
            Text(navn).font(.archivo(16, vekt: 800)).fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top, spacing: 10) {
                AdminRute(merke: T("Aksjer", "Shares"), verdi: AdminRegn.vis(s.n))
                AdminRute(merke: T("Vist", "Shown"), verdi: AdminRegn.vis(s.vist))
            }
            HStack(alignment: .top, spacing: 10) {
                AdminRute(merke: T("Kjøp per visning", "Purchases per showing"), verdi: perVisning)
                AdminRute(merke: T("Treff", "Hit rate"), verdi: AdminRegn.prosent(s.skjedde, s.avgjort))
            }
        }
        .padding(.vertical, 12)
        .overlay(alignment: .top) { Rectangle().fill(AdminFarge.linje).frame(height: forste ? 0 : 1.5) }
    }

    // MARK: Egne aksjer

    private var egneKort: some View {
        VStack(alignment: .leading, spacing: 0) {
            AdminTittel(T("Egne aksjer folk har laget", "Shares people have made themselves")).padding(.bottom, 8)
            if egne.isEmpty {
                AdminSmaa(T("Ingen ennå.", "None yet."))
            } else {
                AdminSmaa(T("Anonymt – bare teksten og hvor mange ganger den er brukt. De beste kan legges inn som faste aksjer.",
                            "Anonymous – only the text and how many times it has been used. The best ones can be added as regular shares."))
                    .padding(.bottom, 4)
                ForEach(egne) { e in egenRad(e) }
            }
        }
        .adminKort()
    }

    private func egenRad(_ e: AdminEgenAksje) -> some View {
        let type: String = e.janei ? T("Ja/nei", "Yes/no") : T("Hvem", "Who")
        var under: String = type + (engelsk ? " · used \(AdminRegn.vis(e.antall))" : " · brukt \(AdminRegn.vis(e.antall))")
        if let d = AdminRegn.dato(e.sist) { under += T(" · sist ", " · last ") + AdminRegn.kortDato(d, engelsk: engelsk) }
        let tekst: String = under
        return VStack(alignment: .leading, spacing: 3) {
            Text(e.tekst).font(.archivo(15, vekt: 700)).fixedSize(horizontal: false, vertical: true)
            Text(tekst).font(.archivo(13, vekt: 600)).opacity(0.75).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 9)
        .overlay(alignment: .top) { Rectangle().fill(AdminFarge.linje).frame(height: e.id > 0 ? 1.5 : 0) }
    }

    // MARK: Alle aksjene

    /// Overskriften over lista, med valg av kategori og sortering
    private var valgKort: some View {
        let sorteringer: [(id: String, navn: String)] = [
            (id: "vist", navn: T("Mest vist", "Most shown")), (id: "kjop", navn: T("Mest kjøpt", "Most bought")),
            (id: "treff", navn: T("Skjer oftest", "Happens most")), (id: "dod", navn: T("Minst brukt", "Least used"))
        ]
        return VStack(alignment: .leading, spacing: 12) {
            AdminTittel(T("Alle aksjene", "All the shares"))
            FlytLayout(spacing: 8) {
                katKnapp("", T("Alle", "All"))
                ForEach(kategorier.indices, id: \.self) { i in katKnapp(kategorier[i].id, kategorier[i].navn) }
            }
            AdminEtikett(T("Sorter", "Sort"))
            FlytLayout(spacing: 8) {
                ForEach(sorteringer.indices, id: \.self) { i in
                    Button {
                        Haptikk.valg()
                        sorter = sorteringer[i].id
                    } label: {
                        AdminPille(tekst: sorteringer[i].navn, valgt: sorter == sorteringer[i].id)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("admin-aksjer-sorter-\(sorteringer[i].id)")
                }
            }
        }
        .adminKort()
    }

    private func katKnapp(_ id: String, _ navn: String) -> some View {
        Button {
            Haptikk.valg()
            kat = id
        } label: {
            AdminPille(tekst: navn, valgt: kat == id)
        }
        .buttonStyle(.plain)
    }

    /// Én aksje: teksten, typen og kategorien, og de seks tallene
    private func aksjeKort(_ a: AdminAksje) -> some View {
        let skjedde: String = "\(AdminRegn.vis(a.skjedde)) / \(AdminRegn.vis(a.avgjort)) (\(AdminRegn.prosent(a.skjedde, a.avgjort)))"
        return VStack(alignment: .leading, spacing: 10) {
            Text(a.q).font(.archivo(16, vekt: 800)).fixedSize(horizontal: false, vertical: true)
            FlytLayout(spacing: 6) {
                AdminMerke(tekst: a.hvem ? T("Hvem", "Who") : T("Ja/nei", "Yes/no"), farge: Tema.blaa)
                AdminMerke(tekst: katNavn(a.kat), farge: Color.white)
                if a.dod { AdminMerke(tekst: T("Ingen kjøper", "Nobody buys"), farge: Tema.rosa) }
            }
            HStack(alignment: .top, spacing: 10) {
                AdminRute(merke: T("Vist", "Shown"), verdi: AdminRegn.vis(a.vist))
                AdminRute(merke: T("Kjøpere", "Buyers"), verdi: AdminRegn.vis(a.kjopere))
                AdminRute(merke: T("Kjøp", "Purchases"), verdi: AdminRegn.vis(a.kjop))
            }
            HStack(alignment: .top, spacing: 10) {
                AdminRute(merke: T("Meldt", "Reported"), verdi: AdminRegn.vis(a.meldt))
                AdminRute(merke: T("Skjedde", "Happened"), verdi: skjedde)
                AdminRute(merke: T("Vinnere", "Winners"), verdi: AdminRegn.vis(a.vinnere))
            }
        }
        .adminKort(a.dod ? AdminFarge.spor : Color.white, polstring: 14)
    }
}

// MARK: Admin – skjermbildet på en lapp

/// Skjermbildet fra «Trykk og utbedre», med ringen rundt det som ble trykket på. Hentes først når kortet vises.
private struct AdminBilde: View {
    let nr: Int
    let engelsk: Bool
    @State private var bilde: UIImage? = nil
    @State private var ferdig = false

    var body: some View {
        Group {
            if let bilde {
                Image(uiImage: bilde).resizable().scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 420)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Tema.morkBlekk, lineWidth: 2))
                    .accessibilityLabel(engelsk ? "Screenshot" : "Skjermbilde")
            } else if !ferdig {
                AdminHenter(tekst: engelsk ? "Loading the screenshot…" : "Henter skjermbildet …")
            }
        }
        .task {
            if ferdig { return }
            let d: [String: Any] = await Konto.delt.api("api/admin/bilde", lang: engelsk ? "en" : "no", sporring: ["nr": "\(nr)"], base: RomKlient.base)
            ferdig = true
            let url: String = d["bilde"] as? String ?? ""
            guard let komma = url.firstIndex(of: ","), let data = Data(base64Encoded: String(url[url.index(after: komma)...])) else { return }
            bilde = UIImage(data: data)
        }
    }
}

// MARK: Admin – Ønsker

/// Ett ønske på eierens ønskeliste
private struct AdminOnske: Identifiable {
    let nr: Int
    let tekst: String
    let steg: String
    let pri: String
    let hvor: String
    var id: Int { nr }

    init?(_ d: [String: Any]) {
        let n: Int = AdminRegn.tall(d["nr"])
        if n < 1 { return nil }
        nr = n
        tekst = AdminRegn.tekst(d["tekst"])
        steg = AdminRegn.tekst(d["steg"])
        pri = AdminRegn.tekst(d["pri"])
        hvor = AdminRegn.tekst(d["hvor"])
    }
}

/// Ønskelista: idé → planlagt → bygget → lagt ut. Den samme lista som eierbordet på PC-en viser.
private struct AdminOnsker: View {
    let engelsk: Bool
    @State private var alle: [AdminOnske]? = nil
    @State private var feil = ""
    @State private var sender = 0
    @State private var melding = ""
    @State private var fjern: AdminOnske? = nil

    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }
    private let stegene = ["ide", "planlagt", "bygget", "ute"]
    private func stegNavn(_ s: String) -> String {
        switch s {
        case "planlagt": return T("Planlagt", "Planned")
        case "bygget": return T("Bygget", "Built")
        case "ute": return T("Lagt ut", "Released")
        default: return T("Idé", "Idea")
        }
    }
    private func stegFarge(_ s: String) -> Color {
        switch s {
        case "planlagt": return Tema.blaa
        case "bygget": return Tema.gul
        case "ute": return Tema.mint
        default: return Color.white
        }
    }
    private func priNavn(_ p: String) -> String { p == "hoy" ? T("Høy", "High") : p == "lav" ? T("Lav", "Low") : T("Middels", "Medium") }
    private func priFarge(_ p: String) -> Color { p == "hoy" ? Tema.oransje : p == "lav" ? Tema.lys : Tema.gul }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                Button { nytt() } label: { AdminKnappTekst(tekst: T("+ Skriv ned et ønske", "+ Write down a wish"), farge: Tema.oransje, skygge: true) }
                    .buttonStyle(.plain).accessibilityIdentifier("admin-onske-nytt")
                if !melding.isEmpty {
                    Text(melding).font(.archivo(14, vekt: 800)).foregroundColor(AdminFarge.feil).fixedSize(horizontal: false, vertical: true)
                }
                if let l = alle {
                    if l.isEmpty { AdminSmaa(T("Ingen ønsker ennå. Skriv ned et, eller send noe hit fra innboksen.", "No wishes yet. Write one down, or send something here from the inbox.")) }
                    ForEach(stegene, id: \.self) { s in
                        let her: [AdminOnske] = l.filter { $0.steg == s }
                        if !her.isEmpty {
                            HStack {
                                Text(stegNavn(s).uppercased()).font(.archivo(15, vekt: 900))
                                Spacer()
                                Text("\(her.count)").font(.archivo(15, vekt: 900)).monospacedDigit()
                            }
                            .padding(.horizontal, 12).frame(minHeight: 40)
                            .background(RoundedRectangle(cornerRadius: 10).fill(stegFarge(s)))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Tema.morkBlekk, lineWidth: 2.5))
                            ForEach(her) { o in kort(o) }
                        }
                    }
                } else if !feil.isEmpty {
                    AdminFeilBoks(melding: feil, knapp: T("Prøv igjen", "Try again")) { Task { await hent() } }
                } else {
                    AdminHenter(tekst: T("Henter …", "Loading…"))
                }
            }
            .padding(.leading, 16).padding(.trailing, 21).padding(.top, 4).padding(.bottom, 40)
        }
        .task { if alle == nil { await hent() } }
        .confirmationDialog(T("Fjerne ønsket?", "Remove the wish?"), isPresented: Binding(get: { fjern != nil }, set: { if !$0 { fjern = nil } }), titleVisibility: .visible) {
            Button(T("Fjern", "Remove"), role: .destructive) { if let o = fjern { send(["handling": "slett", "nr": o.nr], nr: o.nr) } }
            Button(T("Avbryt", "Cancel"), role: .cancel) {}
        }
    }

    private func kort(_ o: AdminOnske) -> some View {
        let i: Int = stegene.firstIndex(of: o.steg) ?? 0
        return VStack(alignment: .leading, spacing: 10) {
            FlytLayout(spacing: 6) {
                Button { send(["handling": "endre", "nr": o.nr, "pri": o.pri == "hoy" ? "middels" : o.pri == "middels" ? "lav" : "hoy"], nr: o.nr) } label: {
                    AdminMerke(tekst: priNavn(o.pri), farge: priFarge(o.pri))
                }
                .buttonStyle(.plain).accessibilityLabel(T("Prioritet: ", "Priority: ") + priNavn(o.pri)).accessibilityHint(T("Trykk for å bytte", "Tap to change"))
                if !o.hvor.isEmpty { AdminMerke(tekst: o.hvor) }
            }
            Text(o.tekst).font(.archivo(16, vekt: 800)).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            FlytLayout(spacing: 8) {
                if i + 1 < stegene.count {
                    Button { send(["handling": "endre", "nr": o.nr, "steg": stegene[i + 1]], nr: o.nr) } label: {
                        AdminKnappTekst(tekst: "→ " + stegNavn(stegene[i + 1]), farge: stegFarge(stegene[i + 1]), skygge: true)
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("admin-onske-videre-\(o.nr)")
                }
                if i > 0 {
                    Button { send(["handling": "endre", "nr": o.nr, "steg": stegene[i - 1]], nr: o.nr) } label: { AdminKnappTekst(tekst: "← " + stegNavn(stegene[i - 1]), liten: true) }
                        .buttonStyle(.plain)
                }
                Button { rett(o) } label: { AdminKnappTekst(tekst: T("Rett", "Edit"), liten: true) }.buttonStyle(.plain)
                Button { fjern = o } label: { AdminKnappTekst(tekst: T("Fjern", "Remove"), liten: true) }.buttonStyle(.plain)
            }
            .disabled(sender == o.nr)
            .opacity(sender == o.nr ? 0.5 : 1)
        }
        .adminKort()
    }

    private func hent() async {
        feil = ""
        let d: [String: Any] = await Konto.delt.api("api/admin/onsker", lang: engelsk ? "en" : "no", base: RomKlient.base)
        if let f = AdminRegn.feil(d, engelsk: engelsk) { alle = nil; feil = f; return }
        alle = AdminRegn.liste(d["onsker"]).compactMap { AdminOnske($0) }
    }

    private func nytt() {
        let tekst = SkriveDialog.Felt(navn: "tekst", plass: T("Hva ønsker du deg?", "What do you wish for?"), maks: 300, verdi: "")
        let hvor = SkriveDialog.Felt(navn: "hvor", plass: T("Hvor i appen (valgfritt)", "Where in the app (optional)"), maks: 40, verdi: "")
        SkriveDialog.vis(tittel: T("Nytt ønske", "New wish"), felter: [tekst, hvor], knapp: T("Lagre", "Save"), avbryt: T("Avbryt", "Cancel")) { svar in
            let t: String = svar["tekst"] ?? ""
            if t.isEmpty { return }
            send(["handling": "ny", "tekst": t, "hvor": svar["hvor"] ?? ""], nr: -1)
        }
    }

    private func rett(_ o: AdminOnske) {
        let felt = SkriveDialog.Felt(navn: "tekst", plass: T("Ønsket", "The wish"), maks: 300, verdi: o.tekst)
        let nr: Int = o.nr
        SkriveDialog.vis(tittel: T("Rett ønsket", "Edit the wish"), felter: [felt], knapp: T("Lagre", "Save"), avbryt: T("Avbryt", "Cancel")) { svar in
            let t: String = svar["tekst"] ?? ""
            if t.isEmpty || t == o.tekst { return }
            send(["handling": "endre", "nr": nr, "tekst": t], nr: nr)
        }
    }

    private func send(_ kropp: [String: Any], nr: Int) {
        guard sender == 0 else { return }
        sender = nr
        melding = ""
        Haptikk.valg()
        Task {
            let d: [String: Any] = await Konto.delt.api("api/admin/onsker", post: kropp, lang: engelsk ? "en" : "no", base: RomKlient.base)
            sender = 0
            if AdminRegn.feil(d, engelsk: engelsk) != nil {
                let m: String = d["melding"] as? String ?? ""
                melding = m.isEmpty ? T("Det gikk ikke. Prøv igjen.", "That didn't work. Try again.") : m
                Haptikk.melding(.error)
                return
            }
            var l: [AdminOnske] = alle ?? []
            if kropp["handling"] as? String == "slett" { l.removeAll { $0.nr == nr } }
            else if let raa = d["onske"] as? [String: Any], let ny = AdminOnske(raa) {
                if let j = l.firstIndex(where: { $0.nr == ny.nr }) { l[j] = ny } else { l.append(ny) }
            }
            alle = l
            Haptikk.melding(.success)
        }
    }
}

// MARK: Admin – Rapporter

private struct AdminRapport: Identifiable {
    let id: Int
    let navn: String
    let gjest: Bool
    let grunn: String
    let tekst: String
    /// Det spilleren skrev der det skjedde. `den` er meldingen rapporten peker på.
    let meldinger: [(t: String, den: Bool)]
    let hvor: String
    let laget: String
    let ny: Bool
    let tiltak: String
    let ulike: Int
    let kontoLaget: String
    let tidligere: Int
    let pratAv: Bool
    let auto: Bool
    let stengt: Bool

    init?(_ d: [String: Any]) {
        guard let id = (d["id"] as? NSNumber)?.intValue else { return nil }
        self.id = id
        navn = d["navn"] as? String ?? ""
        gjest = (d["gjest"] as? NSNumber)?.boolValue ?? false
        grunn = d["grunn"] as? String ?? ""
        tekst = d["tekst"] as? String ?? ""
        meldinger = (d["meldinger"] as? [[String: Any]] ?? []).map { (t: $0["t"] as? String ?? "", den: ($0["den"] as? NSNumber)?.boolValue ?? false) }
        hvor = d["hvor"] as? String ?? ""
        laget = d["laget"] as? String ?? ""
        ny = (d["status"] as? String ?? "") == "ny"
        tiltak = d["tiltak"] as? String ?? ""
        ulike = (d["ulike"] as? NSNumber)?.intValue ?? 0
        kontoLaget = d["kontoLaget"] as? String ?? ""
        tidligere = (d["tidligere"] as? NSNumber)?.intValue ?? 0
        pratAv = (d["pratAv"] as? NSNumber)?.boolValue ?? false
        auto = (d["auto"] as? NSNumber)?.boolValue ?? false
        stengt = (d["stengt"] as? NSNumber)?.boolValue ?? false
    }
}

/// Det spillerne har sagt fra om. Eieren avgjør: ingen grunn, advarsel, prat av i sju dager eller stengt konto.
/// Kontoer vises med brukernavn – id-ene blir på serveren.
private struct AdminRapporter: View {
    let engelsk: Bool
    @State private var alle: [AdminRapport]? = nil
    @State private var feil = ""
    @State private var melding = ""
    @State private var sender = 0
    @State private var steng: AdminRapport? = nil
    @State private var visFerdige = false

    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }

    private func grunnNavn(_ g: String) -> String {
        switch g {
        case "prat": return T("Stygg eller truende prat", "Nasty or threatening chat")
        case "navn": return T("Støtende navn eller motto", "Offensive name or motto")
        case "juks": return T("Juks i bytte eller på markedet", "Cheating in a trade or on the market")
        default: return T("Noe annet", "Something else")
        }
    }
    private func tiltakNavn(_ t: String) -> String {
        switch t {
        case "advarsel": return T("Advarsel", "Warning")
        case "prat7": return T("Prat av i 7 dager", "Chat off for 7 days")
        case "steng": return T("Kontoen stengt", "Account closed")
        default: return T("Ingen grunn", "No reason")
        }
    }
    private func tid(_ iso: String, klokke: Bool) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var d: Date? = f.date(from: iso)
        if d == nil { f.formatOptions = [.withInternetDateTime]; d = f.date(from: iso) }
        guard let d else { return "" }
        let ut = DateFormatter()
        ut.locale = Locale(identifier: engelsk ? "en_GB" : "nb_NO")
        ut.dateFormat = klokke ? "d. MMM HH:mm" : "d. MMM yyyy"
        return ut.string(from: d)
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                if !melding.isEmpty {
                    Text(melding).font(.archivo(14, vekt: 800)).foregroundColor(AdminFarge.feil).fixedSize(horizontal: false, vertical: true)
                }
                if let l = alle {
                    let nye: [AdminRapport] = l.filter { $0.ny }
                    let ferdige: [AdminRapport] = l.filter { !$0.ny }
                    if nye.isEmpty { AdminSmaa(T("Ingen nye rapporter.", "No new reports.")) }
                    ForEach(nye) { r in kort(r) }
                    if !ferdige.isEmpty {
                        Button { visFerdige.toggle() } label: {
                            AdminPille(tekst: (visFerdige ? T("Skjul ferdige", "Hide handled") : T("Vis ferdige", "Show handled")) + " (\(ferdige.count))", valgt: visFerdige)
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("admin-rapport-ferdige")
                        if visFerdige { ForEach(ferdige) { r in kort(r) } }
                    }
                    AdminSmaa(T("Advarsel: spilleren får beskjeden «Noen har sagt fra om det du skrev. Hold en hyggelig tone, ellers kan praten bli skrudd av.» Tre ulike rapportører på ett døgn setter praten på pause til du har avgjort saken.",
                                "Warning: the player gets the message “Someone reported what you wrote. Keep it friendly, or your chat can be turned off.” Three different reporters within 24 hours pause the chat until you have decided."))
                } else if !feil.isEmpty {
                    AdminFeilBoks(melding: feil, knapp: T("Prøv igjen", "Try again")) { Task { await hent() } }
                } else {
                    AdminHenter(tekst: T("Henter …", "Loading…"))
                }
            }
            .padding(.leading, 16).padding(.trailing, 21).padding(.top, 4).padding(.bottom, 40)
        }
        .task { if alle == nil { await hent() } }
        .confirmationDialog(T("Stenge kontoen til ", "Close the account of ") + (steng?.navn ?? "") + "?", isPresented: Binding(get: { steng != nil }, set: { if !$0 { steng = nil } }), titleVisibility: .visible) {
            Button(T("Steng kontoen", "Close the account"), role: .destructive) { if let r = steng { avgjor(r, "steng") } }
            Button(T("Avbryt", "Cancel"), role: .cancel) {}
        } message: {
            Text(T("Spilleren blir logget ut og kommer ikke inn igjen.", "The player is logged out and can’t get back in."))
        }
    }

    private func kort(_ r: AdminRapport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(r.navn.isEmpty ? T("Uten navn", "No name") : r.navn).font(.archivo(20, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 6)
                Text(tid(r.laget, klokke: true)).font(.archivo(13, vekt: 700)).monospacedDigit()
            }
            FlytLayout(spacing: 6) {
                AdminMerke(tekst: grunnNavn(r.grunn), farge: Tema.gul)
                if r.ny && r.ulike > 1 { AdminMerke(tekst: T("Rapportert av \(r.ulike) ulike", "Reported by \(r.ulike) different"), farge: Tema.oransje) }
                if r.gjest { AdminMerke(tekst: T("Gjest uten konto", "Guest, no account")) }
                if r.stengt { AdminMerke(tekst: T("Stengt", "Closed"), farge: Tema.rosa) }
                else if r.auto { AdminMerke(tekst: T("Prat på pause", "Chat paused"), farge: Tema.rosa) }
                else if r.pratAv { AdminMerke(tekst: T("Prat av", "Chat off"), farge: Tema.rosa) }
            }
            if !r.meldinger.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(r.meldinger.suffix(8).enumerated()), id: \.offset) { _, m in
                        Text("«" + m.t + "»").font(.archivo(14, vekt: m.den ? 900 : 600)).fixedSize(horizontal: false, vertical: true)
                    }
                    if r.meldinger.count > 8 { AdminSmaa(T("… og \(r.meldinger.count - 8) eldre meldinger", "… and \(r.meldinger.count - 8) older messages")) }
                }
                .adminLinje()
            }
            if !r.tekst.isEmpty {
                AdminEtikett(T("Rapportøren skriver", "The reporter writes"))
                Text(r.tekst).font(.archivo(15, vekt: 700)).fixedSize(horizontal: false, vertical: true)
            }
            AdminSmaa([r.hvor.isEmpty ? "" : T("Hvor: ", "Where: ") + r.hvor,
                       r.kontoLaget.isEmpty ? "" : T("Konto fra ", "Account from ") + tid(r.kontoLaget, klokke: false),
                       r.gjest ? "" : (r.tidligere == 0 ? T("ingen tidligere tiltak", "no earlier measures") : T("\(r.tidligere) tidligere tiltak", "\(r.tidligere) earlier measures"))]
                .filter { !$0.isEmpty }.joined(separator: " · "))
            if r.ny {
                FlytLayout(spacing: 8) {
                    knapp(r, "ingen", .white)
                    if !r.gjest {
                        knapp(r, "advarsel", Tema.gul)
                        knapp(r, "prat7", Tema.oransje)
                        Button { steng = r } label: { AdminKnappTekst(tekst: T("Steng kontoen", "Close the account"), farge: Tema.rosa, liten: true) }
                            .buttonStyle(.plain).disabled(sender != 0).accessibilityIdentifier("admin-rapport-steng-\(r.id)")
                    }
                }
            } else {
                AdminEtikett(T("Avgjort: ", "Decided: ") + tiltakNavn(r.tiltak))
            }
        }
        .adminKort()
        .opacity(sender == r.id ? 0.5 : 1)
    }

    private func knapp(_ r: AdminRapport, _ tiltak: String, _ farge: Color) -> some View {
        Button { avgjor(r, tiltak) } label: { AdminKnappTekst(tekst: tiltakNavn(tiltak), farge: farge, liten: true) }
            .buttonStyle(.plain).disabled(sender != 0).accessibilityIdentifier("admin-rapport-\(tiltak)-\(r.id)")
    }

    private func les(_ d: [String: Any]) {
        alle = (d["rapporter"] as? [[String: Any]] ?? []).compactMap { AdminRapport($0) }
    }

    @MainActor
    private func hent() async {
        feil = ""
        let d: [String: Any] = await Konto.delt.api("api/admin/rapporter", lang: engelsk ? "en" : "no")
        if d["feil"] != nil { feil = d["melding"] as? String ?? T("Fikk ikke hentet rapportene.", "Couldn’t load the reports."); return }
        les(d)
    }

    private func avgjor(_ r: AdminRapport, _ tiltak: String) {
        if sender != 0 { return }
        sender = r.id
        melding = ""
        Task { @MainActor in
            let d: [String: Any] = await Konto.delt.api("api/admin/rapporter", post: ["id": r.id, "tiltak": tiltak], lang: engelsk ? "en" : "no")
            sender = 0
            if d["feil"] != nil { melding = d["melding"] as? String ?? T("Det gikk ikke.", "That didn’t work."); Haptikk.melding(.error); return }
            Haptikk.melding(.success)
            les(d)
        }
    }
}
