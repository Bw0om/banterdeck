import SwiftUI
import UIKit
import WebKit

/// Leker-fanen native: alle drikkelekene med søk og filter. Lista ligger i appen (LekeData: Leker/leker.json med bildene som PNG),
/// og et trykk på en lek åpner den native lekesiden over lista – pila tilbake eller et drag fra venstre kant henter lista igjen.
/// Alderssjekken er en iPhone-dialog her, én gang; svaret og «alkoholfri» huskes på telefonen (LekeData) og speiles til nettsiden.
/// Mangler fila i app-pakken, kommer lista fra nettsiden som før (mv-skjerm «leker»).
struct LekeKort: Identifiable {
    let id: String        // adressen til lekesiden
    let navn: String, niva: String, pl: String, gruppe: String, utstyr: String, q: String
    let fra: Int, til: Int   // antall spillere (ikke «min»/«maks» – de navnene kolliderer med Swift sine)
    let pluss: Bool
    var bilde: UIImage?
    /// Siste del av adressen (gris, over-eller-under): merkelappen simulatorsjekken trykker på (lek-gris)
    var slug: String { id.split(separator: "/").last.map(String.init) ?? id }
    /// Leken har en native lekeside i appen (LekeData) – ellers er siden nettsidens
    let egenSide: Bool
    init?(_ d: [String: Any]) {
        guard let href = d["href"] as? String, let navn = d["navn"] as? String else { return nil }
        id = href; self.navn = navn
        niva = d["niva"] as? String ?? "rom"
        pl = d["pl"] as? String ?? ""; gruppe = d["gruppe"] as? String ?? ""; utstyr = d["utstyr"] as? String ?? ""
        q = (d["q"] as? String ?? navn).lowercased()
        fra = d["min"] as? Int ?? 2; til = d["maks"] as? Int ?? 99
        pluss = d["pluss"] as? Bool ?? false
        egenSide = d["side"] as? Bool ?? false
        bilde = LekeData.bilde(d["bilde"] as? String) ?? FigurData.bilde(d["png"] as? String)
    }
}

@Observable
final class LekerModell {
    var leker: [LekeKort] = []
    var sok = ""
    var niva = "rom"     // rom (hovedsiden: lekene som spilles med rommet) eller regler. «Uten rom» er tatt ut (eier, 12. des 2026)
    var pl = 0           // 0, 2, 4, 6
    var bareGratis = false
    var alkfri = false
    var alderOk = true
    var tekst: [String: String] = [:]
    var engelsk = false
    /// Kortene glir inn første gang lista er på plass (settes her, i modellen – ikke i visningens onAppear, som kunne komme før lista)
    var inne = false
    @ObservationIgnored weak var nett: WKWebView?
    @ObservationIgnored var handling: ((String) -> Void)?
    /// Lista er appens egen (LekeData), på dette språket – «» = lista kommer fra nettsiden
    @ObservationIgnored private(set) var egen = ""

    func t(_ k: String) -> String { tekst[k] ?? k }

    /// Lista fra appen selv: vises med en gang, uten å vente på nettsiden. false = fila mangler i app-pakken.
    @discardableResult
    func lastEgen(lang: String) -> Bool {
        if egen == lang { return true }
        var d: [String: Any] = LekeData.liste(lang)
        guard let l = d["leker"] as? [[String: Any]], !l.isEmpty else { return false }
        d["alkfri"] = LekeData.alkfri
        egen = lang
        engelsk = lang == "en"
        sett(d)
        // Alderssjekken: har du svart ja på nettsiden før, sier den fra straks (speil) – vent et øyeblikk før dialogen, så den ikke blinker
        if !LekeData.alderOk {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in if !LekeData.alderOk { self?.alderOk = false } }
        }
        return true
    }

    /// Nettsiden sier hva den husker (la_age_ok, bd_alkoholfri). Første gang tar appen det med seg; etterpå er det appen som bestemmer, og nettsiden rettes.
    func speil(_ d: [String: Any]) {
        guard let nettAlder = d["alder"] as? Bool, let nettAlkfri = d["alkfri"] as? Bool else { return }
        // Siden svarer med en ny melding når den er rettet: ikke rett den samme siden om og om igjen om den ikke tar imot
        let kanRette: Bool = Date().timeIntervalSince(sistRettet) > 3
        if nettAlder && !LekeData.alderOk { LekeData.alderOk = true; alderOk = true }
        else if !nettAlder && !LekeData.alderOk { alderOk = false }
        else if !nettAlder && LekeData.alderOk && kanRette { sistRettet = Date(); js("alder") }
        if LekeData.alkfriValgt == nil { if nettAlkfri { LekeData.alkfri = true; alkfri = true } }
        else if nettAlkfri != LekeData.alkfri && kanRette { sistRettet = Date(); js("alkfri", LekeData.alkfri) }
    }
    @ObservationIgnored private var sistRettet = Date.distantPast

    func sett(_ d: [String: Any]) {
        tekst = d["tekst"] as? [String: String] ?? tekst
        alderOk = d["alder"] as? Bool ?? alderOk
        alkfri = d["alkfri"] as? Bool ?? alkfri
        let nye = (d["leker"] as? [[String: Any]] ?? []).compactMap(LekeKort.init)
        if !nye.isEmpty {
            // Bildene kommer gjerne i en melding etter lista: behold de vi har til de nye er på plass
            let gamle = Dictionary(leker.map { ($0.id, $0.bilde) }, uniquingKeysWith: { a, _ in a })
            leker = nye.map { l in var x = l; if x.bilde == nil { x.bilde = gamle[l.id] ?? nil }; return x }
            if !inne { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in self?.inne = true } }
        }
    }

    func passer(_ l: LekeKort) -> Bool {
        let q = sok.trimmingCharacters(in: .whitespaces).lowercased()
        if !q.isEmpty && !l.q.contains(q) { return false }
        // Søket leter i alle tre sidene; ellers vises bare den som er valgt
        if q.isEmpty && !niva.isEmpty && l.niva != niva { return false }
        if bareGratis && l.pluss { return false }
        switch pl {
        case 2: if !(l.fra <= 2 && l.til >= 2) { return false }
        case 4: if !(l.fra <= 5 && l.til >= 3) { return false }
        case 6: if !(l.til >= 6) { return false }
        default: break
        }
        return true
    }
    func liste(_ n: String) -> [LekeKort] { leker.filter { $0.niva == n && passer($0) } }

    private func js(_ kall: String, _ arg: Any? = nil) {
        var json = ""
        if let a = arg, let data = try? JSONSerialization.data(withJSONObject: [a]), let s = String(data: data, encoding: .utf8) { json = s + "[0]" }
        nett?.evaluateJavaScript("window.__mvLeker && window.__mvLeker.\(kall)(\(json))", completionHandler: nil)
    }
    func aapne(_ l: LekeKort) {
        Haptikk.valg()
        if egen.isEmpty { js("gaa", l.id) }
        else if l.egenSide { handling?("lek:" + l.slug) }
        else { handling?("nett:" + l.id) }   // leker med egen side på nettet (100 spørsmål, Nasjonal vorsprøve)
    }
    func settAlkfri(_ v: Bool) { Haptikk.valg(); LekeData.alkfri = v; js("alkfri", v) }
    func alderJa() { alderOk = true; LekeData.alderOk = true; js("alder") }
}

struct LekerSkjerm: View {
    @Bindable var m: LekerModell
    @FocusState private var sokFokus: Bool
    /// Kortene glir inn med fjær første gang lista vises (30 ms mellom hvert, de første tolv) – m.inne
    private let fjaer = Animation.spring(response: 0.42, dampingFraction: 0.86)

    private var kort: Color { Tema.kort }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18, pinnedViews: []) {
                Text(m.t("tittel").uppercased()).font(.archivo(40, vekt: 900)).padding(.top, 8).padding(.horizontal, 16)

                // Søket
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .bold)).opacity(0.5)
                    TextField(m.t("sok"), text: $m.sok).font(.archivo(17, vekt: 600)).disableAutocorrection(true).submitLabel(.search).focused($sokFokus)
                    if !m.sok.isEmpty { Button(action: { m.sok = "" }) { Image(systemName: "xmark.circle.fill").opacity(0.5) }.buttonStyle(.plain) }
                }
                .padding(.horizontal, 14).frame(height: 50)
                .background(RoundedRectangle(cornerRadius: 14).fill(kort))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(blekk, lineWidth: 2.5))
                .padding(.horizontal, 16)

                // De to sidene: lekene som spilles med rommet (hovedsiden) og reglene
                HStack(spacing: 8) {
                    side(m.engelsk ? "With the room" : "Med rommet", "rom")
                    side(m.engelsk ? "Rules" : "Regler", "regler")
                }
                .padding(.horizontal, 16)

                let alleRom = m.liste("rom"), app = m.liste("app"), regler = m.liste("regler")
                // Den første romleken står som et stort kort (ikke mens du søker)
                let helt: LekeKort? = m.sok.isEmpty ? alleRom.first : nil
                let rom: [LekeKort] = helt == nil ? alleRom : Array(alleRom.dropFirst())
                if alleRom.isEmpty && app.isEmpty && regler.isEmpty {
                    Text(m.t("ingen")).font(.archivo(16, vekt: 600)).opacity(0.7).padding(.horizontal, 16)
                }

                if let h = helt {
                    Button(action: { m.aapne(h) }) { heltKort(h) }.buttonStyle(TrykkStil3()).accessibilityIdentifier("lek-" + h.slug)
                        .padding(.horizontal, 16)
                }
                if !rom.isEmpty {
                    if helt == nil { seksjon(m.t("romH2"), m.t("romP")) }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach(Array(rom.enumerated()), id: \.element.id) { i, l in
                            Button(action: { m.aapne(l) }) { stortKort(l) }.buttonStyle(TrykkStil3()).accessibilityIdentifier("lek-" + l.slug)
                                .opacity(m.inne ? 1 : 0).offset(y: m.inne ? 0 : 12)
                                .animation(fjaer.delay(Double(min(i, 11)) * 0.03), value: m.inne)
                                .transition(.opacity.combined(with: .scale(scale: 0.97)))
                        }
                    }
                    .padding(.horizontal, 16)
                }

                if !app.isEmpty {
                    seksjon(m.t("appH2"), m.t("appP"))
                    VStack(spacing: 10) {
                        ForEach(app) { l in Button(action: { m.aapne(l) }) { rad(l) }.buttonStyle(TrykkStil3()).accessibilityIdentifier("lek-" + l.slug).transition(.opacity.combined(with: .scale(scale: 0.97))) }
                    }
                    .padding(.horizontal, 16)
                }

                if !regler.isEmpty {
                    seksjon(m.t("reglerH2"), m.t("reglerP"))
                    VStack(spacing: 0) {
                        ForEach(Array(regler.enumerated()), id: \.element.id) { i, l in
                            Button(action: { m.aapne(l) }) {
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(l.navn).font(.archivo(16, vekt: 800))
                                        Text([l.utstyr, l.pl].filter { !$0.isEmpty }.joined(separator: " · ")).font(.archivo(13, vekt: 600)).opacity(0.6).lineLimit(1)
                                    }
                                    Spacer(minLength: 8)
                                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).opacity(0.4)
                                }
                                .padding(.horizontal, 14).frame(minHeight: 52).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if i < regler.count - 1 { Rectangle().fill(blekk.opacity(0.12)).frame(height: 1).padding(.leading, 14) }
                        }
                    }
                    .background(RoundedRectangle(cornerRadius: 16).fill(kort))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(blekk.opacity(0.2), lineWidth: 1.5))
                    .padding(.horizontal, 16)
                }
            }
            .padding(.bottom, 110)   // plass til fanelinja
        }
        .background(papir.ignoresSafeArea())
        .foregroundColor(blekk)
        .scrollDismissesKeyboard(.interactively)
        // Filtrene: kortene som forsvinner og kommer, glir med fjær – ikke hopper
        .animation(fjaer, value: m.niva).animation(fjaer, value: m.sok)
        .alert(m.t("alderTittel"), isPresented: Binding(get: { !m.alderOk }, set: { _ in })) {
            Button(m.t("alderJa"), action: m.alderJa)
            Button(m.t("alderNei"), role: .cancel) { m.handling?("tilbake") }
        } message: { Text(m.t("alderTekst")) }
    }

    /// En av de to sidene øverst (Med rommet, Regler)
    private func side(_ tekst: String, _ niva: String) -> some View {
        let paa: Bool = m.niva == niva
        return Button(action: { Haptikk.valg(); m.niva = niva }) {
            Text(tekst.uppercased()).font(.archivo(13, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 6).frame(maxWidth: .infinity).frame(height: 46)
                .foregroundColor(paa ? morkBlekk : blekk)
                .background(RoundedRectangle(cornerRadius: 12).fill(paa ? gul : kort))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(paa ? morkBlekk : blekk.opacity(0.35), lineWidth: 2.5))
        }
        .buttonStyle(TrykkStil3()).accessibilityIdentifier("leker-side-" + niva)
    }

    private func seksjon(_ h2: String, _ p: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(h2).font(.archivo(22, vekt: 900))
            if !p.isEmpty { Text(p).font(.archivo(14, vekt: 600)).opacity(0.7) }
        }
        .padding(.horizontal, 16).padding(.top, 4)
    }

    /// Det store kortet øverst på «Med rommet»: bildet, navnet og knappen inn til leken
    private func heltKort(_ l: LekeKort) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                mint.opacity(0.35)
                if let b = l.bilde { Image(uiImage: b).resizable().scaledToFill() }
            }
            .frame(height: 150).clipped()
            Rectangle().fill(morkBlekk).frame(height: 3)
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(l.navn.uppercased()).font(.archivo(22, vekt: 900)).lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.leading)
                    Spacer(minLength: 4)
                    HStack(spacing: 3) { Image(systemName: "person.2").font(.system(size: 11, weight: .bold)); Text(l.pl).font(.archivo(12, vekt: 700)) }.opacity(0.7)
                    if l.pluss { merke(true) }
                }
                Text(m.t("romP")).font(.archivo(14, vekt: 500)).opacity(0.8).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Text((m.engelsk ? "See the game" : "Se leken").uppercased()).font(.archivo(15, vekt: 900))
                    .frame(maxWidth: .infinity).frame(height: 48).foregroundColor(morkBlekk)
                    .background(RoundedRectangle(cornerRadius: 12).fill(gul))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(morkBlekk, lineWidth: 3))
            }
            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundColor(blekk)
        .background(RoundedRectangle(cornerRadius: 16).fill(kort))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(blekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 16).fill(blekk).offset(x: 4, y: 4))
    }

    /// Kortene i «Spill fra hver sin telefon»: bildet, navnet, antall og Pluss/Gratis.
    /// Navnet har alltid plass til to linjer, så alle kortene i rutenettet blir like høye (kort og lange navn).
    private func stortKort(_ l: LekeKort) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                mint.opacity(0.35)
                if let b = l.bilde { Image(uiImage: b).resizable().scaledToFill() }
            }
            .frame(height: 92).clipped()
            VStack(alignment: .leading, spacing: 4) {
                Text(l.navn.uppercased()).font(.archivo(15, vekt: 900)).lineLimit(2, reservesSpace: true).minimumScaleFactor(0.8).multilineTextAlignment(.leading)
                HStack(spacing: 6) {
                    HStack(spacing: 3) { Image(systemName: "person.2").font(.system(size: 11, weight: .bold)); Text(l.pl).font(.archivo(12, vekt: 700)) }.opacity(0.7)
                    merke(l.pluss)
                }
            }
            .padding(10).frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundColor(blekk)
        .background(RoundedRectangle(cornerRadius: 14).fill(kort))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(blekk, lineWidth: 2.5))
        .background(RoundedRectangle(cornerRadius: 14).fill(blekk).offset(x: 4, y: 4))
    }

    /// Radene i «Telefonen er kortstokken»: lite bilde, navn, antall og gruppa
    private func rad(_ l: LekeKort) -> some View {
        HStack(spacing: 12) {
            ZStack {
                mint.opacity(0.35)
                if let b = l.bilde { Image(uiImage: b).resizable().scaledToFill() }
            }
            .frame(width: 72, height: 44).clipShape(RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 3) {
                Text(l.navn).font(.archivo(16, vekt: 800)).lineLimit(1)
                HStack(spacing: 8) {
                    HStack(spacing: 3) { Image(systemName: "person.2").font(.system(size: 11, weight: .bold)); Text(l.pl).font(.archivo(12, vekt: 700)) }.opacity(0.7)
                    if !l.gruppe.isEmpty { Text(l.gruppe).font(.archivo(12, vekt: 700)).opacity(0.6).lineLimit(1) }
                    if l.pluss { merke(true) }
                }
            }
            Spacer(minLength: 6)
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).opacity(0.4)
        }
        .padding(10).foregroundColor(blekk)
        .background(RoundedRectangle(cornerRadius: 14).fill(kort))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(blekk, lineWidth: 2.5))
        .background(RoundedRectangle(cornerRadius: 14).fill(blekk).offset(x: 3, y: 3))
    }

    private func merke(_ pluss: Bool) -> some View {
        Text(pluss ? "✦ " + m.t("pluss") : m.t("gratis")).font(.archivo(11, vekt: 900))
            .padding(.horizontal, 7).frame(height: 20)
            .foregroundColor(pluss ? morkBlekk : blekk)
            .background(Capsule().fill(pluss ? gul : Color.clear))
            .overlay(Capsule().stroke(pluss ? morkBlekk : blekk.opacity(0.4), lineWidth: 1.5))
    }
}

private struct TrykkStil3: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(x: configuration.isPressed ? 3 : 0, y: configuration.isPressed ? 3 : 0)
            .animation(.spring(response: 0.18, dampingFraction: 0.9), value: configuration.isPressed)
    }
}
