import XCTest
@testable import PallovaloLogic

final class LampLogicTests: XCTestCase {

    // MARK: Värilämpötila

    func testMiredConversion() {
        XCTAssertEqual(LampLogic.mired(fromKelvin: 2700), 370)
        XCTAssertEqual(LampLogic.mired(fromKelvin: 4000), 250)
    }

    func testMiredIsClampedToLampRange() {
        // Lamppu tukee esim. 250–454 mired -> 2000 K (500 mired) rajataan 454:ään
        XCTAssertEqual(LampLogic.mired(fromKelvin: 2000, lo: 250, hi: 454), 454)
        XCTAssertEqual(LampLogic.mired(fromKelvin: 6500, lo: 250, hi: 454), 250)
    }

    // MARK: Kirkkaus

    func testBrightnessIsRoundedAndClamped() {
        XCTAssertEqual(LampLogic.brightnessPercent(42.6), 43)
        XCTAssertEqual(LampLogic.brightnessPercent(0), 1)
        XCTAssertEqual(LampLogic.brightnessPercent(150), 100)
    }

    func testBrightnessTurnsLampOnWhenOff() {
        XCTAssertEqual(LampLogic.commands(forBrightness: 60, isOn: false), [
            LampCommand(property: .power, value: 1),
            LampCommand(property: .brightness, value: 60),
        ])
        XCTAssertEqual(LampLogic.commands(forBrightness: 60, isOn: true), [
            LampCommand(property: .brightness, value: 60),
        ])
    }

    // MARK: RGB -> sävy/kylläisyys

    func testPrimaryColors() {
        assertHS(LampLogic.hueSaturation(red: 1, green: 0, blue: 0), 0, 100)
        assertHS(LampLogic.hueSaturation(red: 0, green: 1, blue: 0), 120, 100)
        assertHS(LampLogic.hueSaturation(red: 0, green: 0, blue: 1), 240, 100)
    }

    func testMixedAndGreyColors() {
        assertHS(LampLogic.hueSaturation(red: 1, green: 0, blue: 1), 300, 100)   // magenta
        assertHS(LampLogic.hueSaturation(red: 1, green: 0.5, blue: 0), 30, 100)  // oranssi
        assertHS(LampLogic.hueSaturation(red: 1, green: 1, blue: 1), 0, 0)       // valkoinen
        assertHS(LampLogic.hueSaturation(red: 0, green: 0, blue: 0), 0, 0)       // musta
        assertHS(LampLogic.hueSaturation(red: 1, green: 0, blue: 0.5), 330, 100) // negatiivinen sävy käännetään
    }

    // MARK: Valmiit värit

    func testColorPresetSendsHueAndSaturation() {
        let blue = ColorPreset.all.first { $0.name == "Sininen" }!
        XCTAssertEqual(LampLogic.commands(for: blue, isOn: true, supportsColorTemperature: true), [
            LampCommand(property: .hue, value: 230),
            LampCommand(property: .saturation, value: 100),
        ])
    }

    func testWhitePresetUsesColorTemperature() {
        let warm = ColorPreset.all.first { $0.name == "Lämmin valkoinen" }!
        XCTAssertEqual(LampLogic.commands(for: warm, isOn: false, supportsColorTemperature: true), [
            LampCommand(property: .power, value: 1),
            LampCommand(property: .colorTemperature, value: 370),
        ])
    }

    func testWhitePresetFallsBackWithoutColorTemperature() {
        let warm = ColorPreset.all.first { $0.name == "Lämmin valkoinen" }!
        XCTAssertEqual(LampLogic.commands(for: warm, isOn: true, supportsColorTemperature: false), [
            LampCommand(property: .hue, value: 30),
            LampCommand(property: .saturation, value: 25),
        ])
    }

    func testAllPresetsAreValid() {
        XCTAssertEqual(ColorPreset.all.count, 10)
        XCTAssertEqual(Set(ColorPreset.all.map(\.name)).count, 10, "Nimet eivät saa toistua")
        for p in ColorPreset.all {
            XCTAssert((0...360).contains(p.hue), p.name)
            XCTAssert((0...100).contains(p.saturation), p.name)
            let cmds = LampLogic.commands(for: p, isOn: true, supportsColorTemperature: true)
            XCTAssertFalse(cmds.isEmpty, p.name)
        }
    }

    func testCustomColorCommands() {
        XCTAssertEqual(LampLogic.commands(forRed: 0, green: 0, blue: 1, isOn: false), [
            LampCommand(property: .power, value: 1),
            LampCommand(property: .hue, value: 240),
            LampCommand(property: .saturation, value: 100),
        ])
    }

    private func assertHS(_ hs: (hue: Double, saturation: Double), _ h: Double, _ s: Double,
                          file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(hs.hue, h, accuracy: 0.01, file: file, line: line)
        XCTAssertEqual(hs.saturation, s, accuracy: 0.01, file: file, line: line)
    }
}
