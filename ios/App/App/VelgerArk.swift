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
                            HStack {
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

    /// En lek i lista: bildet, navnet og én linje om hva den går ut på – så du skjønner leken før du trykker
    private func rad(_ l: Lek) -> some View {
        HStack(spacing: 10) {
            Button(action: { trykk(l) }) {
                HStack(spacing: 12) {
                    symbol(l)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(l.navn).font(.archivo(18, vekt: 800)).foregroundColor(.primary)
                            if l.pluss { Text(l.laast ? "🔒 Pluss" : "✨ Pluss").font(.archivo(12, vekt: 800)).padding(.horizontal, 7).padding(.vertical, 3).background(Capsule().fill(gul.opacity(l.laast ? 0.35 : 1))).foregroundColor(.black) }
                        }
                        if !l.om.isEmpty { Text(l.om).font(.archivo(13, vekt: 500)).foregroundColor(.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true) }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            info(l)
        }
    }

    /// Lekebildet (det samme som i Leker-fanen), eller forbokstaven på gult når leken ikke har bilde
    private func symbol(_ l: Lek) -> some View {
        ZStack {
            if let b = LekeData.romBilde(l.id) {
                Image(uiImage: b).resizable().aspectRatio(contentMode: .fill)
            } else {
                gul
                Text(String(l.navn.prefix(1))).font(.archivo(20, vekt: 900)).foregroundColor(morkBlekk)
            }
        }
        .frame(width: 56, height: 40)
        .clipShape(RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(morkBlekk, lineWidth: 1.5))
        .accessibilityHidden(true)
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
/// Lekene får en runde to og to (Pekeleken og Kategorikongen først). Med «Reduser bevegelse» står den stille på slutten.
struct SeEnRunde: View {
    let lek: String
    let en: Bool
    static func finnes(_ id: String) -> Bool { id == "pekeleken" || id == "quiz" }

    @State private var s: Int
    @State private var pause: Bool
    @State private var fig: [String: UIImage] = [:]
    /// Scenen tegnes i faste mål og skaleres til bredden
    private let B: CGFloat = 358, H: CGFloat = 232

    init(lek: String, en: Bool) {
        self.lek = lek; self.en = en
        let rolig: Bool = UIAccessibility.isReduceMotionEnabled
        _pause = State(initialValue: rolig)
        _s = State(initialValue: rolig ? (lek == "pekeleken" ? 5 : 4) : 0)
    }

    private var pek: Bool { lek == "pekeleken" }
    private func T(_ no: String, _ eng: String) -> String { en ? eng : no }
    /// Hvor lenge hvert bilde står (ms)
    private var varighet: [Int] { pek ? [2200, 650, 650, 650, 1900, 2600, 700] : [1100, 1100, 2600, 1800, 2400, 2600, 600] }
    private var stegNavn: [String] {
        pek ? [T("Les høyt", "Read aloud"), T("Alle peker", "Everyone points"), T("Flest drikker", "Most drinks")]
            : [T("Kategori", "Category"), T("Svar", "Answer"), T("Feil drikker", "Wrong drinks"), T("Konge", "King")]
    }
    private var fase: Int { pek ? (s <= 3 ? 0 : s == 4 ? 1 : 2) : (s <= 1 ? 0 : s <= 3 ? 1 : s == 4 ? 2 : 3) }
    /// Figurene og posisjonene: navn → (folk, retning, positur)
    private var trengs: [String: (String, Int, String)] {
        pek ? ["ida": ("ida", 0, ""), "ida-pek": ("ida", 0, "{\"h\":-90}"), "marius": ("marius", 0, ""), "marius-pek": ("marius", 0, "{\"h\":-90}"),
               "emil": ("emil", 1, ""), "emil-oi": ("emil", 1, "{\"ut\":\"oi\"}"), "emil-drikk": ("emil", 1, "{\"ting\":\"ol\",\"h\":-150}"),
               "sara": ("sara", 1, ""), "sara-pek": ("sara", 1, "{\"h\":-90}")]
            : ["nora": ("nora", 0, ""), "nora-glad": ("nora", 0, "{\"h\":-165}"), "marius": ("marius", 0, ""), "marius-oi": ("marius", 0, "{\"ut\":\"oi\"}"),
               "marius-drikk": ("marius", 0, "{\"ting\":\"ol\",\"h\":-150}"), "sara": ("sara", 1, ""), "sara-glad": ("sara", 1, "{\"h\":-165}")]
    }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { g in
                Group { if pek { pekeleken } else { quiz } }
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
                kategori(T("Film", "Movies"), nil, .white, morkBlekk).frame(width: 76, height: 96).rotationEffect(.degrees(-12)).offset(x: B / 2 - 118, y: 22)
                kategori(T("Fester", "Parties"), T("Drøy", "Spicy"), kortRod, lys).frame(width: 76, height: 96).rotationEffect(.degrees(12)).offset(x: B / 2 + 42, y: 22)
                kategori(T("Geografi", "Geography"), nil, s == 1 ? gul : .white, morkBlekk).frame(width: 80, height: 100)
                    .scaleEffect(s == 1 ? 1.08 : 1).offset(x: B / 2 - 40, y: s == 1 ? 12 : 22)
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
                .frame(width: B).offset(y: H - 38 - 32).opacity(fasit ? 1 : 0)
        }
    }

    // MARK: Delene
    private func person(_ n: String, x: CGFloat) -> some View {
        Group { if let b = fig[n] { Image(uiImage: b).resizable() } else { Color.clear } }
            .frame(width: 114, height: 160).offset(x: x, y: H - 4 - 160)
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
            Text(navn).font(.archivo(14, vekt: 900))
            if let under { Text(under).font(.archivo(11, vekt: 800)) }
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
