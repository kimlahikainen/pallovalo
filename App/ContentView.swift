import SwiftUI

struct ContentView: View {
    @EnvironmentObject var lamp: LampController
    @State private var customColor = Color.white
    @State private var brightnessTask: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            Form {
                if lamp.lights.count > 1 {
                    Section {
                        Picker("Lamppu", selection: $lamp.selectedID) {
                            ForEach(lamp.lights, id: \.uniqueIdentifier) { light in
                                Text(light.accessory?.name ?? light.name)
                                    .tag(Optional(light.uniqueIdentifier))
                            }
                        }
                    }
                }

                Section {
                    Toggle("Valo päällä", isOn: Binding(
                        get: { lamp.isOn },
                        set: { on in Task { await lamp.setPower(on) } }
                    ))
                }

                Section("Väri") {
                    Menu {
                        ForEach(ColorPreset.all) { preset in
                            Button {
                                Task { await lamp.apply(preset) }
                            } label: {
                                Label(preset.name, systemImage: "circle.fill")
                            }
                        }
                    } label: {
                        HStack {
                            Text(lamp.currentColorName)
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down")
                                .foregroundStyle(.secondary)
                        }
                    }

                    ColorPicker("Oma väri", selection: Binding(
                        get: { customColor },
                        set: { color in
                            customColor = color
                            Task { await lamp.applyCustom(color) }
                        }
                    ), supportsOpacity: false)
                }

                Section("Kirkkaus: \(Int(lamp.brightness)) %") {
                    HStack {
                        Image(systemName: "sun.min")
                        Slider(value: Binding(
                            get: { lamp.brightness },
                            set: { value in
                                lamp.brightness = value
                                sendBrightness(value)
                            }
                        ), in: 1...100, step: 1)
                        Image(systemName: "sun.max.fill")
                    }
                }

                if !lamp.status.isEmpty {
                    Section {
                        Text(lamp.status)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Pallovalo")
            .toolbar {
                Button {
                    lamp.reload()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
            }
            .task(id: lamp.selectedID) {
                await lamp.readState()
            }
        }
    }

    /// Lähettää kirkkauden pienellä viiveellä, ettei lamppua tukahduteta
    /// kymmenillä komennoilla, kun liukusäädintä vedetään.
    private func sendBrightness(_ value: Double) {
        brightnessTask?.cancel()
        brightnessTask = Task {
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            await lamp.setBrightness(value)
        }
    }
}
