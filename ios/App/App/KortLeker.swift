import Foundation

/// Kortlekene som leser rommet selv. Hver lek er bare domenet sitt (se KortKjerne.swift): hvilke blokker rommet gir,
/// og hva et trykk betyr. Tekstene og reglene er de samme som nettsidens (rom.js), så TV-en og telefonene sier det samme.

/// Jeg har aldri: alle svarer i hemmelighet, så snus svarene samtidig (aldriSpill i rom.js)
enum JegHarAldri: KortLek {
    static func blokker(_ k: LekKontekst) -> [[String: Any]]? {
        guard let a = k.s["aldri"], a.objekt != nil else { return nil }
        let T = k.T
        let nr: String = T("Jeg har aldri · kort ", "Never have I ever · card ") + "\(k.pos + 1)" + T(" av ", " of ") + "\(k.antall)"
        let avslort: Bool = a["fase"]?.tekst == "avslort"
        var ut: [[String: Any]] = []

        // Kortet uten «Jeg har aldri» foran – det står over teksten, så selve påstanden blir stor
        func kortet(liten: Bool) -> [String: Any] {
            let tekst: String = k.s["kort"]?["t"]?.tekst ?? ""
            var pre: String = T("Jeg har aldri", "Never have I ever"), rest = tekst
            for start in ["Jeg har aldri ", "Never have I ever "] where tekst.lowercased().hasPrefix(start.lowercased()) {
                pre = String(tekst.prefix(start.count - 1)); rest = String(tekst.dropFirst(start.count))
            }
            return Blokk.kort(rest, pre: pre + " …", tag: k.s["kort"]?["k"]?.tekst ?? "", liten: liten)
        }

        if !avslort {
            // Svarrunden: hvem som har svart (ikke hva)
            let svart = k.ider(a["harSvart"])
            let mitt: String = a["mitt"]?.tekst ?? ""
            ut.append(Blokk.topp(nr, T("Svar i hemmelighet", "Answer in secret"), frist: k.s["frist"]?.tall ?? 0))
            ut.append(kortet(liten: false))
            ut.append(Blokk.rad([
                Blokk.knapp("aldri-svar", T("Jeg har", "I have"), under: T("og drikker", "and drink"), attrs: ["v": "har"], stil: "ja", paa: mitt == "har"),
                Blokk.knapp("aldri-svar", T("Aldri", "Never"), under: T("går fri", "off the hook"), attrs: ["v": "aldri"], stil: "nei", paa: mitt == "aldri")
            ]))
            var mangler: [String] = []
            for p in k.t.spillere where !svart.contains(p.id) { mangler.append(p.navn) }
            if mitt.isEmpty {
                ut.append(Blokk.tekst(T("Ingen ser hva du svarer før alle har svart.", "Nobody sees your answer until everyone has answered.")))
            } else if !mangler.isEmpty {
                var hvem: String = mangler.prefix(3).joined(separator: ", ")
                if mangler.count > 3 { hvem += T(" og ", " and ") + "\(mangler.count - 3)" + T(" til", " more") }
                ut.append(Blokk.tekst(T("Venter på ", "Waiting for ") + hvem + T(". Du kan bytte svar så lenge.", ". You can still change your answer.")))
            }
            if k.vert && !svart.isEmpty { ut.append(Blokk.knapp("avslor", T("Vis svarene nå", "Show the answers now"), stil: "link")) }
            let status: String = "\(svart.count)" + T(" av ", " of ") + "\(k.t.spillere.count)" + T(" har svart", " answered")
            ut.append(Blokk.benk(k, status: status, oppe: Set(svart)))
        } else {
            let har = k.ider(a["har"])
            let n = k.t.spillere.count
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
                ut.append(Blokk.tekst(dom, "dom"))
                if let mest = a["mest"], let id = mest["id"]?.tekst {
                    let ganger = Int(mest["n"]?.tall ?? 0)
                    ut.append(Blokk.tekst(k.navn(id) + T(" har gjort det ", " has done it ") + "\(ganger)" + T(" ganger i kveld. Mest av alle.", " times tonight. More than anyone."), "merk"))
                }
                ut.append(videre)
                ut.append(Blokk.benk(k, oi: (kjedelig ?? "").isEmpty ? nil : kjedelig, flat: true))
            }
        }
        if let bryter = Blokk.bryter(k) { ut.append(bryter) }
        return ut
    }

    static func handling(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]? {
        switch g {
        case "aldri-svar":
            guard let v = attrs["v"], v == "har" || v == "aldri" else { return nil }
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
