import SwiftData
import SwiftUI
import WidgetKit

struct ResoDeckWidgetItem: Identifiable {
    let id: String
    let title: String
    let isDone: Bool
}

struct ResoDeckWidgetEntry: TimelineEntry {
    let date: Date
    let items: [ResoDeckWidgetItem]
    let completed: Int
    let total: Int
    let errorMessage: String?
}

struct ResoDeckWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> ResoDeckWidgetEntry {
        ResoDeckWidgetEntry(
            date: .now,
            items: [
                ResoDeckWidgetItem(id: UUID().uuidString, title: "Morning movement", isDone: false),
                ResoDeckWidgetItem(id: UUID().uuidString, title: "Read 20 pages", isDone: true)
            ],
            completed: 1,
            total: 2,
            errorMessage: nil
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (ResoDeckWidgetEntry) -> Void) {
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ResoDeckWidgetEntry>) -> Void) {
        let entry = loadEntry()
        completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(30 * 60))))
    }

    private func loadEntry() -> ResoDeckWidgetEntry {
        do {
            let container = try ResoDeckPersistence.makeContainer()
            let context = ModelContext(container)
            let items = try context.fetch(
                FetchDescriptor<TrackableItemEntity>(
                    sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
                )
            ).filter { $0.deletedAt == nil }
            let done = items.filter(\.didCompleteToday).count
            return ResoDeckWidgetEntry(
                date: .now,
                items: items.prefix(4).map {
                    ResoDeckWidgetItem(id: $0.id.uuidString, title: $0.title, isDone: $0.didCompleteToday)
                },
                completed: done,
                total: items.count,
                errorMessage: nil
            )
        } catch {
            return ResoDeckWidgetEntry(
                date: .now,
                items: [],
                completed: 0,
                total: 0,
                errorMessage: error.localizedDescription
            )
        }
    }
}

struct ResoDeckWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ResoDeckWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("ResoDeck", systemImage: "sparkle")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ResoDeckPalette.charcoal)
                Spacer()
                Text("\(entry.completed)/\(entry.total)")
                    .font(.caption.bold())
                    .monospacedDigit()
                    .foregroundStyle(ResoDeckPalette.sage)
            }

            if let errorMessage = entry.errorMessage {
                Text(errorMessage)
                    .font(.caption2)
                    .foregroundStyle(ResoDeckPalette.secondaryInk)
                Spacer(minLength: 0)
            } else if entry.items.isEmpty {
                Text("Everything is clear for now.")
                    .font(.caption)
                    .foregroundStyle(ResoDeckPalette.secondaryInk)
                Spacer(minLength: 0)
            } else {
                ForEach(Array(entry.items.prefix(family == .systemSmall ? 1 : 3))) { item in
                    Button(intent: ToggleItemIntent(itemID: item.id)) {
                        HStack(spacing: 7) {
                            Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(item.isDone ? ResoDeckPalette.sage : ResoDeckPalette.secondaryInk)
                            Text(item.title)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                                .foregroundStyle(ResoDeckPalette.charcoal)
                            Spacer(minLength: 0)
                        }
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
            }
        }
        .padding()
        .fontDesign(.rounded)
        .containerBackground(ResoDeckPalette.cream, for: .widget)
    }
}

struct ResoDeckWidget: Widget {
    let kind = "ResoDeckWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ResoDeckWidgetProvider()) { entry in
            ResoDeckWidgetView(entry: entry)
        }
        .configurationDisplayName("ResoDeck")
        .description("A gentle nudge toward today's priorities.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct ResoDeckWidgetBundle: WidgetBundle {
    var body: some Widget {
        ResoDeckWidget()
    }
}
