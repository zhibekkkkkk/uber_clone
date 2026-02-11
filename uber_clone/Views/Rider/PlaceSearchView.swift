//
//  PlaceSearchView.swift
//  uber_clone
//
//  Created by Zhibek Yessilzhan on 04.02.2026.
//

import SwiftUI
import MapKit

struct PlaceSearchView: View {
    let onPlaceSelected: (Place) -> Void

    @State private var query = ""
    @StateObject private var completer = SearchCompleter()

    var body: some View {
        List {
            ForEach(completer.results, id: \.self) { item in
                Button {
                    Task {
                        if let place = await SearchResolver.resolve(item) {
                            onPlaceSelected(place)
                        }
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title).font(.body)
                        if !item.subtitle.isEmpty {
                            Text(item.subtitle).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always))
        .onChange(of: query) { _, newValue in
            completer.update(query: newValue)
        }
        .onAppear {
            completer.update(query: query)
        }
    }
}

@MainActor
final class SearchCompleter: NSObject, ObservableObject, MKLocalSearchCompleterDelegate {
    @Published var results: [MKLocalSearchCompletion] = []

    private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest]
    }

    func update(query: String) {
        completer.queryFragment = query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        results = completer.results
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        results = []
    }
}

enum SearchResolver {
    static func resolve(_ completion: MKLocalSearchCompletion) async -> Place? {
        let request = MKLocalSearch.Request(completion: completion)
        let search = MKLocalSearch(request: request)

        return await withCheckedContinuation { cont in
            search.start { response, _ in
                guard
                    let item = response?.mapItems.first
                else {
                    cont.resume(returning: nil)
                    return
                }

                let coord = item.placemark.coordinate
                let title = item.name ?? completion.title
                let subtitle = completion.subtitle.isEmpty ? item.placemark.title : completion.subtitle

                let place = Place(
                    title: title,
                    subtitle: subtitle,
                    coordinate: Coordinate(coord)
                )
                cont.resume(returning: place)
            }
        }
    }
}
