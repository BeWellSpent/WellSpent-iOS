import SwiftUI
import WellSpentAPI
import WellSpentREST

struct AddPaymentMethodView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable private var viewModel: AddPaymentMethodViewModel
    private let people: [Wellspent_V1_BudgetPerson]
    private let onDone: (Wellspent_V1_PaymentMethod) -> Void

    init(
        people: [Wellspent_V1_BudgetPerson],
        restClient: WellSpentREST.Client,
        onDone: @escaping (Wellspent_V1_PaymentMethod) -> Void
    ) {
        _viewModel = Bindable(wrappedValue: AddPaymentMethodViewModel(restClient: restClient))
        self.people = people
        self.onDone = onDone
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $viewModel.name)
                        .accessibilityIdentifier("paymentMethodNameField")

                    Picker("Type", selection: $viewModel.type) {
                        ForEach(PaymentTypeLabel.selectable, id: \.self) { type in
                            Text(PaymentTypeLabel.text(for: type)).tag(type)
                        }
                    }
                    .accessibilityIdentifier("paymentMethodTypePicker")

                    ColorDotPickerField(
                        title: "Owner",
                        selection: $viewModel.personID,
                        options: people.map { ColorDotOption(id: $0.id, name: $0.userName, hex: $0.color) },
                        noneOption: (id: Int64(0), label: "Select a person"),
                        accessibilityIdentifier: "paymentMethodOwnerPicker"
                    )

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Color").font(.caption).foregroundStyle(.secondary)
                        PresetColorPickerView(hex: $viewModel.color)
                    }
                }

                if viewModel.asksForOpeningBalance {
                    Section {
                        Group {
                            if viewModel.type == .credit {
                                TextField("Amount owed today", text: $viewModel.openingBalanceText)
                            } else {
                                TextField("Balance today", text: $viewModel.openingBalanceText)
                            }
                        }
                        .keyboardType(.decimalPad)
                        .accessibilityIdentifier("paymentMethodOpeningBalanceField")
                    } footer: {
                        if viewModel.type == .credit {
                            Text("What you owe on this card right now, so Reports can show what is still owed each month. Enter 0 if it is paid off. A card linked to your bank uses the bank's balance instead.")
                        } else {
                            Text("The money in this account right now, so Home can show your real cash. An account linked to your bank uses the bank's balance instead.")
                        }
                    }
                }

                if let errorMessage = viewModel.errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                            .accessibilityIdentifier("paymentMethodErrorMessage")
                    }
                }
            }
            .sheetChrome(Text("Add Payment Method")) { dismiss() }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task {
                            if let method = await viewModel.submit() {
                                onDone(method)
                                dismiss()
                            }
                        }
                    } label: {
                        if viewModel.isSubmitting {
                            ProgressView()
                        } else {
                            Text("Add")
                        }
                    }
                    .disabled(!viewModel.canSubmit)
                    .accessibilityIdentifier("savePaymentMethodButton")
                }
            }
        }
    }
}

#Preview {
    AddPaymentMethodView(
        people: [.with { $0.id = 1; $0.userName = "Jane" }],
        restClient: RESTClient.makePublicClient(baseURL: "http://localhost:1")
    ) { _ in }
}
