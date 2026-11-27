import Foundation

// Pelkkää logiikkaa ilman Applen HomeKit/SwiftUI-kirjastoja,
// jotta sen voi testata millä tahansa koneella.

/// Lampun ominaisuudet, joita sovellus säätää.
enum LampProperty: Equatable {
    case power, brightness, hue, saturation, colorTemperature
}

/// Yksi lampulle lähetettävä komento.
struct LampCommand: Equatable {
    let property: LampProperty
    let value: Double
}

/// Valmiit värit valikkoa varten.
/// kelvin != nil  -> valkoinen sävy (värilämpötila)
/// kelvin == nil  -> väri (hue 0–360, saturation 0–100)
struct ColorPreset: Identifiable, Hashable {
    let name: String
    let hue: Double
    let saturation: Double
    let kelvin: Int?

    var id: String { name }

    static let all: [ColorPreset] = [
        ColorPreset(name: "Lämmin valkoinen",    hue: 0,   saturation: 0,   kelvin: 2700),
        ColorPreset(name: "Neutraali valkoinen", hue: 0,   saturation: 0,   kelvin: 4000),
        ColorPreset(name: "Punainen",  hue: 0,   saturation: 100, kelvin: nil),
        ColorPreset(name: "Oranssi",   hue: 30,  saturation: 100, kelvin: nil),
        ColorPreset(name: "Keltainen", hue: 55,  saturation: 100, kelvin: nil),
        ColorPreset(name: "Vihreä",    hue: 120, saturation: 100, kelvin: nil),
        ColorPreset(name: "Turkoosi",  hue: 180, saturation: 100, kelvin: nil),
        ColorPreset(name: "Sininen",   hue: 230, saturation: 100, kelvin: nil),
        ColorPreset(name: "Violetti",  hue: 275, saturation: 100, kelvin: nil),
        ColorPreset(name: "Pinkki",    hue: 320, saturation: 80,  kelvin: nil),
    ]
}

enum LampLogic {
    /// Rajaa arvon välille [lo, hi]. Puuttuva raja jätetään huomiotta.
    static func clamp(_ value: Double, lo: Double?, hi: Double?) -> Double {
        var x = value
        if let lo { x = Swift.max(x, lo) }
        if let hi { x = Swift.min(x, hi) }
        return x
    }

    /// HomeKit ilmoittaa värilämpötilan mired-yksikkönä: 1 000 000 / kelvin.
    static func mired(fromKelvin kelvin: Int, lo: Double? = nil, hi: Double? = nil) -> Double {
        clamp((1_000_000.0 / Double(kelvin)).rounded(), lo: lo, hi: hi)
    }

    /// Liukusäätimen arvo -> kokonaisluku 1–100.
    static func brightnessPercent(_ value: Double) -> Double {
        clamp(value.rounded(), lo: 1, hi: 100)
    }

    /// RGB (0–1) -> HomeKitin sävy (0–360) ja kylläisyys (0–100).
    static func hueSaturation(red r: Double, green g: Double, blue b: Double) -> (hue: Double, saturation: Double) {
        let maxV = Swift.max(r, g, b)
        let minV = Swift.min(r, g, b)
        let delta = maxV - minV

        let saturation = maxV == 0 ? 0 : delta / maxV * 100

        var hue: Double = 0
        if delta > 0 {
            if maxV == r {
                hue = 60 * ((g - b) / delta).truncatingRemainder(dividingBy: 6)
            } else if maxV == g {
                hue = 60 * ((b - r) / delta + 2)
            } else {
                hue = 60 * ((r - g) / delta + 4)
            }
        }
        if hue < 0 { hue += 360 }
        return (hue, saturation)
    }

    /// Komennot, joilla valmis väri asetetaan.
    /// - isOn: onko lamppu jo päällä (jos ei, se sytytetään ensin)
    /// - supportsColorTemperature: tukeeko lamppu värilämpötilaa
    /// - miredRange: lampun ilmoittama mired-alue (jos tiedossa)
    static func commands(for preset: ColorPreset,
                         isOn: Bool,
                         supportsColorTemperature: Bool,
                         miredRange: (lo: Double?, hi: Double?) = (nil, nil)) -> [LampCommand] {
        var result: [LampCommand] = []
        if !isOn { result.append(LampCommand(property: .power, value: 1)) }

        if let kelvin = preset.kelvin {
            if supportsColorTemperature {
                let m = mired(fromKelvin: kelvin, lo: miredRange.lo, hi: miredRange.hi)
                result.append(LampCommand(property: .colorTemperature, value: m))
            } else {
                // Varalla: lähes valkoinen värisävy
                result.append(LampCommand(property: .hue, value: 30))
                result.append(LampCommand(property: .saturation, value: kelvin < 3500 ? 25 : 5))
            }
        } else {
            result.append(LampCommand(property: .hue, value: preset.hue))
            result.append(LampCommand(property: .saturation, value: preset.saturation))
        }
        return result
    }

    /// Komennot oman värin (RGB) asettamiseen.
    static func commands(forRed r: Double, green g: Double, blue b: Double, isOn: Bool) -> [LampCommand] {
        let hs = hueSaturation(red: r, green: g, blue: b)
        var result: [LampCommand] = []
        if !isOn { result.append(LampCommand(property: .power, value: 1)) }
        result.append(LampCommand(property: .hue, value: hs.hue.rounded()))
        result.append(LampCommand(property: .saturation, value: hs.saturation.rounded()))
        return result
    }

    /// Komennot kirkkauden asettamiseen (sytyttää lampun tarvittaessa).
    static func commands(forBrightness value: Double, isOn: Bool) -> [LampCommand] {
        var result: [LampCommand] = []
        if !isOn { result.append(LampCommand(property: .power, value: 1)) }
        result.append(LampCommand(property: .brightness, value: brightnessPercent(value)))
        return result
    }
}
