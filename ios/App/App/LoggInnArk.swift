import SwiftUI
import UIKit
import AuthenticationServices
import CryptoKit

/// Kontoen som et iOS-ark: Logg inn med Apple. iOS gir id-tokenet, appen (Konto.swift) sender det til
/// romverten på Cloudflare, som sjekker det hos Apple og gir en innlogging. Første gang finnes det ikke noe brukernavn,
/// så arket spør om det før det lukker seg.
@MainActor
@Observable
final class KontoModell {
    /// inn/ny: Apple-knappen (begge åpner det samme – kontoen lages første gang). navn: velg brukernavn.
    enum Del: String, CaseIterable { case inn, ny, navn }
    var del: Del = .inn
    var brukernavn = ""
    var melding = ""
    var feil = false
    var travel = false
    var engelsk = false
    @ObservationIgnored var ferdig: (() -> Void)?
    /// Tilfeldig nonce for Apple-innloggingen: Apple får SHA-256 av den, romverten får den rå
    @ObservationIgnored private var appleNonce = ""

    func T(_ no: String, _ en: String) -> String { engelsk ? en : no }

    // MARK: Logg inn med Apple
    /// Settes på forespørselen til Apple: fornavnet (bare til forslag på brukernavn) og en hashet nonce
    func appleForespoersel(_ r: ASAuthorizationAppleIDRequest) {
        appleNonce = Self.tilfeldigNonce()
        r.requestedScopes = [.fullName]
        r.nonce = Self.sha256(appleNonce)
    }
    func appleSvar(_ res: Result<ASAuthorization, Error>) {
        switch res {
        case .failure(let e):
            // Lukket arket selv: ingen feilmelding
            if let a = e as? ASAuthorizationError, a.code == .canceled { return }
            si(T("Apple-innloggingen gikk ikke gjennom. Prøv igjen.", "Apple sign-in didn’t go through. Try again."), true)
        case .success(let a):
            guard let c = a.credential as? ASAuthorizationAppleIDCredential,
                  let data = c.identityToken, let token = String(data: data, encoding: .utf8), !token.isEmpty else {
                return si(T("Fikk ikke noe svar fra Apple. Prøv igjen.", "Got no answer from Apple. Try again."), true)
            }
            let fornavn = c.fullName?.givenName ?? ""
            feil = false; melding = ""
            let nonce = appleNonce, lang = engelsk ? "en" : "no"
            kjor({ await Konto.delt.apple(idToken: token, nonce: nonce, lang: lang) }) { [weak self] d in
                guard let self = self else { return }
                let navn = d["brukernavn"] as? String ?? ""
                Haptikk.melding(.success)
                if navn.isEmpty {
                    // Ny konto: velg brukernavn før arket lukkes. Forslag fra fornavnet, om Apple ga oss det.
                    self.brukernavn = Self.forslag(fornavn)
                    self.del = .navn
                } else { self.inne() }
            }
        }
    }

    // MARK: Brukernavn (første gang)
    func lagreBrukernavn() {
        guard !travel else { return }
        let n = brukernavn.trimmingCharacters(in: .whitespaces)
        guard Self.gyldigBrukernavn(n) else {
            return si(T("3–20 tegn: bokstaver, tall, punktum, strek.", "3–20 characters: letters, digits, dot, dash."), true)
        }
        feil = false; melding = ""
        let lang = engelsk ? "en" : "no"
        kjor({ await Konto.delt.settBrukernavn(n, lang: lang) }) { [weak self] _ in
            Haptikk.melding(.success)
            self?.inne()
        }
    }
    /// «Velg senere»: kontoen er laget, brukernavnet kan velges under Innstillinger
    func hoppOverNavn() { ferdig?() }

    static func gyldigBrukernavn(_ s: String) -> Bool {
        s.count >= 3 && s.count <= 20 && s.unicodeScalars.allSatisfy { ($0.isASCII && CharacterSet.alphanumerics.contains($0)) || $0 == "_" || $0 == "." || $0 == "-" }
    }
    /// Et forslag til brukernavn fra fornavnet: «Ola» → «ola», «Åse Marie» → «asemarie»
    static func forslag(_ fornavn: String) -> String {
        let flat = fornavn.lowercased().replacingOccurrences(of: "ø", with: "o").replacingOccurrences(of: "æ", with: "ae")
            .folding(options: .diacriticInsensitive, locale: nil)
        let s = String(String.UnicodeScalarView(flat.unicodeScalars.filter { $0.isASCII && CharacterSet.alphanumerics.contains($0) }))
        return s.count >= 3 ? String(s.prefix(20)) : ""
    }
    private static func tilfeldigNonce() -> String {
        let tegn = Array("0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ")
        var g = SystemRandomNumberGenerator()
        return String((0..<32).map { _ in tegn[Int.random(in: 0..<tegn.count, using: &g)] })
    }
    private static func sha256(_ s: String) -> String {
        SHA256.hash(data: Data(s.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private func inne() {
        si(T("Du er logget inn!", "You’re signed in!"), false)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.ferdig?() }
    }
    private func si(_ t: String, _ erFeil: Bool) {
        melding = t; feil = erFeil
        if erFeil { Haptikk.melding(.warning) }
    }

    /// Kjører et kall mot serveren (Konto.swift). `ok` får svaret når det gikk bra – feil blir en melding i arket.
    private func kjor(_ kall: @escaping () async -> [String: Any], _ ok: @escaping ([String: Any]) -> Void) {
        let galt = T("Noe gikk galt. Prøv igjen.", "Something went wrong. Try again.")
        travel = true
        Haptikk.trykk(.medium)
        Task {
            let d = await kall()
            travel = false
            if let f = d["feil"] as? String, !f.isEmpty { return si(d["melding"] as? String ?? galt, true) }
            guard d["ok"] as? Bool == true else { return si(galt, true) }
            ok(d)
        }
    }
}

struct LoggInnArk: View {
    @Bindable var m: KontoModell
    @Environment(\.colorScheme) private var modus
    @FocusState private var fokus: Bool

    var body: some View {
        VStack(spacing: 0) {
            Capsule().fill(blekk.opacity(0.25)).frame(width: 36, height: 5).padding(.top, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if m.del == .navn { navnSteg } else { appleSteg }
                    if !m.melding.isEmpty {
                        Text(m.melding).font(.archivo(15, vekt: 700)).foregroundColor(m.feil ? rust : blekk).transition(.opacity)
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 30)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(papir.ignoresSafeArea())
        .foregroundColor(blekk)
        .animation(.easeOut(duration: 0.18), value: m.melding)
        .animation(.easeOut(duration: 0.18), value: m.del)
    }

    // MARK: Logg inn med Apple – Apples egen knapp (kravet deres), i samme form som våre
    @ViewBuilder private var appleSteg: some View {
        Text(m.T("Kontoen din", "Your account")).font(.archivo(26, vekt: 900)).padding(.top, 10)
        Text(m.T("Med konto huskes figuren din, tingene du låser opp, og Pluss – på alle telefonene dine.",
                 "With an account your figure, the things you unlock and Plus follow you on every phone."))
            .font(.archivo(15, vekt: 500)).opacity(0.8)
        SignInWithAppleButton(.continue, onRequest: { m.appleForespoersel($0) }, onCompletion: { m.appleSvar($0) })
            .signInWithAppleButtonStyle(modus == .dark ? .white : .black)
            .frame(height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .opacity(m.travel ? 0.5 : 1)
            .disabled(m.travel)
            .padding(.top, 4)
            .accessibilityIdentifier("konto-apple")
        if m.travel { ProgressView().tint(blekk).frame(maxWidth: .infinity) }
        Text(m.T("Ingen passord å huske. Vi får ikke e-posten din om du velger å skjule den.",
                 "No password to remember. We don’t get your email if you choose to hide it."))
            .font(.archivo(13, vekt: 500)).opacity(0.6)
        // Vilkårene godtas ved å fortsette (Apples krav når spillerne selv skriver navn og prat). Lenkene åpner nettsiden.
        Text(.init(m.T("Ved å fortsette godtar du [vilkårene](https://www.mittvors.no/no/vilkar) og [personvernerklæringen](https://www.mittvors.no/no/privacy). Hatprat og trakassering tåles ikke, og kan stenge kontoen.",
                       "By continuing you accept the [terms](https://www.mittvors.no/terms) and the [privacy policy](https://www.mittvors.no/privacy). Hate speech and harassment aren’t tolerated and can close your account.")))
            .font(.archivo(13, vekt: 500)).tint(blekk).foregroundColor(blekk.opacity(0.6))
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("konto-vilkar")
    }

    // MARK: Første gang: velg brukernavn (det andre ser i rommet og på tavla)
    @ViewBuilder private var navnSteg: some View {
        Text(m.T("Du er inne!", "You’re in!")).font(.archivo(26, vekt: 900)).padding(.top, 10)
        Text(m.T("Velg et brukernavn – det er det de andre ser. Du kan endre det senere under Innstillinger.",
                 "Pick a username – that’s what the others see. You can change it later under Settings."))
            .font(.archivo(15, vekt: 500)).opacity(0.8)
        VStack(alignment: .leading, spacing: 6) {
            Text(m.T("Brukernavn", "Username")).font(.archivo(14, vekt: 800))
            TextField("", text: $m.brukernavn)
                .textContentType(.username).keyboardType(.asciiCapable).textInputAutocapitalization(.never).disableAutocorrection(true)
                .submitLabel(.done).focused($fokus)
                .onSubmit { m.lagreBrukernavn() }
                .font(.archivo(18, vekt: 600))
                .padding(.horizontal, 14).frame(height: 52)
                .background(RoundedRectangle(cornerRadius: 12).fill(Tema.kort))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(blekk, lineWidth: 2.5))
                .accessibilityIdentifier("konto-brukernavn")
        }
        .onAppear { fokus = true }
        Text(m.T("3–20 tegn: bokstaver, tall, punktum, strek.", "3–20 characters: letters, digits, dot, dash.")).font(.archivo(12, vekt: 500)).opacity(0.6)
        Button(action: m.lagreBrukernavn) {
            ZStack {
                Text(m.T("Lagre", "Save").uppercased()).font(.archivo(18, vekt: 900)).opacity(m.travel ? 0 : 1)
                if m.travel { ProgressView().tint(morkBlekk) }
            }
            .frame(maxWidth: .infinity).frame(height: 56).foregroundColor(morkBlekk)
            .background(ZStack {
                RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4)
                RoundedRectangle(cornerRadius: 14).fill(gul)
                RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3)
            })
        }.buttonStyle(.plain).disabled(m.travel).padding(.top, 4)
        Button(action: m.hoppOverNavn) { Text(m.T("Velg senere", "Choose later")).font(.archivo(14, vekt: 700)).underline() }
            .buttonStyle(.plain).opacity(0.75).disabled(m.travel)
    }
}
