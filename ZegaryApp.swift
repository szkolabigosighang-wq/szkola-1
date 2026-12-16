import SwiftUI
import Combine

@main
struct ZegaryApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

func formatTime(_ interval: TimeInterval, showCentiseconds: Bool = false) -> String {
    let total = max(0, interval)
    let h = Int(total) / 3600
    let m = (Int(total) % 3600) / 60
    let s = Int(total) % 60
    let cs = Int((total - floor(total)) * 100)
    if h > 0 {
        return showCentiseconds
            ? String(format: "%d:%02d:%02d.%02d", h, m, s, cs)
            : String(format: "%d:%02d:%02d", h, m, s)
    }
    return showCentiseconds
        ? String(format: "%02d:%02d.%02d", m, s, cs)
        : String(format: "%02d:%02d", m, s)
}

struct ContentView: View {
    var body: some View {
        TabView {
            NavigationStack { StopwatchView() }
                .tabItem { Label("Stoper", systemImage: "stopwatch") }
            NavigationStack { CountdownTimerView() }
                .tabItem { Label("Minutnik", systemImage: "timer") }
            NavigationStack { WorldClockView() }
                .tabItem { Label("Zegary świata", systemImage: "globe") }
            NavigationStack { WeatherView() }
                .tabItem { Label("Pogoda", systemImage: "cloud.sun") }
        }
    }
}

final class StopwatchModel: ObservableObject {
    @Published private(set) var running = false
    @Published private(set) var elapsed: TimeInterval = 0
    @Published private(set) var laps: [TimeInterval] = []

    private var startedAt: Date?
    private var accumulated: TimeInterval = 0
    private var cancellable: AnyCancellable?

    private var currentElapsed: TimeInterval {
        accumulated + (running ? Date().timeIntervalSince(startedAt ?? Date()) : 0)
    }

    func toggle() {
        if running {
            accumulated += Date().timeIntervalSince(startedAt ?? Date())
            startedAt = nil
            running = false
            cancellable?.cancel()
            cancellable = nil
        } else {
            startedAt = Date()
            running = true
            cancellable = Timer.publish(every: 0.02, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in
                    guard let self else { return }
                    self.elapsed = self.currentElapsed
                }
        }
    }

    func recordLap() {
        guard running else { return }
        laps.insert(currentElapsed, at: 0)
    }

    func reset() {
        cancellable?.cancel()
        cancellable = nil
        startedAt = nil
        accumulated = 0
        running = false
        elapsed = 0
        laps = []
    }
}

struct StopwatchView: View {
    @StateObject private var model = StopwatchModel()

    var body: some View {
        VStack(spacing: 24) {
            Text(formatTime(model.elapsed, showCentiseconds: true))
                .font(.system(size: 56, weight: .semibold, design: .monospaced))
                .minimumScaleFactor(0.5)
                .padding(.top, 32)

            HStack(spacing: 20) {
                Button {
                    if model.running {
                        model.recordLap()
                    } else {
                        model.reset()
                    }
                } label: {
                    Text(model.running ? "Międzyczas" : "Reset")
                        .frame(width: 110, height: 44)
                }
                .buttonStyle(.bordered)
                .tint(.orange)
                .disabled(!model.running && model.elapsed == 0)

                Button {
                    model.toggle()
                } label: {
                    Text(model.running ? "Stop" : "Start")
                        .font(.title3.bold())
                        .frame(width: 110, height: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(model.running ? .red : .green)
            }

            List {
                ForEach(Array(model.laps.enumerated()), id: \.offset) { index, lap in
                    HStack {
                        Text("Międzyczas \(model.laps.count - index)")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(formatTime(lap, showCentiseconds: true))
                            .font(.body.monospacedDigit())
                    }
                }
            }
            .listStyle(.plain)
            .frame(maxWidth: 480)
        }
        .navigationTitle("Stoper")
    }
}

final class CountdownTimerModel: ObservableObject {
    @Published var minutes = 5
    @Published var seconds = 0
    @Published private(set) var running = false
    @Published private(set) var remaining: TimeInterval = 0
    @Published private(set) var total: TimeInterval = 0
    @Published private(set) var finished = false

    private var endDate: Date?
    private var cancellable: AnyCancellable?

    var progress: Double {
        total > 0 ? remaining / total : 0
    }

    func start() {
        let interval = TimeInterval(minutes * 60 + seconds)
        guard interval > 0 else { return }
        total = interval
        remaining = interval
        endDate = Date().addingTimeInterval(interval)
        running = true
        finished = false
        cancellable = Timer.publish(every: 0.05, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self, let endDate = self.endDate else { return }
                let left = endDate.timeIntervalSinceNow
                if left <= 0 {
                    self.remaining = 0
                    self.running = false
                    self.finished = true
                    self.cancellable?.cancel()
                    self.cancellable = nil
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                } else {
                    self.remaining = left
                }
            }
    }

    func cancel() {
        cancellable?.cancel()
        cancellable = nil
        endDate = nil
        running = false
        finished = false
        remaining = 0
        total = 0
    }

    func dismissFinish() {
        finished = false
        remaining = 0
        total = 0
    }
}

struct CountdownTimerView: View {
    @StateObject private var model = CountdownTimerModel()

    var body: some View {
        VStack(spacing: 32) {
            ZStack {
                Circle()
                    .stroke(Color.secondary.opacity(0.2), lineWidth: 12)
                Circle()
                    .trim(from: 0, to: model.progress)
                    .stroke(Color.blue, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.05), value: model.progress)
                if model.running {
                    Text(formatTime(model.remaining))
                        .font(.system(size: 48, weight: .semibold, design: .monospaced))
                        .minimumScaleFactor(0.5)
                } else {
                    Text(formatTime(TimeInterval(model.minutes * 60 + model.seconds)))
                        .font(.system(size: 48, weight: .semibold, design: .monospaced))
                        .minimumScaleFactor(0.5)
                }
            }
            .frame(width: 240, height: 240)
            .padding(.top, 24)

            if model.running {
                Button("Anuluj") {
                    model.cancel()
                }
                .buttonStyle(.bordered)
                .tint(.red)
            } else {
                HStack(spacing: 16) {
                    Picker("Minuty", selection: $model.minutes) {
                        ForEach(0..<60, id: \.self) { Text("\($0) min").tag($0) }
                    }
                    .pickerStyle(.wheel)
                    .frame(maxWidth: 120)

                    Picker("Sekundy", selection: $model.seconds) {
                        ForEach(0..<60, id: \.self) { Text("\($0) s").tag($0) }
                    }
                    .pickerStyle(.wheel)
                    .frame(maxWidth: 120)
                }
                .frame(height: 140)

                Button {
                    model.start()
                } label: {
                    Text("Start")
                        .font(.title3.bold())
                        .frame(width: 140, height: 44)
                }
                .buttonStyle(.borderedProminent)
                .disabled(model.minutes == 0 && model.seconds == 0)
            }
        }
        .navigationTitle("Minutnik")
        .alert("Czas minął!", isPresented: Binding(
            get: { model.finished },
            set: { _ in model.dismissFinish() }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Minutnik zakończył odliczanie.")
        }
    }
}

struct WorldClockCity: Identifiable {
    let id = UUID()
    let name: String
    let timeZoneIdentifier: String

    var timeZone: TimeZone {
        TimeZone(identifier: timeZoneIdentifier) ?? .current
    }
}

struct WorldClockView: View {
    static let cities: [WorldClockCity] = [
        WorldClockCity(name: "Warszawa", timeZoneIdentifier: "Europe/Warsaw"),
        WorldClockCity(name: "Londyn", timeZoneIdentifier: "Europe/London"),
        WorldClockCity(name: "Nowy Jork", timeZoneIdentifier: "America/New_York"),
        WorldClockCity(name: "Los Angeles", timeZoneIdentifier: "America/Los_Angeles"),
        WorldClockCity(name: "Tokio", timeZoneIdentifier: "Asia/Tokyo"),
        WorldClockCity(name: "Sydney", timeZoneIdentifier: "Australia/Sydney")
    ]

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            List {
                Section("Czas lokalny") {
                    cityRow(name: "Tutaj", date: context.date, timeZone: .current)
                }
                Section("Świat") {
                    ForEach(Self.cities) { city in
                        cityRow(name: city.name, date: context.date, timeZone: city.timeZone)
                    }
                }
            }
            .listStyle(.insetGrouped)
        }
        .navigationTitle("Zegary świata")
    }

    private func cityRow(name: String, date: Date, timeZone: TimeZone) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.headline)
                Text(timeZoneOffsetLabel(timeZone, at: date))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(date.formatted(.dateTime.hour().minute().second().timeZone(timeZone)))
                .font(.title3.monospacedDigit())
        }
    }

    private func timeZoneOffsetLabel(_ timeZone: TimeZone, at date: Date) -> String {
        let seconds = timeZone.secondsFromGMT(for: date)
        let hours = seconds / 3600
        let minutes = abs(seconds % 3600) / 60
        return String(format: "UTC%+02d:%02d", hours, minutes)
    }
}

struct WeatherCity: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let latitude: Double
    let longitude: Double
}

struct WeatherResponse: Decodable {
    struct Current: Decodable {
        let temperature_2m: Double
        let relative_humidity_2m: Int
        let weather_code: Int
        let wind_speed_10m: Double
    }
    let current: Current
}

struct WeatherView: View {
    static let cities: [WeatherCity] = [
        WeatherCity(name: "Warszawa", latitude: 52.23, longitude: 21.01),
        WeatherCity(name: "Kraków", latitude: 50.06, longitude: 19.94),
        WeatherCity(name: "Gdańsk", latitude: 54.35, longitude: 18.65),
        WeatherCity(name: "Londyn", latitude: 51.51, longitude: -0.13),
        WeatherCity(name: "Nowy Jork", latitude: 40.71, longitude: -74.01),
        WeatherCity(name: "Tokio", latitude: 35.68, longitude: 139.69)
    ]

    @State private var selectedCity = WeatherView.cities[0]
    @State private var weather: WeatherResponse?
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 24) {
            Picker("Miasto", selection: $selectedCity) {
                ForEach(Self.cities) { city in
                    Text(city.name).tag(city)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            if isLoading {
                ProgressView("Ładowanie pogody…")
            } else if let errorMessage {
                ContentUnavailableView("Błąd", systemImage: "wifi.exclamationmark", description: Text(errorMessage))
            } else if let weather {
                weatherCard(weather.current)
            } else {
                ContentUnavailableView("Brak danych", systemImage: "cloud")
            }
        }
        .navigationTitle("Pogoda")
        .task(id: selectedCity) {
            await loadWeather()
        }
    }

    private func weatherCard(_ current: WeatherResponse.Current) -> some View {
        VStack(spacing: 12) {
            Text(Self.weatherDescription(for: current.weather_code).emoji)
                .font(.system(size: 72))
            Text(Self.weatherDescription(for: current.weather_code).text)
                .font(.title2)
            Text("\(Int(current.temperature_2m.rounded()))°C")
                .font(.system(size: 64, weight: .bold))
            HStack(spacing: 24) {
                Label("\(current.relative_humidity_2m)%", systemImage: "humidity")
                Label(String(format: "%.0f km/h", current.wind_speed_10m), systemImage: "wind")
            }
            .font(.headline)
            .foregroundStyle(.secondary)
        }
        .padding(32)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 24))
        .padding(.horizontal)
    }

    private func loadWeather() async {
        isLoading = true
        errorMessage = nil
        weather = nil
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: String(selectedCity.latitude)),
            URLQueryItem(name: "longitude", value: String(selectedCity.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m"),
            URLQueryItem(name: "timezone", value: "auto")
        ]
        guard let url = components?.url else {
            errorMessage = "Nie udało się utworzyć adresu zapytania."
            isLoading = false
            return
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            weather = try JSONDecoder().decode(WeatherResponse.self, from: data)
        } catch {
            errorMessage = "Sprawdź połączenie z internetem i spróbuj ponownie."
        }
        isLoading = false
    }

    private static func weatherDescription(for code: Int) -> (emoji: String, text: String) {
        switch code {
        case 0: return ("☀️", "Bezchmurnie")
        case 1: return ("🌤️", "Przeważnie słonecznie")
        case 2: return ("⛅", "Częściowe zachmurzenie")
        case 3: return ("☁️", "Zachmurzenie")
        case 45, 48: return ("🌫️", "Mgła")
        case 51, 53, 55: return ("🌦️", "Mżawka")
        case 56, 57: return ("🌧️", "Marznąca mżawka")
        case 61, 63, 65: return ("🌧️", "Deszcz")
        case 66, 67: return ("🌧️", "Marznący deszcz")
        case 71, 73, 75: return ("🌨️", "Śnieg")
        case 77: return ("❄️", "Ziarna śniegu")
        case 80, 81, 82: return ("🌦️", "Przelotne opady")
        case 85, 86: return ("🌨️", "Przelotne opady śniegu")
        case 95: return ("⛈️", "Burza")
        case 96, 99: return ("⛈️", "Burza z gradem")
        default: return ("🌡️", "Nieznane warunki")
        }
    }
}
