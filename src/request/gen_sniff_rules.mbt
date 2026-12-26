// Generated from file-type 3.9.0 signature order (MIT License).

///|
priv struct SniffCondition {
  offset : Int32
  values : Array[Int32]
}

///|
fn SniffCondition::new(offset : Int32, values : Array[Int32]) -> SniffCondition {
  { offset, values, }
}

///|
priv struct SniffRule {
  ext : String
  mime : String
  alternatives : Array[Array[SniffCondition]]
}

///|
fn SniffRule::new(
  ext : String,
  mime : String,
  alternatives : Array[Array[SniffCondition]],
) -> SniffRule {
  { ext, mime, alternatives, }
}

///|
fn sniff_rules() -> Array[SniffRule] {
  [
    SniffRule::new("jpg", "image/jpeg", [
      [
        SniffCondition::new(0, [255]),
        SniffCondition::new(1, [216]),
        SniffCondition::new(2, [255]),
      ],
    ]),
    SniffRule::new("png", "image/png", [
      [
        SniffCondition::new(0, [137]),
        SniffCondition::new(1, [80]),
        SniffCondition::new(2, [78]),
        SniffCondition::new(3, [71]),
      ],
    ]),
    SniffRule::new("gif", "image/gif", [
      [
        SniffCondition::new(0, [71]),
        SniffCondition::new(1, [73]),
        SniffCondition::new(2, [70]),
      ],
    ]),
    SniffRule::new("webp", "image/webp", [
      [
        SniffCondition::new(8, [87]),
        SniffCondition::new(9, [69]),
        SniffCondition::new(10, [66]),
        SniffCondition::new(11, [80]),
      ],
    ]),
    SniffRule::new("flif", "image/flif", [
      [
        SniffCondition::new(0, [70]),
        SniffCondition::new(1, [76]),
        SniffCondition::new(2, [73]),
        SniffCondition::new(3, [70]),
      ],
    ]),
    SniffRule::new("cr2", "image/x-canon-cr2", [
      [
        SniffCondition::new(0, [73]),
        SniffCondition::new(1, [73]),
        SniffCondition::new(2, [42]),
        SniffCondition::new(3, [0]),
        SniffCondition::new(8, [67]),
        SniffCondition::new(9, [82]),
      ],
      [
        SniffCondition::new(0, [77]),
        SniffCondition::new(1, [77]),
        SniffCondition::new(2, [0]),
        SniffCondition::new(3, [42]),
        SniffCondition::new(8, [67]),
        SniffCondition::new(9, [82]),
      ],
    ]),
    SniffRule::new("tif", "image/tiff", [
      [
        SniffCondition::new(0, [73]),
        SniffCondition::new(1, [73]),
        SniffCondition::new(2, [42]),
        SniffCondition::new(3, [0]),
      ],
      [
        SniffCondition::new(0, [77]),
        SniffCondition::new(1, [77]),
        SniffCondition::new(2, [0]),
        SniffCondition::new(3, [42]),
      ],
    ]),
    SniffRule::new("bmp", "image/bmp", [
      [SniffCondition::new(0, [66]), SniffCondition::new(1, [77])],
    ]),
    SniffRule::new("jxr", "image/vnd.ms-photo", [
      [
        SniffCondition::new(0, [73]),
        SniffCondition::new(1, [73]),
        SniffCondition::new(2, [188]),
      ],
    ]),
    SniffRule::new("psd", "image/vnd.adobe.photoshop", [
      [
        SniffCondition::new(0, [56]),
        SniffCondition::new(1, [66]),
        SniffCondition::new(2, [80]),
        SniffCondition::new(3, [83]),
      ],
    ]),
    SniffRule::new("epub", "application/epub+zip", [
      [
        SniffCondition::new(0, [80]),
        SniffCondition::new(1, [75]),
        SniffCondition::new(2, [3]),
        SniffCondition::new(3, [4]),
        SniffCondition::new(30, [109]),
        SniffCondition::new(31, [105]),
        SniffCondition::new(32, [109]),
        SniffCondition::new(33, [101]),
        SniffCondition::new(34, [116]),
        SniffCondition::new(35, [121]),
        SniffCondition::new(36, [112]),
        SniffCondition::new(37, [101]),
        SniffCondition::new(38, [97]),
        SniffCondition::new(39, [112]),
        SniffCondition::new(40, [112]),
        SniffCondition::new(41, [108]),
        SniffCondition::new(42, [105]),
        SniffCondition::new(43, [99]),
        SniffCondition::new(44, [97]),
        SniffCondition::new(45, [116]),
        SniffCondition::new(46, [105]),
        SniffCondition::new(47, [111]),
        SniffCondition::new(48, [110]),
        SniffCondition::new(49, [47]),
        SniffCondition::new(50, [101]),
        SniffCondition::new(51, [112]),
        SniffCondition::new(52, [117]),
        SniffCondition::new(53, [98]),
        SniffCondition::new(54, [43]),
        SniffCondition::new(55, [122]),
        SniffCondition::new(56, [105]),
        SniffCondition::new(57, [112]),
      ],
    ]),
    SniffRule::new("xpi", "application/x-xpinstall", [
      [
        SniffCondition::new(0, [80]),
        SniffCondition::new(1, [75]),
        SniffCondition::new(2, [3]),
        SniffCondition::new(3, [4]),
        SniffCondition::new(30, [77]),
        SniffCondition::new(31, [69]),
        SniffCondition::new(32, [84]),
        SniffCondition::new(33, [65]),
        SniffCondition::new(34, [45]),
        SniffCondition::new(35, [73]),
        SniffCondition::new(36, [78]),
        SniffCondition::new(37, [70]),
        SniffCondition::new(38, [47]),
        SniffCondition::new(39, [109]),
        SniffCondition::new(40, [111]),
        SniffCondition::new(41, [122]),
        SniffCondition::new(42, [105]),
        SniffCondition::new(43, [108]),
        SniffCondition::new(44, [108]),
        SniffCondition::new(45, [97]),
        SniffCondition::new(46, [46]),
        SniffCondition::new(47, [114]),
        SniffCondition::new(48, [115]),
        SniffCondition::new(49, [97]),
      ],
    ]),
    SniffRule::new("zip", "application/zip", [
      [
        SniffCondition::new(0, [80]),
        SniffCondition::new(1, [75]),
        SniffCondition::new(2, [3, 5, 7]),
        SniffCondition::new(3, [4, 6, 8]),
      ],
    ]),
    SniffRule::new("tar", "application/x-tar", [
      [
        SniffCondition::new(257, [117]),
        SniffCondition::new(258, [115]),
        SniffCondition::new(259, [116]),
        SniffCondition::new(260, [97]),
        SniffCondition::new(261, [114]),
      ],
    ]),
    SniffRule::new("rar", "application/x-rar-compressed", [
      [
        SniffCondition::new(0, [82]),
        SniffCondition::new(1, [97]),
        SniffCondition::new(2, [114]),
        SniffCondition::new(3, [33]),
        SniffCondition::new(4, [26]),
        SniffCondition::new(5, [7]),
        SniffCondition::new(6, [0, 1]),
      ],
    ]),
    SniffRule::new("gz", "application/gzip", [
      [
        SniffCondition::new(0, [31]),
        SniffCondition::new(1, [139]),
        SniffCondition::new(2, [8]),
      ],
    ]),
    SniffRule::new("bz2", "application/x-bzip2", [
      [
        SniffCondition::new(0, [66]),
        SniffCondition::new(1, [90]),
        SniffCondition::new(2, [104]),
      ],
    ]),
    SniffRule::new("7z", "application/x-7z-compressed", [
      [
        SniffCondition::new(0, [55]),
        SniffCondition::new(1, [122]),
        SniffCondition::new(2, [188]),
        SniffCondition::new(3, [175]),
        SniffCondition::new(4, [39]),
        SniffCondition::new(5, [28]),
      ],
    ]),
    SniffRule::new("dmg", "application/x-apple-diskimage", [
      [SniffCondition::new(0, [120]), SniffCondition::new(1, [1])],
    ]),
    SniffRule::new("mp4", "video/mp4", [
      [
        SniffCondition::new(0, [0]),
        SniffCondition::new(1, [0]),
        SniffCondition::new(2, [0]),
        SniffCondition::new(3, [24, 32]),
        SniffCondition::new(4, [102]),
        SniffCondition::new(5, [116]),
        SniffCondition::new(6, [121]),
        SniffCondition::new(7, [112]),
      ],
      [
        SniffCondition::new(0, [51]),
        SniffCondition::new(1, [103]),
        SniffCondition::new(2, [112]),
        SniffCondition::new(3, [53]),
      ],
      [
        SniffCondition::new(0, [0]),
        SniffCondition::new(1, [0]),
        SniffCondition::new(2, [0]),
        SniffCondition::new(3, [28]),
        SniffCondition::new(4, [102]),
        SniffCondition::new(5, [116]),
        SniffCondition::new(6, [121]),
        SniffCondition::new(7, [112]),
        SniffCondition::new(8, [109]),
        SniffCondition::new(9, [112]),
        SniffCondition::new(10, [52]),
        SniffCondition::new(11, [50]),
        SniffCondition::new(16, [109]),
        SniffCondition::new(17, [112]),
        SniffCondition::new(18, [52]),
        SniffCondition::new(19, [49]),
        SniffCondition::new(20, [109]),
        SniffCondition::new(21, [112]),
        SniffCondition::new(22, [52]),
        SniffCondition::new(23, [50]),
        SniffCondition::new(24, [105]),
        SniffCondition::new(25, [115]),
        SniffCondition::new(26, [111]),
        SniffCondition::new(27, [109]),
      ],
      [
        SniffCondition::new(0, [0]),
        SniffCondition::new(1, [0]),
        SniffCondition::new(2, [0]),
        SniffCondition::new(3, [28]),
        SniffCondition::new(4, [102]),
        SniffCondition::new(5, [116]),
        SniffCondition::new(6, [121]),
        SniffCondition::new(7, [112]),
        SniffCondition::new(8, [105]),
        SniffCondition::new(9, [115]),
        SniffCondition::new(10, [111]),
        SniffCondition::new(11, [109]),
      ],
      [
        SniffCondition::new(0, [0]),
        SniffCondition::new(1, [0]),
        SniffCondition::new(2, [0]),
        SniffCondition::new(3, [28]),
        SniffCondition::new(4, [102]),
        SniffCondition::new(5, [116]),
        SniffCondition::new(6, [121]),
        SniffCondition::new(7, [112]),
        SniffCondition::new(8, [109]),
        SniffCondition::new(9, [112]),
        SniffCondition::new(10, [52]),
        SniffCondition::new(11, [50]),
        SniffCondition::new(12, [0]),
        SniffCondition::new(13, [0]),
        SniffCondition::new(14, [0]),
        SniffCondition::new(15, [0]),
      ],
    ]),
    SniffRule::new("m4v", "video/x-m4v", [
      [
        SniffCondition::new(0, [0]),
        SniffCondition::new(1, [0]),
        SniffCondition::new(2, [0]),
        SniffCondition::new(3, [28]),
        SniffCondition::new(4, [102]),
        SniffCondition::new(5, [116]),
        SniffCondition::new(6, [121]),
        SniffCondition::new(7, [112]),
        SniffCondition::new(8, [77]),
        SniffCondition::new(9, [52]),
        SniffCondition::new(10, [86]),
      ],
    ]),
    SniffRule::new("mid", "audio/midi", [
      [
        SniffCondition::new(0, [77]),
        SniffCondition::new(1, [84]),
        SniffCondition::new(2, [104]),
        SniffCondition::new(3, [100]),
      ],
    ]),
    SniffRule::new("mkv", "video/x-matroska", [
      [
        SniffCondition::new(31, [109]),
        SniffCondition::new(32, [97]),
        SniffCondition::new(33, [116]),
        SniffCondition::new(34, [114]),
        SniffCondition::new(35, [111]),
        SniffCondition::new(36, [115]),
        SniffCondition::new(37, [107]),
        SniffCondition::new(38, [97]),
      ],
    ]),
    SniffRule::new("webm", "video/webm", [
      [
        SniffCondition::new(0, [26]),
        SniffCondition::new(1, [69]),
        SniffCondition::new(2, [223]),
        SniffCondition::new(3, [163]),
      ],
    ]),
    SniffRule::new("mov", "video/quicktime", [
      [
        SniffCondition::new(0, [0]),
        SniffCondition::new(1, [0]),
        SniffCondition::new(2, [0]),
        SniffCondition::new(3, [20]),
        SniffCondition::new(4, [102]),
        SniffCondition::new(5, [116]),
        SniffCondition::new(6, [121]),
        SniffCondition::new(7, [112]),
      ],
    ]),
    SniffRule::new("avi", "video/x-msvideo", [
      [
        SniffCondition::new(0, [82]),
        SniffCondition::new(1, [73]),
        SniffCondition::new(2, [70]),
        SniffCondition::new(3, [70]),
        SniffCondition::new(8, [65]),
        SniffCondition::new(9, [86]),
        SniffCondition::new(10, [73]),
      ],
    ]),
    SniffRule::new("wmv", "video/x-ms-wmv", [
      [
        SniffCondition::new(0, [48]),
        SniffCondition::new(1, [38]),
        SniffCondition::new(2, [178]),
        SniffCondition::new(3, [117]),
        SniffCondition::new(4, [142]),
        SniffCondition::new(5, [102]),
        SniffCondition::new(6, [207]),
        SniffCondition::new(7, [17]),
        SniffCondition::new(8, [166]),
        SniffCondition::new(9, [217]),
      ],
    ]),
    SniffRule::new("mpg", "video/mpeg", [
      [
        SniffCondition::new(0, [0]),
        SniffCondition::new(1, [0]),
        SniffCondition::new(2, [1]),
        SniffCondition::new(3, [
          11, 176, 177, 178, 179, 180, 181, 182, 183, 184, 185, 186, 187, 188, 189,
          190, 191,
        ]),
      ],
    ]),
    SniffRule::new("mp3", "audio/mpeg", [
      [
        SniffCondition::new(0, [73]),
        SniffCondition::new(1, [68]),
        SniffCondition::new(2, [51]),
      ],
      [SniffCondition::new(0, [255]), SniffCondition::new(1, [251])],
    ]),
    SniffRule::new("m4a", "audio/m4a", [
      [
        SniffCondition::new(4, [102]),
        SniffCondition::new(5, [116]),
        SniffCondition::new(6, [121]),
        SniffCondition::new(7, [112]),
        SniffCondition::new(8, [77]),
        SniffCondition::new(9, [52]),
        SniffCondition::new(10, [65]),
      ],
      [
        SniffCondition::new(0, [77]),
        SniffCondition::new(1, [52]),
        SniffCondition::new(2, [65]),
        SniffCondition::new(3, [32]),
      ],
    ]),
    SniffRule::new("opus", "audio/opus", [
      [
        SniffCondition::new(28, [79]),
        SniffCondition::new(29, [112]),
        SniffCondition::new(30, [117]),
        SniffCondition::new(31, [115]),
        SniffCondition::new(32, [72]),
        SniffCondition::new(33, [101]),
        SniffCondition::new(34, [97]),
        SniffCondition::new(35, [100]),
      ],
    ]),
    SniffRule::new("ogg", "audio/ogg", [
      [
        SniffCondition::new(0, [79]),
        SniffCondition::new(1, [103]),
        SniffCondition::new(2, [103]),
        SniffCondition::new(3, [83]),
      ],
    ]),
    SniffRule::new("flac", "audio/x-flac", [
      [
        SniffCondition::new(0, [102]),
        SniffCondition::new(1, [76]),
        SniffCondition::new(2, [97]),
        SniffCondition::new(3, [67]),
      ],
    ]),
    SniffRule::new("wav", "audio/x-wav", [
      [
        SniffCondition::new(0, [82]),
        SniffCondition::new(1, [73]),
        SniffCondition::new(2, [70]),
        SniffCondition::new(3, [70]),
        SniffCondition::new(8, [87]),
        SniffCondition::new(9, [65]),
        SniffCondition::new(10, [86]),
        SniffCondition::new(11, [69]),
      ],
    ]),
    SniffRule::new("amr", "audio/amr", [
      [
        SniffCondition::new(0, [35]),
        SniffCondition::new(1, [33]),
        SniffCondition::new(2, [65]),
        SniffCondition::new(3, [77]),
        SniffCondition::new(4, [82]),
        SniffCondition::new(5, [10]),
      ],
    ]),
    SniffRule::new("pdf", "application/pdf", [
      [
        SniffCondition::new(0, [37]),
        SniffCondition::new(1, [80]),
        SniffCondition::new(2, [68]),
        SniffCondition::new(3, [70]),
      ],
    ]),
    SniffRule::new("exe", "application/x-msdownload", [
      [SniffCondition::new(0, [77]), SniffCondition::new(1, [90])],
    ]),
    SniffRule::new("swf", "application/x-shockwave-flash", [
      [
        SniffCondition::new(0, [67, 70]),
        SniffCondition::new(1, [87]),
        SniffCondition::new(2, [83]),
      ],
    ]),
    SniffRule::new("rtf", "application/rtf", [
      [
        SniffCondition::new(0, [123]),
        SniffCondition::new(1, [92]),
        SniffCondition::new(2, [114]),
        SniffCondition::new(3, [116]),
        SniffCondition::new(4, [102]),
      ],
    ]),
    SniffRule::new("woff", "application/font-woff", [
      [
        SniffCondition::new(0, [119]),
        SniffCondition::new(1, [79]),
        SniffCondition::new(2, [70]),
        SniffCondition::new(3, [70]),
        SniffCondition::new(4, [0, 79]),
        SniffCondition::new(5, [1, 84]),
        SniffCondition::new(6, [0, 84]),
        SniffCondition::new(7, [0, 79]),
      ],
    ]),
    SniffRule::new("woff2", "application/font-woff", [
      [
        SniffCondition::new(0, [119]),
        SniffCondition::new(1, [79]),
        SniffCondition::new(2, [70]),
        SniffCondition::new(3, [50]),
        SniffCondition::new(4, [0, 79]),
        SniffCondition::new(5, [1, 84]),
        SniffCondition::new(6, [0, 84]),
        SniffCondition::new(7, [0, 79]),
      ],
    ]),
    SniffRule::new("eot", "application/octet-stream", [
      [
        SniffCondition::new(34, [76]),
        SniffCondition::new(35, [80]),
        SniffCondition::new(8, [0]),
        SniffCondition::new(9, [0]),
        SniffCondition::new(10, [1]),
      ],
      [
        SniffCondition::new(34, [76]),
        SniffCondition::new(35, [80]),
        SniffCondition::new(8, [1]),
        SniffCondition::new(9, [0]),
        SniffCondition::new(10, [2]),
      ],
      [
        SniffCondition::new(34, [76]),
        SniffCondition::new(35, [80]),
        SniffCondition::new(8, [2]),
        SniffCondition::new(9, [0]),
        SniffCondition::new(10, [2]),
      ],
    ]),
    SniffRule::new("ttf", "application/font-sfnt", [
      [
        SniffCondition::new(0, [0]),
        SniffCondition::new(1, [1]),
        SniffCondition::new(2, [0]),
        SniffCondition::new(3, [0]),
        SniffCondition::new(4, [0]),
      ],
    ]),
    SniffRule::new("otf", "application/font-sfnt", [
      [
        SniffCondition::new(0, [79]),
        SniffCondition::new(1, [84]),
        SniffCondition::new(2, [84]),
        SniffCondition::new(3, [79]),
        SniffCondition::new(4, [0]),
      ],
    ]),
    SniffRule::new("ico", "image/x-icon", [
      [
        SniffCondition::new(0, [0]),
        SniffCondition::new(1, [0]),
        SniffCondition::new(2, [1]),
        SniffCondition::new(3, [0]),
      ],
    ]),
    SniffRule::new("flv", "video/x-flv", [
      [
        SniffCondition::new(0, [70]),
        SniffCondition::new(1, [76]),
        SniffCondition::new(2, [86]),
        SniffCondition::new(3, [1]),
      ],
    ]),
    SniffRule::new("ps", "application/postscript", [
      [SniffCondition::new(0, [37]), SniffCondition::new(1, [33])],
    ]),
    SniffRule::new("xz", "application/x-xz", [
      [
        SniffCondition::new(0, [253]),
        SniffCondition::new(1, [55]),
        SniffCondition::new(2, [122]),
        SniffCondition::new(3, [88]),
        SniffCondition::new(4, [90]),
        SniffCondition::new(5, [0]),
      ],
    ]),
    SniffRule::new("sqlite", "application/x-sqlite3", [
      [
        SniffCondition::new(0, [83]),
        SniffCondition::new(1, [81]),
        SniffCondition::new(2, [76]),
        SniffCondition::new(3, [105]),
      ],
    ]),
    SniffRule::new("nes", "application/x-nintendo-nes-rom", [
      [
        SniffCondition::new(0, [78]),
        SniffCondition::new(1, [69]),
        SniffCondition::new(2, [83]),
        SniffCondition::new(3, [26]),
      ],
    ]),
    SniffRule::new("crx", "application/x-google-chrome-extension", [
      [
        SniffCondition::new(0, [67]),
        SniffCondition::new(1, [114]),
        SniffCondition::new(2, [50]),
        SniffCondition::new(3, [52]),
      ],
    ]),
    SniffRule::new("cab", "application/vnd.ms-cab-compressed", [
      [
        SniffCondition::new(0, [77]),
        SniffCondition::new(1, [83]),
        SniffCondition::new(2, [67]),
        SniffCondition::new(3, [70]),
      ],
      [
        SniffCondition::new(0, [73]),
        SniffCondition::new(1, [83]),
        SniffCondition::new(2, [99]),
        SniffCondition::new(3, [40]),
      ],
    ]),
    SniffRule::new("deb", "application/x-deb", [
      [
        SniffCondition::new(0, [33]),
        SniffCondition::new(1, [60]),
        SniffCondition::new(2, [97]),
        SniffCondition::new(3, [114]),
        SniffCondition::new(4, [99]),
        SniffCondition::new(5, [104]),
        SniffCondition::new(6, [62]),
        SniffCondition::new(7, [10]),
        SniffCondition::new(8, [100]),
        SniffCondition::new(9, [101]),
        SniffCondition::new(10, [98]),
        SniffCondition::new(11, [105]),
        SniffCondition::new(12, [97]),
        SniffCondition::new(13, [110]),
        SniffCondition::new(14, [45]),
        SniffCondition::new(15, [98]),
        SniffCondition::new(16, [105]),
        SniffCondition::new(17, [110]),
        SniffCondition::new(18, [97]),
        SniffCondition::new(19, [114]),
        SniffCondition::new(20, [121]),
      ],
    ]),
    SniffRule::new("ar", "application/x-unix-archive", [
      [
        SniffCondition::new(0, [33]),
        SniffCondition::new(1, [60]),
        SniffCondition::new(2, [97]),
        SniffCondition::new(3, [114]),
        SniffCondition::new(4, [99]),
        SniffCondition::new(5, [104]),
        SniffCondition::new(6, [62]),
      ],
    ]),
    SniffRule::new("rpm", "application/x-rpm", [
      [
        SniffCondition::new(0, [237]),
        SniffCondition::new(1, [171]),
        SniffCondition::new(2, [238]),
        SniffCondition::new(3, [219]),
      ],
    ]),
    SniffRule::new("Z", "application/x-compress", [
      [SniffCondition::new(0, [31]), SniffCondition::new(1, [160])],
      [SniffCondition::new(0, [31]), SniffCondition::new(1, [157])],
    ]),
    SniffRule::new("lz", "application/x-lzip", [
      [
        SniffCondition::new(0, [76]),
        SniffCondition::new(1, [90]),
        SniffCondition::new(2, [73]),
        SniffCondition::new(3, [80]),
      ],
    ]),
    SniffRule::new("msi", "application/x-msi", [
      [
        SniffCondition::new(0, [208]),
        SniffCondition::new(1, [207]),
        SniffCondition::new(2, [17]),
        SniffCondition::new(3, [224]),
        SniffCondition::new(4, [161]),
        SniffCondition::new(5, [177]),
        SniffCondition::new(6, [26]),
        SniffCondition::new(7, [225]),
      ],
    ]),
  ]
}
