import AppIntents
import SwiftUI
import WidgetKit

// Flutter 쪽 WidgetService.appGroupId 와 반드시 같아야 함
private let appGroupId = "group.com.hagio.parkingSaver"

// MARK: - Flutter가 넘겨준 차량 목록

struct WidgetCar: Codable {
    let id: String
    let number: String
    let time: String      // 저장 날짜/시간 (주차 정보 없으면 "")
    let location: String  // 층 · 구역
}

enum WidgetCarStore {
    static func loadAll() -> [WidgetCar] {
        guard
            let raw = UserDefaults(suiteName: appGroupId)?.string(forKey: "widget_cars"),
            let data = raw.data(using: .utf8),
            let cars = try? JSONDecoder().decode([WidgetCar].self, from: data)
        else { return [] }
        return cars
    }

    static var defaultCarId: String? {
        UserDefaults(suiteName: appGroupId)?.string(forKey: "widget_default_car")
    }
}

// MARK: - 위젯 편집에서 고르는 '차량' 항목

struct CarEntity: AppEntity {
    let id: String
    let number: String

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "차량"
    static let defaultQuery = CarQuery()

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(number)")
    }
}

struct CarQuery: EntityQuery {
    func entities(for identifiers: [CarEntity.ID]) async throws -> [CarEntity] {
        WidgetCarStore.loadAll()
            .filter { identifiers.contains($0.id) }
            .map { CarEntity(id: $0.id, number: $0.number) }
    }

    func suggestedEntities() async throws -> [CarEntity] {
        WidgetCarStore.loadAll().map { CarEntity(id: $0.id, number: $0.number) }
    }
}

struct SelectCarIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "차량 선택"
    static let description = IntentDescription("위젯에 표시할 차량을 고릅니다.")

    @Parameter(title: "차량")
    var car: CarEntity?
}

// MARK: - 타임라인

struct ParkingEntry: TimelineEntry {
    let date: Date
    let number: String    // 차량 번호 (길면 잘림)
    let time: String      // 저장 날짜/시간 (항상 전부 표시)
    let location: String  // 층 · 구역
    let carId: String
}

struct ParkingProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ParkingEntry {
        ParkingEntry(date: Date(), number: "12가 3456", time: "12.02 15:03",
                     location: "B2 · A-15", carId: "")
    }

    func snapshot(for configuration: SelectCarIntent, in context: Context) async -> ParkingEntry {
        entry(for: configuration)
    }

    func timeline(for configuration: SelectCarIntent, in context: Context) async -> Timeline<ParkingEntry> {
        // 앱에서 저장할 때마다 home_widget 이 갱신을 요청하므로 자동 갱신은 하지 않음
        Timeline(entries: [entry(for: configuration)], policy: .never)
    }

    /// 고른 차량 → (없으면) 최근 주차 차량 → (없으면) 첫 번째 차량
    private func entry(for configuration: SelectCarIntent) -> ParkingEntry {
        let cars = WidgetCarStore.loadAll()
        let picked = cars.first { $0.id == configuration.car?.id }
            ?? cars.first { $0.id == WidgetCarStore.defaultCarId }
            ?? cars.first
        guard let car = picked else {
            return ParkingEntry(date: Date(), number: "parkingSaver", time: "",
                                location: "차량을 추가하세요", carId: "")
        }
        return ParkingEntry(date: Date(), number: car.number, time: car.time,
                            location: car.location, carId: car.id)
    }
}

// MARK: - 화면

struct ParkingWidgetView: View {
    @Environment(\.widgetFamily) var family
    var entry: ParkingEntry

    // homeWidget 쿼리가 있어야 Flutter의 HomeWidget.widgetClicked 로 전달됨
    private var url: URL? {
        var c = URLComponents()
        c.scheme = "parkingsaver"
        c.host = "park"
        c.queryItems = [
            URLQueryItem(name: "carId", value: entry.carId),
            URLQueryItem(name: "homeWidget", value: nil),
        ]
        return c.url
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 0) {
                Text(entry.number)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if !entry.time.isEmpty {
                    Text(" · \(entry.time)")
                        .lineLimit(1)
                        .fixedSize()          // 날짜·시간은 절대 잘리지 않음
                        .layoutPriority(1)
                }
            }
            .font(.caption)
            .foregroundColor(.secondary)

            Text(entry.location)
                .font(.system(size: family == .accessoryRectangular ? 20 : 26, weight: .bold))
                .lineLimit(2)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetURL(url)
        .containerBackground(for: .widget) {
            Color(UIColor.systemBackground)
        }
    }
}

@main
struct ParkingWidget: Widget {
    // Flutter 쪽 WidgetService.iOSName 과 같아야 함
    let kind = "ParkingWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectCarIntent.self, provider: ParkingProvider()) { entry in
            ParkingWidgetView(entry: entry)
        }
        .configurationDisplayName("주차 위치")
        .description("고른 차량의 주차 층과 구역을 보여줍니다. 길게 눌러 '위젯 편집'에서 차량을 바꿀 수 있어요.")
        // iOS 홈 화면에는 2x1 크기가 없어 small(2x2)을 쓰고,
        // 잠금 화면에는 가로형(accessoryRectangular)을 지원
        .supportedFamilies([.systemSmall, .accessoryRectangular])
    }
}
