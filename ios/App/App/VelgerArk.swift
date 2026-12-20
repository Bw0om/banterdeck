import SwiftUI
import UIKit

/// Lekvelgeren i lobbyen som et ekte iOS-ark: anbefalte leker øverst, så alle lekene gruppert, ⓘ med regler, og Start.
/// Lista kommer fra nettsiden (window.__mvLobby.leker()), og valget går tilbake dit (window.__mvLobby.trykk) –
/// så uke-valg i Nyhetsrunden, kortreglene i Ring of Fire og Pluss-låsen virker som før.
struct Lek: Identifiable {
    let id: String, navn: String, om: String, g: String, lek: String, modus: String
    let laast: Bool, pluss: Bool, minst: Int, regler: [String]

    init?(_ d: [String: Any]) {
        guard let id = d["id"] as? String, let navn = d["navn"] as? String else { return nil }
        self.id = id; self.navn = navn
        self.om = d["om"] as? String ?? ""; self.g = d["g"] as? String ?? "start"; self.lek = d["lek"] as? String ?? id; self.modus = d["modus"] as? String ?? "*"
        self.laast = d["laast"] as? Bool ?? false; self.pluss = d["pluss"] as? Bool ?? false; self.minst = d["min"] as? Int ?? 0
        self.regler = d["regler"] as? [String] ?? []
    }
}

struct LekGruppe: Identifiable {
    let id = UUID()
    let navn: String
    let leker: [Lek]
}

@Observable
final class VelgerModell {
    let tittel: String, anbefaltNavn: String, senereNavn: String, startOrd: String, minstOrd: String, spillereOrd: String, plussTekst: String
    let anbefalt: [Lek], grupper: [LekGruppe], senere: [Lek]
    /// Engelsk rom («Se en runde» har sine egne tekster)
    let en: Bool
    @ObservationIgnored var velg: ((Lek) -> Void)?

    init(_ d: [String: Any]) {
        tittel = d["tittel"] as? String ?? "Velg lek"; anbefaltNavn = d["anbefaltNavn"] as? String ?? "Anbefalt nå"; senereNavn = d["senere"] as? String ?? "Når dere er flere"
        en = d["en"] as? Bool ?? (tittel == "Pick a game")
        startOrd = d["start"] as? String ?? "Start"; minstOrd = d["minst"] as? String ?? "Minst"; spillereOrd = d["spillereOrd"] as? String ?? "spillere"; plussTekst = d["plussTekst"] as? String ?? "Krever Pluss"
        var alle: [Lek] = [], grupperUt: [LekGruppe] = [], senereUt: [Lek] = []
        for g in d["grupper"] as? [[String: Any]] ?? [] {
            let leker = (g["leker"] as? [[String: Any]] ?? []).compactMap(Lek.init)
            alle += leker
            let naa = leker.filter { $0.minst == 0 }; senereUt += leker.filter { $0.minst > 0 }
            if !naa.isEmpty { grupperUt.append(LekGruppe(navn: g["navn"] as? String ?? "", leker: naa)) }
        }
        let ider = d["anbefalt"] as? [String] ?? []
        anbefalt = ider.compactMap { id in alle.first { $0.id == id && !$0.laast && $0.minst == 0 } }
        grupper = grupperUt; senere = senereUt
    }
}

struct VelgerArk: View {
    var m: VelgerModell
    @Environment(\.colorScheme) private var modus
    @State private var detalj: Lek? = nil   // ⓘ: leken som vises med regler

    var body: some View {
        NavigationView {
            List {
                if !m.anbefalt.isEmpty {
                    Section(header: etikett(m.anbefaltNavn)) { ForEach(m.anbefalt) { rad($0) } }
                }
                ForEach(m.grupper) { g in
                    Section(header: etikett(g.navn)) { ForEach(g.leker) { rad($0) } }
                }
                if !m.senere.isEmpty {
                    Section(header: etikett(m.senereNavn)) {
                        ForEach(m.senere) { l in
                            HStack(spacing: 12) {
                                LekSymbol(id: l.id, navn: l.navn).opacity(0.45)
                                Text(l.navn).font(.archivo(18, vekt: 800)).opacity(0.45)
                                Spacer()
                                Text("👥 \(m.minstOrd) \(l.minst)").font(.archivo(14, vekt: 600)).opacity(0.6)
                                info(l)
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden).background(papir)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .principal) { Text(m.tittel).font(.archivo(18, vekt: 900)) } }
            // Én skjult lenke for alle ⓘ-ene: trykk på ⓘ setter `detalj`, og lenka åpner seg
            .background(
                NavigationLink(destination: Group { if let l = detalj { LekDetalj(l: l, m: m, trykk: trykk) } },
                               isActive: Binding(get: { detalj != nil }, set: { if !$0 { detalj = nil } })) { EmptyView() }.hidden()
            )
        }
        .navigationViewStyle(.stack)
        .accentColor(rust)
    }

    private func etikett(_ t: String) -> some View { Text(t).font(.archivo(13, vekt: 800)).textCase(nil) }

    /// En lek i lista: symbolet, navnet og én kort linje om hva den går ut på – så du skjønner leken før du trykker
    private func rad(_ l: Lek) -> some View {
        HStack(spacing: 10) {
            Button(action: { trykk(l) }) {
                HStack(spacing: 12) {
                    LekSymbol(id: l.id, navn: l.navn)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(l.navn).font(.archivo(18, vekt: 800)).foregroundColor(.primary)
                            if l.pluss { Text(l.laast ? "🔒 Pluss" : "✨ Pluss").font(.archivo(12, vekt: 800)).padding(.horizontal, 7).padding(.vertical, 3).background(Capsule().fill(gul.opacity(l.laast ? 0.35 : 1))).foregroundColor(.black) }
                        }
                        // Én kort linje – hele forklaringen og runden står i ⓘ
                        if let k = LekSymbol.kort(l.id, en: m.en) {
                            Text(k).font(.archivo(13, vekt: 500)).foregroundColor(.secondary).lineLimit(1)
                        } else if !l.om.isEmpty {
                            Text(l.om).font(.archivo(13, vekt: 500)).foregroundColor(.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            info(l)
        }
    }

    /// ⓘ: hva leken går ut på, reglene, og Start
    private func info(_ l: Lek) -> some View {
        Button(action: { detalj = l }) {
            Image(systemName: "info.circle").font(.system(size: 21, weight: .semibold)).foregroundColor(rust)
                .frame(width: 36, height: 36).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func trykk(_ l: Lek) {
        Haptikk.trykk(.medium)
        m.velg?(l)
    }
}

/// Symbolet til en lek i festen (Leker/symbol-<id>.png fra scripts/lekesymboler.mjs): én enkel ting per lek,
/// og fargen sier hva slags lek det er. Brukes i lekvelgeren i lobbyen og i ark-lista. Uten symbol: forbokstaven på gult.
struct LekSymbol: View {
    let id: String, navn: String
    var storrelse: CGFloat = 44

    var body: some View {
        Group {
            if let b = LekeData.romSymbol(id) {
                Image(uiImage: b).resizable().interpolation(.high)
            } else {
                Text(String(navn.prefix(1))).font(.archivo(storrelse * 0.45, vekt: 900)).foregroundColor(morkBlekk)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(RoundedRectangle(cornerRadius: storrelse * 0.25).fill(gul))
                    .overlay(RoundedRectangle(cornerRadius: storrelse * 0.25).stroke(morkBlekk, lineWidth: 1.5))
            }
        }
        .frame(width: storrelse, height: storrelse)
        .accessibilityHidden(true)
    }

    /// Én kort linje om leken til lista (hele forklaringen står i ⓘ)
    static func kort(_ id: String, en: Bool) -> String? {
        guard let t = linjer[id] else { return nil }
        return en ? t.1 : t.0
    }
    private static let linjer: [String: (String, String)] = [
        "skal": ("Raskest til å trykke når det står SKÅL", "First to tap when it says CHEERS"),
        "overunder": ("Gjett om neste kort er høyere eller lavere", "Guess if the next card is higher or lower"),
        "gris": ("Fire like – og ta på nesa", "Four of a kind – touch your nose"),
        "nyhetsrunden": ("Spørsmål om ukas nyheter", "Questions about this week’s news"),
        "quiz": ("Svar i kategorien – og bli konge", "Answer the category – and be king"),
        "veddelopet": ("Vedd på en hest og se løpet", "Bet on a horse and watch the race"),
        "ring-of-fire": ("Trekk kort fra ringen rundt glasset", "Draw cards from the ring around the glass"),
        "dealer": ("Gjett kortet dealeren trekker", "Guess the card the dealer draws"),
        "forraeder": ("Lyver hen? Resten stemmer", "Lying or not? The rest vote"),
        "gjettaret": ("Hør sangen, gjett året", "Hear the song, guess the year"),
        "seksmin": ("Si artist og sang før klokka ringer", "Name the artist and song before the clock rings"),
        "powerhour": ("Én slurk hvert minutt", "One sip every minute"),
        "tjueen": ("Trill mot 21 – men ikke over", "Roll towards 21 – but not over"),
        "pekeleken": ("Pek på den kortet passer på", "Point at who the card fits"),
        "jeg-har-aldri": ("Har du gjort det? Drikk", "Done it? Drink"),
        "enten-eller": ("Velg side – mindretallet drikker", "Pick a side – the minority drinks"),
        "nodt-eller-sannhet": ("Gjør det, svar ærlig – eller drikk 3", "Do it, answer honestly – or drink 3"),
        "kategorier": ("Si noe før bomba smeller", "Say one before the bomb goes off"),
        "tanken-bak-sangen": ("Hvem valgte låta? Og hvorfor?", "Who picked the song? And why?"),
        "hvemskrev": ("Hvem skrev svaret? Feil gjett drikker", "Who wrote the answer? Wrong guess drinks"),
        "bloff": ("Dikt opp svar – finn det ekte", "Make up answers – find the real one"),
    ]
}

struct LekDetalj: View {
    let l: Lek
    var m: VelgerModell
    let trykk: (Lek) -> Void
    @Environment(\.colorScheme) private var modus
    private let blekk = Color(red: 0.086, green: 0.071, blue: 0.059)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(l.navn).font(.archivo(30, vekt: 900)).padding(.top, 6)
                if SeEnRunde.finnes(l.id) { SeEnRunde(lek: l.id, en: m.en).padding(.bottom, 4) }
                if !l.om.isEmpty { Text(l.om).font(.archivo(17, vekt: 500)).lineSpacing(3) }
                if !l.regler.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(l.regler.enumerated()), id: \.offset) { i, r in
                            HStack(alignment: .top, spacing: 10) {
                                Text("\(i + 1)").font(.archivo(15, vekt: 900)).frame(width: 22, height: 22).background(Circle().fill(gul)).foregroundColor(blekk)
                                Text(r).font(.archivo(16, vekt: 500)).lineSpacing(2)
                            }
                        }
                    }.padding(.top, 4)
                }
                if l.minst > 0 {
                    Text("👥 \(m.minstOrd) \(l.minst) \(m.spillereOrd)").font(.archivo(15, vekt: 700)).opacity(0.7)
                } else if l.laast {
                    Text("✨ \(m.plussTekst)").font(.archivo(15, vekt: 700)).opacity(0.7)
                }
                if l.minst == 0 {
                    Button(action: { trykk(l) }) {
                        Text("\(m.startOrd) \(l.navn)".uppercased()).font(.archivo(18, vekt: 900)).tracking(0.5)
                            .frame(maxWidth: .infinity).frame(height: 58).foregroundColor(blekk)
                            .background(ZStack {
                                RoundedRectangle(cornerRadius: 14).fill(Color.black).offset(x: 4, y: 4)
                                RoundedRectangle(cornerRadius: 14).fill(gul)
                                RoundedRectangle(cornerRadius: 14).stroke(blekk, lineWidth: 3)
                            })
                    }.padding(.top, 10)
                }
            }
            .padding(.horizontal, 20).padding(.bottom, 30)
        }
        .background(papir.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// «Se en runde» øverst i ⓘ-arket: leken spilt av de faste figurene fra kjernen (DEMOFOLK i scripts/etasje/dor.js),
/// i en løkke med stegene under og pause. Ingen video: figurene tegnes av den samme kjernen som i leiligheten.
/// Lekene får en runde to og to (Pekeleken og Kategorikongen, Skål-refleksen og Over eller under, Ring of Fire og Gjett året).
/// Med «Reduser bevegelse» står den stille på slutten.
struct SeEnRunde: View {
    let lek: String
    let en: Bool
    static func finnes(_ id: String) -> Bool { ["pekeleken", "quiz", "skal", "overunder", "ring-of-fire", "gjettaret", "dealer", "veddelopet", "tjueen", "gris", "nyhetsrunden", "forraeder", "powerhour", "jeg-har-aldri", "enten-eller", "nodt-eller-sannhet", "kategorier", "tanken-bak-sangen", "hvemskrev", "bloff"].contains(id) }
    /// Bildet som forklarer mest, der runden står stille med «Reduser bevegelse»
    private static func slutt(_ id: String) -> Int { id == "pekeleken" ? 5 : id == "gjettaret" || id == "nyhetsrunden" || id == "powerhour" || id == "jeg-har-aldri" || id == "hvemskrev" || id == "bloff" ? 3 : 4 }

    @State private var s: Int
    @State private var pause: Bool
    @State private var fig: [String: UIImage] = [:]
    /// Scenen tegnes i faste mål og skaleres til bredden
    private let B: CGFloat = 358, H: CGFloat = 232

    init(lek: String, en: Bool) {
        self.lek = lek; self.en = en
        let rolig: Bool = UIAccessibility.isReduceMotionEnabled
        _pause = State(initialValue: rolig)
        _s = State(initialValue: rolig ? Self.slutt(lek) : 0)
    }

    private func T(_ no: String, _ eng: String) -> String { en ? eng : no }
    /// Hvor lenge hvert bilde står (ms)
    private var varighet: [Int] {
        switch lek {
        case "pekeleken": return [2200, 650, 650, 650, 1900, 2600, 700]
        case "skal": return [1600, 1700, 1100, 1900, 2400, 600]
        case "overunder": return [1500, 1400, 1900, 1400, 2600, 600]
        case "ring-of-fire": return [1300, 1500, 2200, 1500, 2600, 600]
        case "gjettaret": return [1800, 2200, 2400, 2600, 600]
        case "dealer": return [1600, 1300, 1400, 1300, 2600, 600]
        case "veddelopet": return [1800, 1000, 1500, 1000, 2600, 600]
        case "tjueen": return [1500, 1300, 2200, 1500, 2600, 600]
        case "gris": return [1600, 1400, 1300, 1700, 2600, 600]
        case "nyhetsrunden": return [1800, 1600, 1300, 2600, 600]
        case "forraeder": return [1600, 1600, 2000, 1500, 2600, 600]
        case "powerhour": return [1600, 1500, 1500, 2400, 2000, 600]
        case "jeg-har-aldri": return [1900, 1700, 1700, 2600, 600]
        case "enten-eller": return [1700, 1700, 1600, 2400, 2600, 600]
        case "nodt-eller-sannhet": return [1600, 1500, 2000, 1700, 2600, 600]
        case "kategorier": return [1600, 1400, 1400, 1700, 2600, 600]
        case "tanken-bak-sangen": return [1700, 1800, 1700, 1900, 2600, 600]
        case "hvemskrev": return [1700, 2000, 1800, 2600, 600]
        case "bloff": return [1700, 2200, 1700, 2800, 600]
        default: return [1100, 1100, 2600, 1800, 2400, 2600, 600]
        }
    }
    private var stegNavn: [String] {
        switch lek {
        case "pekeleken": return [T("Les høyt", "Read aloud"), T("Alle peker", "Everyone points"), T("Flest drikker", "Most drinks")]
        case "skal": return [T("Vent", "Wait"), T("SKÅL!", "CHEERS!"), T("Treigest drikker", "Slowest drinks")]
        case "overunder": return [T("Gjett", "Guess"), T("Potten vokser", "Pot grows"), T("Feil drikker", "Wrong drinks")]
        case "ring-of-fire": return [T("Snurr", "Spin"), T("Dra ut kortet", "Pull the card"), T("Ringen ryker", "Ring breaks")]
        case "gjettaret": return [T("Lytt", "Listen"), T("Skriv svar", "Write answers"), T("Poeng og slurker", "Points & sips")]
        case "dealer": return [T("Gjett", "Guess"), T("Høyere eller lavere", "Higher or lower"), T("Bom drikker", "Miss drinks")]
        case "veddelopet": return [T("Vedd", "Bet"), T("Løpet går", "The race"), T("Vinneren deler ut", "Winner hands out")]
        case "tjueen": return [T("Trill", "Roll"), T("Akkurat 21", "Exactly 21"), T("Over 21 drikker", "Bust drinks")]
        case "gris": return [T("Send kort", "Pass cards"), T("Trykk på trynet", "Tap the snout"), T("GRIS = shot", "PIGS = shot")]
        case "nyhetsrunden": return [T("Spørsmålet", "The question"), T("Svar før tiden", "Answer in time"), T("Riktig deler ut", "Right hands out")]
        case "forraeder": return [T("Se kortet", "See the card"), T("Fortell", "Tell"), T("Sant eller løgn?", "True or lie?")]
        case "powerhour": return [T("Hvert minutt", "Every minute"), T("Skål og trykk", "Cheers & tap"), T("Rekka", "The streak")]
        case "jeg-har-aldri": return [T("Kortet", "The card"), T("Svar i hemmelighet", "Answer in secret"), T("De som har, drikker", "Those who have drink")]
        case "enten-eller": return [T("Velg side", "Pick a side"), T("Alene? Forsvar!", "Alone? Defend!"), T("Overtalt drikker", "Convinced drinks")]
        case "nodt-eller-sannhet": return [T("I stolen", "Hot seat"), T("Nødt eller sannhet", "Truth or dare"), T("Godkjent eller juks", "Approved or cheat")]
        case "kategorier": return [T("Si noe", "Say one"), T("Sagt før?", "Said before?"), T("Bomba smeller", "The bomb goes off")]
        case "tanken-bak-sangen": return [T("Legg inn låt", "Add a song"), T("Gjett hvem", "Guess who"), T("Historien", "The story")]
        case "hvemskrev": return [T("Svar anonymt", "Answer anonymously"), T("Gjett hvem", "Guess who"), T("Feil drikker", "Wrong drinks")]
        case "bloff": return [T("Dikt opp", "Make it up"), T("Hvilken er ekte?", "Which is real?"), T("Lurt drikker", "Fooled drinks")]
        default: return [T("Kategori", "Category"), T("Svar", "Answer"), T("Feil drikker", "Wrong drinks"), T("Konge", "King")]
        }
    }
    private var fase: Int {
        switch lek {
        case "pekeleken": return s <= 3 ? 0 : s == 4 ? 1 : 2
        case "skal": return s <= 1 ? 0 : s <= 3 ? 1 : 2
        case "overunder": return s == 2 ? 1 : s >= 4 ? 2 : 0
        case "ring-of-fire": return s <= 1 ? 0 : s <= 3 ? 1 : 2
        case "gjettaret": return min(s, 2)
        case "dealer": return s <= 1 ? 0 : s <= 3 ? 1 : 2
        case "veddelopet": return s == 0 ? 0 : s <= 3 ? 1 : 2
        case "tjueen": return s == 2 ? 1 : s >= 4 ? 2 : 0
        case "gris": return s <= 1 ? 0 : s == 2 ? 1 : 2
        case "nyhetsrunden": return s == 0 ? 0 : s <= 2 ? 1 : 2
        case "forraeder": return s <= 1 ? 0 : s == 2 ? 1 : 2
        case "powerhour": return s == 0 ? 0 : s <= 2 ? 1 : 2
        case "jeg-har-aldri": return s == 0 ? 0 : s <= 2 ? 1 : 2
        case "enten-eller": return s <= 1 ? 0 : s <= 3 ? 1 : 2
        case "nodt-eller-sannhet": return s == 0 ? 0 : s <= 2 ? 1 : 2
        case "kategorier": return s <= 2 ? 0 : s == 3 ? 1 : 2
        case "tanken-bak-sangen": return s == 0 ? 0 : s <= 3 ? 1 : 2
        case "hvemskrev", "bloff": return s == 0 ? 0 : s <= 2 ? 1 : 2
        default: return s <= 1 ? 0 : s <= 3 ? 1 : s == 4 ? 2 : 3
        }
    }
    /// Figurene og posisjonene: navn → (folk, retning, positur)
    private var trengs: [String: (String, Int, String)] {
        let pek = "{\"h\":-90}", oi = "{\"ut\":\"oi\"}", drikk = "{\"ting\":\"ol\",\"h\":-150}", glad = "{\"h\":-130}"   // armen opp; brattere enn -140 havner den bak kroppen
        switch lek {
        case "pekeleken":
            return ["ida": ("ida", 0, ""), "ida-pek": ("ida", 0, pek), "marius": ("marius", 0, ""), "marius-pek": ("marius", 0, pek),
                    "emil": ("emil", 1, ""), "emil-oi": ("emil", 1, oi), "emil-drikk": ("emil", 1, drikk), "sara": ("sara", 1, ""), "sara-pek": ("sara", 1, pek)]
        case "skal":
            return ["tobias": ("tobias", 0, ""), "tobias-oi": ("tobias", 0, oi), "tobias-pek": ("tobias", 0, pek), "mia": ("mia", 0, ""), "mia-pek": ("mia", 0, pek),
                    "mia-glad": ("mia", 0, glad), "aksel": ("aksel", 1, ""), "aksel-pek": ("aksel", 1, pek), "aksel-drikk": ("aksel", 1, drikk)]
        case "overunder":
            return ["live": ("live", 0, ""), "live-pek": ("live", 0, pek), "live-glad": ("live", 0, glad),
                    "jonas": ("jonas", 1, ""), "jonas-pek": ("jonas", 1, pek), "jonas-drikk": ("jonas", 1, drikk)]
        case "ring-of-fire":
            return ["emil": ("emil", 0, ""), "emil-pek": ("emil", 0, pek), "ida": ("ida", 1, ""), "ida-pek": ("ida", 1, pek), "ida-drikk": ("ida", 1, drikk)]
        case "gjettaret":
            return ["nora": ("nora", 0, ""), "nora-glad": ("nora", 0, glad), "nora-pek": ("nora", 0, pek), "marius": ("marius", 0, ""), "marius-drikk": ("marius", 0, drikk),
                    "sara": ("sara", 1, ""), "sara-oi": ("sara", 1, oi), "sara-drikk": ("sara", 1, drikk)]
        case "dealer":
            return ["live": ("live", 0, ""), "live-pek": ("live", 0, pek), "live-drikk": ("live", 0, drikk), "tobias": ("tobias", 1, ""), "tobias-pek": ("tobias", 1, pek)]
        case "veddelopet":
            return ["nora": ("nora", 0, ""), "nora-glad": ("nora", 0, glad), "jonas": ("jonas", 1, ""), "jonas-oi": ("jonas", 1, oi), "jonas-drikk": ("jonas", 1, drikk)]
        case "tjueen":
            return ["aksel": ("aksel", 0, ""), "aksel-pek": ("aksel", 0, pek), "aksel-glad": ("aksel", 0, glad),
                    "mia": ("mia", 1, ""), "mia-pek": ("mia", 1, pek), "mia-drikk": ("mia", 1, drikk)]
        case "gris":
            return ["nora": ("nora", 0, ""), "nora-pek": ("nora", 0, pek), "nora-glad": ("nora", 0, glad),
                    "sara": ("sara", 1, ""), "sara-oi": ("sara", 1, oi), "sara-drikk": ("sara", 1, drikk)]
        case "nyhetsrunden":
            return ["live": ("live", 0, ""), "live-glad": ("live", 0, glad), "marius": ("marius", 0, ""), "marius-oi": ("marius", 0, oi),
                    "marius-drikk": ("marius", 0, drikk), "emil": ("emil", 1, ""), "emil-glad": ("emil", 1, glad)]
        case "forraeder":
            return ["ida": ("ida", 0, ""), "ida-pek": ("ida", 0, pek), "ida-drikk": ("ida", 0, drikk), "sara": ("sara", 0, ""), "sara-oi": ("sara", 0, oi),
                    "sara-glad": ("sara", 0, glad), "jonas": ("jonas", 1, ""), "jonas-pek": ("jonas", 1, pek)]
        case "powerhour":
            return ["emil": ("emil", 0, ""), "emil-drikk": ("emil", 0, drikk), "emil-pek": ("emil", 0, pek), "mia": ("mia", 0, ""), "mia-drikk": ("mia", 0, drikk),
                    "mia-pek": ("mia", 0, pek), "aksel": ("aksel", 1, ""), "aksel-drikk": ("aksel", 1, drikk), "aksel-oi": ("aksel", 1, oi)]
        case "jeg-har-aldri":
            return ["nora": ("nora", 0, ""), "nora-drikk": ("nora", 0, drikk), "tobias": ("tobias", 0, ""), "tobias-glad": ("tobias", 0, glad),
                    "mia": ("mia", 1, ""), "mia-oi": ("mia", 1, oi), "mia-drikk": ("mia", 1, drikk)]
        case "tanken-bak-sangen":
            return ["ida": ("ida", 0, ""), "ida-glad": ("ida", 0, glad), "emil": ("emil", 0, ""), "emil-pek": ("emil", 0, pek), "emil-drikk": ("emil", 0, drikk),
                    "live": ("live", 1, ""), "live-pek": ("live", 1, pek), "live-glad": ("live", 1, glad)]
        case "hvemskrev":
            return ["tobias": ("tobias", 0, ""), "tobias-pek": ("tobias", 0, pek), "tobias-drikk": ("tobias", 0, drikk), "nora": ("nora", 0, ""), "nora-glad": ("nora", 0, glad),
                    "sara": ("sara", 1, ""), "sara-pek": ("sara", 1, pek), "sara-glad": ("sara", 1, glad)]
        case "bloff":
            return ["mia": ("mia", 0, ""), "mia-pek": ("mia", 0, pek), "mia-glad": ("mia", 0, glad), "marius": ("marius", 0, ""), "marius-pek": ("marius", 0, pek),
                    "marius-drikk": ("marius", 0, drikk), "live": ("live", 1, ""), "live-pek": ("live", 1, pek), "live-glad": ("live", 1, glad)]
        case "nodt-eller-sannhet":
            return ["emil": ("emil", 0, ""), "emil-pek": ("emil", 0, pek), "sara": ("sara", 0, ""), "sara-oi": ("sara", 0, oi), "sara-glad": ("sara", 0, glad),
                    "sara-drikk": ("sara", 0, drikk), "marius": ("marius", 1, ""), "marius-pek": ("marius", 1, pek)]
        case "kategorier":
            return ["nora": ("nora", 0, ""), "nora-pek": ("nora", 0, pek), "aksel": ("aksel", 0, ""), "aksel-pek": ("aksel", 0, pek), "aksel-glad": ("aksel", 0, glad),
                    "mia": ("mia", 1, ""), "mia-pek": ("mia", 1, pek), "mia-oi": ("mia", 1, oi), "mia-drikk": ("mia", 1, drikk)]
        case "enten-eller":
            return ["aksel": ("aksel", 0, ""), "aksel-glad": ("aksel", 0, glad), "live": ("live", 0, ""), "live-pek": ("live", 0, pek), "live-glad": ("live", 0, glad),
                    "jonas": ("jonas", 1, ""), "jonas-oi": ("jonas", 1, oi), "jonas-drikk": ("jonas", 1, drikk)]
        default:
            return ["nora": ("nora", 0, ""), "nora-glad": ("nora", 0, glad), "marius": ("marius", 0, ""), "marius-oi": ("marius", 0, oi),
                    "marius-drikk": ("marius", 0, drikk), "sara": ("sara", 1, ""), "sara-glad": ("sara", 1, glad)]
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { g in
                Group {
                    switch lek {
                    case "pekeleken": pekeleken
                    case "skal": skal
                    case "overunder": overunder
                    case "ring-of-fire": ringOfFire
                    case "gjettaret": gjettAaret
                    case "dealer": dealer
                    case "veddelopet": veddelopet
                    case "tjueen": tjueen
                    case "gris": gris
                    case "nyhetsrunden": nyhetsrunden
                    case "forraeder": forraeder
                    case "powerhour": powerhour
                    case "jeg-har-aldri": jegHarAldri
                    case "enten-eller": entenEller
                    case "nodt-eller-sannhet": nodtEllerSannhet
                    case "kategorier": kategorier
                    case "tanken-bak-sangen": latbekjennelsen
                    case "hvemskrev": ukjentAvsender
                    case "bloff": skrona
                    default: quiz
                    }
                }
                    .frame(width: B, height: H, alignment: .topLeading)
                    .scaleEffect(g.size.width / B, anchor: .topLeading)
            }
            .aspectRatio(B / H, contentMode: .fit)
            .clipped()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(T("Se en runde", "Watch a round") + ": " + stegNavn[fase])
            Rectangle().fill(morkBlekk).frame(height: 2.5)
            HStack(spacing: 6) {
                ForEach(Array(stegNavn.enumerated()), id: \.offset) { i, n in pille(i, n) }
                Spacer(minLength: 4)
                Button(action: { pause.toggle() }) {
                    Image(systemName: pause ? "play.fill" : "pause.fill").font(.system(size: 13, weight: .bold))
                        .frame(width: 36, height: 36).background(Circle().fill(Color.white)).overlay(Circle().stroke(morkBlekk, lineWidth: 2))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(pause ? T("Spill av", "Play") : T("Pause", "Pause"))
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
        }
        .foregroundColor(morkBlekk)
        .background(lys)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(morkBlekk, lineWidth: 2.5))
        .background(RoundedRectangle(cornerRadius: 18).fill(morkBlekk).offset(y: 4))
        .onAppear {
            if !fig.isEmpty { return }
            var ut: [String: UIImage] = [:]
            for (n, (navn, r, pose)) in trengs { if let b = EtasjeStyring.felles.motor.demo(navn, r: r, pose: pose) { ut[n] = b } }
            fig = ut
        }
        .task(id: pause) {
            if pause { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(varighet[s]) * 1_000_000)
                if Task.isCancelled || pause { return }
                withAnimation(.easeInOut(duration: 0.3)) { s = (s + 1) % varighet.count }
            }
        }
    }

    // MARK: Pekeleken: spørsmålet leses, 3-2-1, alle peker på Emil, Emil drikker 3
    private var pekeleken: some View {
        let peker: Bool = s == 4 || s == 5
        let telling: Bool = s >= 1 && s <= 3
        return ZStack(alignment: .topLeading) {
            Color(hex: "#FFC49B")
            gulv(Color(hex: "#FFDDBE"))
            person(peker ? "ida-pek" : "ida", x: -8)
            person(peker ? "marius-pek" : "marius", x: 74)
            person(s == 5 ? "emil-drikk" : s == 4 ? "emil-oi" : "emil", x: 156)
            person(peker ? "sara-pek" : "sara", x: 238)
            Text(T("Hvem blir først til å synge karaoke i kveld?", "Who's first to sing karaoke tonight?"))
                .font(.archivo(16, vekt: 800)).multilineTextAlignment(.center).lineSpacing(1)
                .padding(.horizontal, 12).padding(.vertical, 10).frame(width: 262)
                .background(boks(14))
                .frame(width: B).offset(y: s <= 3 ? 12 : -2).opacity(s <= 3 ? 1 : 0)
            Text(telling ? "\(4 - s)" : "").font(.archivo(34, vekt: 900)).frame(width: 64, height: 64)
                .background(Circle().fill(gul)).overlay(Circle().stroke(morkBlekk, lineWidth: 2.5))
                .offset(x: B / 2 - 32, y: 88).opacity(telling ? 1 : 0)
            Text(s == 5 ? T("Emil: 3 slurker", "Emil: 3 sips") : T("3 fingre", "3 fingers"))
                .font(.archivo(15, vekt: 900)).lineLimit(1).fixedSize()
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, s == 5 ? gul : .white))
                .scaleEffect(s == 5 ? 1.08 : 1).offset(x: 166, y: 40).opacity(peker ? 1 : 0)
        }
    }

    // MARK: Kategorikongen: Geografi trekkes, spørsmålet, svarene, Marius drikker, Nora blir konge
    private var quiz: some View {
        let fasit: Bool = s == 4 || s == 5
        let valgt: [(String, CGFloat)] = [("B", 54), ("A", 156), ("B", 258)]
        let svar: [(String, String)] = [("A", "Sydney"), ("B", "Canberra"), ("C", "Melbourne"), ("D", "Perth")]
        return ZStack(alignment: .topLeading) {
            Color(hex: "#FFE07A")
            gulv(Color(hex: "#FFEDB0"))
            person(s == 5 ? "nora-glad" : "nora", x: 20)
            person(fasit ? "marius-drikk" : s == 3 ? "marius-oi" : "marius", x: 122)
            person(s == 4 ? "sara-glad" : "sara", x: 224)
            // Vifta med kategorier: Geografi trekkes
            ZStack(alignment: .topLeading) {
                kategori(T("Film", "Movies"), nil, .white, morkBlekk).frame(width: 62, height: 78).rotationEffect(.degrees(-12)).offset(x: B / 2 - 100, y: 8)
                kategori(T("Fester", "Parties"), T("Drøy", "Spicy"), kortRod, lys).frame(width: 62, height: 78).rotationEffect(.degrees(12)).offset(x: B / 2 + 38, y: 8)
                kategori(T("Geografi", "Geography"), nil, s == 1 ? gul : .white, morkBlekk).frame(width: 66, height: 82)
                    .scaleEffect(s == 1 ? 1.08 : 1).offset(x: B / 2 - 33, y: s == 1 ? 2 : 8)
            }
            .opacity(s <= 1 ? 1 : 0)
            // Spørsmålet med fire svar
            VStack(spacing: 8) {
                Text(T("Hva er hovedstaden i Australia?", "What is the capital of Australia?")).font(.archivo(16, vekt: 800)).multilineTextAlignment(.center)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible())], spacing: 6) {
                    ForEach(svar.indices, id: \.self) { i in
                        HStack(spacing: 4) { Text(svar[i].0).font(.archivo(13, vekt: 900)); Text(svar[i].1).font(.archivo(13, vekt: 800)) }
                            .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 8).padding(.vertical, 6).background(boks(9, .white, strek: 2))
                    }
                }
            }
            .padding(10).frame(width: 280).background(boks(14))
            .frame(width: B).offset(y: s == 2 ? 12 : 0).opacity(s == 2 ? 1 : 0)
            // Hva hver svarte, og så fasit
            ForEach(Array(valgt.enumerated()), id: \.offset) { _, v in
                let riktig: Bool = v.0 == "B"
                Text(fasit ? (riktig ? "B ✓" : "A ✗") : v.0).font(.archivo(18, vekt: 900))
                    .frame(width: fasit ? 60 : 46, height: 40)
                    .background(boks(12, fasit ? (riktig ? mint : rosa) : .white))
                    .offset(x: fasit ? v.1 - 7 : v.1, y: 34).opacity(s == 3 || s == 4 ? 1 : 0)
            }
            KroneForm().fill(gul).overlay(KroneForm().stroke(morkBlekk, style: StrokeStyle(lineWidth: 3.6, lineJoin: .round)))
                .frame(width: 44, height: 33).offset(x: 55, y: s == 5 ? 40 : 24).opacity(s == 5 ? 1 : 0)
            Text(s == 5 ? T("Nora er kongen av Geografi", "Nora is King of Geography") : T("Riktig: B Canberra · Marius drikker 1", "Correct: B Canberra · Marius drinks 1"))
                .font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.8)
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, s == 5 ? gul : .white))
                .frame(width: B).offset(y: H - 36).opacity(fasit ? 1 : 0)
        }
    }

    // MARK: Skål-refleksen: glasset bobler, Tobias trykker for tidlig, SKÅL!, tidene, Aksel var treigest
    private var skal: some View {
        let tider: [(String, CGFloat, Color)] = [("✗", 45, rosa), ("0,31 s", 147, mint), ("0,58 s", 249, gul)]
        return ZStack(alignment: .topLeading) {
            Color(hex: "#FFC49B")
            gulv(Color(hex: "#FFDDBE"))
            person(s == 1 ? "tobias-oi" : s == 2 || s == 3 ? "tobias-pek" : "tobias", x: 20)
            person(s == 4 ? "mia-glad" : s == 2 || s == 3 ? "mia-pek" : "mia", x: 122)
            person(s == 4 ? "aksel-drikk" : s == 3 ? "aksel-pek" : "aksel", x: 224)
            // Glasset bobler mens alle venter
            Glass(bobler: true, skum: true).frame(width: 44, height: 60)
                .offset(x: B / 2 - 22, y: 14).opacity(s <= 1 ? 1 : 0)
            Text(T("SKÅL!", "CHEERS!")).font(.archivo(38, vekt: 900)).lineLimit(1).fixedSize()
                .padding(.horizontal, 18).padding(.vertical, 6).background(boks(16, gul))
                .rotationEffect(.degrees(-4)).scaleEffect(s == 2 ? 1 : 0.7)
                .frame(width: B).offset(y: 18).opacity(s == 2 ? 1 : 0)
            // Hvor fort hver trykket
            ForEach(tider.indices, id: \.self) { i in
                Text(tider[i].0).font(.archivo(16, vekt: 900)).lineLimit(1).fixedSize()
                    .frame(width: 64, height: 36).background(boks(12, tider[i].2))
                    .offset(x: tider[i].1, y: 34).opacity(s == 3 || s == 4 ? 1 : 0)
            }
            Text(s == 1 ? T("Tobias trykket for tidlig: 2 slurker", "Tobias tapped too early: 2 sips") : T("Aksel var treigest: 1 slurk", "Aksel was slowest: 1 sip"))
                .font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.8)
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, s == 1 ? rosa : gul))
                .frame(width: B).offset(y: H - 36).opacity(s == 1 || s == 4 ? 1 : 0)
        }
    }

    // MARK: Over eller under: Live gjetter over og har rett, Jonas gjetter under og drikker potten
    private var overunder: some View {
        let kort: (String, Bool) = s <= 1 ? ("7♥", true) : s <= 3 ? (T("D♠", "Q♠"), false) : ("K♦", true)
        let chip: (String, Color) = {
            switch s {
            case 0, 1: return (T("Live har tur · potten: 2", "Live's turn · pot: 2"), Color.white)
            case 2: return (T("Riktig! Potten: 3", "Right! Pot: 3"), mint)
            case 3: return (T("Jonas har tur · potten: 3", "Jonas's turn · pot: 3"), Color.white)
            default: return (T("Feil! Jonas drikker 3", "Wrong! Jonas drinks 3"), gul)
            }
        }()
        return ZStack(alignment: .topLeading) {
            Color(hex: "#FFE07A")
            gulv(Color(hex: "#FFEDB0"))
            person(s == 2 ? "live-glad" : s == 1 ? "live-pek" : "live", x: 30)
            person(s >= 4 ? "jonas-drikk" : s == 3 ? "jonas-pek" : "jonas", x: 214)
            // Kortet på bordet, og det neste som snus
            Text(kort.0).font(.archivo(28, vekt: 900)).foregroundColor(kort.1 ? kortRod : morkBlekk)
                .frame(width: 64, height: 90).background(boks(10))
                .id(kort.0).transition(.scale(scale: 0.8).combined(with: .opacity))
                .offset(x: B / 2 - 32, y: 40)
            Text(T("Over ⬆", "Higher ⬆")).font(.archivo(16, vekt: 900)).lineLimit(1).fixedSize()
                .frame(width: 92, height: 36).background(boks(12))
                .offset(x: 41, y: 34).opacity(s == 1 ? 1 : 0)
            Text(T("Under ⬇", "Lower ⬇")).font(.archivo(16, vekt: 900)).lineLimit(1).fixedSize()
                .frame(width: 92, height: 36).background(boks(12))
                .offset(x: 225, y: 34).opacity(s == 3 ? 1 : 0)
            Text(chip.0).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.8)
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, chip.1))
                .frame(width: B).offset(y: H - 36)
        }
    }

    // MARK: Ring of Fire: Emil snurrer og drar ut en knekt (lag en regel), Ida drar for hardt og ringen ryker
    private var ringOfFire: some View {
        let rot: Double = s == 0 ? 0 : s <= 2 ? 60 : 90   // ringen snurres
        let lyser: Int = s >= 3 ? 9 : 10                   // kortet som står øverst etter snurringen
        let r: CGFloat = s >= 4 ? 84 : 44                  // ryker ringen, flyr kortene ut
        let chip: (String, Color) = {
            switch s {
            case 0, 1: return (T("Emil har tur: snurr ringen", "Emil's turn: spin the ring"), Color.white)
            case 2: return (T("Knekt: lag en regel!", "Jack: make a rule!"), gul)
            case 3: return (T("Ida drar for hardt …", "Ida pulls too hard …"), rosa)
            default: return (T("Ringen røk! Ida drikker opp", "The ring broke! Ida finishes her drink"), rosa)
            }
        }()
        return ZStack(alignment: .topLeading) {
            Color(hex: "#FFC49B")
            gulv(Color(hex: "#FFDDBE"))
            person(s == 1 || s == 2 ? "emil-pek" : "emil", x: -4)
            person(s >= 4 ? "ida-drikk" : s == 3 ? "ida-pek" : "ida", x: 246)
            Glass(bobler: false, skum: true).frame(width: 26, height: 36).offset(x: B / 2 - 13, y: 82)
            ZStack {
                ForEach(0..<12, id: \.self) { i in
                    let a: Double = (Double(i) * 30 - 90) * .pi / 180
                    RoundedRectangle(cornerRadius: 3).fill(i == lyser && s >= 1 ? gul : kortRod)
                        .overlay(RoundedRectangle(cornerRadius: 3).stroke(morkBlekk, lineWidth: 1.5))
                        .frame(width: 16, height: 22)
                        .rotationEffect(.degrees(Double(i) * 30 + (s >= 4 ? Double(i) * 17 : 0)))
                        .offset(x: r * CGFloat(cos(a)), y: r * CGFloat(sin(a)))
                        .opacity(i == 10 && s >= 2 ? 0 : 1)
                }
            }
            .frame(width: 120, height: 120)
            .rotationEffect(.degrees(rot))
            .offset(x: B / 2 - 60, y: 40)
            // Kortet Emil dro ut
            Text("J♣").font(.archivo(20, vekt: 900)).frame(width: 40, height: 56).background(boks(8))
                .offset(x: B / 2 - 20, y: s == 2 ? 0 : 30).opacity(s == 2 ? 1 : 0)
            Text(chip.0).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.8)
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, chip.1))
                .frame(width: B).offset(y: H - 36)
        }
    }

    // MARK: Gjett året: sangen spilles, alle skriver artist og år, poengene, og 3 minus poengene i slurker
    private var gjettAaret: some View {
        let svar: [(String, String, CGFloat)] = [("a-ha", "1985", 29), ("a-ha", "1984", 131), ("Queen", "1986", 233)]
        let poeng: [(String, Color)] = [(T("3 poeng", "3 points"), mint), (T("2 poeng", "2 points"), gul), (T("0 poeng", "0 points"), rosa)]
        return ZStack(alignment: .topLeading) {
            Color(hex: "#FFE07A")
            gulv(Color(hex: "#FFEDB0"))
            person(s == 3 ? "nora-pek" : s == 2 ? "nora-glad" : "nora", x: 20)
            person(s == 3 ? "marius-drikk" : "marius", x: 122)
            person(s == 3 ? "sara-drikk" : s == 2 ? "sara-oi" : "sara", x: 224)
            // Sangen spilles
            HStack(spacing: 10) {
                Image(systemName: "music.note").font(.system(size: 20, weight: .heavy)).frame(width: 40, height: 40)
                    .background(Circle().fill(gul)).overlay(Circle().stroke(morkBlekk, lineWidth: 2.5))
                Text(T("Sangen spilles …", "The song is playing …")).font(.archivo(16, vekt: 800)).lineLimit(1).fixedSize()
            }
            .padding(.horizontal, 12).padding(.vertical, 8).background(boks(14))
            .frame(width: B).offset(y: s == 0 ? 20 : 8).opacity(s == 0 ? 1 : 0)
            // Det hver skrev, og så poengene
            ForEach(svar.indices, id: \.self) { i in
                VStack(spacing: 0) {
                    Text(s >= 2 ? poeng[i].0 : svar[i].0).font(.archivo(14, vekt: 900))
                    if s < 2 { Text(svar[i].1).font(.archivo(12, vekt: 800)) }
                }
                .lineLimit(1).frame(width: 96, height: 42).background(boks(12, s >= 2 ? poeng[i].1 : Color.white))
                .offset(x: svar[i].2, y: 28).opacity(s >= 1 && s <= 3 ? 1 : 0)
            }
            Text(s == 3 ? T("Nora deler ut 3 · Marius drikker 1 · Sara 3", "Nora hands out 3 · Marius drinks 1 · Sara 3")
                        : T("Fasit: a-ha – Take On Me (1985)", "Answer: a-ha – Take On Me (1985)"))
                .font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.75)
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, s == 3 ? gul : Color.white))
                .frame(width: B).offset(y: H - 36).opacity(s == 2 || s == 3 ? 1 : 0)
        }
    }

    // MARK: Fuck the Dealer: Live gjetter 7, «Høyere», Live gjetter 10, kortet er 9 – Live drikker avstanden
    private var dealer: some View {
        let snudd: Bool = s >= 4
        let chip: (String, Color) = {
            switch s {
            case 0: return (T("Tobias er dealer og ser kortet", "Tobias is the dealer and sees the card"), Color.white)
            case 1: return (T("Treff nå, og dealeren drikker kortet", "Hit now and the dealer drinks the card"), Color.white)
            case 2, 3: return (T("Bom – ett forsøk til", "Miss – one more try"), Color.white)
            default: return (T("Bom igjen: Live drikker 1 (10 mot 9)", "Missed again: Live drinks 1 (10 vs 9)"), gul)
            }
        }()
        return ZStack(alignment: .topLeading) {
            Color(hex: "#FFE07A")
            gulv(Color(hex: "#FFEDB0"))
            person(s >= 4 ? "live-drikk" : s == 1 || s == 3 ? "live-pek" : "live", x: 20)
            person(s == 2 ? "tobias-pek" : "tobias", x: 224)
            // Kortet bare dealeren ser, og så snus det
            Group {
                if snudd {
                    Text("9♠").font(.archivo(28, vekt: 900)).frame(width: 64, height: 90).background(boks(10))
                } else {
                    RoundedRectangle(cornerRadius: 10).fill(kortRod)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.white, lineWidth: 2).padding(7))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(morkBlekk, lineWidth: 2.5))
                        .frame(width: 64, height: 90)
                }
            }
            .id(snudd).transition(.scale(scale: 0.8).combined(with: .opacity))
            .offset(x: B / 2 - 32, y: 40)
            Text(s == 1 ? "7!" : "10!").font(.archivo(18, vekt: 900)).frame(width: 64, height: 38).background(boks(12))
                .offset(x: 45, y: 34).opacity(s == 1 || s == 3 ? 1 : 0)
            Text(T("Høyere ⬆", "Higher ⬆")).font(.archivo(16, vekt: 900)).lineLimit(1).fixedSize()
                .frame(width: 96, height: 38).background(boks(12, gul))
                .offset(x: 233, y: 34).opacity(s == 2 ? 1 : 0)
            Text(chip.0).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.75)
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, chip.1))
                .frame(width: B).offset(y: H - 36)
        }
    }

    // MARK: Veddeløpet: Nora vedder på ♥ og Jonas på ♠, et sidekort sender ♠ tilbake, ♥ vinner
    private var veddelopet: some View {
        let farger: [(String, Bool)] = [("♥", true), ("♠", false), ("♦", true), ("♣", false)]
        let steg: [[CGFloat]] = [[0, 0, 0, 0], [2, 2, 1, 0], [3, 1, 2, 1], [5, 3, 3, 2]]
        let pos: [CGFloat] = steg[min(s, 3)]
        let chip: (String, Color) = {
            switch s {
            case 0: return (T("Nora vedder 2 på ♥ · Jonas 3 på ♠", "Nora bets 2 on ♥ · Jonas 3 on ♠"), Color.white)
            case 1: return (T("Ett kort i sekundet …", "One card a second …"), Color.white)
            case 2: return (T("Sidekort: ♠ ett steg tilbake", "Side card: ♠ one step back"), rosa)
            case 3: return (T("♥ vinner!", "♥ wins!"), mint)
            default: return (T("Nora deler ut 4 · Jonas drikker 3", "Nora hands out 4 · Jonas drinks 3"), gul)
            }
        }()
        return ZStack(alignment: .topLeading) {
            Color(hex: "#FFC49B")
            gulv(Color(hex: "#FFDDBE"))
            person(s >= 3 ? "nora-glad" : "nora", x: 34, k: 0.8)
            person(s >= 4 ? "jonas-drikk" : s == 2 ? "jonas-oi" : "jonas", x: 233, k: 0.8)
            // Banen: fire felt, målstreken til høyre
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 12).fill(mint).overlay(RoundedRectangle(cornerRadius: 12).stroke(morkBlekk, lineWidth: 2.5))
                    .frame(width: 334, height: 98)
                Rectangle().fill(morkBlekk).frame(width: 3, height: 90).offset(x: 306, y: 4)
                ForEach(farger.indices, id: \.self) { j in
                    Text(farger[j].0).font(.archivo(15, vekt: 900)).foregroundColor(farger[j].1 ? kortRod : morkBlekk)
                        .frame(width: 20, height: 20).background(boks(5, .white, strek: 1.5))
                        .offset(x: 8 + pos[j] * 56, y: 5 + CGFloat(j) * 23)
                }
            }
            .offset(x: 12, y: 8)
            Text(chip.0).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.75)
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, chip.1))
                .frame(width: B).offset(y: H - 36)
        }
    }

    // MARK: 21 med terninger: Aksel står på 17, triller 4 og treffer 21 – Mia står på 18, triller 3 + 4 og sprekker
    private var tjueen: some View {
        let tall: [Int] = [17, 17, 21, 18, 25, 25]
        let n: Int = tall[min(s, 5)]
        let fyll: Color = s == 2 ? mint : s >= 4 ? rosa : gul
        let chip: (String, Color) = {
            switch s {
            case 0: return (T("Aksel står på 17: én eller to terninger?", "Aksel is on 17: one or two dice?"), Color.white)
            case 1: return (T("Én terning: 4", "One die: 4"), Color.white)
            case 2: return (T("Akkurat 21! Aksel deler ut 3", "Exactly 21! Aksel hands out 3"), mint)
            case 3: return (T("Mia står på 18 og tar to terninger", "Mia is on 18 and takes two dice"), Color.white)
            default: return (T("25 – sprakk! Mia drikker 4", "25 – bust! Mia drinks 4"), gul)
            }
        }()
        return ZStack(alignment: .topLeading) {
            Color(hex: "#FFE07A")
            gulv(Color(hex: "#FFEDB0"))
            person(s == 2 ? "aksel-glad" : s == 1 ? "aksel-pek" : "aksel", x: 20)
            person(s >= 4 ? "mia-drikk" : s == 3 ? "mia-pek" : "mia", x: 224)
            // Det felles tallet
            Text("\(n)").font(.archivo(34, vekt: 900)).frame(width: 76, height: 76)
                .background(Circle().fill(fyll)).overlay(Circle().stroke(morkBlekk, lineWidth: 2.5))
                .offset(x: B / 2 - 38, y: 12)
            // Terningene
            terning(4).offset(x: B / 2 - 17, y: 104).opacity(s == 1 || s == 2 ? 1 : 0)
            terning(3).offset(x: B / 2 - 40, y: 104).opacity(s >= 3 ? 1 : 0)
            terning(4).offset(x: B / 2 + 6, y: 104).opacity(s >= 3 ? 1 : 0)
            Text(chip.0).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.75)
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, chip.1))
                .frame(width: B).offset(y: H - 36)
        }
    }

    // MARK: Gris: Nora sender 7-eren videre og får fire konger, trykker på trynet – Sara er sist og blir grisen
    private var gris: some View {
        let kort: [(String, Bool)] = [("K♥", true), ("K♠", false), ("K♣", false), s == 0 ? ("7♦", true) : ("K♦", true)]
        let chip: (String, Color) = {
            switch s {
            case 0: return (T("Nora sender 7-eren til venstre", "Nora passes the 7 to the left"), Color.white)
            case 1: return (T("Fire like!", "Four of a kind!"), mint)
            case 2: return (T("Nora trykker på trynet – 5 sekunder for de andre", "Nora taps the snout – 5 seconds for the rest"), Color.white)
            case 3: return (T("Sara var sist: hun får en G", "Sara was last: she gets a P"), rosa)
            default: return (T("G-R-I-S: Sara er grisen og tar en shot", "P-I-G-S: Sara is the pig and takes a shot"), gul)
            }
        }()
        return ZStack(alignment: .topLeading) {
            Color(hex: "#FFC49B")
            gulv(Color(hex: "#FFDDBE"))
            person(s == 3 ? "nora-glad" : s == 2 ? "nora-pek" : "nora", x: 20)
            person(s >= 4 ? "sara-drikk" : s == 3 ? "sara-oi" : "sara", x: 224)
            // Kortene på hånda til Nora
            ForEach(kort.indices, id: \.self) { i in
                let byttes: Bool = i == 3 && s == 0
                Text(kort[i].0).font(.archivo(16, vekt: 900)).foregroundColor(kort[i].1 ? kortRod : morkBlekk)
                    .frame(width: 40, height: 56).background(boks(8, s == 1 || s == 2 ? mint : byttes ? rosa : Color.white))
                    .offset(x: B / 2 - 90 + CGFloat(i) * 46, y: 10).opacity(s <= 2 ? 1 : 0)
            }
            // Trynet
            ZStack {
                Circle().fill(rosa).overlay(Circle().stroke(morkBlekk, lineWidth: 2.5))
                HStack(spacing: 10) { ForEach(0..<2, id: \.self) { _ in Capsule().fill(morkBlekk).frame(width: 9, height: 16) } }
            }
            .frame(width: 64, height: 64).scaleEffect(s == 2 ? 1.1 : 1)
            .offset(x: B / 2 - 32, y: 76).opacity(s == 2 || s == 3 ? 1 : 0)
            // Bokstavene til Sara
            Text(s >= 4 ? T("G R I S", "P I G S") : T("G", "P")).font(.archivo(18, vekt: 900)).lineLimit(1).fixedSize()
                .frame(width: 100, height: 38).background(boks(12, rosa))
                .offset(x: 229, y: 30).opacity(s >= 3 ? 1 : 0)
            Text(chip.0).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, chip.1))
                .frame(width: B).offset(y: H - 36)
        }
    }

    // MARK: Nyhetsrunden: spørsmålet med klokke, alle svarer (Marius bytter), riktig deler ut og feil drikker
    private var nyhetsrunden: some View {
        let svar: [(String, CGFloat)] = [("27", 51), (s >= 2 ? "24" : "30", 153), ("27", 255)]
        let klokke: [CGFloat] = [1, 0.6, 0.3, 0, 0]
        let tid: CGFloat = klokke[min(s, 4)]
        let chip: (String, Color) = {
            switch s {
            case 0: return (T("Verten leser spørsmålet høyt", "The host reads the question out loud"), Color.white)
            case 1: return (T("Alle svarer på sin telefon", "Everyone answers on their phone"), Color.white)
            case 2: return (T("Marius bytter svar før tiden er ute", "Marius changes his answer in time"), Color.white)
            default: return (T("Riktig: 27 · Live og Emil deler ut 1 · Marius drikker 1", "Right: 27 · Live and Emil hand out 1 · Marius drinks 1"), gul)
            }
        }()
        return ZStack(alignment: .topLeading) {
            Color(hex: "#FFE07A")
            gulv(Color(hex: "#FFEDB0"))
            person(s >= 3 ? "live-glad" : "live", x: 20)
            person(s >= 3 ? "marius-drikk" : s == 2 ? "marius-oi" : "marius", x: 122)
            person(s >= 3 ? "emil-glad" : "emil", x: 224)
            // Spørsmålet, og klokka som går
            VStack(spacing: 6) {
                Text(T("Hvor mange land er med i EU?", "How many countries are in the EU?")).font(.archivo(15, vekt: 800)).lineLimit(1).minimumScaleFactor(0.8)
                Capsule().fill(morkBlekk.opacity(0.15)).frame(height: 6)
                    .overlay(alignment: .leading) { Capsule().fill(tid > 0.35 ? mint : rust).frame(width: 236 * tid) }
            }
            .padding(.horizontal, 12).padding(.vertical, 8).frame(width: 260).background(boks(12))
            .frame(width: B).offset(y: 6)
            // Svarene over hodene, og så fasit
            ForEach(svar.indices, id: \.self) { i in
                let riktig: Bool = svar[i].0 == "27"
                Text(svar[i].0).font(.archivo(16, vekt: 900)).frame(width: 52, height: 28)
                    .background(boks(10, s >= 3 ? (riktig ? mint : rosa) : Color.white))
                    .offset(x: svar[i].1, y: 54).opacity(s >= 1 ? 1 : 0)
            }
            Text(chip.0).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.65)
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, chip.1))
                .frame(width: B).offset(y: H - 36)
        }
    }

    // MARK: Forræder: Sara ser at hun skal lyve, forteller, Ida tror det er sant og drikker 2
    private var forraeder: some View {
        let chip: (String, Color) = {
            switch s {
            case 0: return (T("Sara holder på kortet", "Sara holds the card"), Color.white)
            case 1: return (T("Bare Sara ser det: hun skal lyve", "Only Sara sees it: she has to lie"), rosa)
            case 2: return (T("Grill henne med spørsmål!", "Grill her with questions!"), Color.white)
            case 3: return (T("Ida: sant · Jonas: løgn", "Ida: true · Jonas: lie"), Color.white)
            default: return (T("Løgn! Ida ble lurt og drikker 2 · Sara deler ut 1", "A lie! Ida was fooled and drinks 2 · Sara hands out 1"), gul)
            }
        }()
        return ZStack(alignment: .topLeading) {
            Color(hex: "#FFC49B")
            gulv(Color(hex: "#FFDDBE"))
            person(s >= 4 ? "ida-drikk" : s == 3 ? "ida-pek" : "ida", x: 20)
            person(s >= 4 ? "sara-glad" : s == 1 ? "sara-oi" : "sara", x: 122)
            person(s == 3 ? "jonas-pek" : "jonas", x: 224)
            // Kortet: baksiden, så LØGN for Sara, og LØGN for alle til slutt
            Group {
                if s == 1 || s >= 4 {
                    Text(T("LØGN", "LIE")).font(.archivo(18, vekt: 900)).frame(width: 80, height: 50).background(boks(8, rosa))
                } else {
                    RoundedRectangle(cornerRadius: 8).fill(kortRod)
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.white, lineWidth: 2).padding(6))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(morkBlekk, lineWidth: 2.5))
                        .frame(width: 80, height: 50)
                }
            }
            .id(s == 1 || s >= 4).transition(.scale(scale: 0.8).combined(with: .opacity))
            .offset(x: B / 2 - 40, y: 12).opacity(s == 2 || s == 3 ? 0 : 1)
            // Det Sara forteller
            Text(T("«Jeg har vært i Japan …»", "“I have been to Japan …”")).font(.archivo(16, vekt: 800)).lineLimit(1).fixedSize()
                .padding(.horizontal, 12).padding(.vertical, 8).background(boks(14))
                .frame(width: B).offset(y: 16).opacity(s == 2 ? 1 : 0)
            // Stemmene
            Text(T("Sant", "True")).font(.archivo(16, vekt: 900)).frame(width: 72, height: 36).background(boks(12, s >= 4 ? rosa : Color.white))
                .offset(x: 41, y: 34).opacity(s >= 3 ? 1 : 0)
            Text(T("Løgn", "Lie")).font(.archivo(16, vekt: 900)).frame(width: 72, height: 36).background(boks(12, s >= 4 ? mint : Color.white))
                .offset(x: 245, y: 34).opacity(s >= 3 ? 1 : 0)
            Text(chip.0).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.65)
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, chip.1))
                .frame(width: B).offset(y: H - 36)
        }
    }

    // MARK: Power hour: klokka går, skål hvert minutt, alle trykker «Drukket» – Aksel glemmer, og rekka hans ryker
    private var powerhour: some View {
        let bobler: [(String, Color)] = {
            switch s {
            case 2: return [("✓ 12", mint), ("✓ 12", mint), ("…", Color.white)]
            case 3: return [("🔥 13", mint), ("🔥 13", mint), ("🔥 0", rosa)]
            default: return [("🔥 13", mint), (T("💧 pause", "💧 break"), gul), ("🔥 0", rosa)]
            }
        }()
        let chip: (String, Color) = {
            switch s {
            case 0: return (T("Musikken på – minutt 12 av 60", "Music on – minute 12 of 60"), Color.white)
            case 1: return (T("Hvert minutt: én slurk", "Every minute: one sip"), gul)
            case 2: return (T("Trykk «Drukket» før neste skål", "Tap “Done” before the next cheers"), Color.white)
            case 3: return (T("Aksel trykket ikke: rekka røk, men han er med", "Aksel didn't tap: streak broken, but he's still in"), rosa)
            default: return (T("Trenger du pause? «Jeg står over»", "Need a break? “I am sitting out”"), Color.white)
            }
        }()
        return ZStack(alignment: .topLeading) {
            Color(hex: "#FFE07A")
            gulv(Color(hex: "#FFEDB0"))
            person(s == 1 ? "emil-drikk" : s == 2 ? "emil-pek" : "emil", x: 20)
            person(s == 1 ? "mia-drikk" : s == 2 ? "mia-pek" : "mia", x: 122)
            person(s == 1 ? "aksel-drikk" : s == 2 || s == 3 ? "aksel-oi" : "aksel", x: 224)
            // Klokka: ett minutt om gangen
            ZStack {
                Circle().stroke(morkBlekk.opacity(0.15), lineWidth: 7)
                Circle().trim(from: 0, to: 0.72).stroke(rust, style: StrokeStyle(lineWidth: 7, lineCap: .round)).rotationEffect(.degrees(-90))
                Text("12").font(.archivo(24, vekt: 900))
            }
            .frame(width: 66, height: 66).padding(6).background(Circle().fill(Color.white)).overlay(Circle().stroke(morkBlekk, lineWidth: 2.5))
            .offset(x: B / 2 - 39, y: 6).opacity(s == 0 ? 1 : 0)
            Text(T("SKÅL!", "CHEERS!")).font(.archivo(38, vekt: 900)).lineLimit(1).fixedSize()
                .padding(.horizontal, 18).padding(.vertical, 6).background(boks(16, gul))
                .rotationEffect(.degrees(-4)).scaleEffect(s == 1 ? 1 : 0.7)
                .frame(width: B).offset(y: 14).opacity(s == 1 ? 1 : 0)
            // Rekka til hver
            ForEach(bobler.indices, id: \.self) { i in
                Text(bobler[i].0).font(.archivo(15, vekt: 900)).lineLimit(1).fixedSize()
                    .frame(width: 76, height: 34).background(boks(12, bobler[i].1))
                    .offset(x: 39 + CGFloat(i) * 102, y: 34).opacity(s >= 2 ? 1 : 0)
            }
            Text(chip.0).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.65)
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, chip.1))
                .frame(width: B).offset(y: H - 36)
        }
    }

    // MARK: Jeg har aldri: kortet, alle svarer i hemmelighet, svarene vises, Nora og Mia har – de drikker
    private var jegHarAldri: some View {
        let svar: [(String, String, CGFloat)] = [(T("Jeg har", "I have"), "har", 31), (T("Aldri", "Never"), "aldri", 133), (T("Jeg har", "I have"), "har", 235)]
        let chip: (String, Color) = {
            switch s {
            case 0: return (T("Kortet kommer opp på alle telefonene", "The card shows up on every phone"), Color.white)
            case 1: return (T("«Jeg har» eller «Aldri» – ingen ser det ennå", "“I have” or “Never” – nobody sees it yet"), Color.white)
            case 2: return (T("Alle har svart – svarene vises", "Everyone has answered – the answers show"), Color.white)
            default: return (T("Nora og Mia har gjort det – de drikker 1", "Nora and Mia have done it – they drink 1"), gul)
            }
        }()
        return ZStack(alignment: .topLeading) {
            Color(hex: "#FFC49B")
            gulv(Color(hex: "#FFDDBE"))
            person(s >= 3 ? "nora-drikk" : "nora", x: 20, k: 0.9)
            person(s >= 3 ? "tobias-glad" : "tobias", x: 122, k: 0.9)
            person(s >= 3 ? "mia-drikk" : s == 2 ? "mia-oi" : "mia", x: 224, k: 0.9)
            // Kortet
            VStack(spacing: 2) {
                Text(T("JEG HAR ALDRI …", "NEVER HAVE I EVER …")).font(.archivo(11, vekt: 900)).opacity(0.6)
                Text(T("sovnet på en fest", "fallen asleep at a party")).font(.archivo(17, vekt: 900)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 14).padding(.vertical, 8).frame(width: 250).background(boks(14))
            .frame(width: B).offset(y: 6)
            // Svarene: skjult til alle har svart
            ForEach(svar.indices, id: \.self) { i in
                let har: Bool = svar[i].1 == "har"
                Text(s >= 2 ? svar[i].0 : "✓").font(.archivo(15, vekt: 900)).lineLimit(1).frame(width: 80, height: 30)
                    .background(boks(10, s >= 2 && har ? mint : Color.white))
                    .offset(x: svar[i].2, y: 58).opacity(s >= 1 ? 1 : 0)
            }
            Text(chip.0).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.65)
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, chip.1))
                .frame(width: B).offset(y: H - 36)
        }
    }

    // MARK: Enten eller: velg side i det skjulte, Live står alene og forsvarer seg, Jonas blir overtalt og drikker
    private var entenEller: some View {
        let side: [(String, CGFloat)] = [(T("Strand", "Beach"), 28), (T("Fjell", "Mountain"), 130), (s >= 4 ? T("Fjell", "Mountain") : T("Strand", "Beach"), 232)]
        let klokke: [CGFloat] = [1, 0.45, 0, 0, 0, 0]
        let tid: CGFloat = klokke[min(s, 5)]
        let chip: (String, Color) = {
            switch s {
            case 0: return (T("Kortet har to valg", "The card has two options"), Color.white)
            case 1: return (T("Velg side på telefonen – ingen ser det før klokka er ute", "Pick a side on your phone – hidden until the clock runs out"), Color.white)
            case 2: return (T("Live står helt alene!", "Live stands all alone!"), rosa)
            case 3: return (T("Live får 20 sekunder til å forsvare valget", "Live gets 20 seconds to defend her pick"), Color.white)
            default: return (T("Jonas ble overtalt – han drikker", "Jonas was won over – he drinks"), gul)
            }
        }()
        return ZStack(alignment: .topLeading) {
            Color(hex: "#9FEBC7")
            gulv(Color(hex: "#C9F5DE"))
            person(s >= 4 ? "aksel-glad" : "aksel", x: 20, k: 0.85)
            person(s >= 4 ? "live-glad" : s == 3 ? "live-pek" : "live", x: 122, k: 0.85)
            person(s >= 4 ? "jonas-drikk" : s == 3 ? "jonas-oi" : "jonas", x: 224, k: 0.85)
            // Kortet med de to valgene og klokka
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    Text(T("Strand", "Beach")).font(.archivo(16, vekt: 900)).frame(maxWidth: .infinity).padding(.vertical, 6).background(boks(10, gul, strek: 2))
                    Text(T("ELLER", "OR")).font(.archivo(11, vekt: 900)).opacity(0.6)
                    Text(T("Fjell", "Mountain")).font(.archivo(16, vekt: 900)).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity).padding(.vertical, 6).background(boks(10, mint, strek: 2))
                }
                Capsule().fill(morkBlekk.opacity(0.15)).frame(height: 6)
                    .overlay(alignment: .leading) { Capsule().fill(tid > 0.35 ? mint : rust).frame(width: 236 * tid) }
            }
            .padding(.horizontal, 12).padding(.vertical, 8).frame(width: 260).background(boks(12))
            .frame(width: B).offset(y: 6).opacity(s == 3 ? 0 : 1)
            // Live forsvarer valget
            HStack(spacing: 8) {
                Text("0:20").font(.archivo(13, vekt: 900)).padding(.horizontal, 6).padding(.vertical, 3).background(Capsule().fill(gul)).overlay(Capsule().stroke(morkBlekk, lineWidth: 2))
                Text(T("«Fjellet har utsikt OG øl!»", "“The mountain has a view AND beer!”")).font(.archivo(15, vekt: 800)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 12).padding(.vertical, 10).frame(width: 300).background(boks(14))
            .frame(width: B).offset(y: 14).opacity(s == 3 ? 1 : 0)
            // Sidene over hodene: skjult til klokka er ute
            ForEach(side.indices, id: \.self) { i in
                let fjell: Bool = side[i].0 == T("Fjell", "Mountain")
                Text(s >= 2 ? side[i].0 : "✓").font(.archivo(15, vekt: 900)).lineLimit(1).minimumScaleFactor(0.8).frame(width: 80, height: 30)
                    .background(boks(10, s >= 2 ? (fjell ? mint : gul) : Color.white))
                    .offset(x: side[i].1, y: 68).opacity(s >= 1 ? 1 : 0)
            }
            Text(chip.0).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.65)
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, chip.1))
                .frame(width: B).offset(y: H - 36)
        }
    }

    // MARK: Nødt eller sannhet: Sara i stolen velger nødt, synger, Emil og Marius sier juks – Sara drikker 2
    private var nodtEllerSannhet: some View {
        let dom: [(String, CGFloat)] = [(T("Juks!", "Cheat!"), 31), (T("Juks!", "Cheat!"), 235)]
        let chip: (String, Color) = {
            switch s {
            case 0: return (T("Appen setter Sara i stolen", "The app puts Sara in the hot seat"), Color.white)
            case 1: return (T("Sara velger nødt på telefonen", "Sara picks dare on her phone"), Color.white)
            case 2: return (T("Gjør det – eller feig ut og drikk 3", "Do it – or chicken out and drink 3"), Color.white)
            case 3: return (T("De andre dømmer: godkjent eller juks?", "The others judge: approved or cheat?"), Color.white)
            default: return (T("Flertallet sa juks – Sara drikker 2", "The majority said cheat – Sara drinks 2"), gul)
            }
        }()
        return ZStack(alignment: .topLeading) {
            Color(hex: "#FFC49B")
            gulv(Color(hex: "#FFDDBE"))
            person(s == 3 ? "emil-pek" : "emil", x: 20, k: 0.9)
            person(s >= 4 ? "sara-drikk" : s == 2 ? "sara-glad" : s == 3 ? "sara-oi" : "sara", x: 122, k: 0.9)
            person(s == 3 ? "marius-pek" : "marius", x: 224, k: 0.9)
            // Kortet: valget først, så nøden
            Group {
                if s <= 1 {
                    HStack(spacing: 8) {
                        Text(T("Nødt", "Dare")).font(.archivo(16, vekt: 900)).frame(maxWidth: .infinity).padding(.vertical, 6).background(boks(10, s == 1 ? gul : Color.white, strek: 2))
                        Text(T("Sannhet", "Truth")).font(.archivo(16, vekt: 900)).frame(maxWidth: .infinity).padding(.vertical, 6).background(boks(10, .white, strek: 2))
                    }
                } else {
                    VStack(spacing: 2) {
                        Text(T("NØDT", "DARE")).font(.archivo(11, vekt: 900)).opacity(0.6)
                        Text(T("Syng refrenget av en julesang", "Sing the chorus of a Christmas song")).font(.archivo(16, vekt: 900)).lineLimit(1).minimumScaleFactor(0.75)
                    }
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 8).frame(width: 280).background(boks(14))
            .id(s <= 1).transition(.opacity)
            .frame(width: B).offset(y: 6)
            // Dommen fra de to andre
            ForEach(dom.indices, id: \.self) { i in
                Text(dom[i].0).font(.archivo(15, vekt: 900)).lineLimit(1).frame(width: 80, height: 30)
                    .background(boks(10, rosa))
                    .offset(x: dom[i].1, y: 58).opacity(s >= 3 ? 1 : 0)
            }
            Text(chip.0).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.65)
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, chip.1))
                .frame(width: B).offset(y: H - 36)
        }
    }

    // MARK: Kategorier: bomba går rundt, «Volvo» blir sagt to ganger, og bomba smeller hos Mia
    private var kategorier: some View {
        let holder: [CGFloat] = [51, 153, 255, 255, 255, 255]
        let chip: (String, Color) = {
            switch s {
            case 0: return (T("Bomba går rundt – si noe i kategorien", "The bomb goes around – say one in the category"), Color.white)
            case 1: return (T("Nora: «Volvo!» – Sagt!", "Nora: “Volvo!” – Said it!"), Color.white)
            case 2: return (T("Aksel: «Tesla!» – Sagt!", "Aksel: “Tesla!” – Said it!"), Color.white)
            case 3: return (T("Mia: «Volvo!» – de andre trykker «Sagt før!»", "Mia: “Volvo!” – the others tap “Said before!”"), rosa)
            default: return (T("Bomba smalt hos Mia – hun drikker 2", "The bomb went off on Mia – she drinks 2"), gul)
            }
        }()
        return ZStack(alignment: .topLeading) {
            Color(hex: "#FFE07A")
            gulv(Color(hex: "#FFEDB0"))
            person(s == 1 ? "nora-pek" : "nora", x: 20, k: 0.9)
            person(s == 2 ? "aksel-pek" : s >= 4 ? "aksel-glad" : "aksel", x: 122, k: 0.9)
            person(s >= 4 ? "mia-drikk" : s == 3 ? "mia-oi" : "mia", x: 224, k: 0.9)
            // Kategorien
            VStack(spacing: 2) {
                Text(T("KATEGORI", "CATEGORY")).font(.archivo(11, vekt: 900)).opacity(0.6)
                Text(T("Bilmerker", "Car brands")).font(.archivo(18, vekt: 900))
            }
            .padding(.horizontal, 14).padding(.vertical, 8).frame(width: 200).background(boks(14))
            .frame(width: B).offset(y: 6)
            // Bomba over den som har den
            bombe.offset(x: holder[min(s, 5)], y: 54).opacity(s >= 4 ? 0 : 1)
            Text("BOOM!").font(.archivo(22, vekt: 900)).lineLimit(1).fixedSize()
                .padding(.horizontal, 10).padding(.vertical, 4).background(boks(12, gul))
                .rotationEffect(.degrees(-6)).scaleEffect(s >= 4 ? 1 : 0.6)
                .offset(x: 236, y: 56).opacity(s >= 4 ? 1 : 0)
            Text(chip.0).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.65)
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, chip.1))
                .frame(width: B).offset(y: H - 36)
        }
    }
    // MARK: Låtbekjennelsen: alle legger inn en låt, låta spilles, Emil gjetter feil og drikker, Ida forteller historien
    private var latbekjennelsen: some View {
        let hvit: Color = .white
        let gjett: [(String, CGFloat, Color)] = {
            switch s {
            case 0: return [("✓", 31, hvit), ("✓", 133, hvit), ("✓", 235, hvit)]
            case 2: return [("Live?", 133, hvit), ("Ida?", 235, hvit)]
            case 3: return [("Live?", 133, rosa), ("Ida?", 235, mint)]
            default: return []
            }
        }()
        let chip: (String, Color) = {
            switch s {
            case 0: return (T("Alle legger inn én låt – i hemmelighet", "Everyone adds one song – in secret"), Color.white)
            case 1: return (T("Verten spiller låtene én og én", "The host plays the songs one by one"), Color.white)
            case 2: return (T("Hvem valgte den? Alle gjetter", "Who picked it? Everyone guesses"), Color.white)
            case 3: return (T("Det var Ida! Emil gjettet feil og drikker 1", "It was Ida! Emil guessed wrong and drinks 1"), rosa)
            default: return (T("Ida forteller historien – beste deler ut 3", "Ida tells the story – best one hands out 3"), gul)
            }
        }()
        return ZStack(alignment: .topLeading) {
            Color(hex: "#FFC49B")
            gulv(Color(hex: "#FFDDBE"))
            person(s >= 4 ? "ida-glad" : "ida", x: 20, k: 0.9)
            person(s == 3 ? "emil-drikk" : s == 2 ? "emil-pek" : "emil", x: 122, k: 0.9)
            person(s == 3 ? "live-glad" : s == 2 ? "live-pek" : "live", x: 224, k: 0.9)
            // Kortet: kategorien, låta som spilles, så historien
            Group {
                if s == 0 {
                    VStack(spacing: 2) {
                        Text(T("KATEGORI", "CATEGORY")).font(.archivo(11, vekt: 900)).opacity(0.6)
                        Text(T("Låta fra russetida", "Your graduation song")).font(.archivo(17, vekt: 900)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                } else if s <= 3 {
                    HStack(spacing: 10) {
                        Text("♪").font(.archivo(20, vekt: 900)).frame(width: 34, height: 34).background(Circle().fill(gul)).overlay(Circle().stroke(morkBlekk, lineWidth: 2))
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Mr. Brightside").font(.archivo(16, vekt: 900)).lineLimit(1)
                            Text("The Killers").font(.archivo(12, vekt: 700)).opacity(0.7)
                        }
                    }
                } else {
                    Text(T("«Vi sang den på russebussen!»", "“We sang it on the party bus!”")).font(.archivo(15, vekt: 800)).lineLimit(1).minimumScaleFactor(0.75)
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 8).frame(width: 290).background(boks(14))
            .id(s == 0 ? 0 : s <= 3 ? 1 : 2).transition(.opacity)
            .frame(width: B).offset(y: 6)
            // Svarene og gjettingen over hodene
            ForEach(Array(gjett.enumerated()), id: \.offset) { _, g in
                Text(g.0).font(.archivo(15, vekt: 900)).lineLimit(1).frame(width: 80, height: 30)
                    .background(boks(10, g.2)).offset(x: g.1, y: 60)
            }
            Text(chip.0).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.65)
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, chip.1))
                .frame(width: B).offset(y: H - 36)
        }
    }

    // MARK: Ukjent avsender: alle svarer anonymt, ett svar vises, Tobias gjetter feil og drikker
    private var ukjentAvsender: some View {
        let hvit: Color = .white
        let gjett: [(String, CGFloat, Color)] = {
            switch s {
            case 0: return [("✓", 31, hvit), ("✓", 133, hvit), ("✓", 235, hvit)]
            case 2: return [("Sara?", 31, hvit), ("Nora?", 235, hvit)]
            case 1: return []
            default: return [("Sara?", 31, rosa), ("Nora?", 235, mint)]
            }
        }()
        let chip: (String, Color) = {
            switch s {
            case 0: return (T("Alle svarer anonymt på telefonen", "Everyone answers anonymously on their phone"), Color.white)
            case 1: return (T("Svarene vises ett og ett", "The answers show one at a time"), Color.white)
            case 2: return (T("Hvem skrev det? Alle gjetter", "Who wrote it? Everyone guesses"), Color.white)
            default: return (T("Nora skrev det – Tobias bommet og drikker", "Nora wrote it – Tobias missed and drinks"), gul)
            }
        }()
        return ZStack(alignment: .topLeading) {
            Color(hex: "#FFE07A")
            gulv(Color(hex: "#FFEDB0"))
            person(s >= 3 ? "tobias-drikk" : s == 2 ? "tobias-pek" : "tobias", x: 20, k: 0.9)
            person(s >= 3 ? "nora-glad" : "nora", x: 122, k: 0.9)
            person(s >= 3 ? "sara-glad" : s == 2 ? "sara-pek" : "sara", x: 224, k: 0.9)
            // Spørsmålet, så det anonyme svaret
            Group {
                if s == 0 {
                    VStack(spacing: 2) {
                        Text(T("SPØRSMÅL", "QUESTION")).font(.archivo(11, vekt: 900)).opacity(0.6)
                        Text(T("Det rareste du har spist?", "The weirdest thing you've eaten?")).font(.archivo(16, vekt: 900)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                } else {
                    VStack(spacing: 2) {
                        Text(T("UKJENT AVSENDER", "UNKNOWN SENDER")).font(.archivo(11, vekt: 900)).opacity(0.6)
                        Text(T("«Maur, på et marked i Thailand»", "“Ants, at a market in Thailand”")).font(.archivo(16, vekt: 900)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 8).frame(width: 290).background(boks(14))
            .id(s == 0).transition(.opacity)
            .frame(width: B).offset(y: 6)
            ForEach(Array(gjett.enumerated()), id: \.offset) { _, g in
                Text(g.0).font(.archivo(15, vekt: 900)).lineLimit(1).frame(width: 80, height: 30)
                    .background(boks(10, g.2)).offset(x: g.1, y: 60)
            }
            Text(chip.0).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.65)
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, chip.1))
                .frame(width: B).offset(y: H - 36)
        }
    }

    // MARK: Skrøna: alle dikter opp en betydning, én er ekte, Marius går på Mias skrøne og drikker
    private var skrona: some View {
        let hvit: Color = .white
        let linjer: [(String, String)] = [(T("En dans fra Peru", "A dance from Peru"), T("Mias", "Mia's")),
                                          (T("En papegøye som ikke kan fly", "A parrot that can't fly"), ""),
                                          (T("Et gresk brød", "A Greek bread"), T("Marius'", "Marius's")),
                                          (T("En vulkan på Island", "A volcano in Iceland"), T("Lives", "Live's"))]
        let gjett: [(String, CGFloat, Color)] = {
            switch s {
            case 0: return [("✓", 31, hvit), ("✓", 133, hvit), ("✓", 235, hvit)]
            case 1: return []
            case 2: return [("2", 31, hvit), ("1", 133, hvit), ("2", 235, hvit)]
            default: return [("2", 31, mint), ("1", 133, rosa), ("2", 235, mint)]
            }
        }()
        let chip: (String, Color) = {
            switch s {
            case 0: return (T("Alle dikter opp en falsk betydning", "Everyone makes up a fake meaning"), Color.white)
            case 1: return (T("Én av dem er ekte – hvilken?", "One of them is real – which?"), Color.white)
            case 2: return (T("Alle velger den de tror er ekte", "Everyone picks the one they think is real"), Color.white)
            default: return (T("Marius gikk på Mias skrøne og drikker 1", "Marius fell for Mia's fib and drinks 1"), gul)
            }
        }()
        return ZStack(alignment: .topLeading) {
            Color(hex: "#C9E9F6")
            gulv(Color(hex: "#E3F3FA"))
            person(s >= 3 ? "mia-glad" : s == 2 ? "mia-pek" : "mia", x: 25, k: 0.8)
            person(s >= 3 ? "marius-drikk" : s == 2 ? "marius-pek" : "marius", x: 127, k: 0.8)
            person(s >= 3 ? "live-glad" : s == 2 ? "live-pek" : "live", x: 229, k: 0.8)
            // Oppslaget i leksikonet, så betydningene – fasit: skrønene strekes over, det ekte markeres
            Group {
                if s == 0 {
                    VStack(spacing: 2) {
                        Text(T("LEKSIKON · OPPSLAG", "ENCYCLOPEDIA · ENTRY")).font(.archivo(11, vekt: 900)).opacity(0.6)
                        Text(T("Hva er en kakapo?", "What is a kakapo?")).font(.archivo(18, vekt: 900)).lineLimit(1)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 1) {
                        ForEach(Array(linjer.enumerated()), id: \.offset) { i, l in
                            HStack(spacing: 6) {
                                Text("\(i + 1). " + l.0).font(.archivo(13, vekt: 800)).lineLimit(1)
                                    .strikethrough(s >= 3 && !l.1.isEmpty, color: kortRod)
                                    .padding(.horizontal, 4).background(Capsule().fill(s >= 3 && l.1.isEmpty ? mint : .clear))
                                Spacer(minLength: 0)
                                if s >= 3 { Text(l.1.isEmpty ? T("ekte", "real") : l.1).font(.archivo(11, vekt: 900)).foregroundColor(l.1.isEmpty ? morkBlekk : kortRod) }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 6).frame(width: 300).background(boks(14))
            .id(s == 0).transition(.opacity)
            .frame(width: B).offset(y: 6)
            // Valgene over hodene: Mia og Live fant det ekte, Marius valgte Mias skrøne
            ForEach(Array(gjett.enumerated()), id: \.offset) { _, g in
                Text(g.0).font(.archivo(15, vekt: 900)).lineLimit(1).frame(width: 80, height: 26)
                    .background(boks(10, g.2)).offset(x: g.1, y: 90)
            }
            Text(chip.0).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.65)
                .padding(.horizontal, 10).padding(.vertical, 6).background(boks(12, chip.1))
                .frame(width: B).offset(y: H - 36)
        }
    }

    /// Bomba i Kategorier: svart kule med lunte og gnist (som symbolet)
    private var bombe: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 2).fill(morkBlekk).frame(width: 9, height: 8).rotationEffect(.degrees(45)).offset(x: 22, y: 3)
            Circle().fill(morkBlekk).frame(width: 30, height: 30).offset(x: 2, y: 8)
            Circle().trim(from: 0.55, to: 0.72).stroke(lys, style: StrokeStyle(lineWidth: 2.5, lineCap: .round)).frame(width: 20, height: 20).offset(x: 7, y: 13)
            Circle().fill(gul).overlay(Circle().stroke(morkBlekk, lineWidth: 1.5)).frame(width: 10, height: 10).offset(x: 29, y: 0)
        }
        .frame(width: 40, height: 40, alignment: .topLeading)
    }

    /// En terning med prikker
    private func terning(_ n: Int) -> some View {
        let d: CGFloat = 9
        let pkt: [Int: [(CGFloat, CGFloat)]] = [1: [(0, 0)], 2: [(-d, -d), (d, d)], 3: [(-d, -d), (0, 0), (d, d)], 4: [(-d, -d), (d, -d), (-d, d), (d, d)],
                                                5: [(-d, -d), (d, -d), (0, 0), (-d, d), (d, d)], 6: [(-d, -d), (d, -d), (-d, 0), (d, 0), (-d, d), (d, d)]]
        let p: [(CGFloat, CGFloat)] = pkt[n] ?? []
        return ZStack {
            boks(8)
            ForEach(p.indices, id: \.self) { i in Circle().fill(morkBlekk).frame(width: 6, height: 6).offset(x: p[i].0, y: p[i].1) }
        }
        .frame(width: 34, height: 34)
    }

    // MARK: Delene
    /// En figur som står på gulvet. `k` < 1 gjør den mindre (når scenen trenger plass over hodene).
    private func person(_ n: String, x: CGFloat, k: CGFloat = 1) -> some View {
        Group { if let b = fig[n] { Image(uiImage: b).resizable() } else { Color.clear } }
            .frame(width: 114 * k, height: 160 * k).offset(x: x, y: H - 4 - 160 * k)
    }
    private func gulv(_ c: Color) -> some View {
        Rectangle().fill(c).frame(width: B, height: 30)
            .overlay(alignment: .top) { Rectangle().fill(morkBlekk.opacity(0.25)).frame(height: 2) }
            .offset(y: H - 30)
    }
    private func boks(_ r: CGFloat, _ fyll: Color = .white, strek: CGFloat = 2.5) -> some View {
        RoundedRectangle(cornerRadius: r).fill(fyll).overlay(RoundedRectangle(cornerRadius: r).stroke(morkBlekk, lineWidth: strek))
    }
    private func kategori(_ navn: String, _ under: String?, _ fyll: Color, _ tekst: Color) -> some View {
        VStack(spacing: 1) {
            Text(navn).font(.archivo(12, vekt: 900)).lineLimit(1).minimumScaleFactor(0.8)
            if let under { Text(under).font(.archivo(10, vekt: 800)) }
        }
        .foregroundColor(tekst).frame(maxWidth: .infinity, maxHeight: .infinity).background(boks(12, fyll))
    }
    private func pille(_ i: Int, _ n: String) -> some View {
        HStack(spacing: 5) {
            Text("\(i + 1)").font(.archivo(11, vekt: 900)).foregroundColor(lys).frame(width: 18, height: 18).background(Circle().fill(morkBlekk))
            if i == fase { Text(n).font(.archivo(12, vekt: 800)).lineLimit(1).fixedSize() }
        }
        .padding(.leading, 5).padding(.trailing, i == fase ? 8 : 5).padding(.vertical, 5)
        .background(Capsule().fill(i == fase ? gul : Color.white)).overlay(Capsule().stroke(morkBlekk, lineWidth: 2))
    }
}

/// Kongekrona i «Se en runde» (tegnet i et 24 × 18-rutenett)
struct KroneForm: Shape {
    func path(in r: CGRect) -> Path {
        let k: CGFloat = r.width / 24
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * k, y: r.minY + y * k) }
        var sti = Path()
        sti.move(to: p(3, 13))
        for (x, y) in [(2, 4), (7, 8), (12, 1), (17, 8), (22, 4), (21, 13)] as [(CGFloat, CGFloat)] { sti.addLine(to: p(x, y)) }
        sti.closeSubpath()
        sti.move(to: p(2, 16)); sti.addLine(to: p(22, 16))
        return sti
    }
}
