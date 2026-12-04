import Combine
import Foundation

public struct EmojiEntry: Identifiable, Hashable, Sendable {
    public let symbol: String
    public let keywords: String

    public var id: String { symbol }

    public init(_ symbol: String, keywords: String) {
        self.symbol = symbol
        self.keywords = keywords
    }
}

public struct EmojiCategory: Identifiable, Sendable {
    public let id: String
    public let titleKey: String
    public let icon: String
    public let entries: [EmojiEntry]

    public func title(language: AppLanguage = .system) -> String {
        L10n.string(titleKey, language: language)
    }

    public init(id: String, titleKey: String, icon: String, entries: [EmojiEntry]) {
        self.id = id
        self.titleKey = titleKey
        self.icon = icon
        self.entries = entries
    }
}

public struct KaomojiEntry: Identifiable, Hashable, Sendable {
    public let text: String
    public let labelKey: String

    public var id: String { text }

    public func label(language: AppLanguage = .system) -> String {
        L10n.string(labelKey, language: language)
    }

    public init(_ text: String, labelKey: String) {
        self.text = text
        self.labelKey = labelKey
    }
}

public struct KaomojiCategory: Identifiable, Sendable {
    public let id: String
    public let titleKey: String
    public let entries: [KaomojiEntry]

    public func title(language: AppLanguage = .system) -> String {
        L10n.string(titleKey, language: language)
    }

    public init(id: String, titleKey: String, entries: [KaomojiEntry]) {
        self.id = id
        self.titleKey = titleKey
        self.entries = entries
    }
}

public struct SymbolEntry: Identifiable, Hashable, Sendable {
    public let symbol: String
    public let nameKey: String

    public var id: String { symbol }

    public func name(language: AppLanguage = .system) -> String {
        L10n.string(nameKey, language: language)
    }

    public init(_ symbol: String, nameKey: String) {
        self.symbol = symbol
        self.nameKey = nameKey
    }
}

public struct SymbolCategory: Identifiable, Sendable {
    public let id: String
    public let titleKey: String
    public let entries: [SymbolEntry]

    public func title(language: AppLanguage = .system) -> String {
        L10n.string(titleKey, language: language)
    }

    public init(id: String, titleKey: String, entries: [SymbolEntry]) {
        self.id = id
        self.titleKey = titleKey
        self.entries = entries
    }
}

public enum PickerCatalog {
    public static let emojiCategories: [EmojiCategory] = [
        EmojiCategory(
            id: "smileys",
            titleKey: "picker.emoji.smileys",
            icon: "😊",
            entries: [
                EmojiEntry("😀", keywords: "smile happy grin sorriso felice"),
                EmojiEntry("😃", keywords: "smile happy joy sorriso gioia"),
                EmojiEntry("😄", keywords: "laugh smile happy risata felice"),
                EmojiEntry("😁", keywords: "grin teeth denti sorriso"),
                EmojiEntry("😆", keywords: "laugh xd risata"),
                EmojiEntry("😅", keywords: "sweat nervous awkward sudore imbarazzo"),
                EmojiEntry("🤣", keywords: "rofl lol laugh crying ridere lacrime"),
                EmojiEntry("😂", keywords: "joy lol cry laugh ridere piangere"),
                EmojiEntry("🙂", keywords: "slight smile leggero sorriso"),
                EmojiEntry("😉", keywords: "wink occhiolino"),
                EmojiEntry("😊", keywords: "blush happy shy sorriso timido"),
                EmojiEntry("😇", keywords: "angel halo angelo buono"),
                EmojiEntry("🥰", keywords: "love hearts amore cuori"),
                EmojiEntry("😍", keywords: "heart eyes love innamorato cuori"),
                EmojiEntry("🤩", keywords: "star struck wow stelle"),
                EmojiEntry("😘", keywords: "kiss love bacio"),
                EmojiEntry("😋", keywords: "yum delicious buono gnam"),
                EmojiEntry("😛", keywords: "tongue joke lingua scherzo"),
                EmojiEntry("😜", keywords: "crazy wink tongue lingua occhiolino"),
                EmojiEntry("🤪", keywords: "silly goofy crazy pazzo"),
                EmojiEntry("🤨", keywords: "raised eyebrow doubt dubbio sopracciglio"),
                EmojiEntry("🧐", keywords: "monocle inspect analysis monocolo analisi"),
                EmojiEntry("🤓", keywords: "nerd geek glasses occhiali"),
                EmojiEntry("😎", keywords: "cool sunglasses figo occhiali sole"),
                EmojiEntry("🥳", keywords: "party celebrate birthday festa compleanno"),
                EmojiEntry("😏", keywords: "smirk sly furbo"),
                EmojiEntry("😒", keywords: "unamused annoyed annoiato"),
                EmojiEntry("😔", keywords: "sad pensive triste pensieroso"),
                EmojiEntry("😴", keywords: "sleep zzz tired sonno dormire"),
                EmojiEntry("🤯", keywords: "mind blown shock mente esplosa"),
                EmojiEntry("😳", keywords: "flushed surprised sorpreso imbarazzato"),
                EmojiEntry("🥺", keywords: "pleading puppy eyes prego cucciolo"),
                EmojiEntry("😭", keywords: "cry sob sad pianto forte"),
                EmojiEntry("😤", keywords: "triumph frustrated sbuffo frustrato"),
                EmojiEntry("😡", keywords: "angry rage mad arrabbiato furioso"),
                EmojiEntry("🤔", keywords: "think hmm idea pensare"),
                EmojiEntry("🤭", keywords: "oops giggle ops risatina"),
                EmojiEntry("🤫", keywords: "shh secret quiet silenzio"),
                EmojiEntry("🫠", keywords: "melt sciogliersi"),
                EmojiEntry("🫡", keywords: "salute respect saluto militare")
            ]
        ),
        EmojiCategory(
            id: "gestures",
            titleKey: "picker.emoji.gestures",
            icon: "👍",
            entries: [
                EmojiEntry("👍", keywords: "ok thumbs up like pollice su"),
                EmojiEntry("👎", keywords: "thumbs down no dislike pollice giu"),
                EmojiEntry("👌", keywords: "perfect ok perfetto"),
                EmojiEntry("✌️", keywords: "peace victory pace vittoria"),
                EmojiEntry("🤞", keywords: "crossed fingers luck dita incrociate fortuna"),
                EmojiEntry("🤟", keywords: "love you rock ti amo"),
                EmojiEntry("🤘", keywords: "rock metal"),
                EmojiEntry("👏", keywords: "clap applause bravo applausi"),
                EmojiEntry("🙌", keywords: "hooray raised hands evviva mani alzate"),
                EmojiEntry("🙏", keywords: "pray please thanks grazie prego mani giunte"),
                EmojiEntry("🤝", keywords: "handshake deal agreement stretta mano accordo"),
                EmojiEntry("💪", keywords: "strong muscle power forza muscolo"),
                EmojiEntry("👋", keywords: "wave hello bye ciao saluto"),
                EmojiEntry("🫶", keywords: "heart hands love cuore mani"),
                EmojiEntry("👀", keywords: "eyes look watch occhi guardare"),
                EmojiEntry("🧠", keywords: "brain smart idea cervello"),
                EmojiEntry("✍️", keywords: "write note scrivere nota"),
                EmojiEntry("🤷", keywords: "shrug idk boh non lo so")
            ]
        ),
        EmojiCategory(
            id: "hearts",
            titleKey: "picker.emoji.hearts",
            icon: "❤️",
            entries: [
                EmojiEntry("❤️", keywords: "red heart love cuore rosso amore"),
                EmojiEntry("🧡", keywords: "orange heart cuore arancione"),
                EmojiEntry("💛", keywords: "yellow heart cuore giallo"),
                EmojiEntry("💚", keywords: "green heart cuore verde"),
                EmojiEntry("💙", keywords: "blue heart cuore blu"),
                EmojiEntry("💜", keywords: "purple heart cuore viola"),
                EmojiEntry("🖤", keywords: "black heart cuore nero"),
                EmojiEntry("🤍", keywords: "white heart cuore bianco"),
                EmojiEntry("💔", keywords: "broken heart cuore spezzato"),
                EmojiEntry("✨", keywords: "sparkles magic shine scintille magia"),
                EmojiEntry("🔥", keywords: "fire hot lit top fuoco"),
                EmojiEntry("⭐", keywords: "star favorite stella preferito"),
                EmojiEntry("🌟", keywords: "glowing star stella brillante"),
                EmojiEntry("⚡", keywords: "lightning fast bolt fulmine veloce"),
                EmojiEntry("💯", keywords: "100 perfect hundred cento perfetto"),
                EmojiEntry("🎉", keywords: "party tada celebrate festa coriandoli"),
                EmojiEntry("🎊", keywords: "confetti party festa coriandoli"),
                EmojiEntry("✅", keywords: "check done green spunta verde fatto"),
                EmojiEntry("❌", keywords: "cross error x croce errore"),
                EmojiEntry("⚠️", keywords: "warning alert attenzione avviso")
            ]
        ),
        EmojiCategory(
            id: "nature",
            titleKey: "picker.emoji.nature",
            icon: "🐶",
            entries: [
                EmojiEntry("🐶", keywords: "dog puppy cane"),
                EmojiEntry("🐱", keywords: "cat kitty gatto"),
                EmojiEntry("🦊", keywords: "fox volpe"),
                EmojiEntry("🐻", keywords: "bear orso"),
                EmojiEntry("🐼", keywords: "panda"),
                EmojiEntry("🦁", keywords: "lion leone"),
                EmojiEntry("🐸", keywords: "frog rana"),
                EmojiEntry("🦋", keywords: "butterfly farfalla"),
                EmojiEntry("🐝", keywords: "bee ape"),
                EmojiEntry("🐢", keywords: "turtle tartaruga"),
                EmojiEntry("🐙", keywords: "octopus polpo"),
                EmojiEntry("🦄", keywords: "unicorn unicorno"),
                EmojiEntry("🌸", keywords: "blossom flower cherry fiore ciliegio"),
                EmojiEntry("🌿", keywords: "leaf nature foglia natura"),
                EmojiEntry("☀️", keywords: "sun sole"),
                EmojiEntry("🌙", keywords: "moon night luna notte"),
                EmojiEntry("🌈", keywords: "rainbow arcobaleno"),
                EmojiEntry("❄️", keywords: "snow cold neve freddo")
            ]
        ),
        EmojiCategory(
            id: "food",
            titleKey: "picker.emoji.food",
            icon: "🍕",
            entries: [
                EmojiEntry("☕", keywords: "coffee espresso caffe"),
                EmojiEntry("🍵", keywords: "tea matcha te"),
                EmojiEntry("🍺", keywords: "beer birra"),
                EmojiEntry("🍷", keywords: "wine vino"),
                EmojiEntry("🍕", keywords: "pizza"),
                EmojiEntry("🍝", keywords: "pasta spaghetti"),
                EmojiEntry("🍔", keywords: "burger hamburger"),
                EmojiEntry("🍟", keywords: "fries chips patatine"),
                EmojiEntry("🍣", keywords: "sushi"),
                EmojiEntry("🥐", keywords: "croissant cornetto brioche"),
                EmojiEntry("🍰", keywords: "cake sweet torta dolce"),
                EmojiEntry("🍫", keywords: "chocolate cioccolato"),
                EmojiEntry("🍎", keywords: "apple mela"),
                EmojiEntry("🍋", keywords: "lemon limone"),
                EmojiEntry("🥑", keywords: "avocado")
            ]
        ),
        EmojiCategory(
            id: "objects",
            titleKey: "picker.emoji.objects",
            icon: "💻",
            entries: [
                EmojiEntry("💻", keywords: "laptop computer mac"),
                EmojiEntry("📱", keywords: "phone smartphone iphone telefono"),
                EmojiEntry("⌨️", keywords: "keyboard tastiera"),
                EmojiEntry("🖱️", keywords: "mouse"),
                EmojiEntry("📧", keywords: "email mail posta"),
                EmojiEntry("📁", keywords: "folder cartella"),
                EmojiEntry("📄", keywords: "document file page documento"),
                EmojiEntry("📌", keywords: "pin puntina fissa"),
                EmojiEntry("📎", keywords: "paperclip clip attachment graffetta allegato"),
                EmojiEntry("🔒", keywords: "lock security lucchetto sicurezza"),
                EmojiEntry("🔑", keywords: "key chiave"),
                EmojiEntry("🔍", keywords: "search magnifying glass cerca lente"),
                EmojiEntry("⚙️", keywords: "settings gear impostazioni ingranaggio"),
                EmojiEntry("🚀", keywords: "rocket launch razzo lancio"),
                EmojiEntry("💡", keywords: "lightbulb idea lampadina"),
                EmojiEntry("🎯", keywords: "target goal bersaglio obiettivo"),
                EmojiEntry("📅", keywords: "calendar date calendario data"),
                EmojiEntry("⏰", keywords: "alarm timer clock sveglia orologio"),
                EmojiEntry("🎵", keywords: "music note musica nota"),
                EmojiEntry("🏆", keywords: "trophy win trofeo vittoria")
            ]
        )
    ]

    public static let kaomojiCategories: [KaomojiCategory] = [
        KaomojiCategory(
            id: "classics",
            titleKey: "picker.kaomoji.classics",
            entries: [
                KaomojiEntry("¯\\_(ツ)_/¯", labelKey: "picker.kaomoji.shrug"),
                KaomojiEntry("(╯°□°)╯︵ ┻━┻", labelKey: "picker.kaomoji.tableflip"),
                KaomojiEntry("┬─┬ノ( º _ ºノ)", labelKey: "picker.kaomoji.unflip"),
                KaomojiEntry("ಠ_ಠ", labelKey: "picker.kaomoji.stare"),
                KaomojiEntry("( ͡° ͜ʖ ͡°)", labelKey: "picker.kaomoji.lenny"),
                KaomojiEntry("ʕ•ᴥ•ʔ", labelKey: "picker.kaomoji.bear"),
                KaomojiEntry("ᕙ(⇀‸↼‶)ᕗ", labelKey: "picker.kaomoji.flex"),
                KaomojiEntry("(•_•) ( •_•)>⌐■-■ (⌐■_■)", labelKey: "picker.kaomoji.sunglasses")
            ]
        ),
        KaomojiCategory(
            id: "happy",
            titleKey: "picker.kaomoji.happy",
            entries: [
                KaomojiEntry("(*^▽^*)", labelKey: "picker.kaomoji.happy"),
                KaomojiEntry("(づ｡◕‿‿◕｡)づ", labelKey: "picker.kaomoji.hug"),
                KaomojiEntry("ヽ(>∀<☆)ノ", labelKey: "picker.kaomoji.cheer"),
                KaomojiEntry("(✿◠‿◠)", labelKey: "picker.kaomoji.cute"),
                KaomojiEntry("٩(◕‿◕｡)۶", labelKey: "picker.kaomoji.excited"),
                KaomojiEntry("(ﾉ◕ヮ◕)ﾉ*:･ﾟ✧", labelKey: "picker.kaomoji.magic"),
                KaomojiEntry("(☆▽☆)", labelKey: "picker.kaomoji.starry"),
                KaomojiEntry("(⌒▽⌒)☆", labelKey: "picker.kaomoji.smile"),
                KaomojiEntry("(o^▽^o)", labelKey: "picker.kaomoji.joyful")
            ]
        ),
        KaomojiCategory(
            id: "love",
            titleKey: "picker.kaomoji.love",
            entries: [
                KaomojiEntry("(♥_♥)", labelKey: "picker.kaomoji.hearts"),
                KaomojiEntry("(づ￣ ³￣)づ", labelKey: "picker.kaomoji.kiss"),
                KaomojiEntry("(*˘︶˘*).｡.:*♡", labelKey: "picker.kaomoji.sweet"),
                KaomojiEntry("(´ ∀ ` *)ﾉ", labelKey: "picker.kaomoji.hi"),
                KaomojiEntry("( ´ ▽ ` )ﾉ", labelKey: "picker.kaomoji.wave"),
                KaomojiEntry("＼(￣▽￣)／", labelKey: "picker.kaomoji.open_arms"),
                KaomojiEntry("(´,,•ω•,,)♡", labelKey: "picker.kaomoji.shy")
            ]
        ),
        KaomojiCategory(
            id: "sad",
            titleKey: "picker.kaomoji.sad",
            entries: [
                KaomojiEntry("(っ˘̩╭╮˘̩)っ", labelKey: "picker.kaomoji.sad"),
                KaomojiEntry("(╥﹏╥)", labelKey: "picker.kaomoji.crying"),
                KaomojiEntry("(；′⌒`)", labelKey: "picker.kaomoji.disappointed"),
                KaomojiEntry("(⊙_⊙)", labelKey: "picker.kaomoji.surprised"),
                KaomojiEntry("(°ロ°)!", labelKey: "picker.kaomoji.shocked"),
                KaomojiEntry("(・_・;)", labelKey: "picker.kaomoji.awkward"),
                KaomojiEntry("(-_-;)・・・", labelKey: "picker.kaomoji.nervous"),
                KaomojiEntry("(－‸ლ)", labelKey: "picker.kaomoji.facepalm")
            ]
        ),
        KaomojiCategory(
            id: "angry",
            titleKey: "picker.kaomoji.angry",
            entries: [
                KaomojiEntry("(╬ಠ益ಠ)", labelKey: "picker.kaomoji.furious"),
                KaomojiEntry("(`皿´＃)", labelKey: "picker.kaomoji.annoyed"),
                KaomojiEntry("(ง •̀_•́)ง", labelKey: "picker.kaomoji.fight"),
                KaomojiEntry("ლ(ಠ益ಠლ)", labelKey: "picker.kaomoji.why"),
                KaomojiEntry("(눈_눈)", labelKey: "picker.kaomoji.suspicious")
            ]
        )
    ]

    public static let symbolCategories: [SymbolCategory] = [
        SymbolCategory(
            id: "punctuation",
            titleKey: "picker.symbol.punctuation",
            entries: [
                SymbolEntry("—", nameKey: "picker.symbol.em_dash"),
                SymbolEntry("–", nameKey: "picker.symbol.en_dash"),
                SymbolEntry("…", nameKey: "picker.symbol.ellipsis"),
                SymbolEntry("«", nameKey: "picker.symbol.guillemet_left"),
                SymbolEntry("»", nameKey: "picker.symbol.guillemet_right"),
                SymbolEntry("“", nameKey: "picker.symbol.quote_left"),
                SymbolEntry("”", nameKey: "picker.symbol.quote_right"),
                SymbolEntry("•", nameKey: "picker.symbol.bullet"),
                SymbolEntry("·", nameKey: "picker.symbol.middot"),
                SymbolEntry("§", nameKey: "picker.symbol.section"),
                SymbolEntry("¶", nameKey: "picker.symbol.pilcrow"),
                SymbolEntry("©", nameKey: "picker.symbol.copyright"),
                SymbolEntry("®", nameKey: "picker.symbol.registered"),
                SymbolEntry("™", nameKey: "picker.symbol.trademark"),
                SymbolEntry("°", nameKey: "picker.symbol.degree"),
                SymbolEntry("‰", nameKey: "picker.symbol.permille")
            ]
        ),
        SymbolCategory(
            id: "currency",
            titleKey: "picker.symbol.currency",
            entries: [
                SymbolEntry("€", nameKey: "picker.symbol.euro"),
                SymbolEntry("$", nameKey: "picker.symbol.dollar"),
                SymbolEntry("£", nameKey: "picker.symbol.pound"),
                SymbolEntry("¥", nameKey: "picker.symbol.yen"),
                SymbolEntry("¢", nameKey: "picker.symbol.cent"),
                SymbolEntry("CHF", nameKey: "picker.symbol.chf"),
                SymbolEntry("₹", nameKey: "picker.symbol.rupee"),
                SymbolEntry("₩", nameKey: "picker.symbol.won"),
                SymbolEntry("₿", nameKey: "picker.symbol.bitcoin")
            ]
        ),
        SymbolCategory(
            id: "math",
            titleKey: "picker.symbol.math",
            entries: [
                SymbolEntry("±", nameKey: "picker.symbol.plus_minus"),
                SymbolEntry("×", nameKey: "picker.symbol.multiply"),
                SymbolEntry("÷", nameKey: "picker.symbol.divide"),
                SymbolEntry("≠", nameKey: "picker.symbol.not_equal"),
                SymbolEntry("≈", nameKey: "picker.symbol.approx"),
                SymbolEntry("≤", nameKey: "picker.symbol.less_equal"),
                SymbolEntry("≥", nameKey: "picker.symbol.greater_equal"),
                SymbolEntry("∞", nameKey: "picker.symbol.infinity"),
                SymbolEntry("√", nameKey: "picker.symbol.sqrt"),
                SymbolEntry("∑", nameKey: "picker.symbol.sum"),
                SymbolEntry("∏", nameKey: "picker.symbol.product"),
                SymbolEntry("π", nameKey: "picker.symbol.pi"),
                SymbolEntry("Δ", nameKey: "picker.symbol.delta"),
                SymbolEntry("Ω", nameKey: "picker.symbol.omega"),
                SymbolEntry("µ", nameKey: "picker.symbol.micro"),
                SymbolEntry("∈", nameKey: "picker.symbol.element_of")
            ]
        ),
        SymbolCategory(
            id: "arrows",
            titleKey: "picker.symbol.arrows",
            entries: [
                SymbolEntry("←", nameKey: "picker.symbol.arrow_left"),
                SymbolEntry("→", nameKey: "picker.symbol.arrow_right"),
                SymbolEntry("↑", nameKey: "picker.symbol.arrow_up"),
                SymbolEntry("↓", nameKey: "picker.symbol.arrow_down"),
                SymbolEntry("↔", nameKey: "picker.symbol.arrow_left_right"),
                SymbolEntry("↕", nameKey: "picker.symbol.arrow_up_down"),
                SymbolEntry("↖", nameKey: "picker.symbol.arrow_nw"),
                SymbolEntry("↗", nameKey: "picker.symbol.arrow_ne"),
                SymbolEntry("↘", nameKey: "picker.symbol.arrow_se"),
                SymbolEntry("↙", nameKey: "picker.symbol.arrow_sw"),
                SymbolEntry("↵", nameKey: "picker.symbol.return"),
                SymbolEntry("⇒", nameKey: "picker.symbol.implies"),
                SymbolEntry("⇔", nameKey: "picker.symbol.iff")
            ]
        ),
        SymbolCategory(
            id: "mac",
            titleKey: "picker.symbol.mac",
            entries: [
                SymbolEntry("⌘", nameKey: "picker.symbol.cmd"),
                SymbolEntry("⌥", nameKey: "picker.symbol.option"),
                SymbolEntry("⇧", nameKey: "picker.symbol.shift"),
                SymbolEntry("⌃", nameKey: "picker.symbol.ctrl"),
                SymbolEntry("⎋", nameKey: "picker.symbol.esc"),
                SymbolEntry("⌫", nameKey: "picker.symbol.delete"),
                SymbolEntry("⇥", nameKey: "picker.symbol.tab"),
                SymbolEntry("⇪", nameKey: "picker.symbol.capslock"),
                SymbolEntry("✓", nameKey: "picker.symbol.check"),
                SymbolEntry("✗", nameKey: "picker.symbol.cross"),
                SymbolEntry("★", nameKey: "picker.symbol.star_filled"),
                SymbolEntry("☆", nameKey: "picker.symbol.star_outline")
            ]
        )
    ]

    public static func searchEmojis(query: String) -> [EmojiEntry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let all = emojiCategories.flatMap(\.entries)
        guard !trimmed.isEmpty else { return all }
        return all.filter {
            $0.symbol.contains(trimmed) || $0.keywords.lowercased().contains(trimmed)
        }
    }

    public static func searchKaomoji(query: String, language: AppLanguage = .system) -> [KaomojiEntry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let all = kaomojiCategories.flatMap(\.entries)
        guard !trimmed.isEmpty else { return all }
        return all.filter { entry in
            entry.text.lowercased().contains(trimmed)
                || entry.label(language: language).lowercased().contains(trimmed)
                || entry.label(language: .english).lowercased().contains(trimmed)
                || entry.label(language: .italian).lowercased().contains(trimmed)
        }
    }

    public static func searchSymbols(query: String, language: AppLanguage = .system) -> [SymbolEntry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let all = symbolCategories.flatMap(\.entries)
        guard !trimmed.isEmpty else { return all }
        return all.filter { entry in
            entry.symbol.lowercased().contains(trimmed)
                || entry.name(language: language).lowercased().contains(trimmed)
                || entry.name(language: .english).lowercased().contains(trimmed)
                || entry.name(language: .italian).lowercased().contains(trimmed)
        }
    }
}

@MainActor
public final class RecentPickerStore: ObservableObject {
    public static let maxCount = 16
    private let defaults: UserDefaults
    private let key: String

    @Published public private(set) var recents: [String]

    public init(defaults: UserDefaults = .standard, key: String = "snipper.recentPickerItems") {
        self.defaults = defaults
        self.key = key
        self.recents = defaults.stringArray(forKey: key) ?? []
    }

    public func record(_ value: String) {
        var updated = recents.filter { $0 != value }
        updated.insert(value, at: 0)
        if updated.count > Self.maxCount {
            updated = Array(updated.prefix(Self.maxCount))
        }
        recents = updated
        defaults.set(updated, forKey: key)
    }
}
