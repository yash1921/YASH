import SwiftUI

/// The colour and background picker that opens when you press and hold the Yash logo (home and first screen).
struct ColorMenuOverlay: View {
    @Binding var showColors: Bool
    @AppStorage("yash.endOfDay") private var endOfDay = true
    var centered = false          // on the first screen: drops below the centred logo with a small arrow
    @AppStorage("yash.ambience") private var ambience = "auto"
    @Environment(\.modelContext) private var context
    @State private var confirmReset = false
    @State private var canUndo = DataReset.hasBackup
    @State private var resetFailed = false
    private var divider: some View { Rectangle().fill(.white.opacity(0.14)).frame(height: 0.5) }     // full width, edge to edge
    var body: some View {
        if showColors {
            ZStack(alignment: centered ? .top : .topLeading) {
                Color.clear.contentShape(Rectangle()).ignoresSafeArea().onTapGesture { withAnimation(.snappy) { showColors = false } }
                // same look as the + menu: deep translucent panel, left-aligned rows, full-width hairlines
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 14) {
                        ForEach(Array(Palettes.all.enumerated()), id: \.offset) { i, pal in
                            Button {
                                Haptic.done()
                                withAnimation(.easeInOut(duration: 0.3)) { Palettes.set(i); showColors = false }
                            } label: {
                                Circle().fill(Color(hex: pal.base)).frame(width: 30, height: 30)
                                    .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 0.8))
                                    .overlay { if i == Palettes.index { Image(systemName: "checkmark").font(.system(size: 13, weight: .heavy)).foregroundStyle(.white) } }
                                    .overlay(Circle().stroke(.white, lineWidth: i == Palettes.index ? 2 : 0).padding(-4))
                                    .frame(height: 40).contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityLabel(pal.name)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 20).padding(.vertical, 8).padding(.leading, 0)
                    divider
                    HStack(spacing: 12) {
                        ForEach([("auto", "Automatic", "sparkles"), ("snow", "Snow", "snowflake"), ("rain", "Rain", "cloud.rain.fill"), ("heat", "Heat", "sun.max.fill"), ("fireflies", "Fireflies", "moon.stars.fill"), ("off", "Off", "nosign")], id: \.0) { key, label, icon in
                            let on = ambience == key
                            Button { Haptic.tap(); withAnimation(.easeInOut(duration: 0.4)) { ambience = key } } label: {
                                Image(systemName: icon).font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(on ? Theme.red : .white.opacity(0.8))
                                    .frame(width: 38, height: 38)
                                    .background(on ? Color.white : Color.white.opacity(0.0), in: Circle())
                            }.buttonStyle(.plain).accessibilityLabel("\(label) background")
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 20).padding(.vertical, 8)
                    divider
                    HStack(spacing: 12) {
                        Image(systemName: "bell.badge").font(.system(size: 15, weight: .medium)).foregroundStyle(.white.opacity(0.75)).frame(width: 20)
                        Text("Evening check (9:30 pm)").font(Theme.font(17, .medium)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
                        Spacer(minLength: 0)
                        Toggle("", isOn: $endOfDay).labelsHidden().tint(Color(hex: 0xFFD84D))
                            .onChange(of: endOfDay) { _, _ in Reminders.refresh(context) }
                    }
                    .padding(.horizontal, 20).frame(height: 54)
                    divider
                    Button {
                        Haptic.tap(); showColors = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { NotificationCenter.default.post(name: .yashOpenEyes, object: nil) }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "eye").font(.system(size: 15, weight: .medium)).foregroundStyle(.white.opacity(0.75)).frame(width: 20)
                            Text("Eye exercises").font(Theme.font(17, .medium)).foregroundStyle(.white)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 20).frame(height: 54).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }.buttonStyle(MenuPressStyle())
                    divider
                    // start the whole app from scratch; the last reset can always be undone
                    Button {
                        Haptic.tap()
                        if canUndo {
                            do { try DataReset.undo(context); withAnimation(.snappy) { canUndo = DataReset.hasBackup } } catch { resetFailed = true }
                        } else { confirmReset = true }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: canUndo ? "arrow.uturn.backward" : "arrow.counterclockwise").font(.system(size: 15, weight: .medium)).foregroundStyle(.white.opacity(0.75)).frame(width: 20)
                            Text(canUndo ? "Undo reset" : "Reset everything").font(Theme.font(17, .medium)).foregroundStyle(.white)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 20).frame(height: 54).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }.buttonStyle(MenuPressStyle())
                    .confirmationDialog("Erase all habits, tasks, roadmaps, saved links and the morning ritual, and start from scratch?", isPresented: $confirmReset, titleVisibility: .visible) {
                        Button("Reset everything", role: .destructive) {
                            do { try DataReset.resetAll(context); withAnimation(.snappy) { canUndo = DataReset.hasBackup } } catch { resetFailed = true }
                        }
                        Button("Cancel", role: .cancel) {}
                    } message: { Text("Your streak starts again from zero. You can undo this right after, from this same menu.") }
                    .alert("Couldn't do that", isPresented: $resetFailed) { Button("OK", role: .cancel) {} } message: { Text("Nothing was changed.") }
                }
                .frame(width: 336)
                .background(Theme.deep.opacity(0.88), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.16), lineWidth: 0.8))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .shadow(color: .black.opacity(0.25), radius: 18, y: 8)
                .overlay(alignment: centered ? .top : .topLeading) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous).fill(Theme.deep).frame(width: 18, height: 18)
                        .rotationEffect(.degrees(45)).offset(x: centered ? 0 : 52, y: -7)
                }
                .padding(.leading, centered ? 0 : 12).padding(.top, centered ? 92 : 66)
                .transition(.scale(scale: 0.85, anchor: centered ? .top : .topLeading).combined(with: .opacity))
            }
        }
    }
}

private struct MenuPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.background(Color.white.opacity(configuration.isPressed ? 0.14 : 0))
    }
}

extension Notification.Name { static let yashOpenEyes = Notification.Name("yash.openEyes") }
