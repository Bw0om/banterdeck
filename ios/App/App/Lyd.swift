import AVFoundation
import UIKit

/// Lydene i appen, spilt av appen selv (før: nettsidens `spillLyd` i rom.js). Samme filer (public/lyd/*.mp3), samme
/// navn, samme styrke – og samme lille dunk i hånda som følger lyden, også når lyden er slått av.
/// Regelen fra rommet gjelder her også: telefonen lager bare lyd for egne, åpne trykk og felles øyeblikk.
@MainActor
enum Lyd {
    /// Lyd av/på. Nettsiden eier bryteren enn så lenge (Mer-menyen) og sender den med skjermmeldingene.
    static var paa: Bool = UserDefaults.standard.object(forKey: "mv_lyd") as? Bool ?? true {
        didSet { if paa != oldValue { UserDefaults.standard.set(paa, forKey: "mv_lyd") } }
    }

    /// Over nett: du er ikke i samme rom som verten/TV-en, så felleslyden (sangen i Gjett året, Kategorikongen,
    /// kommentatoren i Veddeløpet) spilles på denne telefonen også. Hver telefon velger selv i Mer-menyen.
    static var fjern: Bool = UserDefaults.standard.bool(forKey: "mv_fjern") {
        didSet {
            guard fjern != oldValue else { return }
            UserDefaults.standard.set(fjern, forKey: "mv_fjern")
            // Leken på skjermen tar bryteren med en gang (sangen starter eller stopper her)
            Task { @MainActor in RomKlient.delt.paaNytt() }
        }
    }
    /// Bryteren din i rommet: du er med over nett (fjern er også sann når du er rommets høyttaler fordi verten er borte)
    static var overNett: Bool = false
    /// Spilles felleslyden her? På TV-en når den er koblet til, ellers hos verten – og hos alle som er med over nett.
    static func felles(vert: Bool, tv: Bool) -> Bool { (vert && !tv) || fjern }

    /// Lydnavn → fil (LYDFIL i rom.js)
    private static let filer: [String: String] = [
        "tikk": "hjul", "grip": "trykk", "pek": "trykk", "tur": "tur", "pop": "kort", "svar": "kort", "ding": "kort", "knus": "knus", "bom": "bombe", "slurk": "slurk",
        "naa": "naa", "fanfare": "fanfare", "womp": "womp", "lunte": "lunte", "vann": "vann", "skaal": "skaal", "forsent": "forsent", "terning": "terning",
        "kortsnu": "kortsnu", "kortlegg": "kortlegg", "dundun": "dundun", "bytt": "bytt", "kaching": "kaching", "mynt": "mynt",
        "sprekk": "sprekk", "blink": "blink", "lykketall": "lykketall",
        // Kategorikongen: spørsmålet kommer, du låste svaret, fasit, ny konge
        "qzspm": "spm", "qzlaast": "laast", "qzfasit": "fasit", "qzkonge": "konge",
    ]
    private static var spillere: [String: AVAudioPlayer] = [:]
    private static var sist: [String: Date] = [:]
    private static var lunteStopp: Task<Void, Never>? = nil

    /// Spiller lyden `navn`. `tall`: 3 – 2 – 1 i nedtellingen («tell»).
    static func spill(_ navn: String, tall: Int? = nil) {
        dunk(navn)
        guard paa else { return }
        let fil: String
        if navn == "tell", let tall { fil = "tell\(tall)" } else if let f = filer[navn] { fil = f } else { return }
        // Hjulet tikker aldri tettere enn dette
        let naa = Date()
        if let forrige = sist[fil], naa.timeIntervalSince(forrige) < 0.04 { return }
        sist[fil] = naa
        guard let s = spiller(fil) else { return }
        // Lunta freser sammenhengende så lenge bomba går: den startes ikke på nytt for hvert tikk, og stopper av seg selv
        if fil == "lunte" {
            s.numberOfLoops = -1
            if !s.isPlaying { s.play() }
            lunteStopp?.cancel()
            lunteStopp = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(1500))
                if Task.isCancelled { return }
                s.stop()
                s.currentTime = 0
            }
            return
        }
        if fil == "bombe", let l = spillere["lunte"] {
            lunteStopp?.cancel()
            l.stop()
            l.currentTime = 0
        }
        s.currentTime = 0
        s.play()
    }

    /// Lydløs-bryteren på telefonen gjelder for lydene og stemmene (.ambient), og annen musikk i rommet får gå videre.
    /// Unntaket er sangen i Gjett året og Musikkbingo: den er hele leken, og høres uansett (musikk(true) mens den spilles).
    private static var oktModus = 0 // 0 ikke satt · 1 lyder · 2 sang
    static func okt() {
        guard oktModus == 0 else { return }
        oktModus = 1
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)
    }
    static func musikk(_ paa: Bool) {
        if paa {
            guard oktModus != 2 else { return }
            oktModus = 2
            try? AVAudioSession.sharedInstance().setCategory(.playback, options: [])
            try? AVAudioSession.sharedInstance().setActive(true)
        } else if oktModus == 2 {
            oktModus = 0; okt()
        }
    }

    private static func spiller(_ fil: String) -> AVAudioPlayer? {
        if let s = spillere[fil] { return s }
        okt()
        guard let url = Bundle.main.url(forResource: fil, withExtension: "mp3", subdirectory: "public/lyd"), let s = try? AVAudioPlayer(contentsOf: url) else {
            SjekkLogg.skriv("lyd: fant ikke \(fil).mp3")
            return nil
        }
        s.volume = fil == "hjul" || fil == "trykk" ? 0.45 : 0.6
        s.prepareToPlay()
        spillere[fil] = s
        return s
    }

    /// Dunket i hånda som følger lyden (VIB i app.js)
    private static func dunk(_ navn: String) {
        switch navn {
        case "tur": Haptikk.melding(.success)
        case "bom", "knus": Haptikk.melding(.error)
        case "tikk": Haptikk.valg()
        case "naa", "pek": Haptikk.trykk(.medium)
        case "svar", "ding", "pop", "grip": Haptikk.trykk(.light)
        case "slurk":
            Haptikk.trykk(.heavy)
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(140))
                Haptikk.trykk(.heavy)
            }
        default: break
        }
    }
}
