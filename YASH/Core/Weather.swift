import SwiftUI
import CoreLocation

/// What the background should feel like. Picked from the real weather where you are, or from the season if
/// location is off or you're offline.
enum WeatherMood: String {
    case snow, rain, heat, calm, fireflies

    /// A sensible guess from the month alone (northern hemisphere), used until real weather arrives.
    static func seasonal(_ date: Date = Date()) -> WeatherMood {
        switch Calendar.current.component(.month, from: date) {
        case 11, 12, 1, 2: return .snow
        case 4, 5, 6: return .heat
        case 7, 8, 9: return .rain
        default: return .calm
        }
    }
}

/// Reads your rough location once, asks a free weather service (Open-Meteo) for the current conditions, and keeps the answer
/// for a while. Only coordinates rounded to about 10 km are sent, nothing else, and nothing is stored on a server.
@MainActor final class WeatherModel: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = WeatherModel()
    @Published var mood: WeatherMood
    private let manager = CLLocationManager()
    private let moodKey = "yash.weather.mood", stampKey = "yash.weather.stamp"

    override init() {
        let d = UserDefaults.standard
        if let raw = d.string(forKey: moodKey), let m = WeatherMood(rawValue: raw), Date().timeIntervalSince1970 - d.double(forKey: stampKey) < 3 * 3600 {
            mood = m
        } else { mood = .seasonal() }
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
    }

    func refresh() {
        #if DEBUG
        if let i = ProcessInfo.processInfo.arguments.firstIndex(of: "-debug-weather"), i + 1 < ProcessInfo.processInfo.arguments.count,
           let m = WeatherMood(rawValue: ProcessInfo.processInfo.arguments[i + 1]) { mood = m; return }
        #endif
        let d = UserDefaults.standard
        if Date().timeIntervalSince1970 - d.double(forKey: stampKey) < 1800 { return }
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways: manager.requestLocation()
        default: break
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        if m.authorizationStatus == .authorizedWhenInUse || m.authorizationStatus == .authorizedAlways { m.requestLocation() }
    }

    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let c = locations.last?.coordinate else { return }
        let lat = (c.latitude * 10).rounded() / 10, lon = (c.longitude * 10).rounded() / 10
        Task { await self.fetch(lat: lat, lon: lon) }
    }

    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError error: Error) {}

    private func fetch(lat: Double, lon: Double) async {
        guard let url = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)&current=temperature_2m,weather_code") else { return }
        struct Reply: Decodable { struct Cur: Decodable { let temperature_2m: Double; let weather_code: Int }; let current: Cur }
        guard let (data, _) = try? await URLSession.shared.data(from: url), let r = try? JSONDecoder().decode(Reply.self, from: data) else { return }
        let code = r.current.weather_code, temp = r.current.temperature_2m
        let m: WeatherMood
        if (51...67).contains(code) || (80...82).contains(code) || (95...99).contains(code) { m = .rain }
        else if (71...77).contains(code) || code == 85 || code == 86 || temp <= 20 { m = .snow }
        else if temp >= 33 { m = .heat }
        else { m = .calm }
        mood = m
        UserDefaults.standard.set(m.rawValue, forKey: moodKey)
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: stampKey)
    }
}

/// Very quiet, uneven particles behind everything: flakes in the cold, streaks in the rain, warm embers in the heat.
struct WeatherAmbience: View {
    @ObservedObject private var weather = WeatherModel.shared
    /// auto = follow the real weather; snow / rain / heat = always that; off = nothing. Set from the Yash long-press menu.
    @AppStorage("yash.ambience") private var setting = "auto"
    private var mood: WeatherMood {
        switch setting { case "off": return .calm; case "auto": return weather.mood; default: return WeatherMood(rawValue: setting) ?? .calm }
    }
    private struct P { var x, y, speed, size, sway, phase, alpha: Double }
    private static let parts: [P] = (0..<44).map { _ in
        P(x: .random(in: 0...1), y: .random(in: 0...1), speed: .random(in: 0.012...0.05), size: .random(in: 1.3...3.6),
          sway: .random(in: 0.4...1.6), phase: .random(in: 0...6.3), alpha: .random(in: 0.25...0.8))
    }

    private static let drops: [P] = (0..<46).map { _ in
        P(x: .random(in: 0...1), y: 0, speed: .random(in: 0.22...0.7), size: .random(in: 3...9),
          sway: .random(in: 0...6.3), phase: .random(in: 0...1), alpha: .random(in: 0.10...0.38))
    }
    private static let flies: [P] = (0..<26).map { _ in
        P(x: .random(in: 0.05...0.95), y: .random(in: 0.08...0.95), speed: .random(in: 0.01...0.05), size: .random(in: 5.5...9),
          sway: .random(in: 0.6...1.8), phase: .random(in: 0...6.3), alpha: 1)
    }

    var body: some View {
        if setting != "off" {
            TimelineView(.animation(minimumInterval: 1 / 30)) { tl in
                Canvas { ctx, size in
                    let t = tl.date.timeIntervalSinceReferenceDate
                    let mood = self.mood
                    if mood == .heat {
                        let g = Gradient(colors: [Color.orange.opacity(0), Color.orange.opacity(0.10)])
                        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(g, startPoint: CGPoint(x: 0, y: size.height * 0.5), endPoint: CGPoint(x: 0, y: size.height)))
                    }
                    // fireflies: soft warm lights that wander slowly and breathe. Only in the separate "fireflies" mode.
                    for f in (mood == .fireflies ? Self.flies : []) {
                        let x = (f.x + sin(t * f.sway * 0.11 + f.phase) * 0.07 + sin(t * f.sway * 0.05 + f.phase * 2) * 0.04) * size.width
                        let y = (f.y + cos(t * f.sway * 0.09 + f.phase) * 0.06 + sin(t * f.sway * 0.04 + f.phase * 3) * 0.03) * size.height
                        let b = pow(0.5 + 0.5 * sin(t * (0.45 + f.speed * 6) + f.phase), 2)          // slow breathing glow
                        let a = 0.15 + 0.85 * b
                        let r = f.size * 3.8
                        let g = Gradient(colors: [Color(red: 1, green: 0.93, blue: 0.5).opacity(0.55 * a), Color(red: 1, green: 0.8, blue: 0.3).opacity(0.14 * a), .clear])
                        ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                                 with: .radialGradient(g, center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r))
                        let c = f.size * 0.55
                        ctx.fill(Path(ellipseIn: CGRect(x: x - c, y: y - c, width: c * 2, height: c * 2)), with: .color(Color(red: 1, green: 0.97, blue: 0.75).opacity(0.35 + 0.65 * a)))
                    }
                    if mood == .rain {
                        // natural rain: every drop has its own place, speed, length and brightness, so nothing lines up
                        for d in Self.drops {
                            let ph = (t * d.speed + d.phase).truncatingRemainder(dividingBy: 1)
                            let len = d.size * size.height * 0.012, slant = len * 0.18
                            let x0 = d.x * size.width + sin(t * 0.3 + d.sway) * 6
                            let y = (ph * 1.25 - 0.15) * size.height
                            var s = Path(); s.move(to: CGPoint(x: x0, y: y)); s.addLine(to: CGPoint(x: x0 - slant, y: y + len))
                            ctx.stroke(s, with: .color(.white.opacity(d.alpha)), style: StrokeStyle(lineWidth: 0.8 + d.size * 0.12, lineCap: .round))
                        }
                    }
                    for p in Self.parts {
                        switch mood {
                        case .snow:
                            let y = ((p.y + t * p.speed * 0.6).truncatingRemainder(dividingBy: 1.1)) - 0.05
                            let x = p.x + sin(t * p.sway * 0.5 + p.phase) * 0.03
                            let d = p.size * 1.9
                            ctx.fill(Path(ellipseIn: CGRect(x: x * size.width, y: y * size.height, width: d, height: d)), with: .color(.white.opacity(p.alpha * 0.55)))
                        case .rain: break
                        case .heat:
                            let y = 1.05 - ((p.y + t * p.speed * 0.7).truncatingRemainder(dividingBy: 1.1))
                            let x = p.x + sin(t * p.sway + p.phase) * 0.025
                            let flick = 0.6 + 0.4 * sin(t * 3 + p.phase)
                            ctx.fill(Path(ellipseIn: CGRect(x: x * size.width, y: y * size.height, width: p.size * 1.4, height: p.size * 1.4)), with: .color(Color(red: 1, green: 0.78, blue: 0.45).opacity(p.alpha * 0.5 * flick)))
                        case .calm, .fireflies: break
                        }
                    }
                }
            }
            .allowsHitTesting(false).ignoresSafeArea()
            .transition(.opacity)
        }
    }
}
