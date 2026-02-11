//
//  RiderHomeView.swift
//  uber_clone
//
//  Created by Zhibek Yessilzhan on 04.02.2026.
//


import SwiftUI
import MapKit

struct RiderHomeView: View {
    @StateObject private var locationManager = LocationManager()
    @StateObject private var vm = RiderTripViewModel()

    @State private var showingPickupSearch = false
    @State private var showingDropoffSearch = false
    

    var body: some View {
        ZStack(alignment: .bottom) {
            RiderMapView(
                userCoordinate: locationManager.lastCoordinate,
                pickup: vm.pickup,
                dropoff: vm.dropoff,
                route: vm.route,
                driverCoordinate: nil
            )
            .ignoresSafeArea()

            VStack(spacing: 10) {
                TripStatusBannerView(trip: vm.trip) { vm.cancelTrip() }
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                    .opacity(vm.trip == nil ? 0 : 1)

                Spacer()

                TripRequestSheetView(
                    pickup: vm.pickup,
                    dropoff: vm.dropoff,
                    estimate: vm.previewEstimate,
                    isEnabled: vm.trip == nil,
                    canRequest: vm.canRequest,
                    onSelectPickup: { showingPickupSearch = true },
                    onSelectDropoff: { showingDropoffSearch = true },
                    onRequestRide: { vm.requestRide() },
                    onUseCurrentLocation: {
                        guard let coord = locationManager.lastCoordinate else { return }
                        Task {
                            if let place = await CurrentLocationPicker.makePlace(from: coord) {
                                vm.setPickup(place)
                            }
                        }
                    }
                )
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
                
                Text("route=\(vm.route != nil) estimate=\(vm.previewEstimate != nil)")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(.bottom, 4)
            }
        }
        .navigationTitle("Rider")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingPickupSearch) {
            NavigationStack {
                PlaceSearchView { place in
                    vm.setPickup(place)
                    showingPickupSearch = false
                }
                .navigationTitle("Pickup")
                .navigationBarTitleDisplayMode(.inline)
            }
        }
        .sheet(isPresented: $showingDropoffSearch) {
            NavigationStack {
                PlaceSearchView { place in
                    vm.setDropoff(place)
                    showingDropoffSearch = false
                }
                .navigationTitle("Destination")
                .navigationBarTitleDisplayMode(.inline)
            }
        }
        .onAppear {
            locationManager.requestWhenInUse()
        }
    }
}

#Preview {
    NavigationStack { RiderHomeView() }
}
