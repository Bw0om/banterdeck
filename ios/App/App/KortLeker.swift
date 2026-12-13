import Foundation

/// Kortlekene som leser rommet selv. Hver lek er bare domenet sitt (se KortKjerne.swift): hvilke blokker rommet gir,
/// og hva et trykk betyr. Tekstene og reglene er de samme som nettsidens (rom.js), så TV-en og telefonene sier det samme.

/// Deler den faste starten («Jeg har aldri», «Hvem av dere») fra resten av kortet, så selve påstanden blir stor
private func delStart(_ tekst: String, _ starter: [String], ellers: String) -> (pre: String, rest: String) {
    for start in starter where tekst.lowercased().hasPrefix(start.lowercased() + " ") {
        return (String(tekst.prefix(start.count)), String(tekst.dropFirst(start.count + 1)))
    }
    return (ellers, tekst)
}

/// «Spill igjen» slik den står under de fleste kåringene
private func spillIgjen(_ k: LekKontekst, _ no: String, _ en: String) -> (g: String, tittel: String, under: String) {
    (g: "runde", tittel: k.T("Spill igjen", "Play again"), under: k.T(no, en))
}

/// Bunken er tom: oppsummeringen og «Hva nå?» (kortFerdig, aldriFerdig og rofSlutt i rom.js).
/// Står først i KortLeker.alle, så ingen av kortlekene tegner et kort som ikke finnes.
enum KortFerdig: KortLek {
    /// Kåringen: den øverste stort, resten som søyler
    private static func tavle(_ k: LekKontekst, _ liste: JSONVerdi?, etikett: String) -> [[String: Any]] {
        var rader: [(id: String, n: Int)] = []
        for x in liste?.liste ?? [] { rader.append((id: x["id"]?.tekst ?? "", n: Int(x["n"]?.tall ?? 0))) }
        guard let forste = rader.first, forste.n > 0 else { return [] }
        var ut: [[String: Any]] = [Blokk.tekst(etikett, "etikett")]
        ut.append(["type": "vinner", "png": k.png(forste.id), "navn": k.duNavn(forste.id), "n": "\(forste.n)"])
        if rader.count > 1 { ut.append(Blokk.soyler(k, Array(rader.dropFirst()), maks: forste.n)) }
        return ut
    }

    static func blokker(_ k: LekKontekst) -> [[String: Any]]? {
        guard k.s["type"]?.tekst == "kort", k.s["ferdig"]?.bool == true else { return nil }
        let T = k.T
        let s = k.s
        let lek: String = s["lek"]?.tekst ?? ""
        let brukt: String = T("Kortene er brukt opp", "The cards are used up")
        var ut: [[String: Any]] = []

        if lek == "ring-of-fire" {
            let ring: Bool = s["ring"]?.bool == true
            var hvordan: String = T("Alle kortene er trukket.", "Every card has been drawn.")
            if ring {
                let brutt: Bool = s["ringBrutt"]?.bool == true && s["brudd"]?.objekt != nil
                hvordan = brutt ? (s["brudd"]?["navn"]?.tekst ?? "") + T(" brøt ringen.", " broke the ring.") : T("Ringen holdt hele veien!", "The ring held all the way!")
            }
            ut.append(Blokk.topp("Ring of Fire · 52 " + T("kort", "cards"), ring ? T("Ringen er tom", "The ring is empty") : brukt, gul: true))
            ut.append(Blokk.kort("\(Int(s["konger"]?.tall ?? 0))/4", under: T("konger. ", "kings. ") + hvordan))
            let ny: (g: String, tittel: String, under: String) = (g: "kort-igjen", tittel: ring ? T("Ny ring", "New ring") : T("Ny kortstokk", "New deck"), under: T("Alle 52 kortene ut igjen", "All 52 cards out again"))
            ut.append(contentsOf: Blokk.slutt(k, igjen: ny))
            return ut
        }

        let nye: (g: String, tittel: String, under: String) = (g: "kort-igjen", tittel: T("Nye kort", "New cards"), under: T("Kort dere ikke har hatt", "Cards you haven’t had"))
        if lek == "jeg-har-aldri" {
            ut.append(Blokk.topp(T("Jeg har aldri · ", "Never have I ever · ") + "\(k.antall)" + T(" kort", " cards"), brukt, gul: true))
            let tavla: [[String: Any]] = tavle(k, s["jaTavle"], etikett: T("Mest erfaren", "Most experienced"))
            if tavla.isEmpty {
                ut.append(Blokk.tekst(T("Ingen har gjort noe av det. Et uskyldig rom – eller en gjeng gode løgnere.", "Nobody has done any of it. An innocent room – or a bunch of good liars.")))
            } else {
                ut.append(contentsOf: tavla)
                let l: [JSONVerdi] = s["jaTavle"]?.liste ?? []
                if l.count > 2, let sist = l.last, Int(sist["n"]?.tall ?? 0) < Int(l[0]["n"]?.tall ?? 0) {
                    ut.append(Blokk.tekst(k.duNavn(sist["id"]?.tekst) + T(": «Et uskyldig liv.» Eller en god løgner.", ": “An innocent life.” Or a good liar."), "merk"))
                }
            }
            ut.append(contentsOf: Blokk.slutt(k, igjen: nye))
            return ut
        }

        ut.append(Blokk.topp((s["navn"]?.tekst ?? "") + " · \(k.antall)" + T(" kort", " cards"), brukt, gul: true))
        let pekt: [[String: Any]] = lek == "pekeleken" ? tavle(k, s["pekSlutt"], etikett: T("Mest utpekt i kveld", "Most pointed at tonight")) : []
        if pekt.isEmpty { ut.append(Blokk.kort("\(k.antall)", under: T("kort spilt. Det var det.", "cards played. That was it."))) }
        else { ut.append(contentsOf: pekt) }
        ut.append(contentsOf: Blokk.slutt(k, igjen: nye))
        return ut
    }

    static func handling(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]? { nil }
}

/// Jeg har aldri: alle svarer i hemmelighet, så snus svarene samtidig (aldriSpill i rom.js).
/// Ved avsløringen deler rommet seg i to: de som har, går til den ene siden, resten til den andre.
enum JegHarAldri: KortLek {
    /// Kortet figurene i rommet sist ble stilt opp etter (én gang per kort, ikke for hver oppdatering)
    private static var stilt: String = ""

    /// De to sidene etter avsløringen: «Har» (rosa, drikker) og «Har aldri» (slipper), med hodene på hver side
    private static func side(_ k: LekKontekst, _ tittel: String, _ ider: [String], har: Bool) -> [String: Any] {
        var hoder: [String] = []
        var navnene: [String] = []
        for id in ider { hoder.append(k.png(id, har ? "oi" : "")); navnene.append(k.duNavn(id)) }
        let ingen: [String: String] = [:]
        var f: [String: Any] = ["tekst": tittel, "under": navnene.joined(separator: " · "), "alene": har, "stor": false, "hoder": hoder, "farge": har ? "rosa" : "mint"]
        f["valgt"] = false; f["g"] = ""; f["attrs"] = ingen
        f["stempel"] = har ? k.T("drikker", "drinks") : k.T("slipper", "safe")
        return f
    }

    static func blokker(_ k: LekKontekst) -> [[String: Any]]? {
        guard let a = k.s["aldri"], a.objekt != nil else { return nil }
        let T = k.T
        let nr: String = T("Jeg har aldri · kort ", "Never have I ever · card ") + "\(k.pos + 1)" + T(" av ", " of ") + "\(k.antall)"
        let avslort: Bool = a["fase"]?.tekst == "avslort"
        var ut: [[String: Any]] = []

        // Kortet uten «Jeg har aldri» foran – det står over teksten, så selve påstanden blir stor
        func kortet(liten: Bool) -> [String: Any] {
            let del = delStart(k.s["kort"]?["t"]?.tekst ?? "", ["Jeg har aldri", "Never have I ever"], ellers: T("Jeg har aldri", "Never have I ever"))
            return Blokk.kort(del.rest, pre: del.pre + " …", tag: k.s["kort"]?["k"]?.tekst ?? "", liten: liten)
        }

        if !avslort {
            // Svarrunden: hvem som har svart (ikke hva)
            let svart = k.ider(a["harSvart"])
            let mitt: String = a["mitt"]?.tekst ?? ""
            ut.append(Blokk.topp(nr, T("Svar i hemmelighet", "Answer in secret"), frist: k.s["frist"]?.tall ?? 0))
            ut.append(kortet(liten: false))
            // To store knapper under hverandre: rosa «Jeg har» og mint «Har aldri» (holdstem-blokka sender «lh-stem»)
            let harKnapp: [String: Any] = ["paa": "har", "tekst": T("Jeg har", "I have"), "under": T("jeg drikker", "I drink"), "valgt": mitt == "har", "dempet": mitt == "aldri", "x2": false, "logn": true]
            let aldriKnapp: [String: Any] = ["paa": "aldri", "tekst": T("Har aldri", "Never"), "under": T("jeg slipper", "I’m safe"), "valgt": mitt == "aldri", "dempet": mitt == "har", "x2": false, "logn": false]
            ut.append(["type": "holdstem", "knapper": [harKnapp, aldriKnapp]])
            ut.append(Blokk.tekst(T("SVARET VISES FØRST NÅR ALLE HAR SVART", "ANSWERS SHOW ONCE EVERYONE HAS ANSWERED"), "etikett"))
            var mangler: [String] = []
            for p in k.t.spillere where !svart.contains(p.id) { mangler.append(p.navn) }
            if !mitt.isEmpty && !mangler.isEmpty {
                var hvem: String = mangler.prefix(3).joined(separator: ", ")
                if mangler.count > 3 { hvem += T(" og ", " and ") + "\(mangler.count - 3)" + T(" til", " more") }
                ut.append(Blokk.tekst(T("Venter på ", "Waiting for ") + hvem + T(". Du kan bytte svar så lenge.", ". You can still change your answer.")))
            }
            if k.vert && !svart.isEmpty { ut.append(Blokk.knapp("avslor", T("Vis svarene nå", "Show the answers now"), stil: "link")) }
            let status: String = "\(svart.count)" + T(" AV ", " OF ") + "\(k.t.spillere.count)" + T(" HAR SVART", " HAVE ANSWERED")
            ut.append(Blokk.benk(k, status: status, oppe: Set(svart)))
        } else {
            let har = k.ider(a["har"])
            let n = k.t.spillere.count
            var resten: [String] = []
            for p in k.t.spillere where !har.contains(p.id) { resten.append(p.id) }
            // Rommet deler seg i to – én gang per kort
            let kortNokkel: String = k.t.kode + "|\(k.pos)|" + (k.s["kort"]?["id"]?.tekst ?? "")
            if kortNokkel != stilt {
                stilt = kortNokkel
                EtasjeStyring.felles.festStill("sider", [har, resten])
            }
            let sisteKort: Bool = k.pos + 1 >= k.antall
            let videre = Blokk.videre(k, sisteKort ? T("Til oppsummeringen", "To the recap") : T("Neste kort", "Next card"))
            ut.append(Blokk.topp(nr, T("Snudd!", "Flipped!"), gul: true))
            ut.append(kortet(liten: true))
            if let ulv = a["ulv"]?.tekst, !ulv.isEmpty {
                // Bare én har gjort det: søkelyset og historien
                let jeg: Bool = ulv == k.meg
                let nektet: Bool = a["nektet"]?.bool ?? false
                var tekst: String
                if nektet { tekst = (jeg ? T("Du nektet. Fire ", "You refused. Four ") : k.navn(ulv) + T(" nektet. Fire ", " refused. Four ")) + k.slurkOrd(4) + "." }
                else if jeg { tekst = T("Du drikker to. Nekter du å fortelle, blir det fire.", "You drink two. Refuse to tell and it’s four.") }
                else { tekst = k.navn(ulv) + T(" drikker to. Nekter hen å fortelle, blir det fire.", " drinks two. Refuse to tell and it’s four.") }
                var nekt: [String: Any]? = nil
                if (jeg || k.vert) && !nektet {
                    nekt = Blokk.knapp("aldri-nekt", jeg ? T("Jeg nekter (+2)", "I refuse (+2)") : T("Nekter å fortelle (+2)", "Refuses to tell (+2)"), stil: "link")
                }
                ut.append(Blokk.ulv(etikett: T("Bare én har gjort det", "Only one has done it"), navn: k.duNavn(ulv), be: T("Fortell historien!", "Tell the story!"),
                                    tekst: tekst, png: k.png(ulv, "oi"), knapp: nekt))
                ut.append(videre)
                ut.append(Blokk.benk(k, oi: ulv, flat: true))
            } else {
                let kjedelig: String? = a["kjedelig"]?.tekst
                var dom: String
                if har.isEmpty {
                    dom = T("Ingen har gjort det.", "Nobody has.") + " " + T("Et uskyldig rom.", "What an innocent room.")
                    if let kj = kjedelig, !kj.isEmpty {
                        dom += " " + (kj == k.meg ? T("Du trakk kortet og drikker én for å ha valgt et kjedelig kort.", "You drew it, so you drink one for picking a boring card.")
                                                  : k.navn(kj) + T(" trakk kortet og drikker én for å ha valgt et kjedelig kort.", " drew it and drinks one for picking a boring card."))
                    }
                } else if har.count == n && n > 1 {
                    dom = T("Alle har gjort det.", "Everyone has.") + " " + T("Skål – dere er like ille alle sammen.", "Cheers – you’re all as bad as each other.")
                } else {
                    let hvem: String = har.contains(k.meg) ? T("dere drikker én.", "you drink one.") : T("de drikker én.", "they drink one.")
                    dom = "\(har.count)" + T(" av ", " of ") + "\(n)" + T(" har gjort det", " have done it") + " – " + hvem
                }
                // De to sidene med hodene: «Har» drikker, «Har aldri» slipper
                var sidene: [[String: Any]] = []
                if !har.isEmpty { sidene.append(side(k, T("Har", "Have"), har, har: true)) }
                if !har.isEmpty && !resten.isEmpty { sidene.append(side(k, T("Har aldri", "Never have"), resten, har: false)) }
                if !sidene.isEmpty { ut.append(["type": "flokker", "kort": sidene, "side": true]) }
                ut.append(Blokk.tekst(dom, "dom"))
                if let mest = a["mest"], let id = mest["id"]?.tekst {
                    let ganger = Int(mest["n"]?.tall ?? 0)
                    ut.append(Blokk.tekst(k.navn(id) + T(" har gjort det ", " has done it ") + "\(ganger)" + T(" ganger i kveld. Mest av alle.", " times tonight. More than anyone."), "merk"))
                }
                ut.append(videre)
                // Uten sider (ingen har gjort det) står benken der, med den som trakk det kjedelige kortet
                if sidene.isEmpty { ut.append(Blokk.benk(k, oi: (kjedelig ?? "").isEmpty ? nil : kjedelig, flat: true)) }
            }
        }
        if let bryter = Blokk.bryter(k) { ut.append(bryter) }
        return ut
    }

    static func handling(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]? {
        switch g {
        case "lh-stem":
            // De to store svarknappene (holdstem-blokka): «paa» er svaret
            guard let v = attrs["paa"], v == "har" || v == "aldri" else { return nil }
            return ["handling": "aldri-svar", "v": v]
        case "aldri-nekt": return ["handling": "aldri-nekt"]
        default: return nil
        }
    }
}

/// Enten eller: alle velger side i hemmelighet, mindretallet drikker – og står én alene, må valget forsvares (eeSpill i rom.js)
enum EntenEller: KortLek {
    static func blokker(_ k: LekKontekst) -> [[String: Any]]? {
        guard let e = k.s["ee"], e.objekt != nil else { return nil }
        let T = k.T
        let fase: String = e["fase"]?.tekst ?? "svar"
        let a: String = e["a"]?.tekst ?? "", b: String = e["b"]?.tekst ?? ""
        let nr: String = T("Enten eller · kort ", "Would you rather · card ") + "\(k.pos + 1)" + T(" av ", " of ") + "\(k.antall)"
        var ut: [[String: Any]] = []

        if fase == "svar" {
            let svart = k.ider(e["harSvart"])
            let mitt: String = e["mitt"]?.tekst ?? ""
            let alleHar: Bool = !k.t.spillere.contains { !svart.contains($0.id) }
            ut.append(Blokk.topp(nr, T("Velg side", "Pick a side"), frist: k.s["frist"]?.tall ?? 0))
            ut.append(Blokk.rad([
                Blokk.knapp("ee-velg", a, under: T("Enten", "Either"), attrs: ["v": "a"], paa: mitt == "a"),
                Blokk.knapp("ee-velg", b, under: T("Eller", "Or"), attrs: ["v": "b"], paa: mitt == "b")
            ]))
            var hint: String
            if mitt.isEmpty { hint = T("Velg, så reiser hodet ditt seg. Ingen ser hva du velger før klokka er ute. Mindretallet drikker.", "Pick, and your head rises. Nobody sees your pick until the clock runs out. The minority drinks.") }
            else if alleHar { hint = T("Alle har valgt. Snus om et øyeblikk …", "Everyone has picked. Flipping in a moment …") }
            else { hint = T("Valgt. Ingen ser noe før klokka er ute – du kan bytte så lenge.", "Picked. Nobody sees anything until the clock runs out – you can still change.") }
            ut.append(Blokk.tekst(hint))
            if k.vert && !svart.isEmpty && !alleHar { ut.append(Blokk.knapp("avslor", T("Snu nå", "Flip now"), stil: "link")) }
            ut.append(Blokk.benk(k, oppe: Set(svart)))
            return ut
        }

        let r: JSONVerdi? = e["resultat"]
        let paaA = k.ider(r?["a"]), paaB = k.ider(r?["b"])
        let alene: String = r?["alene"]?.tekst ?? ""
        ut.append(Blokk.topp(nr, fase == "forsvar" ? T("Én alene!", "One alone!") : T("Snudd!", "Flipped!"), gul: true))
        ut.append(Blokk.sider(k, a: (T("Enten", "Either") + " · \(paaA.count)", a, paaA), b: (T("Eller", "Or") + " · \(paaB.count)", b, paaB)))
        let benk = Blokk.benk(k, oi: alene.isEmpty ? nil : alene, flat: true)

        if fase == "forsvar" {
            let jeg: Bool = alene == k.meg
            let valg: String = paaA.contains(alene) ? a : b
            let hvem: String = jeg ? T("du", "you") : k.navn(alene)
            let ellers: String = jeg ? T("drikker du to.", "you drink two.") : T("drikker hen to.", "they drink two.")
            let tekst: String = T("20 sekunder. Får ", "20 seconds. If ") + hvem + T(" med seg én, drikker den personen. Ellers ", " wins one person over, that person drinks. Otherwise ") + ellers
            ut.append(Blokk.ulv(etikett: T("Alene om ", "Alone on ") + "«" + valg + "»", navn: k.duNavn(alene),
                                be: jeg ? T("Forsvar valget ditt!", "Defend your pick!") : T("Forsvar valget!", "Defend the pick!"), tekst: tekst))
            if jeg || k.vert {
                if k.merker.contains("ee-med") {
                    // Hvem byttet side? Én knapp per person
                    ut.append(Blokk.tekst(T("Hvem byttet side?", "Who switched?"), "etikett"))
                    var knapper: [[String: Any]] = []
                    for p in k.t.spillere where p.id != alene { knapper.append(Blokk.knapp("ee-forsvar", p.navn, attrs: ["med": p.id])) }
                    ut.append(Blokk.rad(knapper))
                } else {
                    ut.append(Blokk.rad([Blokk.knapp("ee-med", T("Fikk med én", "Won one over")), Blokk.knapp("ee-forsvar", T("Drikk to", "Drink two"), stil: "nei")]))
                }
            } else {
                ut.append(Blokk.tekst(k.navn(alene) + T(" (eller verten) trykker når talen er holdt.", " (or the host) taps once the speech is done.")))
            }
            ut.append(benk)
            return ut
        }

        // Avslørt: dommen
        var dom: String
        let mindretall = k.ider(r?["mindretall"])
        if r?["uavgjort"]?.bool == true {
            dom = T("Uavgjort!", "A tie!") + " " + T("Skål, alle sammen.", "Cheers, everyone.")
        } else if let kj = r?["kjedelig"]?.tekst, !kj.isEmpty {
            dom = T("Enstemmig.", "Unanimous.") + " " + T("For lett kort – ", "Too easy a card – ") + k.duNavn(kj) + T(" trakk det og drikker én.", " drew it and drinks one.")
        } else if !alene.isEmpty {
            if let med = r?["med"]?.tekst, !med.isEmpty { dom = k.duNavn(alene) + T(" fikk med seg ", " won over ") + k.duNavn(med) + ". " + k.duNavn(med) + T(" drikker én.", " drinks one.") }
            else { dom = k.duNavn(alene) + T(" sto alene.", " stood alone.") + " " + T("Drikker to.", "Drinks two.") }
        } else if !mindretall.isEmpty {
            var navnene: [String] = []
            for id in mindretall { navnene.append(k.duNavn(id)) }
            let hale: String = T(" er i mindretall.", mindretall.count == 1 ? " is in the minority." : " are in the minority.")
            dom = navnene.joined(separator: T(" og ", " and ")) + hale + " " + T("Én slurk hver.", "One sip each.")
        } else {
            dom = T("Ingen valgte. Et stille rom.", "Nobody picked. A quiet room.")
        }
        ut.append(Blokk.tekst(dom, "dom"))
        ut.append(Blokk.videre(k, k.pos + 1 >= k.antall ? T("Til oppsummeringen", "To the recap") : T("Neste kort", "Next card")))
        ut.append(benk)
        return ut
    }

    static func handling(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]? {
        switch g {
        case "ee-velg":
            guard let v = attrs["v"], v == "a" || v == "b" else { return nil }
            return ["handling": "ee-velg", "v": v, "_lyd": "pop"]
        case "ee-med": return ["_merk": "ee-med"]
        case "ee-forsvar":
            if let med = attrs["med"], !med.isEmpty { return ["handling": "ee-forsvar", "med": med] }
            return ["handling": "ee-forsvar"]
        default: return nil
        }
    }
}

/// Rygg mot rygg: to peker i hemmelighet på seg selv eller den andre, resten gjetter (rrSpill i rom.js)
enum RyggMotRygg: KortLek {
    static func blokker(_ k: LekKontekst) -> [[String: Any]]? {
        guard let r = k.s["rr"], r.objekt != nil else { return nil }
        let T = k.T
        let a: String = r["a"]?.tekst ?? "", b: String = r["b"]?.tekst ?? "", jeg: String = k.meg
        let iPar: Bool = jeg == a || jeg == b
        let annen: String = jeg == a ? b : a
        let svarer: Bool = (r["fase"]?.tekst ?? "svar") == "svar"
        let res: JSONVerdi? = r["resultat"]
        let harFasit: Bool = res?["fasit"]?.tekst != nil
        let enige: Bool = res?["enige"]?.bool ?? false
        let mitt: String = r["mitt"]?.tekst ?? ""
        let gjettere = k.t.spillere.filter { $0.id != a && $0.id != b }
        var ut: [[String: Any]] = []

        var chip: String
        if svarer { chip = iPar ? T("Rygg mot rygg", "Back to back") : T("Gjett", "Guess") }
        else if harFasit { chip = enige ? T("Enige!", "Agreed!") : T("Uenige!", "Disagreed!") }
        else { chip = T("Snudd!", "Flipped!") }
        let nr: String = T("Rygg mot rygg · kort ", "Back to back · card ") + "\(k.pos + 1)" + T(" av ", " of ") + "\(k.antall)"
        ut.append(Blokk.topp(nr, chip, gul: !svarer, frist: svarer ? (k.s["frist"]?.tall ?? 0) : 0))

        let del = delStart(k.s["kort"]?["t"]?.tekst ?? "", ["Hvem av dere", "Which of you", "Who of you"], ellers: T("Hvem av dere", "Which of you"))
        let paret: String = iPar ? "" : k.navn(a) + T(" og ", " and ") + k.navn(b) + ": "
        ut.append(Blokk.kort(del.rest, pre: paret + del.pre + " …"))

        if svarer {
            let pekt = k.ider(r["harPekt"]), gjettet = k.ider(r["harGjettet"])
            var status: String = "\(pekt.count)" + T(" av 2 har pekt", " of 2 pointed")
            if !gjettere.isEmpty { status += " · \(gjettet.count)" + T(" av ", " of ") + "\(gjettere.count)" + T(" har gjettet", " guessed") }
            if iPar {
                ut.append(Blokk.tekst(T("Snu ryggen til ", "Turn your back to ") + k.navn(annen) + T(". Ikke se – pek i hemmelighet.", ". No peeking – point in secret.")))
                ut.append(Blokk.rad([
                    Blokk.knapp("rr-pek", T("Meg", "Me"), under: T("Pek på", "Point at"), attrs: ["v": jeg], paa: mitt == jeg),
                    Blokk.knapp("rr-pek", k.navn(annen), under: T("Pek på", "Point at"), attrs: ["v": annen], paa: mitt == annen)
                ]))
                var hint: String
                if !mitt.isEmpty { hint = T("Pekt. ", "Pointed. ") + k.navn(annen) + T(" ser ikke hva du valgte – og du ser ikke hva hen valgte.", " can’t see your pick – and you can’t see theirs.") }
                else if !gjettere.isEmpty { hint = T("De andre gjetter hva dere peker på.", "The others are guessing what you point at.") }
                else { hint = T("Blir dere enige?", "Will you agree?") }
                ut.append(Blokk.tekst(hint))
            } else {
                ut.append(Blokk.tekst(T("Hva tror du de to peker på? Gjetter du feil, drikker du én.", "What do you think the two point at? Guess wrong and you drink one.")))
                ut.append(Blokk.rad([
                    Blokk.knapp("rr-gjett", k.navn(a), under: T("Begge peker på", "Both point at"), attrs: ["v": a], paa: mitt == a),
                    Blokk.knapp("rr-gjett", k.navn(b), under: T("Begge peker på", "Both point at"), attrs: ["v": b], paa: mitt == b),
                    Blokk.knapp("rr-gjett", T("De blir uenige", "They disagree"), under: T("Peker på hver sin", "Each points at someone else"), attrs: ["v": "uenig"], paa: mitt == "uenig")
                ]))
                ut.append(Blokk.tekst(mitt.isEmpty ? T("Ingen ser hva du gjetter før de to har pekt.", "Nobody sees your guess until the two have pointed.")
                                                   : T("Gjettet – hodet ditt reiser seg. Du kan bytte til tiden er ute.", "Guessed – your head rises. You can change until time is up.")))
            }
            if k.vert && (!pekt.isEmpty || !gjettet.isEmpty) { ut.append(Blokk.knapp("avslor", T("Snu dem nå", "Turn them now"), stil: "link")) }
            ut.append(Blokk.benk(k, status: status, oppe: Set([a, b] + gjettet)))
            return ut
        }

        // Snudd: dommen, og hvem som gjettet hva
        let pa: String = res?["pa"]?.tekst ?? "", pb: String = res?["pb"]?.tekst ?? ""
        let mangler = k.ider(res?["mangler"]), feil = k.ider(res?["feil"])
        func selv(_ id: String) -> String { id == jeg ? T("deg selv", "yourself") : T("seg selv", "themself") }
        func paa(_ hvem: String, _ pekte: String) -> String { pekte == hvem ? selv(hvem) : (pekte == jeg ? T("deg", "you") : k.navn(pekte)) }
        if !harFasit {
            var navnene: [String] = []
            for id in mangler { navnene.append(k.duNavn(id)) }
            ut.append(Blokk.dom(navnene.joined(separator: T(" og ", " and ")) + T(" pekte ikke", " didn’t point"), stil: "tom",
                                over: T("Snudd", "Flipped"), under: T("Glemte du det? Én slurk.", "Forgot? One sip.")))
        } else if enige {
            ut.append(Blokk.dom(T("Begge pekte på ", "Both pointed at ") + (pa == jeg ? T("deg", "you") : k.navn(pa)), stil: "enige",
                                over: T("Enige!", "Agreed!"), under: k.duNavn(pa) + (pa == jeg ? T(" drikker én.", " drink one.") : T(" drikker én.", " drinks one."))))
        } else {
            let tittel: String = k.duNavn(a) + T(" pekte på ", " pointed at ") + paa(a, pa) + ", " + k.duNavn(b) + T(" på ", " at ") + paa(b, pb)
            ut.append(Blokk.dom(tittel, stil: "uenige", over: T("Uenige!", "Disagreed!"),
                                under: T("Dere kjenner ikke hverandre så godt som dere tror. Begge drikker én.", "You don’t know each other as well as you think. Both drink one.")))
        }
        var rader: [(navn: String, mellom: String, tekst: String, rett: Bool)] = []
        for p in gjettere {
            guard let g = res?["gjett"]?[p.id]?.tekst, !g.isEmpty else { continue }
            let bom: Bool = feil.contains(p.id)
            let utfall: String = harFasit ? (bom ? T("Drikk én", "Drink one") : T("Riktig", "Right")) : ""
            rader.append((k.duNavn(p.id), T("gjettet ", "guessed ") + (g == "uenig" ? T("uenige", "disagree") : k.navn(g)), utfall, !bom))
        }
        if !rader.isEmpty { ut.append(Blokk.liste(rader)) }
        var videre: String = T("Til oppsummeringen", "To the recap")
        if k.pos + 1 < k.antall {
            let alle = k.t.spillere
            var neste: String = k.navn(a)
            if alle.count > 2, let bi = alle.firstIndex(where: { $0.id == b }) { neste = alle[(bi + 1) % alle.count].navn }
            videre = T("Neste par: ", "Next pair: ") + k.navn(b) + T(" og ", " and ") + neste
        }
        ut.append(Blokk.videre(k, videre))
        ut.append(Blokk.benk(k, oier: harFasit && !enige ? [a, b] : mangler))
        return ut
    }

    static func handling(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]? {
        guard g == "rr-pek" || g == "rr-gjett", let v = attrs["v"], !v.isEmpty else { return nil }
        return ["handling": g, "v": v, "_lyd": "pop"]
    }
}

/// Nødt eller sannhet: én i stolen velger, gjør det, og de andre dømmer (nsSpill i rom.js)
enum NodtEllerSannhet: KortLek {
    static func blokker(_ k: LekKontekst) -> [[String: Any]]? {
        guard let r = k.s["ns"], r.objekt != nil else { return nil }
        let T = k.T
        let hvem: String = r["hvem"]?.tekst ?? "", jeg: String = k.meg
        let iStol: Bool = jeg == hvem
        let han: String = k.navn(hvem)
        let fase: String = r["fase"]?.tekst ?? "velg"
        let nodt: Bool = r["valg"]?.tekst == "nodt"
        let res: JSONVerdi? = r["resultat"]
        let feig: Bool = res?["feig"]?.bool ?? false, juks: Bool = res?["juks"]?.bool ?? false
        let mitt: String = r["mitt"]?.tekst ?? ""
        let dommere = k.t.spillere.filter { $0.id != hvem }
        let stemt = k.ider(r["harStemt"])
        var ut: [[String: Any]] = []

        var chip: String
        switch fase {
        case "velg": chip = iStol ? T("Du i stolen", "You’re up") : han + T(" i stolen", " is up")
        case "avslort": chip = feig ? T("Feig!", "Chicken!") : juks ? T("Juks!", "Cheat!") : T("Godkjent!", "Approved!")
        default: chip = nodt ? T("Nødt", "Dare") : T("Sannhet", "Truth")
        }
        let nr: String = T("Nødt eller sannhet · kort ", "Truth or dare · card ") + "\(k.pos + 1)" + T(" av ", " of ") + "\(k.antall)"
        ut.append(Blokk.topp(nr, chip, gul: fase == "velg" || fase == "avslort", frist: k.s["frist"]?.tall ?? 0))

        func kortet(liten: Bool) -> [String: Any] {
            var pre: String = (nodt ? T("Nødt for ", "Dare for ") : T("Sannhet for ", "Truth for ")) + (iStol ? T("deg", "you") : han)
            if r["auto"]?.bool == true { pre += T(" · appen valgte", " · the app picked") }
            return Blokk.kort(k.s["kort"]?["t"]?.tekst ?? "", pre: pre, stil: nodt ? "nodt" : "sannhet", liten: liten)
        }

        if fase == "velg" {
            if iStol {
                ut.append(Blokk.tekst(T("Du sitter i stolen.\nHva tør du?", "You’re in the hot seat.\nWhat do you dare?"), "stor"))
                ut.append(Blokk.rad([
                    Blokk.knapp("ns-velg", T("Nødt", "Dare"), under: T("Gjør noe – foran alle", "Do something – in front of everyone"), attrs: ["v": "nodt"], stil: "nodt"),
                    Blokk.knapp("ns-velg", T("Sannhet", "Truth"), under: T("Svar ærlig – høyt", "Answer honestly – out loud"), attrs: ["v": "sannhet"], stil: "sann")
                ]))
                ut.append(Blokk.tekst(T("Velger du ikke før klokka er ute, velger appen for deg.", "If you don’t pick before time runs out, the app picks for you.")))
            } else {
                ut.append(Blokk.tekst(han + T(" sitter i stolen.", " is in the hot seat."), "stor"))
                ut.append(Blokk.tekst(T("Hen velger nødt eller sannhet. Så blir du dommer.", "They pick truth or dare. Then you judge.")))
                if k.vert {
                    ut.append(Blokk.knapp("ns-velg", T("Velg nødt for ", "Pick dare for ") + han, attrs: ["v": "nodt"], stil: "link"))
                    ut.append(Blokk.knapp("ns-velg", T("Velg sannhet for ", "Pick truth for ") + han, attrs: ["v": "sannhet"], stil: "link"))
                }
            }
            ut.append(Blokk.benk(k, status: iStol ? T("Alle ser på deg", "Everyone’s looking at you") : T("Alle venter på ", "Everyone waits for ") + han, oppe: [], stol: hvem))
            return ut
        }
        if fase == "gjor" {
            ut.append(kortet(liten: false))
            if iStol || k.vert {
                ut.append(Blokk.knapp("ns-ferdig", iStol ? T("Ferdig – la dem dømme", "Done – let them judge") : T("Ferdig – la dem dømme ", "Done – judge ") + han, stil: "stor"))
                ut.append(Blokk.knapp("ns-feig", iStol ? T("Feig ut · drikk 3", "Chicken out · drink 3") : han + T(" feiget ut · drikker 3", " chickened out · drinks 3"), stil: "nei"))
            } else {
                ut.append(Blokk.tekst(han + (nodt ? T(" gjør det nå. Når hen er ferdig, dømmer du.", " is doing it now. When they’re done, you judge.")
                                                  : T(" svarer nå. Når hen er ferdig, dømmer du.", " is answering now. When they’re done, you judge."))))
            }
            ut.append(Blokk.benk(k, status: han + (nodt ? T(" gjør det nå", " is doing it") : T(" svarer nå", " is answering")), oppe: [], stol: hvem))
            return ut
        }
        if fase == "dom" {
            ut.append(kortet(liten: true))
            if iStol {
                ut.append(Blokk.tekst(T("De andre dømmer deg nå …", "The others are judging you …"), "stor"))
                ut.append(Blokk.knapp("ns-feig", T("Feig ut likevel · drikk 3", "Chicken out anyway · drink 3"), stil: "nei"))
            } else {
                ut.append(Blokk.tekst(nodt ? T("Du er dommer. Gjorde ", "You’re the judge. Did ") + han + T(" det skikkelig?", " really do it?")
                                           : T("Du er dommer. Tror du på ", "You’re the judge. Do you believe ") + han + "?"))
                ut.append(Blokk.rad([
                    Blokk.knapp("ns-stem", T("Godkjent", "Approved"), under: nodt ? T("Det telte", "That counts") : T("Jeg tror deg", "I believe it"), attrs: ["v": "ja"], stil: "ja", paa: mitt == "ja"),
                    Blokk.knapp("ns-stem", T("Juks!", "Cheat!"), under: nodt ? T("Det der telte ikke", "That didn’t count") : T("Det er løgn", "That’s a lie"), attrs: ["v": "nei"], stil: "nei", paa: mitt == "nei")
                ]))
                ut.append(Blokk.tekst(mitt.isEmpty ? T("Flertallet bestemmer. Likt = godkjent.", "The majority decides. A tie = approved.")
                                                   : T("Dømt. Ingen ser hva du stemte før alle har stemt.", "Judged. Nobody sees your vote until everyone has voted.")))
            }
            if k.vert && !stemt.isEmpty { ut.append(Blokk.knapp("avslor", T("Døm nå", "Judge now"), stil: "link")) }
            ut.append(Blokk.benk(k, status: "\(stemt.count)" + T(" av ", " of ") + "\(dommere.count)" + T(" har dømt", " judged"), oppe: Set(stemt), stol: hvem))
            return ut
        }

        // Dommen
        let ja = Int(res?["ja"]?.tall ?? 0), nei = Int(res?["nei"]?.tall ?? 0)
        ut.append(kortet(liten: true))
        if feig {
            ut.append(Blokk.dom(k.duNavn(hvem) + (iStol ? T(" drikker 3", " drink 3") : T(" drikker 3", " drinks 3")), stil: "feig",
                                over: T("Feig!", "Chicken!"), under: T("Alle så det. Neste gang tør du.", "Everyone saw it. Next time you’ll dare.")))
        } else if juks {
            ut.append(Blokk.dom(k.duNavn(hvem) + (iStol ? T(" drikker 2", " drink 2") : T(" drikker 2", " drinks 2")), stil: "uenige",
                                over: T("Juks · ", "Cheat · ") + "\(nei)" + T(" mot ", " to ") + "\(ja)", under: T("Det der telte ikke, mener flertallet.", "That didn’t count, says the majority.")))
        } else {
            var tittel: String
            if nodt { tittel = iStol ? T("Du klarte det!", "You did it!") : han + T(" klarte det!", " did it!") }
            else { tittel = iStol ? T("De tror deg", "They believe you") : T("Vi tror på ", "We believe ") + han }
            let over: String = T("Godkjent", "Approved") + (ja + nei > 0 ? " · \(ja)" + T(" mot ", " to ") + "\(nei)" : "")
            ut.append(Blokk.dom(tittel, stil: "enige", over: over, under: iStol ? T("Du slipper å drikke.", "You don’t drink.") : han + T(" slipper å drikke.", " doesn’t drink.")))
        }
        var rader: [(navn: String, mellom: String, tekst: String, rett: Bool)] = []
        for p in dommere {
            guard let st = res?["stemmer"]?[p.id]?.tekst, !st.isEmpty else { continue }
            rader.append((k.duNavn(p.id), "", st == "nei" ? T("Juks", "Cheat") : T("Godkjent", "Approved"), st != "nei"))
        }
        if !rader.isEmpty { ut.append(Blokk.liste(rader)) }
        var videre: String = T("Til oppsummeringen", "To the recap")
        if k.pos + 1 < k.antall {
            let alle = k.t.spillere
            var neste: String = ""
            if let hi = alle.firstIndex(where: { $0.id == hvem }) {
                let p = alle[(hi + 1) % alle.count]
                neste = p.id == jeg ? T("deg", "you") : p.navn
            }
            videre = T("Neste i stolen: ", "Next in the hot seat: ") + neste
        }
        ut.append(Blokk.videre(k, videre))
        ut.append(Blokk.benk(k, stol: hvem, oier: feig || juks ? [hvem] : []))
        return ut
    }

    static func handling(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]? {
        switch g {
        case "ns-velg":
            guard let v = attrs["v"], v == "nodt" || v == "sannhet" else { return nil }
            return ["handling": g, "v": v, "_lyd": "pop"]
        case "ns-stem":
            guard let v = attrs["v"], v == "ja" || v == "nei" else { return nil }
            return ["handling": g, "v": v, "_lyd": "pop"]
        case "ns-ferdig", "ns-feig": return ["handling": g, "_lyd": "pop"]
        default: return nil
        }
    }
}

/// Kategorier: bomba går rundt til den smeller – den som sitter med den, drikker (kbSpill i rom.js).
/// Smellet meldes av klokka i KortRom («kb-smell» når tiden er ute).
enum Kategorier: KortLek {
    static func blokker(_ k: LekKontekst) -> [[String: Any]]? {
        guard let b = k.s["kb"], b.objekt != nil else { return nil }
        let T = k.T
        let holder: String = b["holder"]?.tekst ?? "", jeg: String = k.meg
        let har: Bool = holder == jeg
        let han: String = k.navn(holder)
        let bom: Bool = b["fase"]?.tekst == "bom"
        let protest = k.ider(b["protest"])
        var ut: [[String: Any]] = []

        let chip: String = bom ? "BOM!" : har ? T("Din tur!", "Your turn!") : han + T(" har bomba", " has the bomb")
        let nr: String = T("Kategorier · kort ", "Categories · card ") + "\(k.pos + 1)" + T(" av ", " of ") + "\(k.antall)"
        ut.append(Blokk.topp(nr, chip, gul: !bom && !har))
        ut.append(Blokk.kort(k.s["kort"]?["t"]?.tekst ?? "", pre: T("Kategori", "Category")))

        let svar = Int(b["svar"]?.tall ?? 0)
        let bombe: [String: Any] = ["id": holder, "bom": bom, "start": NSNumber(value: b["start"]?.tall ?? 0), "smell": NSNumber(value: b["smell"]?.tall ?? 0)]
        let benk = Blokk.benk(k, status: svar > 0 ? "\(svar)" + T(" svar", " answers") : "", oier: bom ? [holder] : [], bombe: bombe)

        if bom {
            let n = Int(b["resultat"]?["svar"]?.tall ?? 0)
            ut.append(Blokk.dom(har ? T("Du drikker 2", "You drink 2") : han + T(" drikker 2", " drinks 2"), stil: "uenige", over: "BOM! · \(n)" + T(" svar", " answers")))
            ut.append(Blokk.videre(k, k.pos + 1 >= k.antall ? T("Til oppsummeringen", "To the recap") : T("Ny kategori", "New category")))
            ut.append(benk)
            return ut
        }
        var sagt: [String: Any]? = nil
        if !protest.isEmpty {
            var navnene: [String] = []
            for id in protest { navnene.append(id == jeg ? T("du", "you") : k.navn(id)) }
            sagt = Blokk.tekst(T("Sagt før!", "Said before!") + " " + navnene.joined(separator: ", "), "merk")
        }
        if har {
            ut.append(Blokk.knapp("kb-send", T("Sagt!", "Said it!"), under: T("Send bomba →", "Pass the bomb →"), attrs: ["fra": holder], stil: "stor"))
            if let sagt { ut.append(sagt) }
        } else {
            if let sagt { ut.append(sagt) }
            if !protest.contains(jeg) { ut.append(Blokk.knapp("kb-protest", T("Sagt før!", "Said before!"), stil: "nei")) }
            if k.vert { ut.append(Blokk.knapp("kb-send", T("Send for ", "Pass for ") + han, attrs: ["fra": holder], stil: "link")) }
        }
        ut.append(benk)
        return ut
    }

    static func handling(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]? {
        switch g {
        case "kb-send":
            guard let fra = attrs["fra"], !fra.isEmpty else { return nil }
            return ["handling": g, "fra": fra, "_lyd": "pop"]
        case "kb-protest": return ["handling": g, "_lyd": "womp"]
        default: return nil
        }
    }
}

/// Vanlige kort: ett kort om gangen, og den som kan, trekker neste (slutten av kortSpill i rom.js).
/// Står sist i KortLeker.alle – lekene med egne regler får velge først.
enum VanligKort: KortLek {
    static func blokker(_ k: LekKontekst) -> [[String: Any]]? {
        if k.s["ring"]?.bool == true || k.s["lek"]?.tekst == "ring-of-fire" { return nil }
        if k.s["lb"]?.objekt != nil { return nil }
        if let pek = k.s["pek"], pek.objekt != nil, pek["fase"]?.tekst != "hendelse" { return nil }
        guard let tekst = k.s["kort"]?["t"]?.tekst, !tekst.isEmpty else { return nil }
        var ut: [[String: Any]] = []
        ut.append(Blokk.topp(k.s["navn"]?.tekst ?? "", k.antall > 0 ? "\(k.pos + 1) / \(k.antall)" : ""))
        ut.append(Blokk.kort(tekst, tag: k.s["kort"]?["k"]?.tekst ?? ""))
        ut.append(Blokk.videre(k, k.T("Neste kort", "Next card")))
        if let bryter = Blokk.bryter(k) { ut.append(bryter) }
        return ut
    }

    static func handling(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]? { nil }
}

/// Låttittel og artist fra «Låt – artist» (lbDel i rom.js)
private func latDel(_ tekst: String) -> (tittel: String, artist: String) {
    var forst: Range<String.Index>? = nil
    for skille in [" – ", " - "] {
        if let r = tekst.range(of: skille), forst == nil || r.lowerBound < forst!.lowerBound { forst = r }
    }
    guard let r = forst else { return (tekst, "") }
    return (String(tekst[..<r.lowerBound]), String(tekst[r.upperBound...]))
}

/// Låtbekjennelsen: alle legger en låt i bunken, så gjetter dere hvem som valgte hver, og til slutt kåres beste historie
/// (lbSpill i rom.js). Spotify-lenka til verten står bare på nettsiden.
enum Latbekjennelsen: KortLek {
    static func blokker(_ k: LekKontekst) -> [[String: Any]]? {
        guard let b = k.s["lb"], b.objekt != nil else { return nil }
        let T = k.T
        let jeg: String = k.meg
        let fase: String = b["fase"]?.tekst ?? "skriv"
        let nr = Int(b["nr"]?.tall ?? 0), antall = Int(b["antall"]?.tall ?? 0)
        let tittel: String = T("Låtbekjennelsen · kategori ", "Song confessions · category ") + "\(k.pos + 1)" + T(" av ", " of ") + "\(k.antall)"
        let frist: Double = k.s["frist"]?.tall ?? 0
        let kategori = Blokk.kort(k.s["kort"]?["t"]?.tekst ?? "")
        var ut: [[String: Any]] = []

        // Alle unntatt deg selv, som knapper med figuren på
        func hoder(_ g: String, valgt: String) -> [String: Any] {
            var knapper: [[String: Any]] = []
            for p in k.t.spillere where p.id != jeg {
                var kn = Blokk.knapp(g, p.navn, attrs: ["paa": p.id], paa: valgt == p.id)
                kn["png"] = k.png(p.id)
                knapper.append(kn)
            }
            return ["type": "hoder", "fasit": false, "knapper": knapper]
        }

        if fase == "skriv" {
            let har = k.ider(b["harSkrevet"])
            let min: String = b["min"]?.tekst ?? ""
            ut.append(Blokk.topp(tittel, min.isEmpty ? T("Velg en låt", "Pick a song") : T("Valgt", "Picked"), gul: min.isEmpty, frist: frist))
            ut.append(kategori)
            if min.isEmpty {
                ut.append(Blokk.skriv("lb-lat", felt: "v", tekst: T("Din låt", "Your song"), knapp: T("Legg i bunken", "Add it"), plass: T("Låt – artist", "Song – artist"), maks: 80))
            } else {
                ut.append(Blokk.tekst("«" + min + "»", "stor"))
                ut.append(Blokk.tekst(T("Ligger i bunken.", "In the pile.")))
            }
            if k.vert && !har.isEmpty { ut.append(Blokk.knapp("avslor", T("Start nå", "Start now"), stil: "link")) }
            ut.append(Blokk.benk(k, status: "\(har.count)" + T(" av ", " of ") + "\(k.t.spillere.count)" + T(" har valgt", " picked"), oppe: Set(har)))
            return ut
        }
        if fase == "gjett" || fase == "avslort" {
            let lat = latDel(b["lat"]?.tekst ?? "")
            let avslort: Bool = fase == "avslort"
            ut.append(Blokk.topp(tittel, T("Låt ", "Song ") + "\(nr + 1)" + T(" av ", " of ") + "\(antall)", gul: avslort, frist: avslort ? 0 : frist))
            ut.append(kategori)
            ut.append(Blokk.kort(lat.tittel, under: lat.artist, liten: true))
            if !avslort {
                let gjettet = k.ider(b["harGjettet"])
                if b["minLat"]?.bool == true {
                    ut.append(Blokk.tekst(T("Din låt! Hold maska.", "Your song! Keep a straight face."), "stor"))
                } else {
                    ut.append(Blokk.tekst(T("Hvem valgte den?", "Who picked it?")))
                    ut.append(hoder("lb-gjett", valgt: b["mittGjett"]?.tekst ?? ""))
                }
                if k.vert && !gjettet.isEmpty { ut.append(Blokk.knapp("avslor", T("Vis hvem nå", "Reveal now"), stil: "link")) }
                ut.append(Blokk.benk(k, status: "\(gjettet.count)" + T(" har gjettet", " guessed")))
                return ut
            }
            let sv: JSONVerdi? = b["svar"]
            let eier: String = sv?["eier"]?.tekst ?? ""
            let rett = k.ider(sv?["rett"]), feil = k.ider(sv?["feil"])
            var minDom: String = ""
            if eier == jeg { minDom = T("Din låt – fortell!", "Your song – tell the story!") }
            else if rett.contains(jeg) { minDom = T("Riktig!", "Right!") }
            else if feil.contains(jeg) { minDom = T("Feil – drikk én", "Wrong – drink one") }
            var bommet: [String] = []
            for id in feil { bommet.append(k.duNavn(id)) }
            ut.append(Blokk.dom(k.duNavn(eier) + T(" – fortell!", " – tell us!"), stil: eier == jeg ? "tom" : feil.contains(jeg) ? "uenige" : "enige",
                                over: minDom, under: bommet.isEmpty ? "" : T("Bommet: ", "Missed: ") + bommet.joined(separator: ", ")))
            ut.append(Blokk.knapp("lb-neste", nr + 1 >= antall ? T("Til avstemningen", "To the vote") : T("Neste låt", "Next song"), attrs: ["nr": "\(nr)"], stil: "stor"))
            ut.append(Blokk.benk(k, stol: eier.isEmpty ? nil : eier))
            return ut
        }
        if fase == "stem" {
            let stemt = k.ider(b["harStemt"])
            let min: String = b["minStemme"]?.tekst ?? ""
            ut.append(Blokk.topp(tittel, min.isEmpty ? T("Beste historie?", "Best story?") : T("Stemt", "Voted"), gul: min.isEmpty, frist: frist))
            ut.append(kategori)
            ut.append(Blokk.tekst(T("Hvem hadde den beste historien?", "Who told the best story?")))
            ut.append(hoder("lb-stem", valgt: min))
            if k.vert && !stemt.isEmpty { ut.append(Blokk.knapp("avslor", T("Vis nå", "Show now"), stil: "link")) }
            ut.append(Blokk.benk(k, status: "\(stemt.count)" + T(" av ", " of ") + "\(k.t.spillere.count)" + T(" har stemt", " voted"), oppe: Set(stemt)))
            return ut
        }

        // Ferdig med kategorien: vinneren og alle låtene
        let r: JSONVerdi? = b["resultat"]
        let vinnere = k.ider(r?["vinnere"])
        ut.append(Blokk.topp(tittel, vinnere.isEmpty ? T("Ferdig", "Done") : T("Vinner!", "Winner!"), gul: true))
        ut.append(kategori)
        if !vinnere.isEmpty {
            let stemmer = Int(r?["stemmer"]?.tall ?? 0)
            var navnene: [String] = []
            for id in vinnere { navnene.append(k.duNavn(id)) }
            ut.append(Blokk.dom(navnene.joined(separator: " & "), stil: "tom",
                                over: T("Beste historie · ", "Best story · ") + "\(stemmer)" + (stemmer == 1 ? T(" stemme", " vote") : T(" stemmer", " votes")), under: T("Deler ut 3.", "Hands out 3.")))
        }
        var rader: [(navn: String, mellom: String, tekst: String, rett: Bool)] = []
        for x in b["logg"]?.liste ?? [] {
            let l = latDel(x["tekst"]?.tekst ?? "")
            rader.append((l.tittel, l.artist, k.duNavn(x["eier"]?.tekst), true))
        }
        if !rader.isEmpty { ut.append(Blokk.liste(rader)) }
        ut.append(Blokk.videre(k, k.pos + 1 >= k.antall ? T("Til oppsummeringen", "To the recap") : T("Neste kategori", "Next category")))
        ut.append(Blokk.benk(k, stol: vinnere.count == 1 ? vinnere[0] : nil))
        return ut
    }

    static func handling(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]? {
        switch g {
        case "lb-gjett", "lb-stem":
            guard let paa = attrs["paa"], !paa.isEmpty else { return nil }
            return ["handling": g, "v": paa, "_lyd": "pop"]
        case "lb-neste":
            guard let nr = Int(attrs["nr"] ?? "") else { return nil }
            return ["handling": g, "nr": nr, "_lyd": "pop"]
        default: return nil
        }
    }
}

/// Ring of Fire uten ringen («Enkel – trykk for neste kort»): kortet med regelen, hvem som trakk, kongene og makkerne
/// (kortSpill og makkerHtml i rom.js). Selve ringen har sin egen skjerm. Verten bytter kortregler nederst.
enum RingOfFire: KortLek {
    /// Vertens «Kortregler»: bytt regelen på ett kort (rofReglerArk i rom.js). Merkene «rr» (åpen) og «rr:<kort>» (kortet som velges).
    private static func kortregler(_ k: LekKontekst) -> [[String: Any]] {
        let T = k.T
        let egne: [String: JSONVerdi] = k.t.raa["rofRegler"]?.objekt ?? [:]
        let teller: String = egne.isEmpty ? "" : " · \(egne.count)"
        guard k.merker.contains("rr") else { return [Blokk.knapp("rof-regler", "🃏 " + T("Kortregler", "Card rules") + teller, stil: "link")] }
        var ut: [[String: Any]] = [Blokk.knapp("rof-regler", T("Lukk kortreglene", "Close the card rules"), stil: "link")]
        var funnet: JSONVerdi? = nil
        for l in k.leker?.liste ?? [] where l["id"]?.tekst == "ring-of-fire" { funnet = l["kortregler"] }
        guard let kr = funnet, kr.objekt != nil else {
            ut.append(Blokk.tekst(T("Reglene er ikke lastet ennå.", "The rules have not loaded yet.")))
            return ut
        }
        ut.append(Blokk.tekst(T("Trykk på et kort for å bytte regelen. Standard er alltid ett trykk unna.", "Tap a card to change its rule. Standard is always one tap away.")))
        let vis: [String: String] = ["A": T("Ess", "Ace"), "J": T("Knekt", "Jack"), "Q": T("Dronning", "Queen")]
        for x in kr["rekke"]?.liste ?? [] {
            guard let v = x.tekst else { continue }
            let std: [JSONVerdi] = kr["std"]?[v]?.liste ?? []
            let egen: [JSONVerdi]? = egne[v]?.liste
            let naa: [JSONVerdi] = egen ?? std
            let apen: Bool = k.merker.contains("rr:" + v)
            let kortet: String = vis[v] ?? v
            let navn: String = naa.first?.tekst ?? ""
            let regel: String = naa.count > 1 ? (naa[1].tekst ?? "") : ""
            ut.append(Blokk.knapp("rr-apne", kortet + " · " + navn + (egen == nil ? "" : " ✎"), under: regel, attrs: ["v": v], stil: "kort", paa: apen))
            guard apen else { continue }
            ut.append(Blokk.knapp("rr-std", (std.first?.tekst ?? "") + " · " + T("standard", "standard"), attrs: ["v": v], stil: "ja", paa: egen == nil))
            for a in kr["alt"]?[v]?.liste ?? [] {
                let par: [JSONVerdi] = a.liste ?? []
                let an: String = par.first?.tekst ?? ""
                let at: String = par.count > 1 ? (par[1].tekst ?? "") : ""
                ut.append(Blokk.knapp("rr-alt", an, under: at, attrs: ["v": v, "navn": an, "tekst": at], stil: "kort", paa: egen?.first?.tekst == an))
            }
            let regelFelt: [String: Any] = ["felt": "tekst", "plass": T("Regelen", "The rule"), "maks": 160]
            ut.append(Blokk.skriv("rof-regel", felt: "navn", tekst: T("Egen regel for ", "Custom rule for ") + kortet, knapp: T("Bruk", "Use"), plass: T("Navn, f.eks. Hopp", "Name, e.g. Jump"), maks: 30,
                                  liten: true, lenke: T("Egen …", "Custom …"), fast: ["v": v], ekstra: [regelFelt]))
        }
        ut.append(Blokk.tekst(T("Kongen kan ikke byttes: første konge drikker 5, så 10, 15 og 20.", "The king cannot be changed: first king drinks 5, then 10, 15 and 20.")))
        return ut
    }

    static func blokker(_ k: LekKontekst) -> [[String: Any]]? {
        guard k.s["lek"]?.tekst == "ring-of-fire", k.s["ring"]?.bool != true else { return nil }
        guard let kort = k.s["kort"], let regel = kort["regel"]?.tekst, !regel.isEmpty else { return nil }
        let T = k.T
        let igjen: Int = max(0, k.antall - k.pos - 1)
        let konger = Int(k.s["konger"]?.tall ?? 0)
        var ut: [[String: Any]] = []
        ut.append(Blokk.topp("Ring of Fire", "\(igjen)" + T(" kort igjen", " cards left")))
        if let hvem = kort["hvem"]?.tekst, !hvem.isEmpty { ut.append(Blokk.tekst(T("Trekker", "Drawing") + ": " + hvem, "etikett")) }
        let hjorne: String = ((kort["v"]?.tekst ?? "") + " " + (kort["s"]?.tekst ?? "")).trimmingCharacters(in: .whitespaces)
        ut.append(Blokk.kort(regel, pre: hjorne, under: kort["tekst"]?.tekst ?? "", stil: kort["rod"]?.bool == true ? "rod" : ""))
        ut.append(Blokk.tekst("\(konger)/4" + T(" konger", " kings")))

        // Åtteren: den som trakk, velger makker (verten kan velge for hen)
        if let velger = k.s["velgMakker"]?.tekst, !velger.isEmpty {
            if velger == k.meg || k.vert {
                let tittel: String = velger == k.meg ? T("Velg makkeren din", "Pick your mate") : k.navn(velger) + T(" velger makker", " picks a mate")
                ut.append(Blokk.tekst("🤝 " + tittel, "etikett"))
                var knapper: [[String: Any]] = []
                for p in k.t.spillere where p.id != velger {
                    var kn = Blokk.knapp("rof-makker", p.navn, attrs: ["paa": p.id])
                    kn["png"] = k.png(p.id)
                    knapper.append(kn)
                }
                ut.append(["type": "hoder", "fasit": false, "knapper": knapper])
            } else {
                ut.append(Blokk.tekst("🤝 " + k.navn(velger) + T(" velger makker …", " is picking a mate …")))
            }
        }
        var par: [String] = []
        for m in k.s["makkere"]?.liste ?? [] {
            let to = k.ider(m)
            if to.count == 2 { par.append(k.navn(to[0]) + " ↔ " + k.navn(to[1])) }
        }
        if !par.isEmpty { ut.append(Blokk.tekst("🤝 " + par.joined(separator: " · "))) }
        ut.append(Blokk.videre(k, T("Neste kort", "Next card")))
        if k.vert { ut.append(contentsOf: kortregler(k)) }
        return ut
    }

    static func handling(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]? {
        switch g {
        case "rof-makker":
            guard let paa = attrs["paa"], !paa.isEmpty else { return nil }
            return ["handling": "rof-makker", "paa": paa, "_lyd": "pop"]
        case "rof-regler":
            guard k.vert else { return nil }
            return k.merker.contains("rr") ? ["_glem": "rr"] : ["_merk": "rr"]
        case "rr-apne":
            guard let v = attrs["v"], !v.isEmpty else { return nil }
            return k.merker.contains("rr:" + v) ? ["_glem": "rr:"] : ["_glem": "rr:", "_merk": "rr:" + v]
        case "rr-std":
            guard k.vert, let v = attrs["v"], !v.isEmpty else { return nil }
            return ["handling": "rof-regel", "v": v, "std": true]
        case "rr-alt":
            guard k.vert, let v = attrs["v"], let navn = attrs["navn"], let tekst = attrs["tekst"], !v.isEmpty else { return nil }
            return ["handling": "rof-regel", "v": v, "navn": navn, "tekst": tekst]
        default: return nil
        }
    }
}

/// Ukjent avsender (Hvem skrev): alle svarer anonymt, så gjetter dere hvem som sendte hver melding (hvemskrevSpill i rom.js).
enum UkjentAvsender: KortLek {
    static func blokker(_ k: LekKontekst) -> [[String: Any]]? {
        guard k.s["type"]?.tekst == "hvemskrev" else { return nil }
        let T = k.T
        let s = k.s
        let fase: String = s["fase"]?.tekst ?? ""
        let n = k.t.spillere.count
        let frist: Double = s["frist"]?.tall ?? 0
        let i = Int(s["i"]?.tall ?? 0), antall = Int(s["antallSvar"]?.tall ?? 0)
        let oppgave: String = s["oppgave"]?.tekst ?? ""
        var ut: [[String: Any]] = []

        if fase == "skriv" {
            let har = k.ider(s["harSkrevet"])
            let mitt: String = s["mittSvar"]?.tekst ?? ""
            ut.append(Blokk.topp(T("Ukjent avsender · runde ", "Unknown sender · round ") + "\(Int(s["runde"]?.tall ?? 1))", T("Svar anonymt", "Answer anonymously"), gul: true, frist: frist))
            ut.append(Blokk.kort(oppgave))
            if mitt.isEmpty {
                ut.append(Blokk.skriv("hs-skriv", tekst: T("Ingen får vite at det var deg", "Nobody will know it was you"), knapp: T("Send anonymt", "Send anonymously"), plass: T("Svaret ditt …", "Your answer …"), maks: 160))
            } else {
                ut.append(Blokk.tekst(T("Sendt anonymt", "Sent anonymously"), "dom"))
                ut.append(Blokk.skriv("hs-skriv", tekst: T("Endre svaret", "Edit your answer"), knapp: T("Send anonymt", "Send anonymously"), plass: T("Svaret ditt …", "Your answer …"), maks: 160,
                                      verdi: mitt, liten: true, lenke: T("Endre svaret", "Edit your answer")))
            }
            ut.append(Blokk.benk(k, status: "\(har.count)" + T(" av ", " of ") + "\(n)" + T(" har svart", " answered"), oppe: Set(har)))
            return ut
        }
        if fase == "ferdig" {
            // Alle avslørt: hvem som gjemte seg best, og alle meldingene med navn
            var logg: [(av: String, t: String, lurte: Int)] = []
            for x in s["logg"]?.liste ?? [] { logg.append((av: x["av"]?.tekst ?? "", t: x["t"]?.tekst ?? "", lurte: Int(x["lurte"]?.tall ?? 0))) }
            var best: (av: String, t: String, lurte: Int)? = nil
            for x in logg where x.lurte > (best?.lurte ?? 0) { best = x }
            ut.append(Blokk.topp(T("Ukjent avsender · runde ", "Unknown sender · round ") + "\(Int(s["runde"]?.tall ?? 1))", T("Alle avslørt", "All revealed")))
            if let best { ut.append(Blokk.dom(k.duNavn(best.av), stil: "tom", over: T("Best gjemt", "Hid best"), under: T("lurte ", "fooled ") + "\(best.lurte)")) }
            for x in logg { ut.append(["type": "melding", "navn": k.duNavn(x.av), "under": "", "tekst": x.t, "ukjent": false, "png": k.png(x.av)]) }
            ut.append(contentsOf: Blokk.slutt(k, igjen: spillIgjen(k, "Nytt spørsmål – teller i kvelden", "New question – counts tonight")))
            return ut
        }
        guard fase == "gjett" || fase == "fasit" else { return nil }
        let tittel: String = T("Ukjent avsender · melding ", "Unknown sender · message ") + "\(i + 1)" + T(" av ", " of ") + "\(antall)"
        let under: String = T("Melding ", "Message ") + "\(i + 1)" + T(" av ", " of ") + "\(antall)"
        let tekst: String = s["tekst"]?.tekst ?? ""

        if fase == "gjett" {
            let gjettet = k.ider(s["harStemt"])
            let status = Blokk.tekst("\(gjettet.count)" + T(" av ", " of ") + "\(max(0, n - 1))" + T(" har gjettet", " guessed"))
            ut.append(Blokk.topp(tittel, T("Hvem sendte den?", "Who sent it?"), gul: true, frist: frist))
            ut.append(Blokk.kort(oppgave, liten: true))
            ut.append(["type": "melding", "navn": T("Ukjent avsender", "Unknown sender"), "under": under, "tekst": tekst, "ukjent": true, "png": ""])
            if s["erMitt"]?.bool == true {
                ut.append(Blokk.tekst(T("Det er din. Hold masken.", "It’s yours. Keep a straight face."), "stor"))
            } else {
                let min: String = s["minStemme"]?.tekst ?? ""
                var knapper: [[String: Any]] = []
                for p in k.t.spillere where p.id != k.meg {
                    var kn = Blokk.knapp("hs-stem", p.navn, attrs: ["paa": p.id], paa: min == p.id)
                    kn["png"] = k.png(p.id)
                    knapper.append(kn)
                }
                ut.append(["type": "hoder", "fasit": false, "knapper": knapper])
            }
            ut.append(status)
            return ut
        }

        // Fasit: hvem som sendte den, og hvem som gjettet hva
        let forfatter: String = s["forfatter"]?.tekst ?? ""
        let erMin: Bool = forfatter == k.meg
        var stemmer: [String: String] = [:]
        for (id, v) in s["stemmer"]?.objekt ?? [:] { if let paa = v.tekst { stemmer[id] = paa } }
        var rekke: [String] = []
        for p in k.t.spillere where stemmer[p.id] != nil { rekke.append(p.id) }
        var riktige = 0
        for id in rekke where stemmer[id] == forfatter { riktige += 1 }
        ut.append(Blokk.topp(tittel, T("Avslørt", "Revealed")))
        ut.append(Blokk.kort(oppgave, liten: true))
        ut.append(["type": "melding", "navn": erMin ? T("Deg", "You") : k.navn(forfatter), "under": under, "tekst": tekst, "ukjent": false, "png": k.png(forfatter)])
        let mitt: String = stemmer[k.meg] ?? ""
        if erMin {
            if riktige > 0 { ut.append(Blokk.dom(T("Avslørt – ", "Caught – ") + "\(riktige)" + T(" gjettet deg", " guessed you"))) }
            else { ut.append(Blokk.dom(T("Ingen gjettet deg – del ut 2", "Nobody guessed you – hand out 2"), stil: "tom")) }
        } else if mitt.isEmpty {
            ut.append(Blokk.dom(T("Du gjettet ikke", "You didn’t guess")))
        } else if mitt == forfatter {
            ut.append(Blokk.dom(T("Riktig gjettet", "Right guess")))
        } else {
            ut.append(Blokk.dom(T("Feil – drikk 1", "Wrong – drink 1"), stil: "feig"))
        }
        var rader: [[String: Any]] = []
        for id in rekke {
            let paa: String = stemmer[id] ?? ""
            let rett: Bool = paa == forfatter
            let hvem: String = paa == k.meg ? T("deg", "you") : k.navn(paa)
            rader.append(["navn": k.duNavn(id), "mellom": T("gjettet", "guessed"), "tekst": hvem, "rett": rett, "feil": false, "png": k.png(id, rett ? "" : "flat")])
        }
        if !rader.isEmpty { ut.append(["type": "liste", "rader": rader]) }
        if !erMin && riktige == 0 && !rekke.isEmpty { ut.append(Blokk.tekst(k.navn(forfatter) + T(" lurte alle – deler ut 2", " fooled everyone – hands out 2"))) }
        let neste: String = i + 1 < antall ? T("Neste melding", "Next message") : T("Se hvem som gjemte seg best", "See who hid best")
        ut.append(Blokk.knapp("hs-neste", neste, attrs: ["i": "\(i)"], stil: "stor"))
        return ut
    }

    static func handling(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]? {
        switch g {
        case "hs-stem":
            guard let paa = attrs["paa"], !paa.isEmpty else { return nil }
            return ["handling": "hs-stem", "hvem": paa, "_lyd": "pop"]
        case "hs-neste":
            guard let i = Int(attrs["i"] ?? "") else { return nil }
            return ["handling": "hs-neste", "i": i]
        default: return nil
        }
    }
}

/// Skrøna (Bløff): alle dikter opp et svar, så gjelder det å finne det ekte blant skrønene (bloffSpill i rom.js).
enum Skrona: KortLek {
    static func blokker(_ k: LekKontekst) -> [[String: Any]]? {
        guard k.s["type"]?.tekst == "bloff" else { return nil }
        let T = k.T
        let s = k.s
        let fase: String = s["fase"]?.tekst ?? ""
        guard fase == "skriv" || fase == "stem" || fase == "fasit" || fase == "ferdig" else { return nil }
        let n = k.t.spillere.count
        let frist: Double = s["frist"]?.tall ?? 0
        let nr = Int(s["nr"]?.tall ?? 0), antall = Int(s["antall"]?.tall ?? 5)
        let navnet: String = T("Skrøna · leksikonet", "Tall tales · the encyclopedia")
        let oppslag: String = T("LEKSIKON · OPPSLAG ", "ENCYCLOPEDIA · ENTRY ") + "\(min(antall, nr + 1))"
        func siden(_ hint: String) -> [String: Any] { Blokk.kort(s["q"]?.tekst ?? "", pre: oppslag, under: hint) }
        var ut: [[String: Any]] = []

        if fase == "ferdig" {
            // Beste skrønemaker: de tre som lurte flest
            ut.append(Blokk.topp(navnet, T("Beste skrønemaker", "Best fibber")))
            var beste: [[String: Any]] = []
            for x in (s["lurt"]?.liste ?? []).prefix(3) {
                let id: String = x["id"]?.tekst ?? ""
                beste.append(["navn": k.duNavn(id), "mellom": "", "tekst": T("lurte ", "fooled ") + "\(Int(x["n"]?.tall ?? 0))", "rett": false, "feil": false, "png": k.png(id)])
            }
            if beste.isEmpty { ut.append(Blokk.tekst(T("Ingen ble lurt – for et ærlig lag!", "Nobody got fooled – what an honest crew!"), "dom")) }
            else { ut.append(["type": "liste", "rader": beste]) }
            ut.append(contentsOf: Blokk.slutt(k, igjen: spillIgjen(k, "Fem nye oppslag – teller i kvelden", "Five new entries – counts tonight")))
            return ut
        }
        if fase == "skriv" {
            let har = k.ider(s["harSkrevet"])
            let mitt: String = s["mittSvar"]?.tekst ?? ""
            ut.append(Blokk.topp(navnet, T("Dikt opp", "Make it up"), gul: true, frist: frist))
            ut.append(siden(T("Ett av forslagene blir det ekte. Dikt opp resten.", "One of the suggestions will be the real one. Make up the rest.")))
            if mitt.isEmpty {
                ut.append(Blokk.skriv("bf-skriv", tekst: T("Dikt opp et svar som høres ekte ut", "Make up an answer that sounds real"), knapp: T("Før det inn", "Write it in"), maks: 80))
            } else {
                ut.append(Blokk.tekst("1. " + mitt, "dom"))
                ut.append(Blokk.tekst("← " + T("ditt falske oppslag", "your fake entry"), "merk"))
                ut.append(Blokk.skriv("bf-skriv", tekst: T("Endre skrøna", "Change your fib"), knapp: T("Endre", "Change"), maks: 80, liten: true))
            }
            ut.append(Blokk.benk(k, status: "\(har.count)" + T(" av ", " of ") + "\(n)" + T(" har skrevet", " have written"), oppe: Set(har)))
            return ut
        }

        let valg: [JSONVerdi] = s["valg"]?.liste ?? []
        let minStemme: Int? = s["minStemme"]?.tall.map { Int($0) }
        let hint: String = T("Ett av forslagene er ekte.", "One of the suggestions is real.")
        if fase == "stem" {
            let stemt = k.ider(s["harStemt"])
            ut.append(Blokk.topp(navnet, T("Hvilket er ekte?", "Which is real?"), gul: true, frist: frist))
            ut.append(siden(hint))
            for (i, v) in valg.enumerated() {
                let tekst: String = "\(i + 1). " + (v["t"]?.tekst ?? "")
                if v["min"]?.bool == true { ut.append(Blokk.knapp("", tekst, stil: "", av: true)) }
                else { ut.append(Blokk.knapp("bf-stem", tekst, attrs: ["i": "\(i)"], stil: "kort", paa: minStemme == i)) }
            }
            ut.append(Blokk.tekst(minStemme == nil ? T("Trykk på betydningen du tror er ekte.", "Tap the meaning you think is real.") : T("Markert! Du kan bytte til alle har valgt.", "Marked! You can switch until everyone has picked.")))
            ut.append(Blokk.benk(k, status: "\(stemt.count)" + T(" av ", " of ") + "\(n)" + T(" har valgt", " have picked"), oppe: Set(stemt)))
            return ut
        }

        // Fasit: det ekte ringes rundt, og hver skrøne får navnet til den som diktet den opp
        var stemmer: [String: Int] = [:]
        for (id, v) in s["stemmer"]?.objekt ?? [:] { if let x = v.tall { stemmer[id] = Int(x) } }
        func velgere(_ i: Int) -> [String] {
            var ider: [String] = []
            for p in k.t.spillere where stemmer[p.id] == i { ider.append(p.id) }
            return ider
        }
        func navnene(_ ider: [String]) -> String {
            var navn: [String] = []
            for id in ider { navn.append(k.duNavn(id)) }
            return navn.joined(separator: ", ")
        }
        var mittValg = -1
        var jegRett = false
        var linjer: [[String: Any]] = []
        for (i, v) in valg.enumerated() {
            let av = k.ider(v["av"])
            let sann: Bool = av.first == "sant"
            let vg = velgere(i)
            if av.contains(k.meg) { mittValg = i }
            if sann && minStemme == i { jegRett = true }
            var notat: String
            if sann {
                notat = "✓ " + (vg.isEmpty ? T("ingen fant det", "nobody found it") : navnene(vg) + T(" fant det", " found it"))
            } else {
                var eiere: [String] = []
                for id in av { eiere.append(id == k.meg ? T("din", "your") : k.navn(id) + T("s", "’s")) }
                notat = eiere.joined(separator: " + ") + T(" skrøne", " fib")
                if !vg.isEmpty { notat += T(" – lurte ", " – fooled ") + navnene(vg) }
            }
            linjer.append(Blokk.knapp("", "\(i + 1). " + (v["t"]?.tekst ?? ""), under: notat, stil: sann ? "ja" : "", av: true))
        }
        ut.append(Blokk.topp(navnet, jegRett ? T("Du fant det!", "You found it!") : T("Fasit", "Answer")))
        ut.append(siden(hint))
        ut.append(contentsOf: linjer)
        if let fakta = s["fakta"]?.tekst, !fakta.isEmpty { ut.append(Blokk.tekst(T("Visste du at …", "Did you know …") + " " + fakta, "merk")) }
        let lurte: Int = mittValg < 0 ? 0 : velgere(mittValg).count
        var dom: String
        if minStemme == nil { dom = T("Valgte ikke – drikk 1", "Didn’t pick – drink 1") }
        else if jegRett { dom = T("Du fant fakta – del ut 1", "You found the fact – hand out 1") }
        else { dom = T("Du ble lurt – drikk 1", "You got fooled – drink 1") }
        var skrone: String = ""
        if mittValg >= 0 {
            skrone = lurte > 0 ? T("Skrøna di lurte ", "Your fib fooled ") + "\(lurte)" + T(" – del ut ", " – hand out ") + "\(lurte)" : T("Ingen falt for skrøna di", "Nobody fell for your fib")
        }
        ut.append(Blokk.dom(dom, stil: !jegRett ? "feig" : lurte > 0 ? "tom" : "enige", under: skrone))
        ut.append(Blokk.tekst(nr + 1 >= antall ? T("Det var siste oppslag …", "That was the last entry …") : T("Neste oppslag kommer av seg selv.", "The next entry comes by itself.")))
        return ut
    }

    static func handling(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]? {
        guard g == "bf-stem", let i = Int(attrs["i"] ?? "") else { return nil }
        return ["handling": "bf-stem", "i": i, "_lyd": "pop"]
    }
}

/// Saueflokken: alle skriver ett ord, og det gjelder å tenke som flokken (sammeSpill i rom.js).
/// Verten kan slå sammen to svar som egentlig er like.
enum Saueflokken: KortLek {
    static func blokker(_ k: LekKontekst) -> [[String: Any]]? {
        guard k.s["type"]?.tekst == "samme" else { return nil }
        let T = k.T
        let s = k.s
        let fase: String = s["fase"]?.tekst ?? ""
        guard fase == "skriv" || fase == "fasit" || fase == "slutt" else { return nil }
        let n = k.t.spillere.count
        let navnet: String = T("Saueflokken", "The herd")
        let oppgave: String = s["oppgave"]?.tekst ?? ""
        var ut: [[String: Any]] = []

        if fase == "slutt" {
            // Flokken er samlet: hvem som tenkte mest som flokken, og stillingen
            let vinnere: [String] = k.ider(s["vinnere"])
            let sauen: String = s["svartSau"]?.tekst ?? ""
            var sluttPoeng: [String: Int] = [:]
            for (id, v) in s["poeng"]?.objekt ?? [:] { sluttPoeng[id] = Int(v.tall ?? 0) }
            var navnene: [String] = []
            for id in vinnere { navnene.append(k.navn(id)) }
            let tittel: String = vinnere.isEmpty ? T("Ferdig for denne gang!", "That’s it for now!") : navnene.joined(separator: T(" og ", " and ")) + T(" tenkte mest som flokken!", " thought most like the herd!")
            var under: [String] = []
            if !vinnere.isEmpty { under.append(T("Deler ut 3 hver.", "Hand out 3 each.")) }
            if !sauen.isEmpty { under.append(k.navn(sauen) + T(" satt igjen med den svarte sauen – drikk 2.", " got stuck with the black sheep – drink 2.")) }
            ut.append(Blokk.topp(navnet, T("Flokken er samlet", "The herd is home"), gul: true))
            ut.append(Blokk.dom(tittel, stil: "enige", over: "\(Int(s["antall"]?.tall ?? Double(n)))" + T(" spørsmål", " questions"), under: under.joined(separator: " ")))
            var rekke: [(id: String, n: Int)] = []
            for p in k.t.spillere { rekke.append((id: p.id, n: sluttPoeng[p.id] ?? 0)) }
            rekke.sort { $0.n > $1.n }
            var stilling: [[String: Any]] = []
            for x in rekke {
                stilling.append(["navn": k.duNavn(x.id) + (sauen == x.id ? " 🐑" : ""), "mellom": "", "tekst": "\(x.n)", "rett": vinnere.contains(x.id), "feil": false, "png": k.png(x.id, sauen == x.id ? "oi" : "")])
            }
            ut.append(["type": "liste", "rader": stilling])
            ut.append(contentsOf: Blokk.slutt(k, igjen: spillIgjen(k, "Nye spørsmål – teller i kvelden", "New questions – counts tonight")))
            return ut
        }

        if fase == "skriv" {
            let har = k.ider(s["harSkrevet"])
            let mitt: String = s["mittSvar"]?.tekst ?? ""
            ut.append(Blokk.topp(navnet, T("Tenk som flokken", "Think like the herd"), gul: true, frist: s["frist"]?.tall ?? 0))
            ut.append(Blokk.kort(oppgave))
            if mitt.isEmpty {
                ut.append(Blokk.skriv("sm-skriv", tekst: T("Ett ord", "One word"), knapp: "Send", plass: T("Det flokken tenker", "What the herd thinks"), maks: 40))
            } else {
                ut.append(Blokk.tekst("«" + mitt + "» " + T("ligger i flokken", "is in the herd"), "dom"))
                ut.append(Blokk.skriv("sm-skriv", tekst: T("Bytt ord", "Change word"), knapp: T("Bytt", "Change"), maks: 40, liten: true))
            }
            ut.append(Blokk.benk(k, status: "\(har.count)" + T(" av ", " of ") + "\(n)" + T(" har skrevet", " wrote"), oppe: Set(har)))
            return ut
        }

        // Flokkene: den største øverst, de som står alene nederst
        var grupper: [(i: Int, t: String, ider: [String])] = []
        var med: Set<String> = []
        for (i, g) in (s["grupper"]?.liste ?? []).enumerated() {
            let ider = k.ider(g["ider"])
            grupper.append((i, g["t"]?.tekst ?? "", ider))
            med.formUnion(ider)
        }
        var uten: [String] = []
        for p in k.t.spillere where !med.contains(p.id) { uten.append(p.id) }
        var maks = 0
        for g in grupper { maks = max(maks, g.ider.count) }
        var storste = 0
        for g in grupper where g.ider.count == maks { storste += 1 }
        let slaar: Bool = k.vert && k.merker.contains("slaa")
        var valgt: Int? = nil
        for g in grupper where k.merker.contains("slaa:\(g.i)") { valgt = g.i }

        func flokk(_ tekst: String, _ ider: [String], alene: Bool, stor: Bool, i: Int?) -> [String: Any] {
            var hoder: [String] = []
            for id in ider { hoder.append(k.png(id, alene ? "oi" : "")) }
            var under: String
            if i == nil { under = T("Ingen svar · drikk 1", "No answer · drink 1") }
            else if alene { under = T("Svart får · drikk 1", "Black sheep · drink 1") }
            else if stor { under = "\(ider.count)" + T(" i flokken", " in the herd") }
            else { under = T("Trygge", "Safe") }
            var f: [String: Any] = ["tekst": tekst, "under": under, "alene": alene, "stor": stor, "hoder": hoder]
            let kan: Bool = slaar && i != nil
            f["valgt"] = kan && valgt == i
            f["g"] = kan ? "sm-kort" : ""
            var attrs: [String: String] = [:]
            if let i, kan { attrs["i"] = "\(i)" }
            f["attrs"] = attrs
            f["stempel"] = stor ? T("Flokken! +1", "The herd! +1") : ""
            return f
        }
        var kort: [[String: Any]] = []
        for g in grupper.sorted(by: { $0.ider.count > $1.ider.count }) {
            let alene: Bool = g.ider.count == 1
            kort.append(flokk(g.t, g.ider, alene: alene, stor: !alene && g.ider.count == maks && storste == 1, i: g.i))
        }
        if !uten.isEmpty { kort.append(flokk(T("Ingen svar", "No answer"), uten, alene: true, stor: false, i: nil)) }

        ut.append(Blokk.topp(navnet, T("Flokkene", "The herds")))
        ut.append(Blokk.kort(oppgave, liten: true))
        ut.append(["type": "flokker", "kort": kort])
        if k.t.spiller(k.meg) != nil {
            var min: [String]? = nil
            for g in grupper where g.ider.contains(k.meg) { min = g.ider }
            if min == nil { ut.append(Blokk.dom(T("Ingen svar – drikk 1", "No answer – drink 1"), stil: "feig")) }
            else if min?.count == 1 { ut.append(Blokk.dom(T("Svart får – drikk 1", "Black sheep – drink 1"), stil: "feig")) }
            else { ut.append(Blokk.dom(T("Du er trygg", "You’re safe"))) }
        }
        // Stillingen
        var poeng: [String: Int] = [:]
        for (id, v) in s["poeng"]?.objekt ?? [:] { poeng[id] = Int(v.tall ?? 0) }
        let sau: String = s["svartSau"]?.tekst ?? ""
        var rader: [[String: Any]] = []
        for (_, p) in k.t.spillere.enumerated().sorted(by: { (poeng[$0.element.id] ?? 0, -$0.offset) > (poeng[$1.element.id] ?? 0, -$1.offset) }) {
            rader.append(["navn": k.duNavn(p.id) + (sau == p.id ? " 🐑" : ""), "mellom": "", "tekst": "\(poeng[p.id] ?? 0)", "rett": false, "feil": false, "png": k.png(p.id, sau == p.id ? "oi" : "")])
        }
        ut.append(["type": "liste", "rader": rader])
        if !sau.isEmpty {
            ut.append(Blokk.tekst("🐑 " + (sau == k.meg ? T("Du har den svarte sauen. Den går videre til neste som står alene – og du kan ikke vinne med den.", "You have the black sheep. It moves on to the next loner – and you can’t win while holding it.")
                                             : k.navn(sau) + T(" har den svarte sauen.", " has the black sheep."))))
        }
        if k.vert {
            let slaaTekst: String = !slaar ? T("Slå sammen", "Merge") : valgt == nil ? T("Trykk på et svar", "Tap an answer") : T("Trykk på det andre", "Tap the other one")
            let sisteSporsmal: Bool = Int(s["nr"]?.tall ?? 0) + 1 >= Int(s["antall"]?.tall ?? Double(n))
            ut.append(Blokk.rad([
                Blokk.knapp("sm-slaa-modus", slaaTekst, stil: "kort", paa: slaar),
                Blokk.knapp("runde", sisteSporsmal ? T("Avslutt", "Finish") : T("Nytt spørsmål", "New question"), stil: "stor")
            ]))
        } else {
            ut.append(Blokk.tekst(k.navn(k.t.vert) + T(" tar neste spørsmål.", " picks the next question.")))
        }
        return ut
    }

    static func handling(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]? {
        switch g {
        case "sm-slaa-modus":
            // Av og på – og valget glemmes begge veier
            return k.merker.contains("slaa") ? ["_glem": "slaa"] : ["_merk": "slaa"]
        case "sm-kort":
            guard k.vert, k.merker.contains("slaa"), let i = Int(attrs["i"] ?? "") else { return nil }
            var valgt: Int? = nil
            for m in k.merker where m.hasPrefix("slaa:") { valgt = Int(m.dropFirst(5)) }
            guard let fra = valgt else { return ["_merk": "slaa:\(i)"] }
            if fra == i { return ["_glem": "slaa:"] }
            return ["handling": "sm-slaa", "fra": fra, "til": i]
        default: return nil
        }
    }
}

/// Muldvarpen (Spion): alle har samme ord, én har et nesten likt. Snakk, stem, og la den som blir tatt gjette ordet
/// (spionSpill i rom.js). Når stemmetiden er ute, teller rommet opp selv (klokka i KortRom).
enum Muldvarpen: KortLek {
    static func blokker(_ k: LekKontekst) -> [[String: Any]]? {
        guard k.s["type"]?.tekst == "spion" else { return nil }
        let T = k.T
        let s = k.s
        let fase: String = s["fase"]?.tekst ?? ""
        guard fase == "snakk" || fase == "stem" || fase == "gjett" || fase == "fasit" else { return nil }
        let frist: Double = s["frist"]?.tall ?? 0
        let vertNavn: String = k.navn(k.t.vert)
        let chip: String = fase == "snakk" ? T("Snakk sammen", "Talk it out") : fase == "stem" ? T("Stem", "Vote") : fase == "fasit" ? T("Fasit", "Answer") : T("Tatt!", "Caught!")
        var ut: [[String: Any]] = []
        ut.append(Blokk.topp(T("Muldvarpen", "The mole"), chip, gul: fase == "snakk" || fase == "stem", frist: fase == "snakk" || fase == "fasit" ? 0 : frist))

        if fase == "fasit" {
            // Fasit: ordene, hvem som var muldvarpen, hva det kostet – og hvem som stemte på hvem
            let muldvarp: String = s["spion"]?.tekst ?? ""
            let hen: String = k.navn(muldvarp)
            var stemmer: [String: String] = [:]
            for (id, v) in s["stemmer"]?.objekt ?? [:] { if let paa = v.tekst { stemmer[id] = paa } }
            var rett: [String] = []
            for p in k.t.spillere where p.id != muldvarp && stemmer[p.id] == muldvarp { rett.append(p.navn) }
            var fasit: String = T("Ordet var ", "The word was ") + "«" + (s["ordA"]?.tekst ?? "") + "». " + hen + T(" var muldvarpen og hadde ", " was the mole and had ") + "«" + (s["ordB"]?.tekst ?? "") + "»."
            if let gjett = s["gjett"]?.tekst, !gjett.isEmpty { fasit += " " + T("Hen gjettet ", "They guessed ") + "«" + gjett + "»." }
            ut.append(Blokk.tekst(fasit, "merk"))
            let utfall: String = s["utfall"]?.tekst ?? ""
            var dom: String
            if utfall == "fanget" {
                dom = hen + T(" drikker 3", " drinks 3")
                if !rett.isEmpty { dom += " · " + rett.joined(separator: T(" og ", " and ")) + T(" deler ut 1", " hand out 1") }
            } else if utfall == "spion-gjettet" {
                dom = hen + T(" gjettet ordet – alle andre drikker 2", " guessed the word – everyone else drinks 2")
            } else {
                dom = hen + T(" slapp unna – alle andre drikker 2", " got away – everyone else drinks 2")
            }
            ut.append(Blokk.dom(dom, stil: utfall == "fanget" ? "enige" : "feig"))
            var hoder: [[String: Any]] = []
            for p in k.t.spillere {
                let til: String = stemmer[p.id] ?? ""
                var kn = Blokk.knapp("", p.navn, under: til.isEmpty ? T("stemte ikke", "didn’t vote") : "→ " + k.navn(til), paa: p.id == muldvarp)
                kn["png"] = k.png(p.id, p.id == muldvarp ? "oi" : "")
                hoder.append(kn)
            }
            ut.append(["type": "hoder", "fasit": true, "knapper": hoder])
            ut.append(contentsOf: Blokk.slutt(k, igjen: spillIgjen(k, "Nytt ord og ny muldvarp – teller i kvelden", "New word and new mole – counts tonight")))
            return ut
        }

        if fase == "snakk" || fase == "stem" {
            var tema: String = ""
            if let navn = s["temaNavn"]?.liste, navn.count == 2 { tema = (k.en ? navn[1].tekst : navn[0].tekst) ?? "" }
            let under: String = T("Ditt ord", "Your word") + (tema.isEmpty ? "" : " · " + tema)
            ut.append(["type": "hold", "dekk": T("Hold for å se ordet ditt", "Hold to see your word"), "tittel": s["ord"]?.tekst ?? "", "under": under, "stil": ""])
        }
        if fase == "snakk" {
            ut.append(Blokk.tekst(k.navn(s["starter"]?.tekst) + T(" begynner.", " starts.") + " " + T("Si én ting om ordet ditt, to runder rundt bordet. Ikke si selve ordet – og vær akkurat vag nok til at muldvarpen ikke skjønner det. Én av dere har et nesten likt ord og vet det ikke selv.", "Say one thing about your word, two rounds around the table. Don’t say the word itself – and stay just vague enough that the mole can’t work it out. One of you has a near-miss word and doesn’t know it.")))
            if k.vert { ut.append(Blokk.knapp("sp-stem-start", T("Vi er klare til å stemme", "We’re ready to vote"), stil: "stor")) }
            else { ut.append(Blokk.tekst(vertNavn + T(" sier fra når dere skal stemme.", " calls the vote when you’re ready."))) }
            return ut
        }
        if fase == "stem" {
            let stemt = k.ider(s["harStemt"])
            let min: String = s["minStemme"]?.tekst ?? ""
            ut.append(Blokk.tekst(T("Hvem har et annet ord? Trykk på den du tror er muldvarpen.", "Who has a different word? Tap the one you think is the mole.")))
            var knapper: [[String: Any]] = []
            for p in k.t.spillere {
                let erMeg: Bool = p.id == k.meg
                var kn = Blokk.knapp("sp-stem", erMeg ? T("Du", "You") : p.navn, under: stemt.contains(p.id) ? "✓" : "", attrs: ["paa": p.id], paa: min == p.id, av: erMeg)
                kn["png"] = k.png(p.id)
                knapper.append(kn)
            }
            ut.append(["type": "hoder", "fasit": false, "knapper": knapper])
            ut.append(Blokk.tekst("\(stemt.count)" + T(" av ", " of ") + "\(k.t.spillere.count)" + T(" har stemt", " have voted")))
            if k.vert && !stemt.isEmpty { ut.append(Blokk.knapp("sp-tell", T("Tell opp nå", "Count the votes now"), stil: "link")) }
            return ut
        }
        // Tatt: muldvarpen får én sjanse til å gjette ordet de andre hadde
        let spion: String = s["spion"]?.tekst ?? ""
        if spion == k.meg {
            ut.append(Blokk.dom(T("Du er tatt!", "You’re caught!"), stil: "feig"))
            ut.append(Blokk.tekst(T("Siste sjanse: hvilket ord hadde de andre? Treffer du, drikker de – bommer du, drikker du 3.", "Last chance: which word did the others have? Hit it and they drink – miss and you drink 3.")))
            for v in s["valg"]?.liste ?? [] {
                if let ord = v.tekst { ut.append(Blokk.knapp("sp-gjett", ord, attrs: ["ord": ord], stil: "kort")) }
            }
        } else {
            ut.append(Blokk.dom(k.navn(spion) + T(" er muldvarpen!", " is the mole!")))
            ut.append(Blokk.tekst(T("Nå gjetter hen hva ordet deres var …", "Now they’re guessing your word …")))
        }
        return ut
    }

    static func handling(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]? {
        switch g {
        case "sp-stem":
            guard let paa = attrs["paa"], !paa.isEmpty, paa != k.meg else { return nil }
            return ["handling": "sp-stem", "hvem": paa, "_lyd": "pop"]
        case "sp-stem-start", "sp-tell": return k.vert ? ["handling": g] : nil
        case "sp-gjett":
            guard let ord = attrs["ord"], !ord.isEmpty else { return nil }
            return ["handling": "sp-gjett", "ord": ord]
        default: return nil
        }
    }
}

/// Løgnhalsen (Forræder): den i stolen fullfører setningen – sant eller løgn – og resten griller og stemmer
/// (forraederSpill og lhBenk i rom.js). Trykk = stemme, hold = helt sikker (holdstem-blokka sender «lh-stem»).
enum Lognhalsen: KortLek {
    private static let grill: [(String, String)] = [
        ("Hvem var med?", "Who was there?"), ("Hvor skjedde det?", "Where was it?"), ("Hva sa du da?", "What did you say?"), ("Hvor gammel var du?", "How old were you?"),
        ("Hvor er den nå?", "Where is it now?"), ("Hva skjedde rett etterpå?", "What happened right after?"), ("Hvem andre vet om det?", "Who else knows?"), ("Hvordan endte det?", "How did it end?")]

    /// En idé til løgnen: sted, hvem og en detalj (lhIde i rom.js)
    private static func ide(_ en: Bool) -> String {
        let sted: [String] = en ? ["in Gran Canaria", "on a cabin trip", "at a Christmas party", "in Copenhagen", "at a petrol station by the airport", "at a wedding", "at a festival", "in a lift at work"]
            : ["på Gran Canaria", "på en hyttetur på Geilo", "på et julebord i Bergen", "i Kiel", "på en bensinstasjon på Gardermoen", "i et bryllup", "på Roskilde", "i en heis på jobb"]
        let hvem: [String] = en ? ["with a colleague", "with my brother-in-law", "with someone I had just met", "with three friends from school", "all alone", "with a former teacher"]
            : ["med en kollega", "med svogeren min", "med en jeg nettopp hadde møtt", "med tre venner fra videregående", "helt alene", "med en tidligere lærer"]
        let detalj: [String] = en ? ["mention a dog", "say it cost 4,000", "say the police showed up", "say your mum still does not know", "say it ended up on Snapchat", "say you still have the receipt"]
            : ["nevn en hund", "si at det kostet 4 000 kroner", "si at politiet kom innom", "si at mamma fortsatt ikke vet om det", "si at det havnet på Snapchat", "si at du fortsatt har kvitteringen"]
        let start: String = en ? "Say it happened " : "Si at det skjedde "
        let slutt: String = en ? ". Stick to the details when they grill you." : ". Hold deg til detaljene når de griller deg."
        return start + (sted.randomElement() ?? "") + " " + (hvem.randomElement() ?? "") + (en ? ", and " : ", og ") + (detalj.randomElement() ?? "") + slutt
    }

    static func blokker(_ k: LekKontekst) -> [[String: Any]]? {
        guard k.s["type"]?.tekst == "forraeder" else { return nil }
        let T = k.T
        let s = k.s
        let fase: String = s["fase"]?.tekst ?? ""
        guard fase == "svar" || fase == "stem" || fase == "avslort" || fase == "ferdig" else { return nil }
        let aktiv: String = s["aktiv"]?.tekst ?? ""
        let jeg: Bool = aktiv == k.meg
        let han: String = k.navn(aktiv)
        let navnet: String = T("Løgnhalsen", "The liar")
        let tekst: String = s["tekst"]?.tekst ?? ""
        let frist: Double = s["frist"]?.tall ?? 0
        let runde = Int(s["runde"]?.tall ?? 1)
        let iRommet: Bool = k.t.spiller(aktiv) != nil
        var ut: [[String: Any]] = []

        if fase == "ferdig" {
            // Alle har sittet i stolen: beste løgnhals
            var tavle: [(id: String, n: Int)] = []
            for x in s["lurtTavle"]?.liste ?? [] { tavle.append((id: x["id"]?.tekst ?? "", n: Int(x["n"]?.tall ?? 0))) }
            var linjer: [String] = []
            for x in tavle { linjer.append(k.duNavn(x.id) + T(" lurte ", " fooled ") + "\(x.n)") }
            let best: String = tavle.first.map { k.duNavn($0.id) } ?? T("Ingen lurte noen", "Nobody fooled anyone")
            ut.append(Blokk.topp(navnet, T("Alle har sittet i stolen", "Everyone has been in the chair"), gul: true))
            ut.append(Blokk.dom(best, stil: "uenige", over: T("Beste løgnhals", "Best liar"), under: linjer.joined(separator: " · ")))
            ut.append(contentsOf: Blokk.slutt(k, igjen: spillIgjen(k, "En ny runde i stolen – teller i kvelden", "Another round in the chair – counts tonight")))
            return ut
        }

        // Grillspørsmål: ett om gangen – trykk for et nytt
        var grillNr = runde
        for m in k.merker where m.hasPrefix("grill") { grillNr += 1 }
        func grillKnapp() -> [String: Any] {
            let g = grill[grillNr % grill.count]
            return Blokk.knapp("lh-grill", "«" + T(g.0, g.1) + "»", under: T("Grill ", "Grill ") + han, stil: "kort")
        }

        if fase == "svar" {
            if jeg {
                let lyv: Bool = s["hemmelig"]?.tekst == "lyv"
                let byttet: Bool = s["byttet"]?.bool == true
                ut.append(Blokk.topp(navnet, T("Din tur", "Your turn"), gul: true))
                ut.append(Blokk.kort(tekst, tag: T("Fullfør høyt", "Finish it out loud")))
                ut.append(["type": "hold", "dekk": T("Hold for å se", "Hold to see"), "tittel": lyv ? T("Lyv", "Lie") : T("Sannhet", "Truth"),
                           "under": lyv ? T("Gjør det troverdig.", "Make it believable.") : T("Fortell det som skjedde.", "Tell what happened."), "stil": lyv ? "logn" : "sant"])
                ut.append(Blokk.rad([
                    Blokk.knapp("lh-ide", T("Idé", "Idea"), stil: "kort"),
                    Blokk.knapp("lh-bytt", byttet ? T("Byttet", "Swapped") : T("Bytt kort", "Swap card"), stil: "kort", av: byttet)
                ]))
                for m in k.merker where m.hasPrefix("ide:") { ut.append(Blokk.tekst(String(m.dropFirst(4)), "merk")) }
                ut.append(Blokk.knapp("svart", T("Ferdig – grill meg", "Done – grill me"), stil: "stor"))
            } else {
                ut.append(Blokk.topp(navnet, han + T(" forteller", " is telling"), gul: true))
                ut.append(Blokk.kort(tekst))
                ut.append(grillKnapp())
                if k.vert { ut.append(Blokk.knapp("svart", T("Til stemming", "Go to voting"), stil: "stor")) }
            }
            if iRommet { ut.append(Blokk.benk(k, oppe: [aktiv], stol: aktiv)) }
            return ut
        }
        if fase == "stem" {
            let stemt = k.ider(s["harStemt"])
            if jeg {
                ut.append(Blokk.topp(navnet, T("De stemmer", "They are voting"), gul: true, frist: frist))
                ut.append(Blokk.kort(tekst, liten: true))
                ut.append(Blokk.tekst(T("Hold masken.", "Keep a straight face."), "stor"))
            } else {
                let min: String = s["minStemme"]?.tekst ?? ""
                let sikker: Bool = s["minSikker"]?.bool == true
                ut.append(Blokk.topp(navnet, han + T(" forteller", " is telling"), gul: true, frist: frist))
                ut.append(Blokk.kort(tekst, liten: true))
                ut.append(grillKnapp())
                ut.append(["type": "holdstem", "knapper": [
                    ["paa": "sannhet", "tekst": T("Sant", "True"), "valgt": min == "sannhet", "x2": min == "sannhet" && sikker, "logn": false],
                    ["paa": "lyv", "tekst": T("Løgn", "Lie"), "valgt": min == "lyv", "x2": min == "lyv" && sikker, "logn": true]
                ] as [[String: Any]]])
                ut.append(Blokk.tekst(T("Hold = helt sikker. Rett: del ut 1 · feil: drikk 4", "Hold = absolutely sure. Right: hand out 1 · wrong: drink 4")))
            }
            if iRommet {
                ut.append(Blokk.benk(k, status: "\(stemt.count)" + T(" av ", " of ") + "\(max(0, k.t.spillere.count - 1))" + T(" har stemt", " voted"), oppe: Set(stemt), stol: aktiv))
            }
            // Ingen klokke: verten kan avsløre uten å vente på alle (ikke stemt = drikk 2)
            if k.vert && !stemt.isEmpty && stemt.count < k.t.spillere.count - 1 { ut.append(Blokk.knapp("avslor", T("Avslør nå", "Reveal now"), stil: "link")) }
            return ut
        }

        // Avsløringen: stempelet, og bare det som gjelder deg
        let r: JSONVerdi? = s["resultat"]
        let svar: String = r?["svar"]?.tekst ?? ""
        let lyv: Bool = svar == "lyv"
        let lurte = Int(r?["lurte"]?.tall ?? 0)
        var rader: [[String: Any]] = []
        func rad(_ navn: String, _ utfall: String, rett: Bool = false, feil: Bool = false) {
            rader.append(["navn": navn, "mellom": "", "tekst": utfall, "rett": rett, "feil": feil, "png": ""])
        }
        if jeg {
            if lurte > 0 { rad("\(lurte)" + T(" ble lurt", " fooled"), T("Del ut ", "Hand out ") + "\(lurte)", rett: true) }
            else { rad(T("Ingen ble lurt", "Nobody fooled"), T("Drikk 3", "Drink 3"), feil: true) }
        } else {
            let mitt: String = r?["stemmer"]?[k.meg]?.tekst ?? ""
            let sikker: Bool = r?["sikker"]?[k.meg]?.bool == true
            if !mitt.isEmpty {
                if mitt == svar { rad(sikker ? T("Helt sikker – og rett", "Sure – and right") : T("Du så det", "You saw it"), sikker ? T("Del ut 1", "Hand out 1") : T("Slipper", "Safe"), rett: true) }
                else { rad(sikker ? T("Helt sikker – og lurt", "Sure – and fooled") : T("Du ble lurt", "You were fooled"), T("Drikk ", "Drink ") + (sikker ? "4" : "2"), feil: true) }
            } else {
                rad(T("Du stemte ikke", "You didn’t vote"), T("Drikk 2", "Drink 2"), feil: true)
            }
            if lurte > 0 { rad(han + T(" lurte ", " fooled ") + "\(lurte)", T("Deler ut ", "Hands out ") + "\(lurte)") }
            else { rad(han + T(" lurte ingen", " fooled nobody"), T("Drikker 3", "Drinks 3")) }
        }
        var andre: [String] = []
        for x in r?["drikker"]?.liste ?? [] {
            let id: String = x["id"]?.tekst ?? ""
            if id != aktiv && id != k.meg { andre.append((x["navn"]?.tekst ?? k.navn(id)) + " \(Int(x["slurker"]?.tall ?? 0))") }
        }
        if !andre.isEmpty { rad(andre.joined(separator: " · "), T("Drikker", "Drink")) }
        var stempel: String
        if jeg { stempel = lyv ? T("Du løy!", "You lied!") : T("Du sa sant!", "You told the truth!") }
        else { stempel = han + " " + (lyv ? T("løy!", "lied!") : T("sa sant!", "told the truth!")) }
        let siste: Bool = runde >= Int(s["antall"]?.tall ?? Double(k.t.spillere.count))
        ut.append(Blokk.topp(navnet, T("Avslørt", "Revealed")))
        ut.append(Blokk.dom(stempel, stil: lyv ? "feig" : "enige", over: tekst))
        ut.append(["type": "liste", "rader": rader])
        ut.append(Blokk.knapp("runde", siste ? T("Se hvem som lurte flest", "See who fooled the most") : T("Neste i stolen", "Next in the chair"), stil: "stor"))
        if iRommet { ut.append(Blokk.benk(k, oi: lyv ? aktiv : nil, stol: aktiv)) }
        return ut
    }

    static func handling(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]? {
        switch g {
        case "lh-grill": return ["_merk": "grill\(k.merker.count)"]
        case "lh-ide": return ["_glem": "ide:", "_merk": "ide:" + ide(k.en)]
        case "lh-bytt", "svart", "runde", "avslor": return ["handling": g]
        case "lh-stem":
            guard let paa = attrs["paa"], paa == "sannhet" || paa == "lyv" else { return nil }
            return ["handling": "stem", "paa": paa, "sikker": attrs["sikker"] == "1"]
        default: return nil
        }
    }
}

/// Mest sannsynlig (Pekeleken på mobilen): trykk på den det passer best på – hver stemme er én slurk (mestSpill i rom.js).
enum MestSannsynlig: KortLek {
    static func blokker(_ k: LekKontekst) -> [[String: Any]]? {
        guard k.s["type"]?.tekst == "mest" else { return nil }
        let T = k.T
        let s = k.s
        let fase: String = s["fase"]?.tekst ?? ""
        guard fase == "stem" || fase == "resultat" || fase == "ferdig" else { return nil }
        let del = delStart(s["tekst"]?.tekst ?? "", ["Hvem er mest sannsynlig til å", "Who's most likely to", "Who is most likely to"], ellers: "")
        let kortet = Blokk.kort(del.rest, pre: del.pre.isEmpty ? "" : del.pre + " …")
        let runde = Int(s["runde"]?.tall ?? 1)
        var ut: [[String: Any]] = []

        if fase == "ferdig" {
            // Kåringen: flest stemmer i kveld
            var rang: [(id: String, n: Int)] = []
            for p in k.t.spillere { rang.append((id: p.id, n: Int(s["tot"]?[p.id]?.tall ?? 0))) }
            rang.sort { $0.n > $1.n }
            var vinner: String? = nil
            if let forste = rang.first, forste.n > 0 { vinner = forste.id }
            var linjer: [String] = []
            var tot: [String: String] = [:]
            for x in rang { linjer.append(k.duNavn(x.id) + " \(x.n)"); tot[x.id] = "\(x.n)" }
            let vinnerNavn: String = vinner.map { k.duNavn($0) } ?? T("Ingen", "Nobody")
            ut.append(Blokk.topp(T("Pekeleken · på mobilen", "Most likely to"), T("Kåringen", "The verdict"), gul: true))
            ut.append(Blokk.dom(vinnerNavn, stil: "uenige", over: T("Flest stemmer i kveld", "Most votes tonight"), under: linjer.joined(separator: " · ")))
            ut.append(Blokk.benk(k, flat: true, tall: tot, oier: vinner.map { [$0] } ?? []))
            ut.append(contentsOf: Blokk.slutt(k, igjen: spillIgjen(k, "Nye spørsmål – teller i kvelden", "New questions – counts tonight")))
            return ut
        }

        if fase == "stem" {
            let stemt = k.ider(s["harStemt"])
            let min: String = s["minStemme"]?.tekst ?? ""
            ut.append(Blokk.topp(T("Pekeleken · på mobilen · runde ", "Most likely to · round ") + "\(runde)", min.isEmpty ? T("Trykk på én", "Tap someone") : T("Stemt", "Voted"), gul: min.isEmpty, frist: s["frist"]?.tall ?? 0))
            ut.append(kortet)
            var knapper: [[String: Any]] = []
            for p in k.t.spillere {
                var kn = Blokk.knapp("stem", p.id == k.meg ? T("Meg", "Me") : p.navn, attrs: ["paa": p.id], paa: min == p.id)
                kn["png"] = k.png(p.id)
                knapper.append(kn)
            }
            ut.append(["type": "hoder", "fasit": false, "knapper": knapper])
            ut.append(Blokk.benk(k, status: "\(stemt.count)" + T(" av ", " of ") + "\(k.t.spillere.count)" + T(" har stemt", " voted"), oppe: Set(stemt)))
            return ut
        }

        // Resultatet: den med flest stemmer drikker så mange
        var res: [(id: String, n: Int)] = []
        for x in s["resultat"]?.liste ?? [] { res.append((x["id"]?.tekst ?? "", Int(x["stemmer"]?.tall ?? 0))) }
        let maks: Int = res.first?.n ?? 0
        var topp: [String] = [], toppNavn: [String] = [], resten: [String] = []
        var tall: [String: String] = [:]
        for x in res {
            tall[x.id] = "\(x.n)"
            if x.n == maks { topp.append(x.id); toppNavn.append(k.duNavn(x.id)) }
            else { resten.append(k.duNavn(x.id) + " \(x.n)") }
        }
        let siste: Bool = runde >= Int(s["antall"]?.tall ?? Double(k.t.spillere.count))
        ut.append(Blokk.topp(T("Pekeleken · på mobilen", "Most likely to"), topp.isEmpty ? T("Ingen stemmer", "No votes") : toppNavn.joined(separator: " & "), gul: true))
        ut.append(kortet)
        if !topp.isEmpty {
            let drikker: String = topp.count == 1 && topp[0] == k.meg ? T(" drikker ", " drink ") : T(" drikker ", " drinks ")
            ut.append(Blokk.dom(toppNavn.joined(separator: T(" og ", " and ")) + drikker + "\(maks)", stil: "uenige",
                                over: T("Flest stemmer · ", "Most votes · ") + "\(maks)", under: resten.joined(separator: " · ")))
        }
        ut.append(Blokk.knapp("runde", siste ? T("Se kåringen", "See the verdict") : T("Neste spørsmål", "Next question"), stil: "stor"))
        ut.append(Blokk.benk(k, flat: true, tall: tall, oier: topp))
        return ut
    }

    static func handling(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]? {
        switch g {
        case "stem":
            guard let paa = attrs["paa"], !paa.isEmpty else { return nil }
            return ["handling": "stem", "paa": paa, "_lyd": "pop"]
        case "runde": return ["handling": "runde"]
        default: return nil
        }
    }
}
