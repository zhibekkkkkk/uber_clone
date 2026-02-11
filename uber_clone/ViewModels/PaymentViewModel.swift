//
//  PaymentViewModel.swift
//  uber_clone
//
//  Created by Zhibek Yessilzhan on 09.02.2026.
//

import Foundation

@MainActor
final class PaymentViewModel: ObservableObject {

    @Published var txtName: String = ""
    @Published var txtCardNumber: String = ""
    @Published var txtCardYear: String = ""
    @Published var txtCardMonth: String = ""

    @Published private(set) var listArr: [PaymentModel] = []
    @Published var showError: Bool = false
    @Published var errorMessage: String = ""

    private let service: PaymentService

    init(service: PaymentService = MockPaymentService()) {
        self.service = service
    }

    func load() {
        Task {
            do {
                listArr = try await service.list()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }

    func clearAll() {
        txtName = ""
        txtCardNumber = ""
        txtCardYear = ""
        txtCardMonth = ""
    }

    func remove(_ pObj: PaymentModel) {
        Task {
            do {
                try await service.remove(id: pObj.id)
                listArr = try await service.list()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }

    func add(didDone: (() -> Void)? = nil) {
        let name = txtName.trimmingCharacters(in: .whitespacesAndNewlines)
        let number = txtCardNumber.filter(\.isNumber)
        let month = txtCardMonth.filter(\.isNumber)
        let year = txtCardYear.filter(\.isNumber)

        if name.isEmpty {
            errorMessage = "Please enter name"
            showError = true
            return
        }
        if number.count != 16 {
            errorMessage = "Please enter valid card number"
            showError = true
            return
        }
        if month.count != 2 {
            errorMessage = "Please enter valid card month"
            showError = true
            return
        }
        if year.count != 4 {
            errorMessage = "Please enter valid card year"
            showError = true
            return
        }

        Task {
            do {
                try await service.add(name: name, cardNumber: number, month: month, year: year)
                clearAll()
                listArr = try await service.list()
                didDone?()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }
}
