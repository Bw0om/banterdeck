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
    /// «status» er HTTP-koden (0 = ingen kontakt).
    func api(_ sti: String, post body: [String: Any]? = nil, erPost: Bool = false, lang: String = "no", sporring: [String: String] = [:]) async -> [String: Any] {
        let en = lang == "en"
        var adresse: URL = RomKlient.sky.appendingPathComponent(sti)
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
        guard !token.isEmpty else { erAdmin = false; adminSpurtFor = ""; return }
        guard adminSpurtFor != token else { return }
        let t = token
        let d = await api("api/statistikk", sporring: ["sjekk": "1"])
        guard t == token, (d["status"] as? Int ?? 0) != 0 else { return }
        adminSpurtFor = t
        erAdmin = d["ok"] as? Bool ?? false
    }

    /// Adressen til adminsiden i nettleseren, ferdig innlogget (en egen innlogging, så appen forblir innlogget om du logger ut der)
    func adminLenke() async -> URL? {
        let d = await api("api/konto/adminlenke", erPost: true)
        return (d["lenke"] as? String).flatMap { URL(string: $0) }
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

/// «Admin» under profilen: bare eierens konto ser den. Åpner adminsiden (statistikk, hvem som har Pluss, gi Pluss, gavekoder) i nettleseren.
struct AdminKnapp: View {
    @State private var henter = false
    @State private var feil = false

    var body: some View {
        let konto = Konto.delt
        Group {
            if konto.erAdmin {
                Button {
                    guard !henter else { return }
                    henter = true; feil = false
                    Task {
                        let adresse = await konto.adminLenke()
                        henter = false
                        if let adresse { await UIApplication.shared.open(adresse) } else { feil = true }
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "wrench.and.screwdriver.fill").font(.system(size: 15, weight: .bold))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Admin").font(.archivo(17, vekt: 800))
                            Text(feil ? "Fikk ikke åpnet. Prøv igjen." : "Statistikk, Pluss og gavekoder").font(.archivo(13, vekt: 600)).opacity(0.65)
                        }
                        Spacer(minLength: 8)
                        if henter { ProgressView() } else { Image(systemName: "arrow.up.right").font(.system(size: 14, weight: .bold)).opacity(0.5) }
                    }
                    .padding(.horizontal, 16).frame(minHeight: 58)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Tema.lys))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 3))
                    .foregroundColor(Tema.morkBlekk)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("admin")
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
