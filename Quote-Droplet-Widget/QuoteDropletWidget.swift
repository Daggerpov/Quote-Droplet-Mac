//
//  QuoteDropletWidget.swift
//  Quote-Droplet-Widget
//
//  A desktop / Notification Center widget for the Mac: a fresh quote every hour, from the category
//  picked in the widget's settings (right-click > Edit "Quote Droplet"). It fetches straight from the
//  Quote Dropper API, so it needs nothing from the menu bar app.
//

import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Configuration

enum WidgetQuoteCategory: String, AppEnum {
    case all, wisdom, motivation, discipline, philosophy, inspiration, upliftment, love

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Category"
    static var caseDisplayRepresentations: [WidgetQuoteCategory: DisplayRepresentation] = [
        .all: "All",
        .wisdom: "Wisdom",
        .motivation: "Motivation",
        .discipline: "Discipline",
        .philosophy: "Philosophy",
        .inspiration: "Inspiration",
        .upliftment: "Upliftment",
        .love: "Love",
    ]

    var title: String { self == .all ? "Quote Droplet" : rawValue.capitalized }
}

struct QuoteWidgetIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Quote Category"
    static var description = IntentDescription("Choose which kind of quotes the widget shows.")

    @Parameter(title: "Category", default: .all)
    var category: WidgetQuoteCategory
}

// MARK: - Data

struct QuoteEntry: TimelineEntry {
    let date: Date
    let text: String
    let author: String?
    let category: WidgetQuoteCategory

    static let sample = QuoteEntry(
        date: .now,
        text: "The happiness of your life depends upon the quality of your thoughts.",
        author: "Marcus Aurelius",
        category: .all
    )
}

private struct APIQuote: Decodable {
    let text: String
    let author: String?
}

enum QuoteFetcher {
    static let baseURL = "https://quote-dropper-production.up.railway.app"

    /// Longest quote that still reads well at each size.
    static func maxLength(for family: WidgetFamily) -> Int {
        switch family {
            case .systemSmall: return 90
            case .systemMedium: return 160
            default: return 320
        }
    }

    static func randomQuote(category: WidgetQuoteCategory, family: WidgetFamily) async -> QuoteEntry {
        var components = URLComponents(string: baseURL + "/quotes/random")!
        components.queryItems = [
            URLQueryItem(name: "classification", value: category.rawValue),
            URLQueryItem(name: "maxLength", value: String(maxLength(for: family))),
        ]
        do {
            let (data, response) = try await URLSession.shared.data(from: components.url!)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let quote = try JSONDecoder().decode(APIQuote.self, from: data)
            return QuoteEntry(date: .now, text: quote.text, author: validAuthor(quote.author), category: category)
        } catch {
            // Offline: show a known quote instead of an empty widget, and try again sooner
            return QuoteEntry(date: .now, text: QuoteEntry.sample.text, author: QuoteEntry.sample.author, category: category)
        }
    }

    /// Same rule as the apps: hide placeholder authors.
    static func validAuthor(_ author: String?) -> String? {
        guard let author = author?.trimmingCharacters(in: .whitespacesAndNewlines),
              !author.isEmpty, author != "NULL", author != "Unknown Author" else { return nil }
        return author
    }
}

struct QuoteProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> QuoteEntry { .sample }

    func snapshot(for configuration: QuoteWidgetIntent, in context: Context) async -> QuoteEntry {
        if context.isPreview { return .sample }
        return await QuoteFetcher.randomQuote(category: configuration.category, family: context.family)
    }

    func timeline(for configuration: QuoteWidgetIntent, in context: Context) async -> Timeline<QuoteEntry> {
        let entry = await QuoteFetcher.randomQuote(category: configuration.category, family: context.family)
        // A new quote every hour
        return Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(60 * 60)))
    }
}

// MARK: - View

/// The menu bar card's colors: Espresso in dark mode, Linen in light mode.
struct WidgetPalette {
    let background: Color
    let text: Color
    let accent: Color

    static let espresso = WidgetPalette(
        background: Color(red: 0x3A / 255, green: 0x2C / 255, blue: 0x24 / 255),
        text: Color(red: 0xF7 / 255, green: 0xEE / 255, blue: 0xDD / 255),
        accent: Color(red: 0xE8 / 255, green: 0xB6 / 255, blue: 0x6B / 255)
    )
    static let linen = WidgetPalette(
        background: Color(red: 0xF6 / 255, green: 0xF0 / 255, blue: 0xE6 / 255),
        text: Color(red: 0x3A / 255, green: 0x2E / 255, blue: 0x27 / 255),
        accent: Color(red: 0xA9 / 255, green: 0x49 / 255, blue: 0x2A / 255)
    )
}

struct QuoteWidgetView: View {
    let entry: QuoteEntry
    /// Set only by the offscreen renderer in scripts/store-media (the environment value is read-only)
    var familyOverride: WidgetFamily? = nil
    @Environment(\.widgetFamily) private var environmentFamily
    @Environment(\.colorScheme) private var colorScheme

    private var family: WidgetFamily { familyOverride ?? environmentFamily }

    private var palette: WidgetPalette { colorScheme == .dark ? .espresso : .linen }

    private var quoteFontSize: CGFloat {
        switch family {
            case .systemSmall: return 15
            case .systemMedium: return 18
            default: return 24
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: family == .systemSmall ? 6 : 10) {
            HStack(spacing: 5) {
                Image(systemName: "drop.fill")
                    .font(.system(size: 10, weight: .bold))
                Text(entry.category.title.uppercased())
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.2)
                    .lineLimit(1)
            }
            .foregroundColor(palette.accent)

            Text(entry.text)
                .font(.system(size: quoteFontSize, design: .serif))
                .foregroundColor(palette.text)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

            if let author = entry.author {
                Text("— \(author)")
                    .font(.system(size: family == .systemSmall ? 11 : 13, weight: .semibold))
                    .foregroundColor(palette.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .containerBackground(palette.background, for: .widget)
    }
}

// MARK: - Widget

struct QuoteDropletWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "QuoteDropletMacWidget", intent: QuoteWidgetIntent.self, provider: QuoteProvider()) { entry in
            QuoteWidgetView(entry: entry)
        }
        .configurationDisplayName("Quote Droplet")
        .description("A new quote every hour. Edit the widget to pick a category.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct QuoteDropletWidgetBundle: WidgetBundle {
    var body: some Widget {
        QuoteDropletWidget()
    }
}

#Preview(as: .systemMedium) {
    QuoteDropletWidget()
} timeline: {
    QuoteEntry.sample
}
