//
//  AutoTiming32 for macOS  ·  基础版
//  时序（分辨率×刷新率）枚举 / 切换  +  EDID 读取与解析
//
//  与 Windows 版的差异（受 macOS 系统能力限制，非工具缺陷）：
//    · 无法读取/设置「颜色格式」（RGB / YCbCr444 / 422 / 420）
//    · 无法读取/设置「位深」（8bit / 10bit）
//    · HDR 只有系统级开关，没有 activeColorMode 级别的细分状态
//    因此本版备注列不会出现 “YCbCr444 8bit·HDR” 这类链路信息。
//
//  编译：见同目录 build.command
//

import Cocoa
import CoreGraphics
import IOKit
import Darwin

// ======================================================================
//  MARK: - 常量
// ======================================================================

let kAppTitle = "自动切换显示器模式 · macOS v1.1.0"

/// CTA-861 VIC 表：(宽, 高, 刷新率, 是否隔行)
private let kVicTable: [Int: (Int, Int, Double, Bool)] = [
    1: (640, 480, 59.94, false),
    2: (720, 480, 59.94, false),
    3: (720, 480, 59.94, false),
    4: (1280, 720, 60, false),
    5: (1920, 1080, 59.94, true),
    6: (1440, 480, 59.94, true),
    7: (1440, 480, 59.94, true),
    8: (1440, 240, 59.94, false),
    9: (1440, 240, 59.94, false),
    10: (2880, 480, 59.94, true),
    11: (2880, 480, 59.94, true),
    12: (2880, 240, 59.94, false),
    13: (2880, 240, 59.94, false),
    14: (1440, 480, 59.94, false),
    15: (1440, 480, 59.94, false),
    16: (1920, 1080, 60, false),
    17: (720, 576, 50, false),
    18: (720, 576, 50, false),
    19: (1280, 720, 50, false),
    20: (1920, 1080, 50, true),
    21: (1440, 576, 50, true),
    22: (1440, 576, 50, true),
    23: (1440, 288, 50, false),
    24: (1440, 288, 50, false),
    25: (2880, 576, 50, true),
    26: (2880, 576, 50, true),
    27: (2880, 288, 50, false),
    28: (2880, 288, 50, false),
    29: (1440, 576, 50, false),
    30: (1440, 576, 50, false),
    31: (1920, 1080, 50, false),
    32: (1920, 1080, 23.98, false),
    33: (1920, 1080, 25, false),
    34: (1920, 1080, 29.97, false),
    35: (2880, 480, 59.94, false),
    36: (2880, 480, 59.94, false),
    37: (2880, 576, 50, false),
    38: (2880, 576, 50, false),
    39: (1920, 1080, 50, true),
    40: (1920, 1080, 100, true),
    41: (1280, 720, 100, false),
    42: (720, 576, 100, false),
    43: (720, 576, 100, false),
    44: (1440, 576, 100, true),
    45: (1440, 576, 100, true),
    46: (1920, 1080, 120, true),
    47: (1280, 720, 120, false),
    48: (720, 480, 120, false),
    49: (720, 480, 120, false),
    50: (1440, 480, 120, true),
    51: (1440, 480, 120, true),
    52: (720, 576, 200, false),
    53: (720, 576, 200, false),
    54: (1440, 576, 200, true),
    55: (1440, 576, 200, true),
    56: (720, 480, 240, false),
    57: (720, 480, 240, false),
    58: (1440, 480, 240, true),
    59: (1440, 480, 240, true),
    60: (1280, 720, 24, false),
    61: (1280, 720, 25, false),
    62: (1280, 720, 30, false),
    63: (1920, 1080, 120, false),
    64: (1920, 1080, 100, false),
    65: (1280, 720, 24, false),
    66: (1280, 720, 25, false),
    67: (1280, 720, 30, false),
    68: (1280, 720, 50, false),
    69: (1280, 720, 60, false),
    70: (1280, 720, 100, false),
    71: (1280, 720, 120, false),
    72: (1920, 1080, 24, false),
    73: (1920, 1080, 25, false),
    74: (1920, 1080, 30, false),
    75: (1920, 1080, 50, false),
    76: (1920, 1080, 60, false),
    77: (1920, 1080, 100, false),
    78: (1920, 1080, 120, false),
    79: (1680, 720, 24, false),
    80: (1680, 720, 25, false),
    81: (1680, 720, 30, false),
    82: (1680, 720, 50, false),
    83: (1680, 720, 60, false),
    84: (1680, 720, 100, false),
    85: (1680, 720, 120, false),
    86: (2560, 1080, 24, false),
    87: (2560, 1080, 25, false),
    88: (2560, 1080, 30, false),
    89: (2560, 1080, 50, false),
    90: (2560, 1080, 60, false),
    91: (2560, 1080, 100, false),
    92: (2560, 1080, 120, false),
    93: (3840, 2160, 24, false),
    94: (3840, 2160, 25, false),
    95: (3840, 2160, 30, false),
    96: (3840, 2160, 50, false),
    97: (3840, 2160, 60, false),
    98: (4096, 2160, 24, false),
    99: (4096, 2160, 25, false),
    100: (4096, 2160, 30, false),
    101: (4096, 2160, 50, false),
    102: (4096, 2160, 60, false),
    103: (3840, 2160, 24, false),
    104: (3840, 2160, 25, false),
    105: (3840, 2160, 30, false),
    106: (3840, 2160, 50, false),
    107: (3840, 2160, 60, false),
    108: (1280, 720, 48, false),
    109: (1280, 720, 48, false),
    110: (1680, 720, 48, false),
    111: (1920, 1080, 48, false),
    112: (2560, 1080, 48, false),
    113: (3840, 2160, 48, false),
    114: (4096, 2160, 48, false),
    115: (3840, 2160, 100, false),
    116: (3840, 2160, 120, false),
    117: (3840, 2160, 100, false),
    118: (3840, 2160, 120, false),
    119: (3840, 2160, 100, false),
    120: (3840, 2160, 120, false),
    121: (5120, 2160, 24, false),
    122: (5120, 2160, 25, false),
    123: (5120, 2160, 30, false),
    124: (5120, 2160, 48, false),
    125: (5120, 2160, 50, false),
    126: (5120, 2160, 60, false),
    127: (5120, 2160, 100, false),
    193: (5120, 2160, 120, false),
    194: (7680, 4320, 24, false),
    195: (7680, 4320, 25, false),
    196: (7680, 4320, 30, false),
    197: (7680, 4320, 48, false),
    198: (7680, 4320, 50, false),
    199: (7680, 4320, 60, false),
    200: (7680, 4320, 100, false),
    201: (7680, 4320, 120, false),
    202: (10240, 4320, 24, false),
    203: (10240, 4320, 25, false),
    204: (10240, 4320, 30, false),
    205: (10240, 4320, 48, false),
    206: (10240, 4320, 50, false),
    207: (10240, 4320, 60, false),
    208: (10240, 4320, 100, false),
    209: (10240, 4320, 120, false),
    210: (4096, 2160, 100, false),
    211: (4096, 2160, 120, false),
    212: (4096, 2160, 100, false),
    213: (4096, 2160, 120, false),
    214: (4096, 2160, 100, false),
    215: (4096, 2160, 120, false),
    216: (4096, 2160, 100, false),
    217: (4096, 2160, 120, false),
    218: (4096, 2160, 100, false),
    219: (4096, 2160, 120, false)
]

// ======================================================================
//  MARK: - EDID 数据结构
// ======================================================================

struct EdidTiming {
    var w: Int
    var h: Int
    var refresh: Double
    var source: String
    var interlaced: Bool
}

struct EdidInfo {
    var raw = Data()
    var manufacturer = ""
    var productCode = 0
    var serialText = ""
    var week = 0
    var year = 0
    var versionMajor = 0
    var versionMinor = 0
    var sizeCmW = 0
    var sizeCmH = 0
    var displayName = ""
    var extCount = 0
    var checksumsOK = true
    var timings: [EdidTiming] = []
    var notes: [String] = []

    var hasData: Bool { return raw.count >= 128 }

    /// 按 宽/高/刷新率 去重后的模式列表
    func uniqueTimings() -> [EdidTiming] {
        var seen = Set<String>()
        var out: [EdidTiming] = []
        for t in timings {
            let key = "\(t.w)x\(t.h)@\(String(format: "%.2f", t.refresh))\(t.interlaced ? "i" : "")"
            if seen.contains(key) { continue }
            seen.insert(key)
            out.append(t)
        }
        return out
    }
}

// ======================================================================
//  MARK: - EDID 解析
// ======================================================================

enum EdidParser {

    static func parse(_ data: Data) -> EdidInfo {
        var info = EdidInfo()
        info.raw = data
        let b = [UInt8](data)
        guard b.count >= 128 else {
            info.notes.append("数据不足 128 字节，无法解析")
            return info
        }
        // 头部
        let header: [UInt8] = [0x00, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x00]
        if Array(b[0..<8]) != header {
            info.notes.append("头部标识不是 00 FF FF FF FF FF FF 00，可能不是标准 EDID")
        }

        // 厂商 ID：2 字节大端，3 个 5bit 字母
        let mfg = (Int(b[8]) << 8) | Int(b[9])
        info.manufacturer = decodeMfg(mfg)
        info.productCode = Int(b[10]) | (Int(b[11]) << 8)
        let serialNum = UInt32(b[12]) | (UInt32(b[13]) << 8) | (UInt32(b[14]) << 16) | (UInt32(b[15]) << 24)
        info.serialText = serialNum == 0 ? "" : String(serialNum)
        info.week = Int(b[16])
        info.year = 1990 + Int(b[17])
        info.versionMajor = Int(b[18])
        info.versionMinor = Int(b[19])
        info.sizeCmW = Int(b[21])
        info.sizeCmH = Int(b[22])
        info.extCount = Int(b[126])

        // 校验和
        info.checksumsOK = checkSum(b, 0)

        // 基块描述符区（54..125，4 × 18 字节）
        for i in 0..<4 {
            let off = 54 + i * 18
            parseDescriptor(b, off, &info)
        }

        // 标准时序（38..53，8 × 2 字节）
        var s = 38
        while s <= 52 {
            let b1 = Int(b[s]), b2 = Int(b[s + 1])
            // b1 == 0 表示未使用；0x01 0x01 也是“未使用”占位
            if b1 != 0 && !(b1 == 1 && b2 == 1) {
                let h = (b1 + 31) * 8
                let ratio = b2 >> 6
                let v: Int
                switch ratio {
                case 0: v = h * 10 / 16
                case 1: v = h * 3 / 4
                case 2: v = h * 4 / 5
                default: v = h * 9 / 16
                }
                let refresh = Double((b2 & 0x3F) + 60)
                if h > 0 && v > 0 {
                    info.timings.append(EdidTiming(w: h, h: v, refresh: refresh,
                                                   source: "标准时序", interlaced: false))
                }
            }
            s += 2
        }

        // 扩展块
        var extOff = 128
        var extIndex = 1
        while extOff + 128 <= b.count && extIndex <= info.extCount {
            if checkSum(b, extOff) == false {
                info.checksumsOK = false
                info.notes.append("扩展块 #\(extIndex) 校验和错误")
            }
            let tag = b[extOff]
            if tag == 0x02 {
                parseCTA(b, extOff, &info)
            } else if tag == 0x70 {
                parseDisplayID(b, extOff, &info)
            } else if tag == 0x10 {
                info.notes.append("含 VTB 扩展块（旧式，已忽略）")
            } else {
                info.notes.append("含未解析扩展块 tag=0x\(String(format: "%02X", tag))")
            }
            extOff += 128
            extIndex += 1
        }

        if info.displayName.isEmpty {
            info.displayName = "（EDID 未写名称）"
        }
        return info
    }

    private static func decodeMfg(_ v: Int) -> String {
        let c1 = (v >> 10) & 0x1F
        let c2 = (v >> 5) & 0x1F
        let c3 = v & 0x1F
        var s = ""
        for c in [c1, c2, c3] where c >= 1 && c <= 26 {
            s.append(Character(UnicodeScalar(64 + c)!))
        }
        return s
    }

    private static func checkSum(_ b: [UInt8], _ off: Int) -> Bool {
        guard off + 128 <= b.count else { return false }
        var sum = 0
        for i in off..<(off + 128) { sum = (sum + Int(b[i])) & 0xFF }
        return sum == 0
    }

    /// 18 字节描述符：可能是 DTD，也可能是显示描述符（名称/序列号/范围）
    private static func parseDescriptor(_ b: [UInt8], _ off: Int, _ info: inout EdidInfo) {
        guard off + 18 <= b.count else { return }
        let clock = Int(b[off]) | (Int(b[off + 1]) << 8)
        if clock == 0 {
            // 显示描述符
            let tag = b[off + 3]
            switch tag {
            case 0xFC:
                var s = ""
                for i in 0..<13 {
                    let c = b[off + 5 + i]
                    if c == 0x0A || c == 0 { break }
                    if c >= 0x20 && c < 0x7F { s.append(Character(UnicodeScalar(c))) }
                }
                let trimmed = s.trimmingCharacters(in: .whitespaces)
                if !trimmed.isEmpty { info.displayName = trimmed }
            case 0xFF:
                var s = ""
                for i in 0..<13 {
                    let c = b[off + 5 + i]
                    if c == 0x0A || c == 0 { break }
                    if c >= 0x20 && c < 0x7F { s.append(Character(UnicodeScalar(c))) }
                }
                let trimmed = s.trimmingCharacters(in: .whitespaces)
                if !trimmed.isEmpty { info.serialText = trimmed }
            case 0xFD:
                // 范围描述符：maxV/maxH 的 2 位扩展在 byte4
                let minV = Int(b[off + 5])
                let maxVBase = Int(b[off + 6])
                let minH = Int(b[off + 7])
                let maxHBase = Int(b[off + 8])
                let b4 = Int(b[off + 4])
                // 扩展值为 3 时表示 255（规范：0b11 -> 255）
                let maxV = (b4 & 0x03) == 3 ? 255 : maxVBase
                let maxH = ((b4 >> 2) & 0x03) == 3 ? 255 : maxHBase
                // 最大像素时钟（单位 10 MHz）
                let maxClock = (Int(b[off + 9]) | (Int(b[off + 10]) << 8)) * 10
                let vTxt = (minV == maxV) ? "\(minV) Hz" : "\(minV)–\(maxV) Hz"
                let hTxt = (minH == maxH) ? "\(minH) kHz" : "\(minH)–\(maxH) kHz"
                var txt = "垂直范围 \(vTxt)，水平范围 \(hTxt)"
                if maxClock > 0 { txt += "，最大像素时钟 \(maxClock) MHz" }
                // 上下限相同时大概率是厂家填写不规范，提醒一下
                if minV == maxV || minH == maxH {
                    txt += "（上下限相同，EDID 原始数据如此）"
                }
                info.notes.append(txt)
            default:
                break
            }
            return
        }
        // DTD
        let pixClock = Double(clock) * 10000.0
        let hActive = Int(b[off + 2]) | ((Int(b[off + 4]) & 0xF0) << 4)
        let hBlank  = Int(b[off + 3]) | ((Int(b[off + 4]) & 0x0F) << 8)
        let vActive = Int(b[off + 5]) | ((Int(b[off + 7]) & 0xF0) << 4)
        let vBlank  = Int(b[off + 6]) | ((Int(b[off + 7]) & 0x0F) << 8)
        let hTotal = hActive + hBlank
        let vTotal = vActive + vBlank
        guard hActive > 0, vActive > 0, hTotal > 0, vTotal > 0 else { return }
        let refresh = pixClock / (Double(hTotal) * Double(vTotal))
        // 隔行标记：EDID 1.4 规定 flags 字节 bit7 (0x80) = 隔行。
        // 注意不是 bit4 —— bit4 属于同步信号极性/类型定义，与隔行无关。
        let flags = b[off + 17]
        let interlaced = (flags & 0x80) != 0
        let src = (off < 128) ? "基块DTD" : "CTA DTD"
        info.timings.append(EdidTiming(w: hActive, h: vActive,
                                       refresh: (refresh * 100).rounded() / 100,
                                       source: src, interlaced: interlaced))
    }

    /// CTA-861 扩展块
    private static func parseCTA(_ b: [UInt8], _ base: Int, _ info: inout EdidInfo) {
        guard base + 128 <= b.count else {
            info.notes.append("CTA 扩展块不完整，已跳过")
            return
        }
        let dtdOffset = Int(b[base + 2])
        let flags = b[base + 3]
        _ = flags  // bit5=YCbCr444 支持, bit4=YCbCr422 支持（本版不展示）

        // 数据块区：base+4 ..< base+dtdOffset
        var p = base + 4
        let dataEnd = base + min(dtdOffset, 127)
        while p < dataEnd {
            let header = b[p]
            let tag = Int(header >> 5)
            let len = Int(header & 0x1F)
            if len == 0 { p += 1; continue }
            let payload = p + 1
            guard payload + len <= base + 128 else { break }

            if tag == 2 {
                // Video Data Block：每个字节是一个 VIC（bit7 = native）
                for i in 0..<len {
                    let raw = Int(b[payload + i])
                    let vic = raw & 0x7F
                    if let (w, h, r, il) = kVicTable[vic] {
                        info.timings.append(EdidTiming(w: w, h: h, refresh: r,
                                                       source: "CTA VIC", interlaced: il))
                    }
                }
            } else if tag == 3 {
                // Vendor Specific：前 3 字节是 OUI（LSB 在前）
                if len >= 3 {
                    let oui = Int(b[payload]) | (Int(b[payload + 1]) << 8) | (Int(b[payload + 2]) << 16)
                    if oui == 0xC45DD8 {
                        info.notes.append("含 HDMI Forum VSDB（4K100/120 常见声明位置）")
                    } else if oui == 0x000C03 {
                        info.notes.append("含 HDMI 1.4 VSDB")
                    }
                }
            }
            p = payload + len
        }

        // DTD 区：base+dtdOffset ..< base+127
        // 数量按 (127 - dtdOffset) / 18 计算（127 是校验和字节，不含在内）
        if dtdOffset > 4 && dtdOffset < 127 {
            var off = base + dtdOffset
            let limit = base + 127
            while off + 18 <= limit {
                parseDescriptor(b, off, &info)
                off += 18
            }
        }
    }

    /// DisplayID 扩展块（tag 0x70）
    private static func parseDisplayID(_ b: [UInt8], _ base: Int, _ info: inout EdidInfo) {
        // 扩展块固定 128 字节，整块必须在数据内，否则后续下标访问会越界
        guard base + 128 <= b.count else {
            info.notes.append("DisplayID 扩展块不完整，已跳过")
            return
        }
        let ver = b[base + 1]
        info.notes.append("含 DisplayID 扩展块 v\(ver >> 4).\(ver & 0x0F)")

        // byte2 = 结构长度（不含 tag/version/length 三个头字节）
        let declared = Int(b[base + 2])
        var structEnd = base + 3 + declared
        if declared == 0 || structEnd > base + 128 { structEnd = base + 128 }

        var p = base + 5
        let end = structEnd
        while p + 3 <= end {
            let tag = b[p]
            let length = Int(b[p + 2])
            if length == 0 { break }          // 0 长度 = 结束标记
            let payload = p + 3
            guard payload + length <= base + 128 else { break }

            if tag == 0x03 {
                // Type I 详细时序：每条 20 字节
                var off = payload
                while off + 20 <= payload + length {
                    parseDisplayIDTypeI(b, off, &info)
                    off += 20
                }
            }
            p = payload + length
        }
    }

    private static func parseDisplayIDTypeI(_ b: [UInt8], _ off: Int, _ info: inout EdidInfo) {
        // 像素时钟：3 字节 LE，单位 10 kHz
        let clk = Int(b[off]) | (Int(b[off + 1]) << 8) | (Int(b[off + 2]) << 16)
        if clk == 0 { return }
        let pixClock = Double(clk) * 10000.0
        let hActive = (Int(b[off + 4]) | (Int(b[off + 5]) << 8)) + 1
        let hBlank  = (Int(b[off + 6]) | (Int(b[off + 7]) << 8)) + 1
        let vActive = (Int(b[off + 12]) | (Int(b[off + 13]) << 8)) + 1
        let vBlank  = (Int(b[off + 14]) | (Int(b[off + 15]) << 8)) + 1
        let hTotal = hActive + hBlank
        let vTotal = vActive + vBlank
        guard hActive > 0, vActive > 0, hTotal > 0, vTotal > 0 else { return }
        let refresh = pixClock / (Double(hTotal) * Double(vTotal))
        info.timings.append(EdidTiming(w: hActive, h: vActive,
                                       refresh: (refresh * 100).rounded() / 100,
                                       source: "DisplayID", interlaced: false))
    }
}

// ======================================================================
//  MARK: - 显示器 / 模式
// ======================================================================

struct DisplayItem {
    var displayID: CGDirectDisplayID
    var name: String
    var isMain: Bool
}

struct ModeItem {
    var mode: CGDisplayMode
    var w: Int          // 实际信号像素宽
    var h: Int          // 实际信号像素高
    var refresh: Double
    var logicalW: Int   // 逻辑（点）宽，用于识别 HiDPI
    var logicalH: Int
    var isHiDPI: Bool
}

/// IOKit 主端口常量。
/// 新 SDK 里叫 kIOMainPortDefault，老 SDK 只有 kIOMasterPortDefault。
/// 这里统一用 kIOMasterPortDefault —— 它在所有 SDK 中都有定义
/// （macOS 12 起被标记为 deprecated，但仅是警告，功能完全正常），
/// 用它能保证在任意版本的 Xcode 命令行工具上都能编过。
private let kIOMasterPortCompat: mach_port_t = kIOMasterPortDefault

enum DisplayManager {

    /// 当前所有活动显示器
    static func activeDisplays() -> [DisplayItem] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &ids, &count) == .success else { return [] }

        // 用 NSScreen 拿友好名称（10.15+），并按 displayID 对应
        var nameMap: [CGDirectDisplayID: String] = [:]
        for screen in NSScreen.screens {
            guard let num = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { continue }
            let did = CGDirectDisplayID(num.uint32Value)
            if #available(macOS 10.15, *) {
                nameMap[did] = screen.localizedName
            }
        }

        var out: [DisplayItem] = []
        let mainID = CGMainDisplayID()
        for (i, did) in ids.enumerated() {
            let name = nameMap[did] ?? "显示器 \(i + 1)"
            out.append(DisplayItem(displayID: did, name: name, isMain: did == mainID))
        }
        return out
    }

    /// 某台显示器的全部模式（去重、排序）
    static func modes(for displayID: CGDirectDisplayID) -> [ModeItem] {
        let opts = [kCGDisplayShowDuplicateLowResolutionModes as String: kCFBooleanTrue as Any] as CFDictionary
        guard let cfArr = CGDisplayCopyAllDisplayModes(displayID, opts) else { return [] }
        let arr = cfArr as NSArray

        var seen = Set<String>()
        var out: [ModeItem] = []
        for element in arr {
            guard let m = element as? CGDisplayMode else { continue }
            let w = m.pixelWidth
            let h = m.pixelHeight
            let r = m.refreshRate
            guard w > 0, h > 0 else { continue }
            let key = "\(w)x\(h)@\(String(format: "%.2f", r))"
            if seen.contains(key) { continue }
            seen.insert(key)
            let hidpi = m.pixelWidth != m.width || m.pixelHeight != m.height
            out.append(ModeItem(mode: m, w: w, h: h, refresh: r,
                                logicalW: m.width, logicalH: m.height, isHiDPI: hidpi))
        }
        out.sort { a, b in
            if a.w != b.w { return a.w < b.w }
            if a.h != b.h { return a.h < b.h }
            return a.refresh < b.refresh
        }
        return out
    }

    /// 当前模式
    static func currentMode(for displayID: CGDirectDisplayID) -> ModeItem? {
        guard let m = CGDisplayCopyDisplayMode(displayID) else { return nil }
        let hidpi = m.pixelWidth != m.width || m.pixelHeight != m.height
        return ModeItem(mode: m, w: m.pixelWidth, h: m.pixelHeight, refresh: m.refreshRate,
                        logicalW: m.width, logicalH: m.height, isHiDPI: hidpi)
    }

    enum SwitchResult {
        case ok
        case failed(CGError)
        case notApplied
    }

    /// 切换模式并回读确认
    static func apply(_ item: ModeItem, to displayID: CGDirectDisplayID) -> SwitchResult {
        var cfg: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&cfg) == .success else {
            return .failed(.failure)
        }
        guard let config = cfg else { return .failed(.failure) }
        let e1 = CGConfigureDisplayWithDisplayMode(config, displayID, item.mode, nil)
        if e1 != .success {
            CGCancelDisplayConfiguration(config)
            return .failed(e1)
        }
        let e2 = CGCompleteDisplayConfiguration(config, .permanently)
        if e2 != .success { return .failed(e2) }

        // 回读确认
        usleep(250_000)
        if let cur = currentMode(for: displayID) {
            if cur.w == item.w && cur.h == item.h
                && abs(cur.refresh - item.refresh) < 1.5 {
                return .ok
            }
            return .notApplied
        }
        return .ok
    }

    static func restore(_ item: ModeItem, to displayID: CGDirectDisplayID) -> SwitchResult {
        return apply(item, to: displayID)
    }

    /// 读取全部 IODisplayConnect 的 EDID
    ///
    /// 这里刻意不用 IODisplayCreateInfoDictionary —— 它属于 IOGraphicsLib，
    /// 部分 macOS SDK 不会随 `import IOKit` 一起暴露，会报 “cannot find in scope”。
    /// 改成直接读注册表属性，只用 IOKit 核心，兼容性最好。
    ///
    /// 同时取出 DisplayVendorID / DisplayProductID，用于和 CGDisplay 精确配对 ——
    /// 只靠枚举顺序在多显示器下会串屏。
    static func readAllEDIDs() -> [(name: String, vendor: Int, product: Int, data: Data)] {
        var out: [(String, Int, Int, Data)] = []
        var iter: io_iterator_t = 0
        let matching = IOServiceMatching("IODisplayConnect")
        guard IOServiceGetMatchingServices(kIOMasterPortCompat, matching, &iter) == KERN_SUCCESS else {
            return []
        }
        defer { IOObjectRelease(iter) }

        var svc = IOIteratorNext(iter)
        while svc != 0 {
            var nm = ""
            // 产品名：DisplayProductName 是个 CFDictionary，键一般是 en_US
            if let nameRef = IORegistryEntryCreateCFProperty(
                svc, "DisplayProductName" as CFString, kCFAllocatorDefault, 0) {
                let nameObj = nameRef.takeRetainedValue()
                if let dict = nameObj as? [String: Any] {
                    if let s = dict["en_US"] as? String {
                        nm = s
                    } else if let first = dict.values.first as? String {
                        nm = first
                    }
                }
            }
            // vendor / product ID（用于和 CGDisplay 配对）
            var vendorID = -1
            var productID = -1
            if let vRef = IORegistryEntryCreateCFProperty(
                svc, "DisplayVendorID" as CFString, kCFAllocatorDefault, 0) {
                if let n = vRef.takeRetainedValue() as? NSNumber { vendorID = n.intValue }
            }
            if let pRef = IORegistryEntryCreateCFProperty(
                svc, "DisplayProductID" as CFString, kCFAllocatorDefault, 0) {
                if let n = pRef.takeRetainedValue() as? NSNumber { productID = n.intValue }
            }
            // EDID 原始字节
            if let edidRef = IORegistryEntryCreateCFProperty(
                svc, "IODisplayEDID" as CFString, kCFAllocatorDefault, 0) {
                let edidObj = edidRef.takeRetainedValue()
                if let data = edidObj as? Data, data.count >= 128 {
                    out.append((nm, vendorID, productID, data))
                }
            }
            IOObjectRelease(svc)
            svc = IOIteratorNext(iter)
        }
        return out
    }

    /// 给某台显示器挑对应的 EDID
    ///
    /// 三层匹配，逐级降级：
    ///   1. vendor + product ID 完全一致 —— 最可靠，多屏也不会串
    ///   2. 显示器名称互相包含 —— 名称来自同一套系统接口，通常能对上
    ///   3. 按枚举顺序兜底 —— 只有前两层都失败才用，可能不准
    static func edidFor(display: DisplayItem, index: Int,
                        all: [(name: String, vendor: Int, product: Int, data: Data)]) -> Data? {
        if all.isEmpty { return nil }

        // 1. vendor + product
        let dv = Int(CGDisplayVendorNumber(display.displayID))
        let dp = Int(CGDisplayModelNumber(display.displayID))
        if dv != 0 || dp != 0 {
            for e in all where e.vendor == dv && e.product == dp {
                return e.data
            }
        }

        // 2. 名称
        let lower = display.name.lowercased()
        for e in all {
            let en = e.name.lowercased()
            if !en.isEmpty && (lower.contains(en) || en.contains(lower)) {
                return e.data
            }
        }

        // 3. 顺序兜底
        if index >= 0 && index < all.count { return all[index].data }
        return all.first?.data
    }
}

// ======================================================================
//  MARK: - 主界面
// ======================================================================

final class AppDelegate: NSObject, NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate {

    var window: NSWindow!

    // 控件
    var displayPopup: NSPopUpButton!
    var refreshButton: NSButton!
    var tableView: NSTableView!
    var scrollView: NSScrollView!
    var statusLabel: NSTextField!
    var infoLabel: NSTextField!
    var btnSwitch: NSButton!
    var btnRestore: NSButton!
    var btnReport: NSButton!

    // 自动循环控件
    var popInterval: NSPopUpButton!
    var popStrategy: NSPopUpButton!
    var btnLoopStart: NSButton!
    var btnLoopStop: NSButton!
    var btnSelectAll: NSButton!
    var btnClearAll: NSButton!
    var loopLabel: NSTextField!

    // 状态
    var displays: [DisplayItem] = []
    var allEdids: [(name: String, vendor: Int, product: Int, data: Data)] = []
    var edid: EdidInfo = EdidInfo()
    var modes: [ModeItem] = []
    var originalMode: ModeItem?
    var currentModeItem: ModeItem?
    /// 最近一次操作的结果消息（切换/恢复/导出）。由 updateStatus 拼在状态行最前面，
    /// 避免被汇总信息覆盖 —— 之前直接写 statusLabel 会被 updateStatus 冲掉。
    var lastMessage: String = ""

    // MARK: 自动循环状态

    /// 循环定时器。挂在 .common 模式上，拖动窗口 / 缩放时也不会停。
    var loopTimer: Timer?
    var loopRunning = false
    /// 循环开始前的模式，停止时用来恢复
    var loopOriginal: ModeItem?
    /// 顺序推进游标
    var loopCursor = 0
    /// 已完成的整遍数
    var loopPass = 0
    /// 本遍已处理个数
    var loopDoneInPass = 0
    /// 累计成功切换次数（只算真正切过去的）
    var loopSwitched = 0
    /// 累计失败次数
    var loopFailed = 0
    /// 乒乓方向
    var loopForward = true
    /// 随机策略下上一次的目标行，用于避免连续重复
    var loopLastTarget = -1
    /// 每个时序被成功切换的次数，键 = modeKey
    var switchCounts: [String: Int] = [:]
    /// 勾选参与循环的行号
    var checkedRows: Set<Int> = []

    /// 时序唯一键，用于统计切换次数
    private func modeKey(_ m: ModeItem) -> String {
        return "\(m.w)x\(m.h)@\(String(format: "%.2f", m.refresh))"
    }

    // MARK: 生命周期

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        buildWindow()
        reloadDisplays()
        // 窗口建好之后再激活 —— 在 run() 之前调 activate 时窗口还不存在，会失效
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }

    /// 退出前先把循环停掉并恢复原始时序，避免留下一个奇怪的分辨率。
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if loopRunning {
            stopLoop(restoreOriginal: true, reason: "⏹ 退出前已停止循环")
        }
        return .terminateNow
    }

    // MARK: 菜单（保证 Cmd+Q 可用）

    private func buildMenu() {
        let mainMenu = NSMenu()
        let appItem = NSMenuItem()
        appItem.title = kAppTitle
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appItem.submenu = appMenu
        let aboutItem = NSMenuItem(title: "关于 \(kAppTitle)",
                                   action: #selector(showAbout), keyEquivalent: "")
        aboutItem.target = self
        appMenu.addItem(aboutItem)
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: "退出", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        NSApp.mainMenu = mainMenu
    }

    @objc private func showAbout() {
        let a = NSAlert()
        a.messageText = kAppTitle
        a.informativeText = """
        枚举并切换显示器的时序（分辨率 × 刷新率），读取并解析 EDID。

        受 macOS 系统限制，本版不提供：
        · 颜色格式（RGB / YCbCr444 / 422 / 420）
        · 位深（8bit / 10bit）
        · HDR 细分状态
        """
        a.alertStyle = .informational
        a.runModal()
    }

    // MARK: 界面搭建

    private func buildWindow() {
        let W: CGFloat = 760
        let H: CGFloat = 560
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: W, height: H),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.title = kAppTitle
        window.center()
        window.minSize = NSSize(width: 760, height: 460)
        window.makeKeyAndOrderFront(nil)

        guard let cv = window.contentView else { return }

        // ---- 第一行：显示器 + 重新读取 ----
        let lblDisplay = NSTextField(labelWithString: "显示器:")
        lblDisplay.frame = NSRect(x: 16, y: H - 42, width: 56, height: 20)
        lblDisplay.autoresizingMask = [.minYMargin]
        cv.addSubview(lblDisplay)

        displayPopup = NSPopUpButton(frame: NSRect(x: 76, y: H - 48, width: 300, height: 28), pullsDown: false)
        displayPopup.target = self
        displayPopup.action = #selector(onDisplayChanged)
        displayPopup.autoresizingMask = [.minYMargin]
        cv.addSubview(displayPopup)

        refreshButton = NSButton(title: "重新读取 EDID", target: self, action: #selector(onRefresh))
        refreshButton.frame = NSRect(x: 386, y: H - 48, width: 142, height: 28)
        refreshButton.bezelStyle = .rounded
        refreshButton.autoresizingMask = [.minYMargin, .minXMargin]
        cv.addSubview(refreshButton)

        infoLabel = NSTextField(labelWithString: "")
        infoLabel.frame = NSRect(x: 536, y: H - 42, width: 208, height: 20)
        infoLabel.font = NSFont.systemFont(ofSize: 11)
        infoLabel.textColor = .secondaryLabelColor
        infoLabel.lineBreakMode = .byTruncatingTail
        infoLabel.autoresizingMask = [.minYMargin, .minXMargin]
        cv.addSubview(infoLabel)

        // ---- 表格 ----
        scrollView = NSScrollView(frame: NSRect(x: 16, y: 132, width: W - 32, height: H - 192))
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .bezelBorder
        scrollView.autoresizingMask = [.width, .height]

        tableView = NSTableView()
        tableView.dataSource = self
        tableView.delegate = self
        tableView.usesAlternatingRowBackgroundColors = true
        tableView.allowsMultipleSelection = false
        tableView.allowsEmptySelection = true
        tableView.rowHeight = 22
        tableView.target = self
        tableView.doubleAction = #selector(onDoubleClickRow)

        let cchk = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("check"))
        cchk.title = "选"
        cchk.width = 34
        cchk.minWidth = 34
        cchk.maxWidth = 34
        tableView.addTableColumn(cchk)

        let c0 = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("timing"))
        c0.title = "时序（分辨率×刷新率）"
        c0.width = 208
        c0.minWidth = 180
        tableView.addTableColumn(c0)

        let c1 = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("source"))
        c1.title = "EDID来源"
        c1.width = 82
        c1.minWidth = 70
        tableView.addTableColumn(c1)

        let c1b = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("count"))
        c1b.title = "切换"
        c1b.width = 52
        c1b.minWidth = 44
        tableView.addTableColumn(c1b)

        let c2 = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("note"))
        c2.title = "备注"
        c2.width = 316
        c2.minWidth = 160
        tableView.addTableColumn(c2)

        scrollView.documentView = tableView
        cv.addSubview(scrollView)

        // ---- 自动循环行 ----
        let lblLoop = NSTextField(labelWithString: "循环:")
        lblLoop.frame = NSRect(x: 16, y: 100, width: 40, height: 20)
        lblLoop.autoresizingMask = [.maxYMargin]
        cv.addSubview(lblLoop)

        popInterval = NSPopUpButton(frame: NSRect(x: 58, y: 96, width: 82, height: 26), pullsDown: false)
        popInterval.target = self
        popInterval.action = #selector(onLoopParamChanged)
        popInterval.autoresizingMask = [.maxYMargin]
        for sec in [3, 5, 7, 10, 15, 20, 30] {
            popInterval.addItem(withTitle: "\(sec) 秒")
        }
        popInterval.selectItem(at: 2)   // 默认 7 秒，与 Windows 版一致
        cv.addSubview(popInterval)

        popStrategy = NSPopUpButton(frame: NSRect(x: 146, y: 96, width: 96, height: 26), pullsDown: false)
        popStrategy.target = self
        popStrategy.action = #selector(onLoopParamChanged)
        popStrategy.autoresizingMask = [.maxYMargin]
        for t in ["顺序", "随机", "乒乓"] {
            popStrategy.addItem(withTitle: t)
        }
        popStrategy.selectItem(at: 0)
        cv.addSubview(popStrategy)

        btnLoopStart = NSButton(title: "开始循环", target: self, action: #selector(onLoopStart))
        btnLoopStart.frame = NSRect(x: 250, y: 95, width: 100, height: 28)
        btnLoopStart.bezelStyle = .rounded
        btnLoopStart.autoresizingMask = [.maxYMargin]
        cv.addSubview(btnLoopStart)

        btnLoopStop = NSButton(title: "停止并恢复", target: self, action: #selector(onLoopStop))
        btnLoopStop.frame = NSRect(x: 356, y: 95, width: 110, height: 28)
        btnLoopStop.bezelStyle = .rounded
        btnLoopStop.isEnabled = false
        btnLoopStop.autoresizingMask = [.maxYMargin]
        cv.addSubview(btnLoopStop)

        btnSelectAll = NSButton(title: "全选", target: self, action: #selector(onSelectAll))
        btnSelectAll.frame = NSRect(x: 472, y: 95, width: 56, height: 28)
        btnSelectAll.bezelStyle = .rounded
        btnSelectAll.autoresizingMask = [.maxYMargin]
        cv.addSubview(btnSelectAll)

        btnClearAll = NSButton(title: "清空", target: self, action: #selector(onClearAll))
        btnClearAll.frame = NSRect(x: 532, y: 95, width: 56, height: 28)
        btnClearAll.bezelStyle = .rounded
        btnClearAll.autoresizingMask = [.maxYMargin]
        cv.addSubview(btnClearAll)

        loopLabel = NSTextField(labelWithString: "未开始")
        loopLabel.frame = NSRect(x: 594, y: 100, width: 150, height: 20)
        loopLabel.font = NSFont.systemFont(ofSize: 11)
        loopLabel.textColor = .secondaryLabelColor
        loopLabel.lineBreakMode = .byTruncatingTail
        loopLabel.alignment = .right
        loopLabel.autoresizingMask = [.maxYMargin, .minXMargin]
        cv.addSubview(loopLabel)

        // ---- 状态行 ----
        statusLabel = NSTextField(labelWithString: "")
        statusLabel.frame = NSRect(x: 16, y: 66, width: W - 32, height: 18)
        statusLabel.font = NSFont.systemFont(ofSize: 11)
        statusLabel.textColor = .labelColor
        statusLabel.lineBreakMode = .byTruncatingMiddle
        statusLabel.autoresizingMask = [.width, .maxYMargin]
        cv.addSubview(statusLabel)

        // ---- 底部按钮 ----
        btnSwitch = NSButton(title: "切换到所选", target: self, action: #selector(onSwitchSelected))
        btnSwitch.frame = NSRect(x: 16, y: 18, width: 118, height: 30)
        btnSwitch.bezelStyle = .rounded
        btnSwitch.keyEquivalent = "\r"
        btnSwitch.autoresizingMask = [.maxYMargin]
        cv.addSubview(btnSwitch)

        btnRestore = NSButton(title: "恢复原始", target: self, action: #selector(onRestoreOriginal))
        btnRestore.frame = NSRect(x: 142, y: 18, width: 110, height: 30)
        btnRestore.bezelStyle = .rounded
        btnRestore.autoresizingMask = [.maxYMargin]
        cv.addSubview(btnRestore)

        btnReport = NSButton(title: "导出报告", target: self, action: #selector(onExportReport))
        btnReport.frame = NSRect(x: 260, y: 18, width: 110, height: 30)
        btnReport.bezelStyle = .rounded
        btnReport.autoresizingMask = [.maxYMargin]
        cv.addSubview(btnReport)

        // ESC = 停止循环（与 Windows 版一致）。
        // 用 local monitor 而不是重写 keyDown —— 表格/按钮抢焦点时也能收到。
        _ = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] ev in
            guard let self = self else { return ev }
            if ev.keyCode == 53 {   // 53 = Escape
                if self.loopRunning {
                    self.onLoopStop()
                    return nil       // 吞掉，不发出提示音
                }
            }
            return ev
        }

        let hint = NSTextField(labelWithString: "双击某行 = 切到该时序 · ESC = 停止循环")
        hint.frame = NSRect(x: 382, y: 24, width: 360, height: 18)
        hint.font = NSFont.systemFont(ofSize: 11)
        hint.textColor = .tertiaryLabelColor
        hint.alignment = .right
        hint.autoresizingMask = [.maxYMargin, .minXMargin]
        cv.addSubview(hint)
    }

    // MARK: 数据加载

    private func reloadDisplays() {
        displays = DisplayManager.activeDisplays()
        displayPopup.removeAllItems()
        for d in displays {
            displayPopup.addItem(withTitle: d.isMain ? "\(d.name)  [主屏]" : d.name)
        }
        if displays.isEmpty {
            statusLabel.stringValue = "没有检测到活动显示器。"
            return
        }
        displayPopup.selectItem(at: 0)
        allEdids = DisplayManager.readAllEDIDs()
        loadSelectedDisplay(captureOriginal: true)
    }

    private func selectedDisplay() -> DisplayItem? {
        let i = displayPopup.indexOfSelectedItem
        guard i >= 0 && i < displays.count else { return nil }
        return displays[i]
    }

    private func loadSelectedDisplay(captureOriginal: Bool) {
        guard let d = selectedDisplay() else { return }

        // 换显示器 / 重新读取后，行号全部失效，勾选必须清空，
        // 否则 checkedRows 里残留的旧下标会指到别的时序上。
        checkedRows.removeAll()
        switchCounts.removeAll()

        // EDID
        if let data = DisplayManager.edidFor(display: d, index: displayPopup.indexOfSelectedItem, all: allEdids) {
            edid = EdidParser.parse(data)
            infoLabel.stringValue = "EDID \(data.count) 字节"
        } else {
            edid = EdidInfo()
            infoLabel.stringValue = "EDID 未读取到"
        }

        // 模式
        modes = DisplayManager.modes(for: d.displayID)
        currentModeItem = DisplayManager.currentMode(for: d.displayID)
        if captureOriginal {
            originalMode = currentModeItem
        }
        tableView.reloadData()

        // 选中当前行
        if let cur = currentModeItem {
            if let idx = modes.firstIndex(where: {
                $0.w == cur.w && $0.h == cur.h && abs($0.refresh - cur.refresh) < 1.5
            }) {
                tableView.selectRowIndexes(IndexSet(integer: idx), byExtendingSelection: false)
                tableView.scrollRowToVisible(idx)
            }
        }
        updateStatus()
        updateButtons()
    }

    private func updateStatus() {
        guard let d = selectedDisplay(), let cur = currentModeItem else {
            statusLabel.stringValue = "—"
            return
        }
        let curText = String(format: "%d×%d @ %.0fHz", cur.w, cur.h, cur.refresh)
        var parts: [String] = []
        if !lastMessage.isEmpty { parts.append(lastMessage) }
        parts.append(d.name)
        parts.append("当前: \(curText)")
        parts.append("系统提供 \(modes.count) 个时序")
        if edid.hasData {
            let u = edid.uniqueTimings()
            parts.append("EDID 声明 \(u.count) 个")
            if !edid.checksumsOK { parts.append("⚠ 校验和有误") }
        }
        if let o = originalMode {
            parts.append(String(format: "原始: %d×%d@%.0f", o.w, o.h, o.refresh))
        }
        statusLabel.stringValue = parts.joined(separator: "  |  ")
    }

    private func updateButtons() {
        if loopRunning {
            btnSwitch.isEnabled = false
            btnRestore.isEnabled = false
            btnLoopStart.isEnabled = false
            btnLoopStop.isEnabled = true
            btnSelectAll.isEnabled = false
            btnClearAll.isEnabled = false
        } else {
            btnSwitch.isEnabled = tableView.selectedRow >= 0
            btnRestore.isEnabled = (originalMode != nil)
            btnLoopStart.isEnabled = true
            btnLoopStop.isEnabled = false
            btnSelectAll.isEnabled = true
            btnClearAll.isEnabled = true
        }
        btnReport.isEnabled = true
    }

    // MARK: 动作

    @objc private func onDisplayChanged() {
        lastMessage = ""
        loadSelectedDisplay(captureOriginal: true)
    }

    @objc private func onRefresh() {
        lastMessage = ""
        allEdids = DisplayManager.readAllEDIDs()
        loadSelectedDisplay(captureOriginal: false)
    }

    @objc private func onDoubleClickRow() {
        let row = tableView.clickedRow
        guard row >= 0 && row < modes.count else { return }
        applyMode(at: row)
    }

    @objc private func onSwitchSelected() {
        let row = tableView.selectedRow
        guard row >= 0 && row < modes.count else { return }
        applyMode(at: row)
    }

    private func applyMode(at row: Int) {
        guard let d = selectedDisplay() else { return }
        guard !loopRunning else {
            lastMessage = "⚠ 循环进行中，请先停止循环再手动切换"
            updateStatus()
            return
        }
        let item = modes[row]
        let result = DisplayManager.apply(item, to: d.displayID)
        switch result {
        case .ok:
            currentModeItem = DisplayManager.currentMode(for: d.displayID)
            switchCounts[modeKey(item), default: 0] += 1
            lastMessage = String(format: "✓ 已切换到 %d×%d @ %.0fHz", item.w, item.h, item.refresh)
        case .notApplied:
            currentModeItem = DisplayManager.currentMode(for: d.displayID)
            let cur = currentModeItem.map { String(format: "%d×%d @ %.0fHz", $0.w, $0.h, $0.refresh) } ?? "未知"
            lastMessage = "⚠ 切换未生效：目标 \(item.w)×\(item.h)@\(Int(item.refresh))Hz，实际 \(cur)"
        case .failed(let err):
            lastMessage = "✗ 切换失败（CGError = \(err.rawValue)）"
        }
        // 分辨率变小后窗口可能跑到屏幕外
        ensureWindowVisible()
        tableView.reloadData()
        updateStatus()
        updateButtons()
    }

    @objc private func onRestoreOriginal() {
        guard let d = selectedDisplay(), let o = originalMode else { return }
        let r = DisplayManager.restore(o, to: d.displayID)
        switch r {
        case .ok:
            lastMessage = String(format: "✓ 已恢复到 %d×%d @ %.0fHz", o.w, o.h, o.refresh)
        case .notApplied:
            lastMessage = "⚠ 恢复请求已发出，但回读不一致"
        case .failed(let e):
            lastMessage = "✗ 恢复失败（CGError = \(e.rawValue)）"
        }
        currentModeItem = DisplayManager.currentMode(for: d.displayID)
        ensureWindowVisible()
        tableView.reloadData()
        updateStatus()
        updateButtons()
    }

    /// 分辨率变小后，把窗口拉回可见区域
    private func ensureWindowVisible() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self = self, let w = self.window else { return }
            guard let screen = w.screen ?? NSScreen.main else { return }
            let vis = screen.visibleFrame
            var f = w.frame
            if f.maxX > vis.maxX { f.origin.x = vis.maxX - f.width }
            if f.minX < vis.minX { f.origin.x = vis.minX }
            if f.maxY > vis.maxY { f.origin.y = vis.maxY - f.height }
            if f.minY < vis.minY { f.origin.y = vis.minY }
            if f.width > vis.width { f.size.width = vis.width }
            if f.height > vis.height { f.size.height = vis.height }
            if f != w.frame { w.setFrame(f, display: true) }
        }
    }

    // MARK: 自动循环

    private var intervalSeconds: Double {
        let t = popInterval.titleOfSelectedItem ?? "7 秒"
        let n = t.replacingOccurrences(of: " 秒", with: "")
        return max(1.0, Double(n) ?? 7.0)
    }

    /// 0=顺序 1=随机 2=乒乓
    private var strategyIndex: Int {
        return max(0, popStrategy.indexOfSelectedItem)
    }

    @objc private func onLoopParamChanged() {
        if loopRunning {
            // 循环中改间隔 / 策略：重建定时器，立即生效
            scheduleLoopTimer()
        }
    }

    @objc private func onLoopStart() {
        guard !loopRunning else { return }
        guard selectedDisplay() != nil else {
            lastMessage = "✗ 没有可用的显示器"
            updateStatus()
            return
        }
        let checked = checkedModes()
        guard !checked.isEmpty else {
            lastMessage = "✗ 请先勾选要循环的时序（每行左侧的「选」列）"
            updateStatus()
            return
        }

        loopRunning = true
        loopOriginal = currentModeItem
        loopCursor = 0
        loopPass = 0
        loopDoneInPass = 0
        loopSwitched = 0
        loopFailed = 0
        loopForward = true
        loopLastTarget = -1
        // 注意：这里不清空 switchCounts —— 「切换」列是本次会话的累计次数，
        // 只在换显示器 / 重新读取 EDID 时归零（见 loadSelectedDisplay）。

        btnLoopStart.isEnabled = false
        btnLoopStop.isEnabled = true
        btnSwitch.isEnabled = false
        btnRestore.isEnabled = false
        displayPopup.isEnabled = false
        refreshButton.isEnabled = false
        popInterval.isEnabled = false
        popStrategy.isEnabled = false
        btnSelectAll.isEnabled = false
        btnClearAll.isEnabled = false
        // 注意：不禁用 tableView 本身 —— 循环中要能看清列表和高亮进度，
        // 只靠复选框 isEnabled = false 与 applyMode 里的 loopRunning 拦截。

        lastMessage = "▶ 开始循环（\(checked.count) 个时序 · 间隔 \(Int(intervalSeconds)) 秒）"
        updateStatus()
        updateLoopLabel()

        // 立刻走第一步，不用等一个间隔
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.loopTick()
        }
    }

    @objc private func onLoopStop() {
        stopLoop(restoreOriginal: true, reason: "⏹ 已停止循环")
    }

    /// 停止循环。restoreOriginal = true 时切回循环开始前的模式。
    private func stopLoop(restoreOriginal: Bool, reason: String) {
        guard loopRunning else { return }
        loopRunning = false
        loopTimer?.invalidate()
        loopTimer = nil

        btnLoopStart.isEnabled = true
        btnLoopStop.isEnabled = false
        displayPopup.isEnabled = true
        refreshButton.isEnabled = true
        popInterval.isEnabled = true
        popStrategy.isEnabled = true
        btnSelectAll.isEnabled = true
        btnClearAll.isEnabled = true

        var msg = reason
        if restoreOriginal, let d = selectedDisplay(), let o = loopOriginal {
            let r = DisplayManager.apply(o, to: d.displayID)
            currentModeItem = DisplayManager.currentMode(for: d.displayID)
            switch r {
            case .ok:
                msg += String(format: "，已恢复到 %d×%d @ %.0fHz", o.w, o.h, o.refresh)
            case .notApplied:
                msg += "，恢复请求已发出但回读不一致"
            case .failed(let e):
                msg += "，恢复失败（CGError = \(e.rawValue)）"
            }
            ensureWindowVisible()
        }
        loopOriginal = nil
        lastMessage = msg
        tableView.reloadData()
        updateStatus()
        updateButtons()
        updateLoopLabel()
    }

    private func scheduleLoopTimer() {
        loopTimer?.invalidate()
        let t = Timer(timeInterval: intervalSeconds, repeats: true) { [weak self] _ in
            self?.loopTick()
        }
        // .common 模式：拖动窗口 / 打开菜单时定时器不会停
        RunLoop.main.add(t, forMode: .common)
        loopTimer = t
    }

    /// 勾选的时序下标（升序）。没勾选时返回空。
    private func checkedModes() -> [Int] {
        return checkedRows.sorted().filter { $0 >= 0 && $0 < modes.count }
    }

    /// 走一步
    private func loopTick() {
        guard loopRunning else { return }
        guard let d = selectedDisplay() else {
            stopLoop(restoreOriginal: false, reason: "✗ 显示器已断开，循环终止")
            return
        }
        let pool = checkedModes()
        guard !pool.isEmpty else {
            stopLoop(restoreOriginal: true, reason: "✗ 没有可循环的时序，循环终止")
            return
        }

        // 选目标
        var target: Int
        switch strategyIndex {
        case 1:
            // 随机：避免连续两次切到同一个
            if pool.count == 1 {
                target = pool[0]
            } else {
                var pick = pool[Int.random(in: 0..<pool.count)]
                var guardCount = 0
                while pick == loopLastTarget && guardCount < 12 {
                    pick = pool[Int.random(in: 0..<pool.count)]
                    guardCount += 1
                }
                target = pick
            }
        case 2:
            // 乒乓：走到头就折返
            if loopCursor >= pool.count || loopCursor < 0 {
                loopCursor = 0
                loopForward = true
            }
            target = pool[loopCursor]
            if loopForward {
                loopCursor += 1
                if loopCursor >= pool.count {
                    loopCursor = pool.count - 1
                    loopForward = false
                }
            } else {
                loopCursor -= 1
                if loopCursor < 0 {
                    loopCursor = 0
                    loopForward = true
                }
            }
        default:
            // 顺序
            if loopCursor >= pool.count { loopCursor = 0 }
            target = pool[loopCursor]
            loopCursor += 1
        }

        // 执行切换
        let item = modes[target]
        let key = modeKey(item)
        loopLastTarget = target
        let isSame = currentModeItem.map {
            $0.w == item.w && $0.h == item.h && abs($0.refresh - item.refresh) < 1.5
        } ?? false

        if isSame {
            // 已经是这个模式，不算一次真切换（与 Windows 版一致）
            loopDoneInPass += 1
        } else {
            let r = DisplayManager.apply(item, to: d.displayID)
            currentModeItem = DisplayManager.currentMode(for: d.displayID)
            switch r {
            case .ok:
                loopSwitched += 1
                switchCounts[key, default: 0] += 1
                lastMessage = String(format: "▶ 已切到 %d×%d @ %.0fHz", item.w, item.h, item.refresh)
            case .notApplied:
                loopFailed += 1
                lastMessage = String(format: "⚠ %d×%d @ %.0fHz 未生效", item.w, item.h, item.refresh)
            case .failed(let e):
                loopFailed += 1
                lastMessage = String(format: "✗ %d×%d @ %.0fHz 失败（CGError = %d）",
                                     item.w, item.h, item.refresh, e.rawValue)
            }
            loopDoneInPass += 1
        }

        // 一遍走完 → 记一圈
        if loopDoneInPass >= pool.count {
            loopDoneInPass = 0
            loopPass += 1
            loopCursor = 0
            loopForward = true
        }

        ensureWindowVisible()
        tableView.reloadData()
        updateStatus()
        updateLoopLabel()

        // 第一次触发时挂上重复定时器
        if loopTimer == nil { scheduleLoopTimer() }
    }

    private func updateLoopLabel() {
        guard loopRunning else {
            if loopSwitched > 0 || loopFailed > 0 {
                loopLabel.stringValue = "已完成 \(loopPass) 轮 · 切换 \(loopSwitched) 次 · 失败 \(loopFailed) 次"
            } else {
                loopLabel.stringValue = "未开始"
            }
            return
        }
        let total = checkedModes().count
        loopLabel.stringValue = "第 \(loopPass + 1) 轮 · \(loopDoneInPass)/\(total) · 切换 \(loopSwitched) 次 · 失败 \(loopFailed) 次"
    }

    // MARK: 导出报告

    @objc private func onExportReport() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "edid_report.txt"
        panel.allowedFileTypes = ["txt"]   // 旧 API，仅产生 deprecation 警告，功能正常
        panel.beginSheetModal(for: window) { [weak self] resp in
            guard let self = self, resp == .OK, let url = panel.url else { return }
            let text = self.buildReport()
            do {
                try text.write(to: url, atomically: true, encoding: .utf8)
                self.lastMessage = "✓ 报告已导出：\(url.lastPathComponent)"
                self.updateStatus()
            } catch {
                self.lastMessage = "✗ 导出失败：\(error.localizedDescription)"
                self.updateStatus()
            }
        }
    }

    private func buildReport() -> String {
        var s = ""
        s += "自动切换显示器模式 · macOS v1.1.0  ·  EDID 报告\n"
        s += "生成时间: \(Date())\n"
        s += String(repeating: "=", count: 66) + "\n\n"

        if let d = selectedDisplay() {
            s += "显示器: \(d.name)\(d.isMain ? " [主屏]" : "")\n"
            s += "DisplayID: \(d.displayID)\n"
        }
        if let cur = currentModeItem {
            s += String(format: "当前时序: %d×%d @ %.2fHz\n", cur.w, cur.h, cur.refresh)
        }
        s += "\n"

        if !edid.hasData {
            s += "EDID: 未读取到（可能是虚拟显示器、转接器，或系统未暴露）\n"
        } else {
            s += "── EDID 基本信息 ──\n"
            s += "厂商: \(edid.manufacturer)   产品码: 0x\(String(format: "%04X", edid.productCode))\n"
            s += "名称: \(edid.displayName)\n"
            if !edid.serialText.isEmpty { s += "序列号: \(edid.serialText)\n" }
            s += "生产: \(edid.week == 0 ? "未指定周" : "第 \(edid.week) 周") / \(edid.year) 年\n"
            s += "EDID 版本: \(edid.versionMajor).\(edid.versionMinor)\n"
            if edid.sizeCmW > 0 && edid.sizeCmH > 0 {
                let diag = (Double(edid.sizeCmW * edid.sizeCmW + edid.sizeCmH * edid.sizeCmH)).squareRoot() / 2.54
                s += String(format: "屏幕尺寸: %d × %d cm（对角约 %.1f 英寸）\n",
                            edid.sizeCmW, edid.sizeCmH, diag)
            }
            s += "扩展块数: \(edid.extCount)\n"
            s += "校验和: \(edid.checksumsOK ? "全部正确" : "存在错误")\n"
            s += "原始数据: \(edid.raw.count) 字节\n\n"

            if !edid.notes.isEmpty {
                s += "── 备注 ──\n"
                for n in edid.notes { s += "  · \(n)\n" }
                s += "\n"
            }

            let uniq = edid.uniqueTimings()
            s += "── EDID 声明的时序（\(uniq.count) 个）──\n"
            for t in uniq.sorted(by: { a, b in
                if a.w != b.w { return a.w < b.w }
                if a.h != b.h { return a.h < b.h }
                return a.refresh < b.refresh
            }) {
                s += String(format: "  %5d×%-5d @ %6.2fHz%@   [%@]\n",
                            t.w, t.h, t.refresh, t.interlaced ? "i" : " ", t.source)
            }
            s += "\n"
        }

        s += "── 系统提供的时序（\(modes.count) 个）──\n"
        for m in modes {
            let mark = (currentModeItem.map { $0.w == m.w && $0.h == m.h && abs($0.refresh - m.refresh) < 1.5 } ?? false)
                ? "▶" : " "
            s += String(format: " %@ %5d×%-5d @ %6.2fHz%@\n",
                        mark, m.w, m.h, m.refresh, m.isHiDPI ? "  (HiDPI)" : "")
        }
        s += "\n"
        s += "说明: macOS 不提供颜色格式（RGB/YCbCr）与位深（8/10bit）的读取与设置接口，\n"
        s += "      因此本报告不含这两项内容。\n"
        return s
    }

    // MARK: NSTableViewDataSource / Delegate

    func numberOfRows(in tableView: NSTableView) -> Int {
        return modes.count
    }

    /// 每个单元格的文字（view-based 表格）
    private func textFor(column: String, row: Int) -> String {
        guard row >= 0 && row < modes.count else { return "" }
        let m = modes[row]
        let isCur = currentModeItem.map {
            $0.w == m.w && $0.h == m.h && abs($0.refresh - m.refresh) < 1.5
        } ?? false

        switch column {
        case "timing":
            let prefix = isCur ? "▶ " : "   "
            let r = m.refresh > 0 ? String(format: "%.0f", m.refresh) : "—"
            return "\(prefix)\(m.w)×\(m.h) @ \(r)Hz"
        case "source":
            if edid.hasData {
                let u = edid.uniqueTimings()
                if let t = u.first(where: {
                    $0.w == m.w && $0.h == m.h && abs($0.refresh - m.refresh) < 1.5
                }) {
                    return t.source
                }
                return "未声明"
            }
            return "—"
        case "count":
            let n = switchCounts[modeKey(m)] ?? 0
            return n > 0 ? "\(n)" : "—"
        case "note":
            var parts: [String] = []
            if m.isHiDPI { parts.append("HiDPI \(m.logicalW)×\(m.logicalH)") }
            if isCur { parts.append("当前生效") }
            return parts.joined(separator: " · ")
        default:
            return ""
        }
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard let col = tableColumn else { return nil }

        // 勾选列：用真实的 NSButton 复选框
        if col.identifier.rawValue == "check" {
            let ident = NSUserInterfaceItemIdentifier("cell_check")
            let cell: NSTableCellView
            if let reused = tableView.makeView(withIdentifier: ident, owner: self) as? NSTableCellView {
                cell = reused
            } else {
                cell = NSTableCellView()
                cell.identifier = ident
                let btn = NSButton(checkboxWithTitle: "", target: self, action: #selector(onToggleCheck(_:)))
                btn.translatesAutoresizingMaskIntoConstraints = false
                btn.setButtonType(.switch)
                cell.addSubview(btn)
                cell.imageView = nil
                NSLayoutConstraint.activate([
                    btn.centerXAnchor.constraint(equalTo: cell.centerXAnchor),
                    btn.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
                ])
                cell.textField = nil
                // 把 btn 存进 cell 的 identifier 之外的路径不方便，用 tag 标记行
                btn.tag = row
            }
            if let btn = cell.subviews.compactMap({ $0 as? NSButton }).first {
                btn.tag = row
                btn.state = checkedRows.contains(row) ? .on : .off
                btn.isEnabled = !loopRunning
            }
            return cell
        }

        let ident = NSUserInterfaceItemIdentifier("cell_" + col.identifier.rawValue)

        let cell: NSTableCellView
        if let reused = tableView.makeView(withIdentifier: ident, owner: self) as? NSTableCellView {
            cell = reused
        } else {
            cell = NSTableCellView()
            cell.identifier = ident
            let tf = NSTextField(labelWithString: "")
            tf.translatesAutoresizingMaskIntoConstraints = false
            tf.lineBreakMode = .byTruncatingTail
            tf.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)
            cell.addSubview(tf)
            cell.textField = tf
            NSLayoutConstraint.activate([
                tf.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 4),
                tf.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -4),
                tf.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
            ])
        }
        cell.textField?.stringValue = textFor(column: col.identifier.rawValue, row: row)
        return cell
    }

    /// 勾选框点击
    @objc private func onToggleCheck(_ sender: NSButton) {
        let row = sender.tag
        guard row >= 0 && row < modes.count else { return }
        if sender.state == .on {
            checkedRows.insert(row)
        } else {
            checkedRows.remove(row)
        }
        updateLoopLabel()
    }

    @objc private func onSelectAll() {
        checkedRows = Set(0..<modes.count)
        tableView.reloadData()
        updateLoopLabel()
    }

    @objc private func onClearAll() {
        checkedRows.removeAll()
        tableView.reloadData()
        updateLoopLabel()
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        updateButtons()
    }
}

// ======================================================================
//  MARK: - 入口
// ======================================================================

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
// 注意：不要在这里调 activate —— 此时窗口还没建，调用无效。
// 已在 applicationDidFinishLaunching 里建完窗口后再激活。
app.run()
