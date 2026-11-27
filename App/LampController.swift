import Foundation
import HomeKit
import SwiftUI
import UIKit

/// Hoitaa yhteyden Applen Koti-järjestelmään (HomeKit).
/// Lamppu pitää ensin lisätä Koti-appiin – sen jälkeen tämä sovellus näkee sen.
/// Varsinainen logiikka (mitä komentoja lähetetään) on tiedostossa LampLogic.swift.
@MainActor
final class LampController: NSObject, ObservableObject, HMHomeManagerDelegate {
    @Published var lights: [HMService] = []
    @Published var selectedID: UUID?
    @Published var isOn = false
    @Published var brightness: Double = 50
    @Published var currentColorName = "Valitse väri"
    @Published var status = "Haetaan valoja…"

    private let manager = HMHomeManager()

    override init() {
        super.init()
        manager.delegate = self
    }

    var selected: HMService? {
        lights.first { $0.uniqueIdentifier == selectedID }
    }

    // MARK: - Valojen haku

    nonisolated func homeManagerDidUpdateHomes(_ manager: HMHomeManager) {
        Task { @MainActor in self.reload() }
    }

    func reload() {
        lights = manager.homes
            .flatMap { $0.accessories }
            .flatMap { $0.services }
            .filter { $0.serviceType == HMServiceTypeLightbulb }

        if selected == nil { selectedID = lights.first?.uniqueIdentifier }

        status = lights.isEmpty
            ? "Valoja ei löytynyt. Lisää lamppu ensin Koti-appiin ja salli sovellukselle pääsy Koti-tietoihin."
            : ""

        Task { await readState() }
    }

    func readState() async {
        if let c = characteristic(.power) {
            try? await c.readValue()
            isOn = (c.value as? NSNumber)?.boolValue ?? false
        }
        if let c = characteristic(.brightness) {
            try? await c.readValue()
            brightness = (c.value as? NSNumber)?.doubleValue ?? 50
        }
    }

    // MARK: - Ohjaus

    func setPower(_ on: Bool) async {
        await send([LampCommand(property: .power, value: on ? 1 : 0)])
    }

    func setBrightness(_ value: Double) async {
        await send(LampLogic.commands(forBrightness: value, isOn: isOn))
    }

    func apply(_ preset: ColorPreset) async {
        currentColorName = preset.name
        let temp = characteristic(.colorTemperature)
        let cmds = LampLogic.commands(
            for: preset,
            isOn: isOn,
            supportsColorTemperature: temp != nil,
            miredRange: (temp?.metadata?.minimumValue?.doubleValue,
                         temp?.metadata?.maximumValue?.doubleValue))
        await send(cmds)
    }

    func applyCustom(_ color: Color) async {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        currentColorName = "Oma väri"
        await send(LampLogic.commands(forRed: Double(r), green: Double(g), blue: Double(b), isOn: isOn))
    }

    // MARK: - Lähetys HomeKitille

    private func send(_ commands: [LampCommand]) async {
        for cmd in commands {
            guard let c = characteristic(cmd.property) else { continue }
            do {
                try await c.writeValue(Self.homeKitValue(cmd))
                if cmd.property == .power { isOn = cmd.value != 0 }
                status = ""
            } catch {
                status = "Lamppu ei vastannut: \(error.localizedDescription)"
                return
            }
        }
    }

    /// HomeKit haluaa virralle Bool-arvon, kirkkaudelle ja värilämpötilalle kokonaisluvun
    /// ja sävylle/kylläisyydelle liukuluvun.
    private static func homeKitValue(_ cmd: LampCommand) -> Any {
        switch cmd.property {
        case .power: return cmd.value != 0
        case .brightness, .colorTemperature: return Int(cmd.value.rounded())
        case .hue, .saturation: return cmd.value
        }
    }

    private func characteristic(_ property: LampProperty) -> HMCharacteristic? {
        let type: String
        switch property {
        case .power: type = HMCharacteristicTypePowerState
        case .brightness: type = HMCharacteristicTypeBrightness
        case .hue: type = HMCharacteristicTypeHue
        case .saturation: type = HMCharacteristicTypeSaturation
        case .colorTemperature: type = HMCharacteristicTypeColorTemperature
        }
        return selected?.characteristics.first { $0.characteristicType == type }
    }
}
