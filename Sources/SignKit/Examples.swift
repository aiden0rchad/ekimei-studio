import Foundation

public extension TemplateID {
    /// A real station for each layout, in the magnet format.
    var defaultDesign: SignDesign {
        switch self {
        case .jrWest:
            sign(n("福井", "ふくい", "Fukui"), n("芦原温泉", "あわらおんせん", "Awaraonsen"), n("越前たけふ", "えちぜんたけふ", "Echizen-Takefu"),
                 mark: .jr, line: n("北陸新幹線", "", "Hokuriku Shinkansen"), locality: "福井県福井市",
                 palette("#F4F2EA", "#1A1A1A", band: "#0072BC"))
        case .jrEast:
            sign(n("新宿", "しんじゅく", "Shinjuku"), n("新大久保", "しんおおくぼ", "Shin-Ōkubo"), n("代々木", "よよぎ", "Yoyogi"),
                 badge("JY", 16, 17, 18, .square, "#9ACD32", code: "SJK"), mark: .jr, line: n("山手線", "", "Yamanote Line"), locality: "東京都新宿区",
                 palette("#FFFFFF", "#1A1A1A", band: "#378640", accent: "#9ACD32"))
        case .jrCentral:
            sign(n("多治見", "たじみ", "Tajimi"), n("古虎渓", "ここけい", "Kokokei"), n("土岐市", "ときし", "Tokishi"),
                 badge("CF", 11, 12, 13, .header, "#28709B"), lead: .kana, mark: .jr, line: n("中央本線", "", "Chūō Line"), locality: "岐阜県多治見市",
                 palette("#FFFFFF", "#1A1A1A", band: "#FF7E1C", bandText: "#FFFFFF"))
        case .jrCentralShinkansen:
            sign(n("京都", "きょうと", "Kyōto"), n("米原", "まいばら", "Maibara"), n("新大阪", "しんおおさか", "Shin-Ōsaka"), arrows: .right,
                 mark: .jr, line: n("東海道新幹線", "", "Tokaido Shinkansen"), locality: "京都市下京区", palette("#FFFFFF", "#1A1A1A", band: "#FF7E1C"))
        case .jrHokkaido:
            sign(n("美瑛", "びえい", "Biei"), n("北美瑛", "きたびえい", "Kita-Biei"), n("美馬牛", "びばうし", "Bibaushi"),
                 badge("F", 36, 37, 38, .ring, "#AA5EA6"), lead: .kana, mark: .jr, line: n("富良野線", "", "Furano Line"),
                 palette("#FFFFFF", "#1A1A1A", band: "#3DB54A", bandText: "#FFFFFF", mark: "#03C13D"))
        case .jrShikoku:
            sign(n("善通寺", "ぜんつうじ", "Zentsūji"), n("金蔵寺", "こんぞうじ", "Konzōji"), n("琴平", "ことひら", "Kotohira"),
                 badge("D", 13, 14, 15, .ring, "#E25885"), mark: .jr, line: n("土讃線", "", "Dosan Line"), locality: "香川県善通寺市",
                 palette("#FFFFFF", "#1A1A1A", band: "#1CADCA", bandText: "#FFFFFF"))
        case .jrKyushu:
            sign(n("門司", "もじ", "Moji"), n("小森江", "こもりえ", "Komorie"), n("小倉", "こくら", "Kokura"),
                 badge("JA", 30, 29, 28, .header, "#EE3D49"), lead: .kana, mark: .jr, line: n("鹿児島本線", "", "Kagoshima Main Line"), locality: "北九州市門司区",
                 palette("#FFFFFF", "#1A1A1A", band: "#D8232A", mark: "#F62E36"))
        case .tokyoMetro:
            sign(n("銀座", "ぎんざ", "Ginza"), n("新橋", "しんばし", "Shimbashi"), n("京橋", "きょうばし", "Kyōbashi"), arrows: .right,
                 badge("G", 8, 9, 10, .ring, "#FF9500"), line: n("銀座線", "", "Ginza Line"), palette("#FFFFFF", "#1A1A1A", band: "#FF9500"))
        case .toei:
            sign(n("春日", "かすが", "Kasuga"), n("飯田橋", "いいだばし", "Iidabashi"), n("本郷三丁目", "ほんごうさんちょうめ", "Hongo-sanchome"), arrows: .right,
                 badge("E", 6, 7, 8, .ring, "#CD045B"), line: n("都営大江戸線", "", "Oedo Line"), palette("#FFFFFF", "#1A1A1A", band: "#CD045B"))
        case .osakaMetro:
            sign(n("心斎橋", "しんさいばし", "Shinsaibashi"), n("本町", "ほんまち", "Hommachi"), n("なんば", "なんば", "Namba"),
                 badge("M", 18, 19, 20, .rect, "#E5171F"), line: n("御堂筋線", "", "Midosuji Line"), palette("#FFFFFF", "#1A1A1A", band: "#E5171F"))
        case .tokyu:
            sign(n("自由が丘", "じゆうがおか", "Jiyūgaoka"), n("都立大学", "とりつだいがく", "Toritsu-daigaku"), n("田園調布", "でんえんちょうふ", "Den-en-chōfu"), arrows: .right,
                 badge("TY", 6, 7, 8, .filledSquare, "#DA0442"), line: n("東横線", "", "Toyoko Line"), palette("#4A4A4E", "#FFFFFF", band: "#DA0442", mark: "#FFFFFF"))
        case .odakyu:
            sign(n("下北沢", "しもきたざわ", "Shimo-Kitazawa"), n("東北沢", "ひがしきたざわ", "Higashi-Kitazawa"), n("世田谷代田", "せたがやだいた", "Setagaya-Daita"), arrows: .right,
                 badge("OH", 6, 7, 8, .square, "#2288CC"), line: n("小田原線", "", "Odawara Line"),
                 palette("#FFFFFF", "#1A1A1A", band: "#2288CC", accent: "#D3E7F5"))
        case .keio:
            sign(n("笹塚", "ささづか", "Sasazuka"), n("幡ヶ谷", "はたがや", "Hatagaya"), n("代田橋", "だいたばし", "Daitabashi"), arrows: .right,
                 badge("KO", 3, 4, 5, .filledCircle, "#DD0077"), line: n("京王線", "", "Keio Line"), palette("#FFFFFF", "#3A2A22", band: "#DD0077", accent: "#000088"))
        case .seibu:
            sign(n("練馬", "ねりま", "Nerima"), n("桜台", "さくらだい", "Sakuradai"), n("中村橋", "なかむらばし", "Nakamurabashi"), arrows: .right,
                 badge("SI", 5, 6, 7, .header, "#FF6600"), line: n("池袋線", "", "Ikebukuro Line"), palette("#FFFFFF", "#1A1A1A", band: "#1F3FA0", accent: "#2E9E4F"))
        case .tobu:
            sign(n("北千住", "きたせんじゅ", "Kita-Senju"), n("牛田", "うしだ", "Ushida"), n("小菅", "こすげ", "Kosuge"), arrows: .right,
                 badge("TS", 8, 9, 10, .square, "#0F3E8C"), lead: .kana, line: n("東武スカイツリーライン", "", "Tobu Skytree Line"), locality: "東京都足立区",
                 palette("#FFFFFF", "#1A1A1A", band: "#F39A2D", bandText: "#FFFFFF", accent: "#0F6CC3"))
        case .keikyu:
            sign(n("雑色", "ぞうしき", "Zōshiki"), n("京急蒲田", "けいきゅうかまた", "Keikyū Kamata"), n("六郷土手", "ろくごうどて", "Rokugōdote"), arrows: .right,
                 badge("KK", 11, 18, 19, .ring, "#00A9E0"), mark: .text("KEIKYU"), line: n("本線", "", "Main Line"),
                 palette("#1B2A6B", "#FFFFFF", band: "#1B2A6B", accent: "#00BFFF", mark: "#FFFFFF"))
        case .keisei:
            sign(n("町屋", "まちや", "Machiya"), n("新三河島", "しんみかわしま", "Shim-Mikawashima"), n("千住大橋", "せんじゅおおはし", "Senju-Ōhashi"), arrows: .right,
                 badge("KS", 3, 4, 5, .ring, "#005AAA"), line: n("京成本線", "", "Main Line"), palette("#FFFFFF", "#1A1A1A", band: "#0060B0"))
        case .kintetsu:
            sign(n("布施", "ふせ", "Fuse"), n("今里", "いまざと", "Imazato"), n("俊徳道", "しゅんとくみち", "Shuntokumichi"), arrows: .right,
                 badge("D", 5, 6, 7, .rect, "#1B75BC"), line: n("大阪線", "", "Osaka Line"), palette("#FFFFFF", "#1A1A1A", band: "#1A1A1A", mark: "#CC0033"))
        case .hankyu:
            sign(n("六甲", "ろっこう", "Rokkō"), n("御影", "みかげ", "Mikage"), n("王子公園", "おうじこうえん", "Ōji-kōen"), arrows: .right,
                 badge("HK", 12, 13, 14, .ring, "#007AC4"), lead: .kana, line: n("神戸線", "", "Kobe Line"),
                 palette("#14183F", "#FFFFFF", band: "#14183F", accent: "#E8502A", mark: "#FFFFFF"))
        case .hanshin:
            sign(n("元町", "もとまち", "Motomachi"), n("神戸三宮", "こうべさんのみや", "Kobe-Sannomiya"), n("西元町", "にしもとまち", "Nishi-Motomachi"), arrows: .right,
                 badge("HS", 32, 33, 34, .filledCircle, "#1550C8"), line: n("阪神本線", "", "Main Line"), palette("#1550C8", "#FFFFFF", band: "#1550C8", mark: "#FFFFFF"))
        case .keihan:
            sign(n("祇園四条", "ぎおんしじょう", "Gion-shijō"), n("清水五条", "きよみずごじょう", "Kiyomizu-gojō"), n("三条", "さんじょう", "Sanjō"), arrows: .right,
                 badge("KH", 38, 39, 40, .split, "#111111"), mark: .text("KEIHAN"), line: n("京阪本線", "", "Main Line"),
                 palette("#1D2088", "#FFFFFF", band: "#1D2088", mark: "#FFFFFF"))
        case .nankai:
            sign(n("堺東", "さかいひがし", "Sakaihigashi"), n("浅香山", "あさかやま", "Asakayama"), n("三国ヶ丘", "みくにがおか", "Mikunigaoka"), arrows: .right,
                 badge("NK", 55, 56, 57, .filledCircle, "#11823C"), mark: .text("NANKAI"), line: n("高野線", "", "Koya Line"),
                 palette("#454A47", "#FFFFFF", band: "#1E9C4C", accent: "#7DBE3C", mark: "#FE4D11"))
        case .meitetsu:
            sign(n("国府宮", "こうのみや", "Kōnomiya"), n("奥田", "おくだ", "Okuda"), n("島氏永", "しまうじなが", "Shima-Ujinaga"), arrows: .none,
                 badge("NH", 46, 47, 48, .header, "#CE1929"), mark: .text("MEITETSU"), line: n("名古屋本線", "", "Nagoya Line"),
                 palette("#FFFFFF", "#14213D", band: "#5BB5E8", accent: "#E2231A", mark: "#E2231A"))
        case .nishitetsu:
            sign(n("薬院", "やくいん", "Yakuin"), n("西鉄福岡（天神）", "にしてつふくおか（てんじん）", "Nishitetsu Fukuoka (Tenjin)"), n("西鉄平尾", "にしてつひらお", "Nishitetsu Hirao"), arrows: .right,
                 badge("T", 1, 2, 3, .split, "#003399"), lead: .kana, line: n("天神大牟田線", "", "Tenjin-Ōmuta Line"), palette("#FFFFFF", "#003399", band: "#D22630", mark: "#003399"))
        case .midBand:
            sign(n("長谷", "はせ", "Hase"), n("極楽寺", "ごくらくじ", "Gokurakuji"), n("由比ヶ浜", "ゆいがはま", "Yuigahama"),
                 badge("EN", 11, 12, 13, .square, "#00734A"), line: n("江ノ島電鉄線", "", "Enoden Line"), locality: "神奈川県鎌倉市",
                 palette("#FFFFFF", "#1A1A1A", band: "#00734A", accent: "#F2C230"))
        case .thinLine:
            sign(n("富士山", "ふじさん", "Mt. Fuji"), n("月江寺", "げっこうじ", "Gekkōji"), n("富士急ハイランド", "ふじきゅうハイランド", "Fujikyū-Highland"),
                 badge("FJ", 15, 16, 17, .filledSquare, "#0A57A4"), line: n("富士急行線", "", "Fujikyuko Line"), locality: "山梨県富士吉田市",
                 palette("#FFFFFF", "#1A1A1A", band: "#0A57A4", accent: "#E4322B"))
        case .topBand:
            sign(n("天神", "てんじん", "Tenjin"), n("赤坂", "あかさか", "Akasaka"), n("中洲川端", "なかすかわばた", "Nakasu-Kawabata"),
                 badge("K", 7, 8, 9, .filledCircle, "#F0561D"), line: n("空港線", "くうこうせん", "Airport Line"),
                 palette("#FFFFFF", "#1A1A1A", band: "#F0561D"))
        case .panel:
            sign(n("大街道", "おおかいどう", "Ōkaidō"), n("県庁前", "けんちょうまえ", "Kenchō-mae"), n("勝山町", "かつやまちょう", "Katsuyama-chō"),
                 line: n("市内電車", "", "City Tram"), locality: "愛媛県松山市", palette("#FFFFFF", "#1A1A1A", band: "#D9601A", bandText: "#FFFFFF"))
        case .jnr:
            sign(n("沼津", "ぬまづ", "Numazu"), n("三島", "みしま", "Mishima"), n("原", "はら", "Hara"), lead: .kana,
                 line: n("東海道本線", "", "Tokaido Line"), locality: "静岡県沼津市", palette("#FAF8F0", "#1A1A1A", band: "#1A1A1A"))
        case .rural:
            sign(n("西岸", "にしぎし", "Nishigishi"), n("能登中島", "のとなかじま", "Noto-Nakajima"), n("能登鹿島", "のとかしま", "Noto-Kashima"), lead: .kana,
                 line: n("七尾線", "", "Nanao Line"), locality: "石川県七尾市", palette("#F4EFE0", "#231C17", band: "#231C17"),
                 fonts: SignFonts(japanese: "Hiragino Mincho ProN", latin: "Times New Roman"))
        }
    }

    /// The same layout used for a place outside Japan, with Latin text only.
    var customExample: SignDesign {
        var d = defaultDesign
        d.name = NameText(kanji: "San Francisco")
        d.left = [Neighbor(name: NameText(kanji: "Millbrae"))]
        d.right = [Neighbor(name: NameText(kanji: "Oakland"))]
        d.arrows = .both
        d.lead = .kanji
        d.number = nil
        d.lineName = NameText()
        d.locality = ""
        if self != .nankai && self != .keikyu && self != .keihan && self != .meitetsu { d.mark = .none } else { d.mark = .text("BAY RAIL") }
        return d
    }
}

// MARK: - Shorthand

private struct Numbers { var own: StationNumber; var left: StationNumber; var right: StationNumber }

private func n(_ kanji: String, _ kana: String, _ romaji: String) -> NameText { NameText(kanji: kanji, kana: kana, romaji: romaji) }

private func badge(_ symbol: String, _ left: Int, _ own: Int, _ right: Int, _ shape: BadgeShape, _ color: String, code: String = "") -> Numbers {
    func number(_ i: Int, _ code: String = "") -> StationNumber {
        StationNumber(symbol: symbol, number: i < 10 ? "0\(i)" : "\(i)", code: code, shape: shape, color: RGB(hex: color)!)
    }
    return Numbers(own: number(own, code), left: number(left), right: number(right))
}

private func palette(_ background: String, _ text: String, band: String, bandText: String? = nil, accent: String? = nil, mark: String? = nil) -> Palette {
    let b = RGB(hex: band)!
    return Palette(background: RGB(hex: background)!, text: RGB(hex: text)!, band: b, bandText: bandText.flatMap(RGB.init(hex:)) ?? .white,
                   accent: accent.flatMap(RGB.init(hex:)) ?? b, mark: mark.flatMap(RGB.init(hex:)) ?? b)
}

private extension TemplateID {
    func sign(_ name: NameText, _ left: NameText, _ right: NameText, arrows: Arrows = .both, _ numbers: Numbers? = nil, lead: LeadScript = .kanji,
              mark: OperatorMark = .none, line: NameText, locality: String = "", _ palette: Palette, fonts: SignFonts = SignFonts()) -> SignDesign {
        SignDesign(template: self, name: name, left: [Neighbor(name: left, number: numbers?.left)], right: [Neighbor(name: right, number: numbers?.right)],
                   arrows: arrows, lead: lead, number: numbers?.own, showsNumber: numbers != nil, mark: mark, lineName: line, locality: locality,
                   palette: palette, size: .magnet, fonts: fonts)
    }
}
